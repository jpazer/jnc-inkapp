local State = require("modules.state")
local Cache = State.modules.ApiCache
local Storage = State.modules.Storage
local DateTime = State.modules.DateTime
local Config = State.modules.config

-- L1: one small raw body in RAM. L2: private SD files plus a compact
-- persistent LRU index. The index never contains response bodies or tokens.
local C = Config.C
local SLOTS, MAX_BODY = C.CACHE_MAX_ENTRIES, C.CACHE_MAX_BODY
local PREFIX, INDEX = 'http-cache-v3-', 'http-cache-v3-index.txt'
local MAX_AGE = 2147483648
local serial, touched = 0, 0
local entries, dirty, ram = nil, false, nil

local function valid_line(s, max)
  return type(s) == 'string' and #s > 0 and #s <= max
    and not s:find('[%c]')
end

local function names(slot)
  return PREFIX .. slot .. '-meta.txt', PREFIX .. slot .. '-body.txt'
end

local function current(scope)
  return scope and scope.token == State.token and scope.owner == State.username
end

local function remove_file(name)
  pcall(function() ctx.storage:remove(name) end)
  local ok, exists = pcall(function() return ctx.storage:exists(name) end)
  return ok and not exists
end

local function remove_slot(slot)
  local meta_name, body_name = names(slot)
  if ram and ram.slot == slot then ram = nil end
  local a = remove_file(meta_name)
  local b = remove_file(body_name)
  return a and b
end

-- Compact deterministic hash; a collision is harmless because lookup
-- also verifies the complete request key and account in the metadata.
local function fingerprint(key)
  local a, b = 0, 0
  for i = 1, #key do
    local c = key:byte(i)
    a = (a * 31 + c) % 65521
    b = (b * 131 + c) % 65519
  end
  return string.format('%04x%04x', a, b)
end

local function save_index()
  if not entries or not dirty then return true end
  local lines = { 'v3' }
  for slot, item in pairs(entries) do
    lines[#lines + 1] = string.format('%d %s %d %d',
      slot, item.key, item.bytes, item.touch)
  end
  if not Storage.store_write(INDEX, table.concat(lines, '\n') .. '\n') then return false end
  dirty = false
  return true
end

-- When no valid index exists, remove only cache files in our namespace.
-- Prefer enumeration; fixed names are a conservative fallback on older hosts.
local function clean_namespace()
  local ok, list = pcall(function() return ctx.storage:list() end)
  local understood = ok and type(list) == 'table'
  if ok and type(list) == 'table' then
    for k, item in pairs(list) do
      local name = type(item) == 'string' and item
        or type(item) == 'table' and item.name
        or type(k) == 'string' and k
      if type(name) ~= 'string' then understood = false end
      if type(name) == 'string' and (name:match('^http%-cache%-v[13]%-%d+%-meta%.txt$')
          or name:match('^http%-cache%-v[13]%-%d+%-body%.txt$')) then
        remove_file(name)
      end
    end
  end
  -- If an unknown list representation was returned, inspect fixed slots.
  if not understood then
    for slot = 1, SLOTS do
      local meta_name, body_name = names(slot)
      local ok1, has1 = pcall(function() return ctx.storage:exists(meta_name) end)
      local ok2, has2 = pcall(function() return ctx.storage:exists(body_name) end)
      if not ok1 or has1 then remove_file(meta_name) end
      if not ok2 or has2 then remove_file(body_name) end
    end
  end
  for slot = 1, 8 do
    remove_file('http-cache-v1-' .. slot .. '-meta.txt')
    remove_file('http-cache-v1-' .. slot .. '-body.txt')
  end
end

local function load_index()
  if entries then return end
  entries = {}
  local raw = Storage.store_read(INDEX)
  local valid = raw and #raw <= 32768 and raw:sub(1, 3) == 'v3\n'
  if valid then
    for line in raw:sub(4):gmatch('[^\n]+') do
      local slot, key, bytes, access = line:match('^(%d+) (%x+) (%d+) (%d+)$')
      slot, bytes, access = tonumber(slot), tonumber(bytes), tonumber(access)
      if not slot or slot < 1 or slot > SLOTS or entries[slot]
          or #key ~= 8 or not bytes or bytes < 1 or bytes > MAX_BODY + 16384
          or not access then valid = false; break end
      entries[slot] = { key = key, bytes = bytes, touch = access }
      touched = math.max(touched, access)
    end
  end
  if not valid then
    entries = {}
    clean_namespace()
    dirty = true
    save_index()
  end
end

local function touch(slot)
  local item = entries and entries[slot]
  if not item then return end
  touched = touched + 1
  item.touch = touched
  dirty = true -- batch until next insertion/revalidation/leave
end

local function quota()
  local max_bytes, max_slots = math.max(0, C.CACHE_MAX_BYTES - 2 * 1024 * 1024), SLOTS
  local ok, usage = pcall(function() return ctx.storage:usage() end)
  if ok and type(usage) == 'table' then
    if tonumber(usage.max_bytes) then
      max_bytes = math.min(max_bytes, math.max(0, tonumber(usage.max_bytes) - 2 * 1024 * 1024))
    end
    if tonumber(usage.max_files) then
      max_slots = math.min(max_slots, math.max(0, math.floor((tonumber(usage.max_files) - 32) / 2)))
    end
  end
  return max_bytes, max_slots
end

local function evict(slot)
  if not remove_slot(slot) then return false end
  entries[slot] = nil
  dirty = true
  return true
end

local function allocate(scope, bytes)
  load_index()
  local max_bytes, max_slots = quota()
  if max_slots < 1 or bytes > max_bytes then return nil end
  local slot = scope.slot
  -- Reuse the same entry's slot only if it still has this key.
  if slot and (not entries[slot] or entries[slot].key ~= scope.key) then slot = nil end
  local total, count = 0, 0
  for id, item in pairs(entries) do
    if id ~= slot then total, count = total + item.bytes, count + 1 end
  end
  while total + bytes > max_bytes or count + 1 > max_slots do
    local oldest, oldest_item
    for id, item in pairs(entries) do
      if id ~= slot and (not oldest_item or item.touch < oldest_item.touch) then
        oldest, oldest_item = id, item
      end
    end
    if not oldest or not evict(oldest) then return nil end
    total, count = total - oldest_item.bytes, count - 1
  end
  if not slot then
    for id = 1, SLOTS do
      if not entries[id] then slot = id; break end
    end
  end
  if not slot then return nil end
  -- Remove old files before reserving their slot. Commit index first:
  -- interruption can leave a missing body, but not untracked new files.
  if not remove_slot(slot) then return nil end
  touched = touched + 1
  entries[slot] = { key = scope.key, bytes = bytes, touch = touched }
  dirty = true
  if not save_index() then return nil end
  scope.slot = slot
  return slot
end

function Cache.scope(url, snapshot)
  if not State.token or not valid_line(State.username, 512)
      or not valid_line(url, 2048) then return nil end
  return { url = url, owner = State.username, token = State.token,
    key = fingerprint(State.username .. '\n' .. url),
    snapshot = snapshot and true or nil }
end

-- Parse IMF-fixdate (the modern HTTP date format), always UTC.
-- Unknown or malformed dates cannot make a response fresh.
local months = { Jan=1, Feb=2, Mar=3, Apr=4, May=5, Jun=6,
  Jul=7, Aug=8, Sep=9, Oct=10, Nov=11, Dec=12 }
local function http_date(value)
  if type(value) ~= 'string' then return nil end
  local d, m, y, h, mi, sec = value:match(
    '^%a%a%a,%s+(%d%d)%s+(%a%a%a)%s+(%d%d%d%d)%s+(%d%d):(%d%d):(%d%d)%s+GMT$')
  m, y, d, h, mi, sec = months[m], tonumber(y), tonumber(d),
    tonumber(h), tonumber(mi), tonumber(sec)
  if not m or not y or d < 1 or d > 31 or h > 23 or mi > 59 or sec > 59 then return nil end
  local iso = string.format('%04d-%02d-%02d', y, m, d)
  local epoch = DateTime.parse_time(iso .. string.format('T%02d:%02d:%02d', h, mi, sec))
  if epoch and DateTime.iso_date(epoch) == iso then return epoch end
end

local function delta_seconds(value)
  if type(value) ~= 'string' or not value:match('^%d+$') then return nil end
  local n = tonumber(value)
  return n and math.min(n, MAX_AGE)
end

-- Respect restrictive directives, including field-qualified no-cache.
-- Invalid or repeated max-age is stale rather than falling back.
local function directives(value)
  local policy = {}
  local function parse(part)
    local name, rest = part:match('^%s*([%w%-]+)%s*(.-)%s*$')
    if name == 'no-store' then policy.no_store = true
    elseif name == 'no-cache' then policy.no_cache = true
    elseif name == 'must-revalidate' then policy.must_revalidate = true
    elseif name == 'private' or name == 'public' then policy.explicit = true
    elseif name == 'max-age' then
      if policy.has_max_age then policy.max_age = nil
      else
        local arg = rest:match('^=%s*(.-)%s*$')
        if arg then policy.max_age = delta_seconds(arg:match('^"(%d+)"$') or arg) end
      end
      policy.has_max_age = true
    end
  end
  -- Do not interpret commas inside quoted extension/field arguments.
  local raw = (value or ''):lower()
  local first, quoted, escaped = 1, false, false
  for i = 1, #raw do
    local c = raw:sub(i, i)
    if escaped then escaped = false
    elseif quoted and c == '\\' then escaped = true
    elseif c == '"' then quoted = not quoted
    elseif c == ',' and not quoted then
      parse(raw:sub(first, i - 1))
      first = i + 1
    end
  end
  if quoted then policy.no_store = true
  else parse(raw:sub(first)) end
  return policy
end

function Cache.forbidden(resp)
  if directives(resp.cache_control).no_store then return true end
  -- Only dimensions fixed by this client/account are represented.
  for value in (resp.vary or ''):lower():gmatch('[^,]+') do
    local field = value:match('^%s*(.-)%s*$')
    if field ~= 'accept-encoding' and field ~= 'authorization'
        and field ~= 'origin' and field ~= 'accept'
        and field ~= 'user-agent' then return true end
  end
  return false
end

-- RFC 9111 private-cache freshness: max-age, else Expires - Date.
-- No heuristic TTL. A private response with only an ETag stays stale
-- and can still be revalidated without transferring its body.
local function fresh_until(policy_headers, timing)
  local policy = directives(policy_headers.cache_control)
  if policy.no_store or policy.no_cache then return 0 end
  local received = timing.received_at or 0
  local sent = timing.requested_at or 0
  if received <= 0 or sent <= 0 or received < sent then return 0 end
  local date = http_date(timing.date)
  if timing.date and not date then return 0 end
  date = date or received
  local age = 0
  if timing.age then
    age = delta_seconds(timing.age)
    if age == nil then return 0 end
  end
  local lifetime
  if policy.has_max_age then lifetime = policy.max_age
  else
    local expires = http_date(policy_headers.expires)
    if expires then lifetime = expires - date end
  end
  if not lifetime or lifetime <= 0 then return 0 end
  local corrected_age = math.max(0, received - date, age + received - sent)
  local remaining = lifetime - corrected_age
  if remaining <= 0 then return 0 end
  return received + remaining
end

local function optional_line(s, max)
  return valid_line(s, max) and s or ''
end

-- Body identity stays immutable across a 304. Only the small metadata
-- file needs updating when validation extends freshness.
local function encode(entry)
  return entry.prefix .. table.concat({
    entry.etag or '', entry.last_modified or '', entry.cache_control or '',
    entry.expires or '', entry.vary or '', string.format("%.0f", entry.received_at),
    string.format("%.0f", entry.fresh_until)
  }, '\n') .. '\n'
end

local function read_entry(scope, slot)
  if not current(scope) then return nil end
  local meta_name = names(slot)
  local meta = Storage.store_read(meta_name)
  if not meta or #meta > 8192 then return nil end
  local prefix, owner, url, agent, size, generation, etag, modified,
    control, expires, vary, received, deadline = meta:match(
      '^(v2\n([^\n]+)\n([^\n]+)\n([^\n]+)\n(%d+)\n([^\n]+)\n)'
      .. '([^\n]*)\n([^\n]*)\n([^\n]*)\n([^\n]*)\n([^\n]*)\n(%d+)\n(%d+)\n$')
  size, received, deadline = tonumber(size), tonumber(received), tonumber(deadline)
  if owner ~= scope.owner or url ~= scope.url or agent ~= Config.UA
      or not size or size < 1 or size > MAX_BODY
      or not received or not deadline then return nil end
  if (etag ~= '' and not valid_line(etag, 1024))
      or (modified ~= '' and not http_date(modified)) then return nil end
  local entry = { scope = scope, meta = meta, prefix = prefix, size = size,
    etag = etag ~= '' and etag or nil,
    last_modified = modified ~= '' and modified or nil,
    cache_control = control ~= '' and control or nil,
    expires = expires ~= '' and expires or nil,
    vary = vary ~= '' and vary or nil,
    received_at = received, fresh_until = deadline }
  if Cache.forbidden(entry) then return nil end
  scope.slot = slot
  return entry
end

function Cache.lookup(scope)
  if not current(scope) then return nil end
  load_index()
  scope.slot = nil
  for slot, item in pairs(entries) do
    if item.key == scope.key then
      local entry = read_entry(scope, slot)
      if entry then return entry end
    end
  end
end

-- Application metadata may be shown as an explicitly labelled snapshot
-- when stale, but never override a server's revalidation requirement.
function Cache.stale_allowed(entry)
  if not entry or not current(entry.scope) or Cache.forbidden(entry) then return false end
  local policy = directives(entry.cache_control)
  return not policy.no_cache and not policy.must_revalidate
end

function Cache.fresh(entry)
  if not entry or not current(entry.scope) then return false end
  local now = DateTime.now_sec()
  return now > 0 and now >= entry.received_at and now < entry.fresh_until
    and not directives(entry.cache_control).no_cache
end

function Cache.read(entry)
  if not entry or not current(entry.scope) then return nil end
  local slot = entry.scope.slot
  if ram and ram.slot == slot and ram.prefix == entry.prefix then
    touch(slot)
    return ram.body
  end
  local _, body_name = names(slot)
  local raw = Storage.store_read(body_name)
  if not raw or #raw ~= #entry.prefix + entry.size
      or raw:sub(1, #entry.prefix) ~= entry.prefix then return nil end
  local body = raw:sub(#entry.prefix + 1)
  if #body <= C.CACHE_RAM_BYTES then
    ram = { slot = slot, prefix = entry.prefix, body = body }
  end
  touch(slot)
  return body
end

function Cache.discard(entry)
  if not entry or not current(entry.scope) then return end
  local slot = entry.scope.slot
  local meta_name = names(slot)
  if Storage.store_read(meta_name) == entry.meta then
    if evict(slot) then save_index() end
  end
end

local function update_policy(entry, resp)
  -- A 304 updates supplied fields; omitted representation headers
  -- retain their stored values. Date/Age describe this validation.
  if resp.etag ~= nil then entry.etag = optional_line(resp.etag, 1024) end
  if resp.last_modified ~= nil then
    entry.last_modified = http_date(resp.last_modified) and resp.last_modified or nil
  end
  if resp.cache_control ~= nil then entry.cache_control = resp.cache_control end
  if resp.expires ~= nil then entry.expires = resp.expires end
  if resp.vary ~= nil then entry.vary = resp.vary end
  -- Never drop a restrictive/malformed header just because it is too large.
  for _, key in ipairs({ 'cache_control', 'expires', 'vary' }) do
    local value = entry[key]
    if value ~= nil and value ~= '' and not valid_line(value, 1024) then return false end
  end
  if Cache.forbidden(entry) then return false end
  local deadline = fresh_until(entry, resp)
  -- Stale-only entries do not need a new timestamp on each 304.
  entry.received_at = deadline > 0 and (resp.received_at or 0) or 0
  entry.fresh_until = deadline
  return (entry.etag and entry.etag ~= '') or entry.last_modified or deadline > 0
    or (entry.scope and entry.scope.snapshot and directives(entry.cache_control).explicit
      and Cache.stale_allowed(entry))
end

function Cache.put(scope, resp)
  if not current(scope) or type(resp.body) ~= 'string'
      or #resp.body == 0 or #resp.body > MAX_BODY then return false end
  local previous = scope.slot and Cache.lookup(scope)
  if previous and previous.size == #resp.body and Cache.read(previous) == resp.body then
    -- A 200 with identical content can update the small metadata file only.
    -- Unlike 304, omitted response headers on 200 must be removed.
    Cache.revalidate(previous, resp, true)
    return true
  end
  serial = serial + 1
  local entry = { scope = scope }
  if not update_policy(entry, resp) then return false end
  entry.prefix = table.concat({ 'v2', scope.owner, scope.url, Config.UA,
    tostring(#resp.body), tostring(resp.received_at or 0) .. ':' .. serial }, '\n') .. '\n'
  local meta = encode(entry)
  if #meta > 8192 then return false end
  -- Include metadata and both copies of the body prefix in the cap.
  local slot = allocate(scope, #meta + #entry.prefix + #resp.body)
  if not slot then return false end
  local meta_name, body_name = names(slot)
  if not Storage.store_write(body_name, entry.prefix .. resp.body)
      or not Storage.store_write(meta_name, meta) then
    if evict(slot) then save_index() end
    return false
  end
  if #resp.body <= C.CACHE_RAM_BYTES then
    ram = { slot = slot, prefix = entry.prefix, body = resp.body }
  end
  return true
end

function Cache.revalidate(entry, resp, replace)
  if not current(entry.scope) then return end
  -- Work on a copy so discard can still identify the old record.
  local updated = {}
  for k, v in pairs(entry) do updated[k] = v end
  if replace then
    updated.etag, updated.last_modified, updated.cache_control, updated.expires, updated.vary = nil, nil, nil, nil, nil
  end
  if not update_policy(updated, resp) then Cache.discard(entry); return end
  local meta = encode(updated)
  if meta == entry.meta then return end
  if #meta > 8192 then Cache.discard(entry); return end
  local slot = entry.scope.slot
  local meta_name = names(slot)
  if Storage.store_read(meta_name) ~= entry.meta then return end
  -- Reserve the new metadata length before writing. Retain the old body.
  local item = entries and entries[slot]
  if not item then return end
  local new_bytes = #meta + #entry.prefix + entry.size
  local max_bytes = quota()
  local total = new_bytes
  for id, other in pairs(entries) do
    if id ~= slot then total = total + other.bytes end
  end
  if total > max_bytes then Cache.discard(entry); return end
  item.bytes = new_bytes
  dirty = true
  if not save_index() or not Storage.store_write(meta_name, meta) then
    if evict(slot) then save_index() end
  end
end

function Cache.release_ram()
  ram = nil
end

function Cache.flush()
  if entries then save_index() end
  ram = nil
end

function Cache.clear()
  load_index()
  -- Use the index for normal logout. Any slot that cannot be removed
  -- stays tracked; ownership checks prevent reuse by another account.
  local slots = {}
  for slot in pairs(entries) do slots[#slots + 1] = slot end
  for _, slot in ipairs(slots) do evict(slot) end
  ram = nil
  save_index()
end

return Cache
