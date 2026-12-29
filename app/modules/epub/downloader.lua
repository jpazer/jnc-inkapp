-- Temporary single-part downloads. Purchased books have a separate
-- entry point and will use the official streaming EPUB endpoint.
local State = require("modules.state")
local UI = State.UI
local Downloader = State.modules.Downloader
local ApiClient = State.modules.ApiClient
local Storage = State.modules.Storage
local Builder = State.modules.EpubBuilder
local Xhtml = State.modules.Xhtml
local DateTime = State.modules.DateTime
local Input = State.modules.Input

Downloader.epub_job = nil

local function safe_label(value)
  local s = tostring(value or ''):gsub('[%z\1-\31\127\\/:%*%?"<>|]', '_')
  s = s:gsub('^[%. ]+', ''):gsub('[%. ]+$', '')
  local cut = math.min(#s, 100)
  while cut > 0 do
    local byte = s:byte(cut + 1) or 0
    if byte >= 128 and byte < 192 then cut = cut - 1 else break end
  end
  s = s:sub(1, cut):gsub('[%. ]+$', '')
  return s ~= '' and s or 'part'
end

local function utc(epoch)
  local sec = epoch % 86400
  return DateTime.iso_date(epoch) .. string.format('T%02d:%02d:%02dZ',
    sec // 3600, (sec % 3600) // 60, sec % 60)
end

-- Cancellation only discards this job's journaled, incomplete file.
-- Never delete a completed part or inspect other downloads here.
function Downloader.cancel_part_download()
  local job = Downloader.epub_job
  Downloader.epub_job = nil
  if job then State.busy, UI.dl_pending, UI.dl_progress = nil, nil, nil end
  if job and job.entry and job.folder then
    return Storage.discard_part(job.entry, job.folder)
  end
  return true
end

local function abort(job, msg)
  if Downloader.epub_job ~= job then return end
  local cleaned = Downloader.cancel_part_download()
  State.busy, UI.dl_pending, UI.dl_progress, UI.loading = nil, nil, nil, nil
  State.status = msg .. (cleaned and '' or ' Cleanup pending at startup.')
  State.gc()
  Input.refresh()
end

local function complete_body(resp)
  return resp and resp.status == 200 and not resp.rerr
    and type(resp.body) == 'string'
    and (not resp.bytes or resp.bytes <= #resp.body)
end

local function finish(job)
  if Downloader.epub_job ~= job then return end
  pcall(function() ctx.budget:extend() end)
  local size, err = Builder.finish_part(job.builder, job.html)
  job.html = nil
  if not size then abort(job, 'EPUB write failed: ' .. tostring(err)); return end
  if not Storage.commit_part(job.entry, job.folder, size) then
    abort(job, 'Could not commit JParts download.')
    return
  end
  Downloader.epub_job, State.busy = nil, nil
  UI.dl_pending, UI.dl_progress, UI.loading = nil, nil, nil
  UI.done_back = job.back_screen
  UI.done_vol = job.volume
  State.done_msg = job.title .. '\nSaved to Downloads/JParts.'
    .. '\nExpires: ' .. utc(job.entry.expires_at)
    .. (job.omitted > 0 and ('\nImages omitted: ' .. job.omitted) or '')
    .. '\nExit to read from the Bookshelf.'
  State.status = nil
  State.screen = 'done'
  State.gc()
  Input.refresh()
end

-- At most one image response and one XHTML part in memory. An omitted
-- image is acceptable, a failed ZIP write is not.
local function next_image(job)
  if Downloader.epub_job ~= job then return end
  local url
  repeat
    job.image_index = job.image_index + 1
    url = job.images[job.image_index]
    if url and not url:match('^https://') then
      job.omitted = job.omitted + 1
    end
  until not url or url:match('^https://')
  if not url then finish(job); return end
  ApiClient.get_image(url, 'Part: image ' .. job.image_index .. '/' .. #job.images,
    function(resp)
      if Downloader.epub_job ~= job then return end
      if complete_body(resp) then
        pcall(function() ctx.budget:extend() end)
        local cover = job.cover_url == url
        local saved = Builder.add_part_image(job.builder, url, resp.body, cover)
        if job.builder.write_error then
          abort(job, 'EPUB image write failed.')
          return
        end
        if not saved then job.omitted = job.omitted + 1 end
      else
        job.omitted = job.omitted + 1
      end
      resp = nil
      State.gc()
      next_image(job)
    end)
end

local function write_part(job, resp)
  if not complete_body(resp) or #resp.body < 40
      or not resp.body:find('<body[%s>]') or not resp.body:find('</body>', 1, true) then
    abort(job, 'Part reply unavailable or incomplete; nothing saved.')
    return
  end
  -- The fresh authenticated content response is required for every copy.
  -- No inferred publishing-date expiry is used as account entitlement.
  local now = DateTime.now_sec()
  local expiry = Storage.part_expiry(now, UI.part_retention_hours, job.part.access_expiry)
  if not expiry or expiry <= now then abort(job, 'Part access expired or clock unavailable.'); return end
  expiry = math.floor(expiry)
  if expiry <= now then abort(job, 'Part access expired.'); return end
  local id = tostring(job.part.part_id)
  local e = { part_id = id, volume_id = tostring(job.volume.volume_id),
    series_id = tostring(job.part.series_id or job.volume.series_id or State.series_id_current or ''),
    downloaded_at = now, expires_at = expiry,
    target = 'JParts/JNC-' .. id .. '-' .. safe_label(job.title) .. '.epub',
  }
  local folder, err = Storage.reserve_part(e)
  if not folder then abort(job, tostring(err)); return end
  job.entry, job.folder = e, folder
  local function sink(chunk, offset)
    local result, write_err
    if offset == 0 then result, write_err = folder:write(e.target, chunk)
    else result, write_err = folder:append(e.target, chunk) end
    if result == false or (result == nil and write_err ~= nil) then
      return nil, write_err or 'io_error'
    end
    return true
  end
  pcall(function() ctx.budget:extend() end)
  job.builder, err = Builder.begin_part({
    identifier = 'urn:jnovel:part:' .. id,
    title = job.title, part_title = job.part.title or job.title,
    creator = job.volume.creator or State.series_creator,
    description = job.part.desc,
    modified = utc(now), expires_at = utc(expiry),
  }, sink)
  if not job.builder then abort(job, 'EPUB write failed: ' .. tostring(err)); return end
  job.html = resp.body
  job.images = Xhtml.image_urls(job.html)
  job.image_index, job.omitted = 0, 0
  -- Use an already known cover only. Never fetch extra volume metadata
  -- just for a temporary part; deduplicate cover vs inline images.
  if type(job.volume.cover_url) == 'string' and job.volume.cover_url:match('^https://') then
    job.cover_url = job.volume.cover_url
    for i = #job.images, 1, -1 do
      if job.images[i] == job.cover_url then table.remove(job.images, i) end
    end
    table.insert(job.images, 1, job.cover_url)
  end
  next_image(job)
end

function Downloader.download_part(part, volume)
  if Downloader.epub_job or UI.dl_pending then
    State.status = 'A part download is already running.'
    return
  end
  if not State.token or not part or not part.part_id or not volume or not volume.volume_id then
    State.status = 'Log in and select a readable part first.'
    return
  end
  if part.locked then State.status = 'This part is not currently readable.'; return end
  if not Storage.part_inventory_ready() then
    State.status = 'JParts inventory unavailable; restart the app.'
    return
  end
  local existing = Storage.part_entry(part.part_id)
  if existing then
    State.status = existing.state == 'ready'
      and ('Already downloaded. Expires: ' .. utc(existing.expires_at))
      or 'Previous copy needs cleanup. Restart the app.'
    return
  end
  local title = tostring(part.title or 'Part')
  local series = tostring(State.series_title or '')
  if series ~= '' and title:sub(1, #series) ~= series then title = series .. ' - ' .. title end
  local job = { part = part, volume = volume, title = title, back_screen = State.screen }
  State.release_other_caches()
  Downloader.epub_job = job
  UI.dl_pending = true
  ApiClient.get_part_xhtml(part.part_id, function()
    abort(job, 'Part download cancelled.')
  end, 'Downloading part...', function(resp, err)
    if Downloader.epub_job ~= job then return end
    if not resp then abort(job, 'Part download failed: ' .. tostring(err)); return end
    write_part(job, resp)
  end)
end

-- Permanent official EPUB downloads need a firmware streaming API or
-- HTTP Range support from J-Novel Club. Keep the owned-volume entry
-- point visible but never start a request or create a file in 0.7.0.
Downloader.BOOK_DOWNLOAD_NOTICE = 'Full-volume downloads are under construction.'

function Downloader.download_book(volume)
  if not State.token or not volume or volume.owned ~= true then
    State.status = 'Only owned books can be downloaded.'
    return
  end
  State.status = Downloader.BOOK_DOWNLOAD_NOTICE
end

return Downloader
