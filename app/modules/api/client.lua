local State = require("modules.state")
local C = State.modules.config.C
local ApiClient = State.modules.ApiClient
local Config = State.modules.config
local Downloader = State.modules.Downloader
local Input = State.modules.Input
local Text = State.modules.Text
local DateTime = State.modules.DateTime
local Cache = State.modules.ApiCache
local API = 'https://labs.j-novel.club/app/v2'
local EMBED = 'https://labs.j-novel.club/embed/v2'

------------------------------------------------------------------ network

ApiClient.pending = nil

local wifi_started
local schedule_refresh
local DEFERRED = 'Background refresh deferred'

function ApiClient.is_deferred(err)
  return err == DEFERRED
end

function ApiClient.body_snippet(body)
  if type(body) ~= 'string' then return '' end
  local s = body:gsub('<[^>]*>', ' '):gsub('%s+', ' ')
  return Text.short(s, 90)
end

-- opts: {url, method, body, auth(bool), on_supersede(fn),
-- background(bool)}; on_done(resp_table) or
-- on_done(nil, err_text, status).
-- A new FOREGROUND request SUPERSEDES any in-flight one: the old
-- firmware job is cancelled (ctx.net:request returns a job with
-- cancel) and its late reply, if one still arrives, is ignored
-- by job identity. on_supersede lets the old caller clean up its
-- loading flags so the work can resume cleanly when the user
-- comes back. The one exception is an EPUB download: taps are
-- blocked while it runs (see tap), so nothing ever supersedes
-- its requests.
-- BACKGROUND requests (availability counting, description
-- prefetches) yield instead: they never start while a
-- foreground request is pending (their on_supersede runs so
-- they can resume later), and any foreground request supersedes
-- them -- counting must never collide with navigation.
-- Cancelling is asynchronous in the firmware: a request issued
-- right after a cancel can be refused outright as "busy"
-- (on-device: "Parts failed: could not ask: busy" after opening
-- a volume while counts were running). That refusal is retried
-- after a short delay instead of surfacing as an error; the
-- busy/loading popup stays up meanwhile. No user-facing error
-- ever says "busy".
-- Track the lease we requested, not the physical radio state.
-- Never use a cache hit as a reason to wake the radio.
function ApiClient.wifi_lease_active()
  if ApiClient.offline or not wifi_started then return false end
  local now = DateTime.now_sec()
  return now > 0 and now >= wifi_started
    and (now - wifi_started) * 1000 < C.WIFI_LEASE_MS
end

function ApiClient.keep_wifi(ms)
  local ok, result = pcall(function() return ctx.net:keep_wifi(ms) end)
  if ok and result ~= false and ms == C.WIFI_LEASE_MS then
    local now = DateTime.now_sec()
    wifi_started = now > 0 and now or nil
  else
    wifi_started = nil
  end
end

local function response_header(resp, name)
  if type(resp.headers) ~= "table" then return nil end
  for key, value in pairs(resp.headers) do
    if type(key) == "string" and key:lower() == name and type(value) == "string" then
      return value
    end
  end
end

-- Common scheduling rules for network requests and local cache hits.
local function prepare_request(opts)
  if opts.background and ApiClient.pending and not ApiClient.pending.background then
    if opts.on_supersede then pcall(opts.on_supersede) end
    return false
  end
  if ApiClient.pending then
    local old = ApiClient.pending
    ApiClient.pending, State.busy = nil, nil
    if old.handle then
      pcall(function() old.handle:cancel() end)
    end
    if old.on_supersede then pcall(old.on_supersede) end
  end
  return true
end

-- Connectivity is inferred from actual transport results, not Wi-Fi's
-- enabled flag. HTTP errors mean the origin was reachable.
local function transport_failed(err, code)
  if ApiClient.is_deferred(err) or (code and code >= 100) then return false end
  local t = tostring(err or ''):lower()
  return not t:find('busy', 1, true) and not t:find('occupied', 1, true)
    and not t:find('invalid_argument', 1, true) and not t:find('cancel', 1, true)
end

local function mark_offline()
  ApiClient.offline = true
  wifi_started = nil
end

local function request(opts, label, on_done)
  -- Optional work may use an existing connection, but cannot wake it.
  -- Complete the callback so feature loading flags are released.
  if opts.background and not ApiClient.wifi_lease_active() then
    on_done(nil, DEFERRED)
    return
  end
  if not prepare_request(opts) then return end
  local headers = { ['Accept'] = 'application/json', ['User-Agent'] = Config.UA }
  if opts.auth and State.token then headers['Authorization'] = 'Bearer ' .. State.token end
  if opts.etag then headers['If-None-Match'] = opts.etag end
  if opts.last_modified then headers['If-Modified-Since'] = opts.last_modified end
  local ropts = { url = opts.url, method = opts.method or 'GET', headers = headers,
                  timeout_ms = opts.timeout or 45000 }
  if opts.body then
    headers['Content-Type'] = 'application/json'
    headers['Content-Length'] = tostring(#opts.body)
    ropts.body = opts.body
  end
  State.busy = label
  local job = { on_supersede = opts.on_supersede,
    background = opts.background or nil, tries = 0 }
  ApiClient.pending = job
  Input.refresh()
  local attempt
  local function fail(msg)
    if transport_failed(msg) then mark_offline() end
    if ApiClient.pending == job then ApiClient.pending, State.busy = nil, nil end
    local okd, e = pcall(on_done, nil, msg)
    if not okd then
      if State.reset_operation_flags then State.reset_operation_flags() end
      State.status = 'Error: ' .. Text.short(e, 60)
    end
    Input.refresh()
  end
  local function retry_or_fail(msg)
    -- refused as busy: the cancelled predecessor is still
    -- winding down in the firmware. Wait a beat and ask again;
    -- superseded meanwhile (pending ~= job) means just stop.
    job.tries = job.tries + 1
    if job.tries <= C.BUSY_RETRIES and ctx.after then
      local ok = pcall(function()
        ctx:after(C.BUSY_RETRY_MS, function()
          if ApiClient.pending == job then attempt() end
        end)
      end)
      if ok then return end
    end
    fail(msg)
  end
  attempt = function()
    if opts.background and not ApiClient.wifi_lease_active() then
      fail(DEFERRED)
      return
    end
    ApiClient.keep_wifi(C.WIFI_LEASE_MS)
    local requested_at = opts.cache and DateTime.now_sec()
    local ok, handle, herr = pcall(function()
      return ctx.net:request(ropts, function(c, resp)
        if ApiClient.pending ~= job then return end
        if type(resp) == 'table' and resp.error
            and tostring(resp.error):lower():find('busy', 1, true)
            and (type(resp.body) ~= 'string' or resp.body == '') then
          retry_or_fail('network was occupied; tap again')
          return
        end
        ApiClient.pending, State.busy = nil, nil
        local okh, e = pcall(function()
          if type(resp) ~= 'table' then mark_offline(); on_done(nil, 'no answer from network'); return end
          local code = tonumber(resp.status) or tonumber(resp.code)
          if code and code >= 100 then ApiClient.offline = false
          elseif transport_failed(resp.error or resp.err, code) then mark_offline() end
          local body = type(resp.body) == 'string' and resp.body or ''
          local result = { status = code, body = body, bytes = tonumber(resp.bytes),
            rerr = resp.error or resp.err }
          if opts.cache then
            result.etag = response_header(resp, 'etag')
            result.last_modified = response_header(resp, 'last-modified')
            result.cache_control = response_header(resp, 'cache-control')
            result.vary = response_header(resp, 'vary')
            result.date = response_header(resp, 'date')
            result.expires = response_header(resp, 'expires')
            result.age = response_header(resp, 'age')
            result.requested_at = requested_at
            result.received_at = DateTime.now_sec()
          end
          if code == 304 and (opts.etag or opts.last_modified) then
            on_done(result)
            return
          end
          if (resp.error or resp.err) and body == '' then on_done(nil, tostring(resp.error or resp.err), code); return end
          if code and code >= 400 then
            local msg
            if (code == 401 or code == 403) and opts.auth then
              msg = 'HTTP ' .. code .. ': login expired or rejected. Log in again (Settings).'
            elseif code == 503 and body:lower():find('cloudflare', 1, true) then
              msg = 'HTTP 503: Cloudflare blocked the request. Try again on home Wi-Fi.'
            else
              msg = 'HTTP ' .. code .. ': ' .. ApiClient.body_snippet(body)
            end
            on_done(nil, msg, code)
            return
          end
          on_done(result)
        end)
        if not okh then
          -- a handler that dies (e.g. out of memory parsing) must
          -- not leave loading/download flags stuck: reset them all
          -- so navigation always works again
          if State.reset_operation_flags then State.reset_operation_flags() end
          State.status = 'Error: ' .. Text.short(e, 60)
          State.gc()
        end
        Input.refresh()
        -- A real response can reopen the opportunity to drain queued
        -- ETag refreshes. Do not retry on a timer while disconnected.
        if schedule_refresh then schedule_refresh(300) end
      end)
    end)
    if ok and handle then job.handle = handle; return end
    if not ok or (not handle and herr) then
      -- firmware refused the request outright: the callback will
      -- never fire. "busy" (a just-cancelled job still winding
      -- down) retries; anything else fails now, not hangs.
      local why = tostring(ok and herr or handle)
      if why:lower():find('busy', 1, true) then
        retry_or_fail('network was occupied; tap again')
      else
        fail('could not ask: ' .. Text.short(why, 60))
      end
    end
  end
  attempt()
end

-- Abandon any in-flight request without starting a new one (tab
-- switch to Settings, Back out of a loading screen, log out).
ApiClient.cancel_pending = function(silent)
  if not ApiClient.pending then return end
  local old = ApiClient.pending
  ApiClient.pending, State.busy = nil, nil
  if old.handle then pcall(function() old.handle:cancel() end) end
  if not silent and old.on_supersede then pcall(old.on_supersede) end
end

-- Salvage complete event objects from a truncated {"events":[...]} body.
-- The firmware caps a response at ~128 KB; a long events list arrives cut
-- off mid-object and plain JSON decoding fails, even though most events
-- are intact. Scan the array respecting strings/escapes, brace-match each
-- top-level object, and decode the ones that are whole.
function ApiClient.salvage_events(body)
  if type(body) ~= 'string' then return nil end
  local arr = body:find('"events"', 1, true)
  if not arr then return nil end
  local i = body:find('[', arr, true)
  if not i then return nil end
  i = i + 1
  local events = {}
  while i <= #body do
    local c = body:sub(i, i)
    if c == ']' then break
    elseif c == '{' then
      local depth, in_str, esc, j = 0, false, false, i
      while j <= #body do
        local ch = body:sub(j, j)
        if in_str then
          if esc then esc = false
          elseif ch == '\\' then esc = true
          elseif ch == '"' then in_str = false end
        elseif ch == '"' then in_str = true
        elseif ch == '{' then depth = depth + 1
        elseif ch == '}' then
          depth = depth - 1
          if depth == 0 then break end
        end
        j = j + 1
      end
      if depth ~= 0 then break end  -- truncated tail object: stop here
      local okj, ev = pcall(function()
        return ctx.json:decode(body:sub(i, j)) end)
      if okj and type(ev) == 'table' then events[#events + 1] = ev end
      i = j + 1
    else
      i = i + 1
    end
  end
  if #events == 0 then return nil end
  return { events = events, salvaged = true }
end

-- GET JSON from the API; on_done(data_table) or on_done(nil, err, status).
-- opts.salvage_events: fall back to salvage_events() on a decode failure.
-- Decode a JSON reply body. An empty body, a bare [] / {} or null
-- is a valid EMPTY result (a search with no matches can come back
-- exactly like that), never an "unexpected reply" error. Only a
-- body that is present but unparseable is an error.
function ApiClient.decode_reply(body)
  local trimmed = type(body) == 'string'
    and body:gsub('^%s+', ''):gsub('%s+$', '') or ''
  if trimmed == '' or trimmed == 'null' then return {} end
  local okj, data = pcall(function() return ctx.json:decode(body) end)
  if okj and type(data) == 'table' then return data end
  if okj and data == nil then return {} end  -- decoded null
  return nil
end

-- The UI callback is invoked once. Background refreshes update only the
-- persistent snapshot; visible lists never jump under the user's finger.
local refresh_queue, refresh_timer, refresh_epoch = {}, false, 0

local function drop_refreshes()
  refresh_queue = {}
  refresh_timer = false
  refresh_epoch = refresh_epoch + 1
end

local function enqueue(spec)
  if not spec.scope or ApiClient.auth_rejected then return end
  for _, item in ipairs(refresh_queue) do
    if item.scope.url == spec.scope.url and item.scope.token == spec.scope.token then return end
  end
  if #refresh_queue >= 6 then table.remove(refresh_queue, 1) end
  refresh_queue[#refresh_queue + 1] = spec
  schedule_refresh(300)
end

-- Cache-only network operation, no view callback or feature state.
-- On a lost/corrupt conditional response, retry once without validators.
local function fetch_metadata(spec, cached, background, label, opts, done, unconditional)
  local scope = spec.scope
  local conditional = not spec.snapshot and not unconditional and cached
  request({ url = spec.url, method = spec.method, body = spec.body,
    auth = true, cache = scope ~= nil, timeout = scope and 20000 or nil,
    etag = conditional and cached.etag,
    last_modified = conditional and cached.last_modified,
    background = background, on_supersede = opts and opts.on_supersede }, label,
    function(resp, err, code)
      if not resp then
        if (code == 401 or code == 403) and (scope or spec.url:find("/me?format=json", 1, true)) then
          -- A rejected authenticated metadata request must not be hidden
          -- by a stale snapshot. Disable reuse until a new login.
          ApiClient.auth_rejected = true
          drop_refreshes()
          Cache.clear()
          State.status = 'Login expired or rejected. Log in again (Settings).'
        end
        if ApiClient.offline and transport_failed(err, code) and not background then
          err = 'Offline: no usable cached response'
        end
        done(nil, err, code)
        return
      end
      if resp.status == 304 then
        local valid = conditional and (cached.etag or cached.last_modified)
          and not (cached.etag and resp.etag and cached.etag ~= resp.etag)
        local body = valid and Cache.read(cached)
        local data = body and ApiClient.decode_reply(body)
        if data then
          Cache.revalidate(cached, resp)
          done(data)
        elseif conditional and not unconditional then
          Cache.discard(cached)
          fetch_metadata(spec, nil, background, label, opts, done, true)
        else
          done(nil, 'unexpected HTTP 304', 304)
        end
        return
      end
      local data = ApiClient.decode_reply(resp.body)
      if not data then
        if cached then Cache.discard(cached) end
        if opts and opts.salvage_events then
          data = ApiClient.salvage_events(resp.body)
          if data then done(data); return end
        end
        done(nil, 'unexpected reply (HTTP ' .. tostring(resp.status) .. ')')
        return
      end
      if scope and not ApiClient.auth_rejected and resp.status == 200 and not resp.rerr
          and (not resp.bytes or resp.bytes <= #resp.body) then
        if not Cache.put(scope, resp) and cached then Cache.discard(cached) end
      elseif cached then Cache.discard(cached) end
      done(data)
    end)
end

schedule_refresh = function(delay)
  if refresh_timer or #refresh_queue == 0 or not ctx.after
      or not ApiClient.wifi_lease_active() then return end
  refresh_timer = true
  local epoch = refresh_epoch
  local ok = pcall(function() ctx:after(delay, function()
    if epoch ~= refresh_epoch then return end
    refresh_timer = false
    if not ApiClient.wifi_lease_active() then return end
    if ApiClient.pending or Downloader.epub_job or State.UI.dl_pending then
      schedule_refresh(1000)
      return
    end
    local spec = table.remove(refresh_queue, 1)
    if not spec then return end
    if ApiClient.auth_rejected or spec.scope.token ~= State.token
        or spec.scope.owner ~= State.username then
      schedule_refresh(300)
      return
    end
    local cached = Cache.lookup(spec.scope)
    if not cached or Cache.fresh(cached) then schedule_refresh(300); return end
    fetch_metadata(spec, cached, true, nil, { on_supersede = function()
      -- Navigation wins; revisit the resource to schedule it again.
      schedule_refresh(300)
    end }, function(data, err, code)
      if epoch ~= refresh_epoch then return end
      if not data and ApiClient.offline and transport_failed(err, code) then
        spec.retries = (spec.retries or 0) + 1
        if spec.retries <= 2 then enqueue(spec) end
      end
      schedule_refresh(300)
    end)
  end) end)
  if not ok then refresh_timer = false end
end

local function metadata_request(spec, label, on_done, opts)
  local scope = spec.scope
  local entry = scope and Cache.lookup(scope)
  local force = opts and opts.force_network
  local function fetch(cached)
    fetch_metadata(spec, cached, opts and opts.background, label, opts,
      function(data, err, code)
        -- Explicit refresh still retains a permitted snapshot if the
        -- origin cannot be reached. Never hide an authentication error.
        if not data and force and cached and ApiClient.offline
            and transport_failed(err, code) and Cache.stale_allowed(cached)
            and not ApiClient.auth_rejected then
          local body = Cache.read(cached)
          data = body and ApiClient.decode_reply(body)
          if data then
            ApiClient.cached_gen = State.UI.gen
            enqueue(spec)
            on_done(data)
            return
          end
        end
        on_done(data, err, code)
      end)
  end
  if not force and entry and (Cache.fresh(entry) or Cache.stale_allowed(entry))
      and not ApiClient.auth_rejected then
    if not prepare_request(opts or {}) then return end
    local job = { background = opts and opts.background,
      on_supersede = opts and opts.on_supersede }
    ApiClient.pending = job
    State.busy = label
    local function deliver()
      if ApiClient.pending ~= job then return end
      ApiClient.pending, State.busy = nil, nil
      local ok, err = pcall(function()
        local fresh = Cache.fresh(entry)
        if not fresh and not Cache.stale_allowed(entry) then fetch(entry); return end
        local body = Cache.read(entry)
        local data = body and ApiClient.decode_reply(body)
        if not data then Cache.discard(entry); fetch(nil); return end
        if not fresh then
          ApiClient.cached_gen = State.UI.gen
          enqueue(spec)
        end
        on_done(data)
      end)
      if not ok then
        if State.reset_operation_flags then State.reset_operation_flags() end
        State.status = 'Error: ' .. Text.short(err, 60)
        State.gc()
      end
      Input.refresh()
    end
    if ctx.after then
      local ok = pcall(function() ctx:after(1, deliver) end)
      if ok then return end
    end
    deliver()
    return
  end
  fetch(entry)
end

local function api_get(path, label, on_done, opts, cacheable)
  local sep = path:find('?', 1, true) and '&' or '?'
  local url = API .. path .. sep .. 'format=json'
  local scope = cacheable and not ApiClient.auth_rejected and Cache.scope(url) or nil
  metadata_request({ url = url, scope = scope }, label, on_done, opts)
end

-- Only this known read-only catalogue query POST may have an application
-- snapshot. Never send conditional POSTs or cache arbitrary mutations.
local function api_post(path, body_table, label, on_done, opts)
  local okj, body = pcall(function() return ctx.json:encode(body_table) end)
  if not okj or type(body) ~= 'string' then on_done(nil, 'could not encode request'); return end
  local sep = path:find('?', 1, true) and '&' or '?'
  local url = API .. path .. sep .. 'format=json'
  local keys = {}
  for k, v in pairs(body_table) do
    keys[#keys + 1] = Text.url_encode(k) .. '=' .. Text.url_encode(tostring(v))
  end
  table.sort(keys)
  local key = 'POST ' .. url .. '|' .. table.concat(keys, '&')
  local scope = not ApiClient.auth_rejected and Cache.scope(key, true) or nil
  metadata_request({ url = url, method = 'POST', body = body, scope = scope,
    snapshot = true }, label, on_done, opts)
end

------------------------------------------------------------------ JNC operations

function ApiClient.clear_cache()
  drop_refreshes()
  ApiClient.auth_rejected, ApiClient.cached_gen = nil, nil
  Cache.clear()
end

function ApiClient.login(login, password, label, on_done)
  local body
  local okj, enc = pcall(function()
    return ctx.json:encode({ login = login, password = password, slim = true })
  end)
  if okj and type(enc) == 'string' then
    body = enc
  else
    local function esc(s)
      return '"' .. tostring(s):gsub('[\\"]', '\\%0'):gsub('\n', '\\n') .. '"'
    end
    body = '{"login":' .. esc(login) .. ',"password":' .. esc(password) .. ',"slim":true}'
  end
  request({ url = API .. '/auth/login?format=json',
    method = 'POST', body = body }, label, on_done)
end

function ApiClient.get_account(label, on_done)
  api_get('/me', label, on_done)
end

local function series_path(limit, skip)
  return '/series?limit=' .. limit .. '&skip=' .. skip
end

function ApiClient.list_series(limit, skip, label, on_done, opts)
  api_get(series_path(limit, skip), label, on_done, opts, true)
end

function ApiClient.query_series(limit, skip, query, label, on_done, opts)
  api_post(series_path(limit, skip), query, label, on_done, opts)
end

local function events_path(from_epoch, to_epoch)
  local from = DateTime.iso_date(from_epoch) .. 'T00:00:00.000Z'
  local to = DateTime.iso_date(to_epoch) .. 'T00:00:00.000Z'
  return '/events?limit=100&start_date=' .. Text.url_encode(from)
    .. '&end_date=' .. Text.url_encode(to)
end

function ApiClient.get_events(from_epoch, to_epoch, label, on_done, opts)
  api_get(events_path(from_epoch, to_epoch), label, on_done, opts, true)
end

function ApiClient.get_series(id, label, on_done, opts)
  api_get('/series/' .. Text.url_encode(id), label, on_done, opts, true)
end

function ApiClient.get_series_aggregate(id, label, on_done, opts)
  api_get('/series/' .. Text.url_encode(id) .. '/aggregate', label, on_done, opts, true)
end

function ApiClient.get_series_volumes(id, label, on_done, opts)
  api_get('/series/' .. Text.url_encode(id) .. '/volumes?limit=100', label, on_done, opts, true)
end

function ApiClient.get_volume(id, label, on_done, opts)
  api_get('/volumes/' .. Text.url_encode(id), label, on_done, opts, true)
end

function ApiClient.get_volume_parts(id, label, on_done, opts)
  api_get('/volumes/' .. Text.url_encode(id) .. '/parts?limit=100', label, on_done, opts, true)
end

function ApiClient.get_part(id, label, on_done, opts)
  api_get('/parts/' .. Text.url_encode(id), label, on_done, opts)
end

function ApiClient.set_following(id, want, on_supersede, label, on_done)
  request({ url = API .. '/me/follow/' .. Text.url_encode(id),
    method = want and 'PUT' or 'DELETE', auth = true,
    on_supersede = on_supersede }, label, function(resp, err, code)
      if resp or code == 409 then drop_refreshes(); Cache.clear() end
      on_done(resp, err, code)
    end)
end

function ApiClient.get_part_xhtml(id, on_supersede, label, on_done)
  Cache.release_ram()
  request({ url = EMBED .. '/' .. Text.url_encode(id) .. '/data.xhtml',
    auth = true, timeout = 60000, on_supersede = on_supersede }, label, on_done)
end

function ApiClient.get_image(url, label, on_done)
  Cache.release_ram()
  request({ url = url:gsub('/webp/', '/jpg/', 1),
    timeout = 60000 }, label, on_done)
end

function ApiClient.on_leave()
  drop_refreshes()
  ApiClient.cancel_pending(true)
  Cache.flush()
  if ApiClient.wifi_lease_active() then ApiClient.keep_wifi(1) end
  wifi_started = nil
end

return ApiClient
