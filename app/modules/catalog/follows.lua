local State = require("modules.state")
local C = State.modules.config.C
local UI = State.UI
local ApiClient = State.modules.ApiClient
local ApiParser = State.modules.ApiParser
local Browse = State.modules.Browse
local Follows = State.modules.Follows
local Recent = State.modules.Recent
local Series = State.modules.Series
local Navigation = State.modules.Navigation
local Storage = State.modules.Storage
local Input = State.modules.Input
local Layout = State.modules.Layout
local DateTime = State.modules.DateTime
local Text = State.modules.Text

------------------------------------------------------------------ home: followed series / recent

State.home_mode = 'follows'  -- follows | recent

-- Normalize an id/slug/title for cross-referencing events to followed
-- rows. Root cause of missing update lines on-device: the events
-- payload's serie object and the follows payload disagree on identity
-- fields (new id vs legacyId vs slug), so exact id/slug matching
-- silently missed; a 7-day events reply can also truncate at the
-- ~128 KB cap, dropping the tail. Match on every identity variant
-- plus a slugified title, and fetch events in two smaller windows.
Follows.norm_key = function(v)
  if v == nil then return nil end
  local k = tostring(v):lower():gsub('[^%w]+', '-'):gsub('^-+', ''):gsub('-+$', '')
  return k ~= '' and k or nil
end
Follows.row_keys = function(r)
  local keys = {}
  for _, v in ipairs({ r.id, r.slug, r.legacy_id, r.title }) do
    local k = Follows.norm_key(v)
    if k then keys[#keys + 1] = k end
  end
  return keys
end

-- Bare list row: id/slug/title/following/latest-update (+ short
-- author sub-line). No description, no sort key, no raw object:
-- descriptions load on the series page, not in every list tab.
-- for_matching (follows/events cross-referencing) also keeps the
-- legacy id and author sub-line those flows match/fall back on.
function Follows.series_row(sr, for_matching)
  if type(sr) ~= 'table' or ApiParser.is_manga(sr) then return nil end
  local sid = ApiParser.id_of(sr)
  if not sid then return nil end
  local sub = {}
  local creators = ApiParser.field(sr, { 'creators', 'author' })
  if type(creators) == 'table' then
    local names = {}
    for _, c in ipairs(creators) do
      local n = type(c) == 'table' and ApiParser.field(c, { 'name' }) or c
      if n then names[#names + 1] = tostring(n) end
    end
    if #names > 0 then sub[#sub + 1] = table.concat(names, ', ') end
  elseif creators then
    sub[#sub + 1] = tostring(creators)
  end
  local slug = ApiParser.field(sr, { 'slug' })
  slug = slug and tostring(slug) or nil
  local legacy = ApiParser.field(sr, { 'legacyId', 'legacy_id' })
  legacy = legacy and tostring(legacy) or nil
  local following = ApiParser.field(sr, { 'following' })
  if State.followed_keys[sid] or (slug and State.followed_keys[slug]) then
    following = true
  end
  -- a latest-update hint carried on the series object itself, when the
  -- API provides one (field names vary; parse tolerantly, show nothing
  -- rather than something wrong)
  local upd = nil
  local latest = ApiParser.field(sr, { 'latestPart', 'lastPart', 'latest_part' })
  if type(latest) == 'table' then
    local lt = ApiParser.title_of(latest)
    upd = Recent.event_what and Recent.event_what(lt) or lt
    local when = DateTime.date_label(ApiParser.field(latest,
      { 'launch', 'launchDate', 'releaseDate', 'date' }))
    if upd and when ~= '' then upd = upd .. ' · ' .. when end
  end
  if not upd then
    local when = DateTime.date_label(ApiParser.field(sr, { 'lastRelease', 'latestRelease',
      'lastPartLaunch', 'updated', 'lastUpdated' }))
    if when ~= '' then upd = 'updated ' .. when end
  end
  local author_sub = table.concat(sub, ' · ')
  return { id = sid, slug = slug,
    legacy_id = for_matching and legacy or nil,
    title = ApiParser.title_of(sr),
    sub = author_sub ~= '' and author_sub or (upd or ''),
    author_sub = for_matching and author_sub or nil,
    update_sub = upd,
    following = following,
    read = ApiParser.read_flag(sr) or nil }
end

-- Is this row's series followed? The object's own `following` field, or
-- a match (id or slug) against the cached followed list.
function Follows.row_followed(r)
  if type(r) ~= 'table' then return false end
  if r.following == true then return true end
  if r.id and State.followed_keys[tostring(r.id)] then return true end
  if r.slug and State.followed_keys[tostring(r.slug)] then return true end
  return false
end

-- Reflect a follow/unfollow in every cached list (star markers, and the
-- `following` carried into the series screen) without a refetch.
function Follows.sync_follow_state(series_id, slug, value)
  local changed = false
  if series_id then
    if value and not State.followed_keys[tostring(series_id)] then
      State.followed_keys[tostring(series_id)] = true; changed = true
    elseif not value and State.followed_keys[tostring(series_id)] then
      State.followed_keys[tostring(series_id)] = nil; changed = true
    end
  end
  if slug then
    if value and not State.followed_keys[tostring(slug)] then
      State.followed_keys[tostring(slug)] = true; changed = true
    elseif not value and State.followed_keys[tostring(slug)] then
      State.followed_keys[tostring(slug)] = nil; changed = true
    end
  end
  for _, list in ipairs({ State.home_items, State.search_items, State.browse_items }) do
    for _, r in ipairs(list) do
      if ((series_id and tostring(r.id) == tostring(series_id))
        or (slug and r.slug and tostring(r.slug) == tostring(slug)))
        and r.following ~= value then
        r.following = value
        changed = true
      end
    end
  end
  -- star reserve changes row layout, but only when something
  -- actually flipped (optimistic flip + success confirm is one)
  if changed and Layout.invalidate_layout then Layout.invalidate_layout() end
end

------------------------------------------------------------------ home caches
-- Followed titles and Recent (today + yesterday, UTC) cached in
-- app storage on the card, NOT memory: both tabs render instantly
-- from the file, then refresh silently and update in place.
-- Only bare row fields are stored (id/slug/title/sub/star/read),
-- capped per list; the file is read only for the list being
-- shown. Logout removes both files (see log_out), and the
-- Followed file carries its owner's name so a different account
-- never sees the previous one's list.
Follows.cache_field = function(v, max)
  local s = tostring(v or ''):gsub('[\t\r\n]+', ' ')
  if #s > (max or 300) then s = s:sub(1, max or 300) end
  return s
end

Follows.follows_cache_write = function(rows)
  local lines = { 'owner\t' .. Follows.cache_field(State.username, 128)
    .. '\t' .. DateTime.now_sec() }
  for i, r in ipairs(rows or {}) do
    if i > C.HOME_CACHE_MAX then break end
    lines[#lines + 1] = table.concat({
      Follows.cache_field(r.id, 128), Follows.cache_field(r.slug, 128),
      Follows.cache_field(r.legacy_id, 128), Follows.cache_field(r.title),
      Follows.cache_field(r.sub, 200), Follows.cache_field(r.author_sub, 200),
      Follows.cache_field(r.update_sub, 200), r.read and '1' or '0',
      Follows.cache_field(r.update_part_id, 128),
    }, '\t')
  end
  UI.follows_cache_epoch = DateTime.now_sec()
  Storage.store_write('follows-cache.txt', table.concat(lines, '\n') .. '\n')
end

-- Returns rows (possibly empty), epoch; nil when no usable cache.
Follows.follows_cache_read = function()
  local raw = Storage.store_read('follows-cache.txt')
  if not raw then return nil end
  local rows, epoch, first = {}, nil, true
  for line in raw:gmatch('[^\n]+') do
    if first then
      first = false
      local owner, ep = line:match('^owner\t([^\t]*)\t(%d+)$')
      if not owner then return nil end
      if owner ~= '' and State.username and owner ~= State.username then
        return nil  -- another account's cache
      end
      epoch = tonumber(ep)
    elseif #rows < C.HOME_CACHE_MAX then
      local id, slug, legacy, title, sub, author, upd, read, upid =
        line:match('^([^\t]+)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t'
          .. '([^\t]*)\t([^\t]*)\t([^\t]*)\t([01])\t([^\t]*)$')
      if not id then  -- pre-v0.4.8 line: no update part id
        id, slug, legacy, title, sub, author, upd, read =
          line:match('^([^\t]+)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t'
            .. '([^\t]*)\t([^\t]*)\t([^\t]*)\t([01])$')
      end
      if id then
        rows[#rows + 1] = {
          id = id, slug = slug ~= '' and slug or nil,
          legacy_id = legacy ~= '' and legacy or nil,
          title = title, sub = sub,
          author_sub = author ~= '' and author or nil,
          update_sub = upd ~= '' and upd or nil,
          update_part_id = upid ~= '' and upid or nil,
          following = true, read = read == '1' or nil }
      end
    end
  end
  if first then return nil end  -- empty file
  return rows, epoch
end

-- Populate followed keys/state from the cache (star markers
-- without waiting for the network). Returns the cached rows.
Follows.follows_cache_apply = function()
  local rows, epoch = Follows.follows_cache_read()
  if not rows then return nil end
  State.followed_keys = {}
  for _, r in ipairs(rows) do
    State.followed_keys[r.id] = true
    if r.slug then State.followed_keys[r.slug] = true end
  end
  State.followed_state = 'known'
  UI.follows_cache_epoch = epoch
  return rows
end

-- Drop one series from the cached Followed list (unfollow), so
-- the instant render never resurrects it before the refresh.
Follows.follows_cache_remove = function(series_id, slug)
  local rows = Follows.follows_cache_read()
  if not rows then return end
  local kept = {}
  for _, r in ipairs(rows) do
    if tostring(r.id) ~= tostring(series_id)
        and not (slug and r.slug
          and tostring(r.slug) == tostring(slug)) then
      kept[#kept + 1] = r
    end
  end
  if #kept ~= #rows then Follows.follows_cache_write(kept) end
end

-- Seed latest-update sub-lines onto followed rows from the
-- Followed cache and the Recent today/yesterday cache. The
-- silent refresh must never blank a known update: a failed or
-- empty events window used to overwrite the cached sub-lines
-- with author/blank and then cache THAT (on-device: Followed
-- rows with no sub-line at all, even for yesterday's release).
-- A seeded update hides only when positively caught up (read
-- flag, or its part already downloaded in-app).
Follows.seed_follow_updates = function(rows, cached)
  if not rows or #rows == 0 then return rows end
  local by_key, recent_by_key = {}, {}
  for _, r in ipairs(cached or {}) do
    for _, k in ipairs(Follows.row_keys(r)) do by_key[k] = r end
  end
  local today, yesterday = Recent.recent_cache_dates()
  for _, day in ipairs({ { today, 'today' },
      { yesterday, 'yesterday' } }) do
    local rrows = Recent.recent_cache_read(day[1])
    for _, r in ipairs(rrows or {}) do
      if r.sub and r.sub ~= '' then
        local upd = r.sub:find(' · ', 1, true) and r.sub
          or (r.sub .. ' · ' .. day[2])
        for _, k in ipairs(Follows.row_keys(r)) do
          if not recent_by_key[k] then
            recent_by_key[k] = upd  -- today wins over yesterday
          end
        end
      end
    end
  end
  Storage.ensure_download_history()
  for _, r in ipairs(rows) do
    local c = nil
    for _, k in ipairs(Follows.row_keys(r)) do
      if by_key[k] then c = by_key[k]; break end
    end
    if c then
      if not r.author_sub and c.author_sub then
        r.author_sub = c.author_sub
      end
      if not r.update_sub and c.update_sub then
        r.update_sub = c.update_sub
        r.update_part_id = c.update_part_id
      end
      if (not r.sub or r.sub == '') and c.sub and c.sub ~= '' then
        r.sub = c.sub
      end
    end
    local caught_up = r.read or (r.update_part_id
      and UI.downloaded_parts[tostring(r.update_part_id)])
    if caught_up then
      if c and r.sub == c.update_sub then r.sub = '' end
      r.update_sub, r.update_part_id = nil, nil
    elseif not r.update_sub then
      for _, k in ipairs(Follows.row_keys(r)) do
        if recent_by_key[k] then
          r.update_sub = recent_by_key[k]
          break
        end
      end
    end
    r.sub = r.update_sub or r.author_sub or r.sub or ''
  end
  return rows
end
-- Fetch the followed list once and cache its ids/slugs for star markers
-- in Recent/Browse/Search. on_done(rows) on success, on_done(nil, err)
-- on failure. force=true refetches even when already known.
-- opts.silent: no busy popup (cached rows are already on screen);
-- opts.background: yields to navigation; opts.keep_known: a
-- failed/superseded refresh keeps the cached keys/state instead
-- of forgetting them.
function Follows.fetch_follows(force, on_done, opts)
  opts = opts or {}
  if State.followed_state == 'known' and not force then
    if on_done then on_done(State.home_mode == 'follows' and State.home_items or {}) end
    return
  end
  if State.followed_state == 'loading' and not force then
    -- tag the waiter with the current generation: if the user
    -- switches away before this lands, the waiter is dropped
    -- instead of yanking them back to the old tab
    if on_done then
      State.followed_waiters[#State.followed_waiters + 1] =
        { gen = UI.gen, fn = on_done }
    end
    return
  end
  State.followed_state = 'loading'
  local fetch_id = (UI.follow_fetch_id or 0) + 1
  UI.follow_fetch_id = fetch_id
  local function run_waiters(rows, err)
    local waiters = State.followed_waiters
    State.followed_waiters = {}
    for _, w in ipairs(waiters) do
      if w.gen == UI.gen then w.fn(rows, err) end
    end
  end
  ApiClient.query_series(100, 0, { only_follows = true },
    not opts.silent and 'Loading followed series...' or nil,
    function(data, err)
      if UI.follow_fetch_id ~= fetch_id then return end  -- replaced
      if not data then
        State.followed_state = opts.keep_known and 'known' or 'failed'
        if on_done then on_done(nil, err) end
        run_waiters(nil, err)
        return
      end
      local rows = {}
      for _, sr in ipairs(ApiParser.as_list(data, { 'series', 'items', 'data' })) do
        local r = Follows.series_row(sr, true)
        if r then
          r.following = true
          rows[#rows + 1] = r
        end
      end
      State.followed_keys = {}
      for _, r in ipairs(rows) do
        State.followed_keys[r.id] = true
        if r.slug then State.followed_keys[r.slug] = true end
      end
      State.followed_state = 'known'
      UI.follows_cache_epoch = DateTime.now_sec()
      -- star/unstar anything already on screen (a background
      -- refresh updates markers in place, both ways)
      for _, list in ipairs({ State.home_items, State.search_items, State.browse_items }) do
        for _, r in ipairs(list) do
          local f = State.followed_keys[r.id]
            or (r.slug and State.followed_keys[r.slug])
          if (f and true or nil) ~= r.following then
            r.following = f and true or nil
            if Layout.invalidate_layout then Layout.invalidate_layout() end
          end
        end
      end
      -- cache (keys/state/stars) updates even if the user switched
      -- away; screen-touching continuations are generation-guarded
      -- by their callers and by run_waiters
      if on_done then on_done(rows) end
      run_waiters(rows)
    end, { background = opts.background, force_network = opts.force_network,
      on_supersede = function()
      -- superseded by an unrelated navigation: forget the fetch so
      -- the next ensure_follows retries instead of queueing forever
      -- (unless cached keys are on screen: keep those). A force
      -- refetch bumps fetch_id first, so this no-ops then.
      if UI.follow_fetch_id == fetch_id then
        State.followed_state = opts.keep_known and 'known' or 'unknown'
        State.followed_waiters = {}
      end
    end })
end

-- Make sure followed state is known (or known-unavailable) before a
-- discovery list loads, so stars are right on first paint. A failed
-- fetch doesn't block the list; markers then rely on each object's own
-- `following` field.
function Follows.ensure_follows(on_done)
  if State.followed_state == 'known' or State.followed_state == 'failed' then
    on_done()
  elseif Follows.follows_cache_apply() then
    on_done()  -- cached stars now; refreshed in the background
  else
    Follows.fetch_follows(false, function() on_done() end)
  end
end

-- Refresh followed keys/stars silently when the cache is stale
-- (e.g. after Recent renders from its cache). Background: any
-- navigation supersedes it and the cached state is kept.
Follows.refresh_follows_stale = function()
  if State.followed_state ~= 'known' then return end
  if UI.follows_cache_epoch
      and DateTime.now_sec() - UI.follows_cache_epoch
        <= C.FOLLOWS_CACHE_STALE then
    return
  end
  Follows.fetch_follows(true, function() Input.refresh() end,
    { silent = true, background = true, keep_known = true })
end

-- POST /series {"only_follows":true} -> {series=[...], pagination={...}}
-- Each followed row's sub-line is its most recent update ("Volume 3
-- Part 5 · yesterday") from one events fetch cross-referenced by series
-- id/slug -- no per-series requests. The update line is hidden when the
-- latest part is already read (API flag, if ever present) or already
-- downloaded in this app (local history as the caught-up proxy); the
-- author line shows instead. Unknown update -> author line, never a guess.
function Follows.load_follows(force)
  Browse.free_browse()  -- leaving Browse frees its catalog
  local gen = Navigation.bump_gen()
  State.home_mode = 'follows'
  State.screen = 'home'
  -- instant render from the card cache; the refresh below is
  -- silent and updates the rows in place (page preserved, so
  -- nothing shifts under a tap). No cache -> skeleton as before.
  local cached = Follows.follows_cache_apply()
  if cached then
    Follows.seed_follow_updates(cached, cached)
    State.home_items, State.home_page = cached, 1
    UI.loading = nil
    State.status = #cached == 0
      and 'No followed novel series. Use Search, or Recent.'
      or nil
    ApiClient.cached_gen = gen
    Input.refresh()
    if not force and not ApiClient.wifi_lease_active() then return end
  else
    State.home_items, State.home_page = {}, 1
    Navigation.set_loading('home')
  end
  Follows.fetch_follows(true, function(rows, err)
    if not Navigation.gen_current(gen) then return end  -- switched away
    if not rows then
      Navigation.clear_loading('home')
      if not cached then  -- cached rows stay up quietly
        State.status = 'Follows failed: ' .. tostring(err)
      end
      return
    end
    local function finish()
      if not Navigation.gen_current(gen) or State.home_mode ~= 'follows' then return end
      Follows.follows_cache_write(rows)
      if force and not ApiClient.offline then ApiClient.cached_gen = nil end
      State.home_items = rows
      State.home_page = math.max(1, math.min(
        Layout.page_count_items(rows, 'series_list'), State.home_page))
      Navigation.clear_loading('home')
      State.status = #rows == 0
        and 'No followed novel series. Use Search, or Recent.'
        or nil
      if Layout.invalidate_layout then Layout.invalidate_layout() end
      Input.refresh()
      State.gc()
    end
    Follows.seed_follow_updates(rows, cached)
    if #rows == 0 or ApiClient.offline then finish(); return end
    local now = DateTime.now_sec()
    -- 2-day windows: a 4-day window can hit the events limit /
    -- ~128 KB cap and drop the newest releases from the tail
    local collected, windows_left = {}, 4
    local function events_done()
      local latest = {}
      for _, ev in ipairs(collected) do
        for _, k in ipairs(Follows.row_keys(ev)) do
          local cur = latest[k]
          if not cur or (ev.launch_t or 0) > (cur.launch_t or 0) then
            latest[k] = ev
          end
        end
      end
      Storage.ensure_download_history()
      for _, r in ipairs(rows) do
        local ev = nil
        for _, k in ipairs(Follows.row_keys(r)) do
          if latest[k] then ev = latest[k]; break end
        end
        if ev then
          local caught_up = ev.read or r.read
            or (ev.part_id and UI.downloaded_parts[tostring(ev.part_id)])
          if caught_up then
            r.update_sub, r.update_part_id = nil, nil
          else
            local when = ev.launch_t > 0
              and DateTime.date_label(DateTime.iso_date(ev.launch_t)) or ''
            r.update_sub = ev.what
              .. (when ~= '' and (' · ' .. when) or '')
            r.update_part_id = ev.part_id
          end
        end
        -- no event matched (window failed/empty/older than the
        -- fetch): keep the seeded cached update, never blank it
        r.sub = r.update_sub or r.author_sub or r.sub or ''
      end
      finish()
    end
    local function fetch_window(i)
      local wins = { { now - 7 * 86400, now - 5 * 86400 },
                     { now - 5 * 86400, now - 3 * 86400 },
                     { now - 3 * 86400, now - 86400 },
                     { now - 86400, now + 86400 } }
      if i > #wins then events_done(); return end
      ApiClient.get_events(wins[i][1], wins[i][2],
        not cached and 'Loading latest updates...' or nil,
        function(data)
          if not Navigation.gen_current(gen) then return end
          if data then
            for _, ev in ipairs(Recent.parse_events(data, true)) do
              collected[#collected + 1] = ev
            end
          end
          windows_left = windows_left - 1
          if windows_left > 0 then fetch_window(i + 1)
          else events_done() end
        end, { salvage_events = true, background = cached ~= nil and not force,
          force_network = force })
    end
    fetch_window(1)
  end, { silent = cached ~= nil, keep_known = cached ~= nil,
    background = cached ~= nil and not force, force_network = force })
end

-- Follow/unfollow: PUT /me/follow/{id} to follow, DELETE to unfollow
-- (confirmed in gvellut/jncep's client; no body). The star flips
-- immediately (optimistic) and reverts if the request fails; a
-- 409 means the server already has us following, so sync to that.
function Follows.toggle_follow()
  if not State.series_id_current or UI.follow_pending then return end
  local sid = State.series_id_current
  local slug = State.series_slug_current
  local prev = State.series_following
  local want = not prev
  -- optimistic: flip the star (and list markers) right away,
  -- while the request is still processing
  UI.follow_pending = sid
  State.series_following = want
  Follows.sync_follow_state(sid, slug, want)
  Input.refresh()
  local function revert()
    if UI.follow_pending == sid then UI.follow_pending = nil end
    if State.series_id_current == sid then State.series_following = prev end
    Follows.sync_follow_state(sid, slug, prev)
  end
  ApiClient.set_following(sid, want, revert,
    want and 'Following...' or 'Unfollowing...', function(resp, err, code)
      if UI.follow_pending == sid then UI.follow_pending = nil end
      local msg
      if resp or code == 409 then
        local final = want or code == 409
        if State.series_id_current == sid then State.series_following = final end
        Follows.sync_follow_state(sid, slug, final)
        State.follows_stale = true
        if not final then Follows.follows_cache_remove(sid, slug) end
        msg = final and 'Following this series.' or 'Unfollowed.'
      else
        revert()  -- failed: change the star back
        msg = (want and 'Follow failed: ' or 'Unfollow failed: ')
          .. tostring(err)
      end
      if State.screen == 'series' and State.series_id_current == sid then
        if UI.loading == 'series' then
          -- the toggle superseded the aggregate load; restart it
          -- so the volume list still arrives
          Series.open_series(sid, State.series_title, State.series_back,
            State.series_following, slug)
        end
        State.status = msg
        -- a count fetch superseded by the toggle resumes now
        Series.series_background(UI.gen, sid)
      end
      Input.refresh()
    end)
end

return Follows
