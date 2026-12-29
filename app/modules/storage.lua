local State = require("modules.state")
local C = State.modules.config.C
local UI = State.UI
local Storage = State.modules.Storage
local DateTime = State.modules.DateTime

------------------------------------------------------------------ storage

function Storage.store_read(name)
  local ok, s = pcall(function() return ctx.storage:read(name) end)
  if ok and type(s) == 'string' and s ~= '' then return s end
  return nil
end

function Storage.store_write(name, s)
  local ok, result, err = pcall(function() return ctx.storage:write(name, s) end)
  return ok and result ~= false and (result ~= nil or err == nil)
end

function Storage.store_remove(name)
  pcall(function() ctx.storage:remove(name) end)
end

Storage.valid_folder = function(name)
  for _, f in ipairs(C.FOLDERS) do
    if f == name then return true end
  end
  return false
end

-- Temporary part policy, independent of any UI or download job.
-- A newly authorised copy's download time is immutable for that copy.
function Storage.part_retention_hours(value)
  local hours = tonumber(value)
  if not hours or hours ~= hours then hours = C.PART_RETENTION_DEFAULT_HOURS end
  return math.max(1, math.min(72, C.PART_RETENTION_MAX_HOURS, math.floor(hours)))
end

function Storage.part_expiry(downloaded_at, retention_hours, access_expiry)
  local at = tonumber(downloaded_at)
  if not at or at <= 0 or at ~= at or at == math.huge then
    return nil, 'Invalid download timestamp'
  end
  local expiry = at + Storage.part_retention_hours(retention_hours) * 3600
  local entitlement = tonumber(access_expiry)
  if entitlement and entitlement > 0 and entitlement < expiry then
    expiry = entitlement
  end
  return expiry
end

function Storage.save_config()
  -- token, display name, chosen folder; never the password
  Storage.store_write('config.txt', 'token=' .. (State.token or '') .. '\nusername='
    .. (State.username or '') .. '\nfolder=' .. (UI.folder or 'Downloads')
    .. '\nbrowse_sort=' .. (UI.browse_sort or 'AZ')
    .. '\npart_retention_hours=' .. Storage.part_retention_hours(UI.part_retention_hours) .. '\n')
end

function Storage.load_config()
  local raw = Storage.store_read('config.txt')
  if not raw then return end
  for line in raw:gmatch('[^\n]+') do
    local k, v = line:match('^([^=]+)=(.*)$')
    if k == 'token' and v ~= '' then State.token = v
    elseif k == 'username' and v ~= '' then State.username = v
    elseif k == 'folder' and Storage.valid_folder(v) then UI.folder = v
    elseif k == 'part_retention_hours' then UI.part_retention_hours = Storage.part_retention_hours(v)
    elseif k == 'browse_sort' and (v == 'AZ' or v == 'NEWEST') then
      UI.browse_sort = v
    end  -- a stale folder=Books line is ignored (unwritable)
  end
end

-- Only files explicitly reserved in this journal belong to JParts.
-- This is separate from the legacy volume download/reading history.
local PART_INDEX = 'jparts-v1.txt'
local part_index, index_ready = {}, false

local function valid_id(s)
  return type(s) == 'string' and #s <= 80 and s:match('^[%w][%w_.-]*$') ~= nil
end

local function valid_target(id, target)
  if type(target) ~= 'string' or not valid_id(id) then return false end
  local prefix = 'JParts/JNC-' .. id .. '-'
  local tail = target:sub(#prefix + 1)
  return target:sub(1, #prefix) == prefix and #target <= 220
    and #tail > 5 and tail:sub(-5) == '.epub'
    and not tail:find('[%z\1-\31\127\\/:%*%?"<>|]')
end

local function save_part_index()
  if not index_ready then return false end
  local rows = { 'JParts v1' }
  for _, e in pairs(part_index) do
    rows[#rows + 1] = table.concat({ e.part_id, e.volume_id, e.series_id,
      e.downloaded_at, e.expires_at, e.bytes, e.state, e.target }, '\t')
  end
  -- Keep the header first, using a stable order for the records.
  local header = table.remove(rows, 1)
  table.sort(rows)
  table.insert(rows, 1, header)
  local raw = table.concat(rows, '\n') .. '\n'
  -- Confirm the journal write before a caller is allowed to create
  -- an EPUB. A truncated/failed journal must never lose file ownership.
  return Storage.store_write(PART_INDEX, raw)
    and Storage.store_read(PART_INDEX) == raw
end

local function open_part_folder()
  local ok, f = pcall(function() return ctx.files:folder('Downloads') end)
  if ok and f then return f end
  return nil, 'Downloads folder unavailable.'
end

-- Returns true/false for a trustworthy existence result; nil for I/O
-- or invalid path errors. Never interpret an unknown result as absent.
local function file_exists(folder, target)
  local ok, v, err = pcall(function() return folder:exists(target) end)
  if not ok then return nil end
  if v == true or v == false then return v end
  if v == nil and err == 'not_found' then return false end
  return nil
end

local function remove_known_file(folder, e)
  if not folder or not valid_target(e.part_id, e.target) then return false end
  if file_exists(folder, e.target) == false then return true end
  pcall(function() folder:remove(e.target) end)
  return file_exists(folder, e.target) == false
end

function Storage.load_part_inventory()
  part_index, index_ready = {}, false
  local ok, raw, err = pcall(function() return ctx.storage:read(PART_INDEX) end)
  if not ok then return false, 'Cannot read JParts inventory.' end
  if raw == nil then
    local absent = err == 'not_found'
    if not absent then
      local exists_ok, exists = pcall(function() return ctx.storage:exists(PART_INDEX) end)
      absent = exists_ok and exists == false
    end
    if not absent then return false, 'Cannot read JParts inventory.' end
    index_ready = true
    return true
  end
  if type(raw) ~= 'string' or raw:sub(1, 10) ~= 'JParts v1\n' then
    return false, 'JParts inventory damaged; downloads disabled.'
  end
  local seen_targets = {}
  for line in raw:sub(11):gmatch('[^\n]+') do
    local pid, vid, sid, at, exp, bytes, state, target =
      line:match('^([^\t]+)\t([^\t]+)\t([^\t]*)\t(%d+)\t(%d+)\t(%d+)\t([a-z]+)\t([^\t]+)$')
    at, exp, bytes = tonumber(at), tonumber(exp), tonumber(bytes)
    if not valid_id(pid) or not valid_id(vid)
        or (sid ~= '' and not valid_id(sid)) or not valid_target(pid, target)
        or not at or at <= 0 or not exp or exp <= at or not bytes
        or at == math.huge or exp == math.huge or bytes == math.huge
        or exp - at > 72 * 3600 or (state ~= 'pending' and state ~= 'ready' and state ~= 'delete')
        or (state == 'ready' and bytes <= 0)
        or part_index[pid] or seen_targets[target] then
      part_index = {}
      return false, 'JParts inventory damaged; downloads disabled.'
    end
    seen_targets[target] = true
    part_index[pid] = { part_id = pid, volume_id = vid, series_id = sid,
      downloaded_at = at, expires_at = exp, bytes = bytes,
      state = state, target = target }
  end
  index_ready = true
  return true
end

function Storage.part_inventory_ready()
  return index_ready
end

function Storage.part_entry(id)
  return index_ready and part_index[tostring(id)] or nil
end

-- One local scan at startup, or an explicit logout purge. No timers,
-- network requests, or directory scans. Failed removals stay journaled.
function Storage.cleanup_parts(purge)
  if not index_ready then return false, 'JParts inventory unavailable.' end
  if not next(part_index) then return true end
  local now = DateTime.now_sec()
  local folder, err = open_part_folder()
  if not folder and not purge then return false, err end
  local changed, incomplete = false, false
  if purge then
    for _, e in pairs(part_index) do
      if e.state ~= 'delete' then e.state = 'delete'; changed = true end
    end
    -- Record the purge intent before file operations, so any failures
    -- can be retried even if the user logs in again before next startup.
    if changed and not save_part_index() then incomplete = true end
  end
  for pid, e in pairs(part_index) do
    local expired = false
    if not purge then
      local local_deadline = Storage.part_expiry(e.downloaded_at, UI.part_retention_hours)
      -- A shorter setting applies at next startup. Longer settings never
      -- extend the recorded deadline or the 72-hour hard cap.
      if local_deadline < e.expires_at then
        e.expires_at, changed = local_deadline, true
      end
      expired = now > 0 and (now < e.downloaded_at or now >= e.expires_at)
    end
    local remove = purge or e.state ~= 'ready' or expired
    if remove then
      if remove_known_file(folder, e) then
        part_index[pid], changed = nil, true
      else
        if e.state ~= 'delete' then e.state = 'delete'; changed = true end
        incomplete = true
      end
    else
      local exists = folder and file_exists(folder, e.target)
      if exists == false then part_index[pid], changed = nil, true
      elseif exists ~= true then incomplete = true end
    end
  end
  if changed and not save_part_index() then incomplete = true end
  if incomplete then return false, 'Some JParts could not be cleaned up; retry on startup.' end
  if not purge and now <= 0 then return false, 'Clock unavailable; expiry cleanup postponed.' end
  return true
end

-- Reserve exactly one filename before writing. No duplicate copy or
-- retention renewal for a part already recorded in the journal.
function Storage.reserve_part(e)
  if not index_ready then return nil, 'JParts inventory unavailable.' end
  if not e.downloaded_at or e.downloaded_at <= 0 or not e.expires_at
      or e.expires_at <= e.downloaded_at or e.expires_at - e.downloaded_at > 72 * 3600 then
    return nil, 'Invalid JParts expiration.'
  end
  if not valid_id(e.part_id) or not valid_id(e.volume_id)
      or (e.series_id ~= '' and not valid_id(e.series_id))
      or not valid_target(e.part_id, e.target) then
    return nil, 'Invalid JParts filename or ID.'
  end
  if part_index[e.part_id] then return nil, 'Part already registered.' end
  local folder, err = open_part_folder()
  if not folder then return nil, err end
  -- Newer firmware supports subdirectories. Try mkdir if exposed;
  -- otherwise a manually created JParts folder may work. No flat-root fallback.
  pcall(function() folder:mkdir('JParts') end)
  local exists = file_exists(folder, e.target)
  if exists ~= false then return nil, exists and 'JParts filename already exists.'
    or 'Cannot access Downloads/JParts; check folder support.' end
  e.state, e.bytes = 'pending', 0
  part_index[e.part_id] = e
  if not save_part_index() then
    -- Do not write the EPUB without a confirmed reservation. Keep the
    -- in-memory record so later cleanup can reconcile uncertain writes.
    return nil, 'Cannot save JParts inventory.'
  end
  return folder
end

function Storage.commit_part(e, folder, size)
  if part_index[e.part_id] ~= e or e.state ~= 'pending' or size <= 0
      or file_exists(folder, e.target) ~= true then return false end
  local ok, actual = pcall(function() return folder:size(e.target) end)
  if ok and type(actual) == 'number' and actual ~= size then return false end
  e.state, e.bytes = 'ready', size
  if save_part_index() then return true end
  e.state, e.bytes = 'pending', 0
  return false
end

-- Explicit failed/cancelled download cleanup, not an expiry scan.
function Storage.discard_part(e, folder)
  if not e or part_index[e.part_id] ~= e then return true end
  e.state = 'delete'
  if remove_known_file(folder, e) then part_index[e.part_id] = nil end
  local saved = save_part_index()
  return part_index[e.part_id] == nil and saved
end

-- Local download history (volume id + included part ids + date), kept in
-- app storage across restarts AND logouts: it is device history, not
-- account state. One line per volume: volume_id \t series_id \t date
-- \t part_id,part_id,...
Storage.load_download_history = function()
  UI.downloads, UI.downloaded_parts = {}, {}
  UI.downloads_loaded = true
  local raw = Storage.store_read('downloads.txt')
  if not raw then return end
  for line in raw:gmatch('[^\n]+') do
    local vid, sid, date, parts =
      line:match('^([^\t]+)\t([^\t]*)\t([^\t]*)\t(.*)$')
    if vid then
      local entry = { series_id = sid, date = date, parts = {} }
      for pid in (parts or ''):gmatch('[^,]+') do
        entry.parts[pid] = true
        UI.downloaded_parts[pid] = true
      end
      UI.downloads[vid] = entry
    end
  end
end

Storage.ensure_download_history = function()
  if not UI.downloads_loaded then Storage.load_download_history() end
end

Storage.record_download = function(volume_id, series_id, part_ids)
  Storage.ensure_download_history()
  if not volume_id then return end
  local entry = UI.downloads[tostring(volume_id)]
    or { series_id = tostring(series_id or ''), parts = {} }
  entry.series_id = tostring(series_id or entry.series_id or '')
  entry.date = DateTime.iso_date(DateTime.now_sec())
  for _, pid in ipairs(part_ids or {}) do
    entry.parts[tostring(pid)] = true
    UI.downloaded_parts[tostring(pid)] = true
  end
  UI.downloads[tostring(volume_id)] = entry
  local lines = {}
  for vid, e in pairs(UI.downloads) do
    local pids = {}
    for pid in pairs(e.parts) do pids[#pids + 1] = pid end
    table.sort(pids)
    lines[#lines + 1] = vid .. '\t' .. (e.series_id or '') .. '\t'
      .. (e.date or '') .. '\t' .. table.concat(pids, ',')
  end
  table.sort(lines)
  Storage.store_write('downloads.txt', table.concat(lines, '\n') .. '\n')
end

Storage.volume_downloaded = function(vrow)
  Storage.ensure_download_history()
  if vrow.volume_id and UI.downloads[tostring(vrow.volume_id)] then
    return true
  end
  for _, r in ipairs(vrow.parts_rows or {}) do
    if UI.downloaded_parts[tostring(r.part_id)] then return true end
  end
  return false
end

Storage.part_downloaded = function(r)
  local e = r.part_id and Storage.part_entry(r.part_id)
  return e ~= nil and e.state == 'ready'
end

return Storage
