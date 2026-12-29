local State = require("modules.state")
local C = State.modules.config.C
local UI = State.UI
local ApiClient = State.modules.ApiClient
local ApiParser = State.modules.ApiParser
local Browse = State.modules.Browse
local Series = State.modules.Series
local Volume = State.modules.Volume
local Navigation = State.modules.Navigation
local Storage = State.modules.Storage
local Input = State.modules.Input
local Layout = State.modules.Layout
local DateTime = State.modules.DateTime
local Text = State.modules.Text

------------------------------------------------------------------ series: volumes and parts

-- sub-line for a volume row: how many parts, and how many are
-- readable now. Counts come from parts embedded in the series
-- reply, from a count field on the volume, or from the silent
-- per-volume count fetch (Series.count_availability) -- which keeps
-- ONLY the counts, never the part rows (memory). On-device the
-- series reply carried volumes with totalParts but no parts
-- (aggregate truncated at the response cap, or the /volumes
-- fallback), so rows showed a bare "8 parts" with no
-- available/expired suffix: that missing-parts path is what the
-- count fetch fills in.
-- Availability line, shared by the series row and the volume
-- header. Counts parts that EXIST (counted), not the planned
-- totalParts: a still-releasing volume planned at 10 with 7
-- parts out reads "7 available · ongoing", not "10 parts · 7
-- available". Partial availability keeps the denominator:
-- "1 of 10 available · completed". All released = completed;
-- counted below the planned total = ongoing. No planned total
-- known: no state word (never guess completed).
Series.avail_line = function(avail, counted, planned, expired, unreleased)
  if not counted or counted == 0 then return '' end
  local denom = math.max(planned or 0, counted)
  local state = ''
  if (unreleased and unreleased > 0)
      or (planned and counted < planned) then
    state = ' · ongoing'
  elseif planned and planned > 0 and unreleased == 0 then
    state = ' · completed'
  end
  if avail == 0 and expired and expired >= counted
      and (not unreleased or unreleased == 0) then
    return '0 of ' .. denom .. ' available · all expired'
  end
  return avail .. ' of ' .. denom .. ' available' .. state
end

-- avail / expired / unreleased counts over built part rows
Series.count_rows = function(parts)
  local avail, expired, unreleased = 0, 0, 0
  for _, r in ipairs(parts or {}) do
    if not r.locked then avail = avail + 1
    elseif tostring(r.note or ''):match('^expired') then
      expired = expired + 1
    elseif tostring(r.note or ''):match('^releases') then
      unreleased = unreleased + 1
    end
  end
  return avail, expired, unreleased
end

function Series.volume_sub(vrow)
  local parts = vrow.parts_rows or {}
  local planned = vrow.total_parts
  if #parts > 0 then planned = math.max(planned or 0, #parts) end
  if not planned or planned == 0 then return '' end
  local avail, expired, counted = vrow.avail_count,
    vrow.expired_count, vrow.counted_parts
  local unreleased = vrow.unreleased_count
  if avail == nil and #parts > 0 then
    avail, expired, unreleased = Series.count_rows(parts)
    counted = #parts
  end
  if avail == nil then
    -- counts not fetched yet: planned total is all we know
    return planned .. (planned == 1 and ' part' or ' parts')
  end
  return Series.avail_line(avail, counted or planned, planned,
    expired, unreleased)
end

-- Count readable/expired parts in a raw parts list WITHOUT
-- retaining any part row: transient rows are built, counted and
-- dropped (stripped-field discipline; only numbers survive).
Series.count_parts = function(list, series_id, vrow)
  local rows, seen = {}, {}
  for _, p in ipairs(list or {}) do
    local r = ApiParser.part_row(p, series_id, vrow)
    if r and not seen[r.part_id] then
      seen[r.part_id] = true
      rows[#rows + 1] = r
    end
  end
  local avail, expired, unreleased = Series.count_rows(rows)
  return avail, expired, #rows, unreleased
end

-- Distinguishing volume label: full title minus the repeated
-- series prefix (arc/part kept), plus a separate subtitle field
-- when the API carries one. Shared by rows, EPUB filename/title,
-- and the completion message so restarted numbering (Bookworm
-- Part 1 Volume 1 vs Part 2 Volume 1) never collides.
Series.volume_label = function(r)
  local t = tostring(r.title or '')
  if State.series_title ~= '' and t:sub(1, #State.series_title) == State.series_title then
    local rest = t:sub(#State.series_title + 1):gsub('^%s*[:%-]?%s*', '')
    if rest ~= '' then t = rest end
  end
  if r.subtitle and r.subtitle ~= ''
      and not t:find(r.subtitle, 1, true) then
    t = t .. ' · ' .. r.subtitle
  end
  return t
end

-- Bare strings extracted from a raw series/volume object at parse
-- time, so the raw object (description, creators, cover tables)
-- is never retained in a row.
Series.creator_string = function(t)
  local creators = type(t) == 'table'
    and ApiParser.field(t, { 'creators', 'author' }) or nil
  if type(creators) == 'table' then
    local first = nil
    for _, c in ipairs(creators) do
      if type(c) == 'table' then
        local name, role = ApiParser.field(c, { 'name' }), ApiParser.field(c, { 'role' })
        if name and role and tostring(role):upper() == 'AUTHOR' then
          return tostring(name)
        end
        if name and not first then first = tostring(name) end
      elseif c and not first then
        first = tostring(c)
      end
    end
    return first
  elseif creators then
    return tostring(creators)
  end
  return nil
end
Series.cover_string = function(t)
  if type(t) ~= 'table' then return nil end
  if type(t.cover) == 'table' then
    local u = ApiParser.field(t.cover, { 'coverUrl', 'url', 'src' })
    if u then return tostring(u) end
  end
  local u = ApiParser.field(t, { 'coverUrl', 'cover', 'thumbnail', 'image' })
  if type(u) == 'string' and u:match('^https?://') then return u end
  return nil
end

-- Series screen rows are VOLUMES ONLY. Parts live in each volume row's
-- parts_rows and show on the volume screen. (v0.3.4 interleaved parts
-- into this list and load_volume_parts inserted them again on every
-- tap, so the list grew duplicate part rows and pages each visit.)
function Series.build_series_rows(data, series_id)
  local rows = {}
  local volumes = ApiParser.as_list(data, { 'volumes' })
  if type(data) == 'table' and type(data.series) == 'table' then
    -- detail page: keep only bare strings, never the raw object.
    -- This is the one description held, for the open series only.
    State.series_title = ApiParser.title_of(data.series)
    State.series_desc = ApiParser.desc_of(data.series) or State.series_desc
    if State.series_desc then UI.series_desc_tried = true end
    local slug = ApiParser.field(data.series, { 'slug' })
    if slug then State.series_slug_current = tostring(slug) end
    State.series_creator = Series.creator_string(data.series) or State.series_creator
    local f = ApiParser.field(data.series, { 'following' })
    if f ~= nil then State.series_following = f == true end
  end
  if #volumes == 0 and type(data) == 'table' and type(data.parts) == 'table' then
    -- parts-only reply (no volume grouping): list the parts directly
    for _, p in ipairs(data.parts) do
      local r = ApiParser.part_row(p, series_id)
      if r then rows[#rows + 1] = r end
    end
    return rows
  end
  for _, v in ipairs(volumes) do
    if type(v) == 'table' then
      -- aggregate wraps each volume: {volume = {...}, parts = [...]}
      -- (the /volumes fallback carries no parts at all; the count
      -- fetch below fills availability in for those rows)
      local vol = type(v.volume) == 'table' and v.volume or v
      local parts = {}
      for _, src in ipairs({ v, vol }) do
        for _, k in ipairs({ 'parts', 'partList', 'prepubParts' }) do
          if type(src[k]) == 'table' and #src[k] > 0 then
            parts = src[k]; break
          end
        end
        if #parts > 0 then break end
      end
      local total = tonumber(ApiParser.field(vol,
        { 'totalParts', 'total_parts', 'partCount', 'partsCount', 'numParts' }))
      local pub = ApiParser.field(vol, { 'publishing', 'publishingDate' })
      local vnum = ApiParser.field(vol, { 'volumeNumber', 'number', 'num' })
      local vrow = {
        kind = 'vol', title = ApiParser.title_of(vol), sub = '',
        read = ApiParser.read_flag(vol) or nil,
        volume_id = ApiParser.id_of(vol), series_id = series_id,
        total_parts = total, loaded = false, parts_rows = {},
        -- bare fields the volume/download pages need; the raw
        -- volume object and its description are NOT retained
        -- (description is fetched when the volume opens)
        publishing = pub and tostring(pub) or nil,
        -- bare arc/subtitle string when the API carries one
        -- separately from the title (distinguishes restarted
        -- volume numbering); the raw object is never retained
        subtitle = (function()
          local s = ApiParser.field(vol, { 'subtitle', 'arc', 'arcTitle',
            'arc_title', 'partTitle', 'part_title' })
          return s and tostring(s) or nil
        end)(),
        owned = ApiParser.field(vol, { 'owned' }) == true or nil,
        creator = Series.creator_string(vol),
        cover_url = Series.cover_string(vol),
        vol_num = tonumber(vnum) and math.floor(tonumber(vnum)) or nil,
      }
      local seen = {}
      for _, p in ipairs(parts) do
        local r = ApiParser.part_row(p, series_id, vrow)
        if r and not seen[r.part_id] then
          seen[r.part_id] = true
          r.num = #vrow.parts_rows + 1
          r.vol_row = vrow
          vrow.parts_rows[#vrow.parts_rows + 1] = r
        end
      end
      -- loaded only when the aggregate actually carried all the parts;
      -- otherwise tapping the volume fetches them (replacing, not adding)
      vrow.loaded = #vrow.parts_rows > 0
        and (not total or #vrow.parts_rows >= total)
      if #vrow.parts_rows > 0 then
        -- availability counts survive even if the part rows are
        -- later stripped; numbers only, no retained rows
        local avail, expired, unreleased =
          Series.count_rows(vrow.parts_rows)
        vrow.avail_count, vrow.expired_count = avail, expired
        vrow.unreleased_count = unreleased
        vrow.counted_parts = #vrow.parts_rows
      else
        -- a count carried on the volume object itself, if any
        local ac = tonumber(ApiParser.field(vol, { 'availableParts',
          'readableParts', 'availableCount', 'partsAvailable' }))
        if ac then
          vrow.avail_count = math.floor(ac)
          vrow.counted_parts = total
          vrow.expired_count = 0
        end
      end
      vrow.sub = Series.volume_sub(vrow)
      rows[#rows + 1] = vrow
    end
  end
  return rows
end

-- Description detail, fetched only on the page that shows it and
-- tolerant of failure (no description is a fine outcome; an error
-- status for a missing synopsis is not). Silent: no busy label.
Series.fetch_series_desc = function(gen, sid, on_done)
  if State.series_desc or UI.series_desc_tried then
    UI.series_desc_tried = true
    if on_done then on_done() end
    return
  end
  if UI.series_desc_loading then return end  -- its on_done runs
  UI.series_desc_loading = true
  ApiClient.get_series(sid, nil, function(data, err)
    UI.series_desc_loading = nil
    if not Navigation.gen_current(gen) or State.series_id_current ~= sid then
      if on_done then on_done() end
      return
    end
    -- resolved either way: with a description the fixed reserve
    -- stays; without one it collapses instead of skeletoning
    -- forever
    UI.series_desc_tried = not ApiClient.is_deferred(err) or nil
    if data then
      local sr = type(data.series) == 'table' and data.series or data
      State.series_desc = ApiParser.desc_of(sr) or State.series_desc
      local slug = ApiParser.field(sr, { 'slug' })
      if slug then State.series_slug_current = tostring(slug) end
      State.series_creator = Series.creator_string(sr) or State.series_creator
      local f = ApiParser.field(sr, { 'following' })
      if f ~= nil then State.series_following = f == true end
    end
    State.gc()
    Input.refresh()
    if on_done then on_done() end
  end, { background = true, on_supersede = function()
    -- superseded (e.g. a volume tap): not tried yet, so the
    -- reserve stays and returning to the series retries it;
    -- still run the continuation check (it no-ops unless the
    -- series screen is current again)
    UI.series_desc_loading = nil
    if on_done then on_done() end
  end })
end

-- Availability count cache, in app storage (SD), NOT memory:
-- one line per volume, volume_id \t avail \t expired \t counted
-- \t total \t epoch. Counts change when a part releases/expires
-- -- or when the user BUYS a part on the J-Novel site, which
-- makes it permanently readable -- so entries live only a few
-- hours (C.AVAIL_TTL) and the volume page always fresh-checks
-- its parts (Volume.open_volume). Only the open series' counts are
-- kept in memory (UI.avail_cache, numbers only); the file is
-- pruned to fresh entries and capped on every write.
Series.avail_cache_read = function()
  local map, now = {}, DateTime.now_sec()
  local raw = Storage.store_read('avail-cache.txt')
  if not raw then return map end
  for line in raw:gmatch('[^\n]+') do
    local vid, avail, expired, counted, total, epoch, unrel =
      line:match(
      '^([^\t]+)\t(%d+)\t(%d+)\t(%d+)\t(%d+)\t(%d+)\t(%d+)$')
    if vid and now - tonumber(epoch) <= C.AVAIL_TTL then
      map[vid] = { avail = tonumber(avail),
        expired = tonumber(expired), counted = tonumber(counted),
        total = tonumber(total), epoch = tonumber(epoch),
        unreleased = tonumber(unrel) }
    end
  end
  return map
end

Series.avail_cache_flush = function()
  local map = Series.avail_cache_read()
  for vid, e in pairs(UI.avail_cache or {}) do map[vid] = e end
  local entries = {}
  for vid, e in pairs(map) do
    entries[#entries + 1] = { vid = vid, e = e }
  end
  table.sort(entries, function(a, b)
    return (a.e.epoch or 0) > (b.e.epoch or 0) end)
  local lines = {}
  for i = 1, math.min(#entries, 600) do
    local e = entries[i].e
    lines[#lines + 1] = entries[i].vid .. '\t' .. e.avail .. '\t'
      .. e.expired .. '\t' .. e.counted .. '\t' .. e.total
      .. '\t' .. e.epoch .. '\t' .. (e.unreleased or 0)
  end
  Storage.store_write('avail-cache.txt', table.concat(lines, '\n') .. '\n')
end

-- Remember one row's counts (in memory + file). flush=false
-- batches: the caller flushes once.
Series.avail_cache_store = function(row, flush)
  if not row or not row.volume_id or row.avail_count == nil
      or not row.counted_parts or row.counted_parts == 0 then
    return
  end
  UI.avail_cache = UI.avail_cache or {}
  UI.avail_cache[tostring(row.volume_id)] = {
    avail = row.avail_count, expired = row.expired_count or 0,
    counted = row.counted_parts,
    total = row.total_parts or row.counted_parts,
    unreleased = row.unreleased_count or 0,
    epoch = DateTime.now_sec() }
  if flush ~= false then Series.avail_cache_flush() end
end

-- Apply fresh cached counts to a series' volume rows; rows that
-- arrived WITH counts (aggregate parts) refresh the cache.
-- UI.avail_cache ends holding only this series' counts.
Series.avail_cache_apply = function(rows)
  local map = Series.avail_cache_read()
  UI.avail_cache = {}
  local changed = false
  for _, r in ipairs(rows or {}) do
    if r.kind == 'vol' and r.volume_id then
      local vid = tostring(r.volume_id)
      if r.avail_count ~= nil and (r.counted_parts or 0) > 0 then
        Series.avail_cache_store(r, false)
        changed = true
      elseif map[vid] then
        local e = map[vid]
        UI.avail_cache[vid] = e
        r.avail_count, r.expired_count = e.avail, e.expired
        r.unreleased_count = e.unreleased
        r.counted_parts = e.counted
        r.total_parts = math.max(r.total_parts or 0, e.total)
        r.sub = Series.volume_sub(r)
      end
    end
  end
  if changed then Series.avail_cache_flush() end
end

-- Availability counts for volume rows whose series reply carried
-- no parts: fetch each such volume's parts silently, count
-- readable/expired, and STRIP the part rows -- only
-- avail_count/expired_count/counted_parts (numbers) are kept on
-- the lightweight row, plus the file cache above. VISIBLE PAGE
-- FIRST: only the volumes on the page being looked at are
-- counted; paging fetches the next page's (page_step/page_jump
-- resume this), so a 35-volume series no longer counts all 35
-- before the first screen is complete. Background request: any
-- navigation supersedes it and it resumes on return. No busy
-- label, no error popup: a failed count leaves the bare
-- "N parts" and stops the chain rather than hammering.
Series.count_availability = function(gen, sid, on_done)
  if State.screen ~= 'series' or State.series_id_current ~= sid
    or not Navigation.gen_current(gen) then return end
  if UI.avail_counting == sid then return end
  if UI.desc_prefetching == sid then
    UI.series_bg_again = true  -- prefetch chain re-runs us after
    return
  end
  if ApiClient.pending and not ApiClient.pending.background then return end
  local target = nil
  local visible = Layout.page_rows
    and Layout.page_rows(State.series_rows, State.series_page, 'series_rows') or {}
  for _, pr in ipairs(visible) do
    local r = pr.item
    if r.kind == 'vol' and r.volume_id and r.avail_count == nil
      and not r.count_tried and (r.total_parts or 0) > 0
      and #(r.parts_rows or {}) == 0 then
      target = r; break
    end
  end
  if not target then
    if UI.avail_done_n then UI.avail_done_n = nil; Input.refresh() end
    if on_done then on_done() end
    return
  end
  UI.avail_counting = sid
  target.count_tried = true
  ApiClient.get_volume_parts(target.volume_id, nil, function(data, err)
    if UI.avail_counting == sid then UI.avail_counting = nil end
    if not Navigation.gen_current(gen) or State.screen ~= 'series'
      or State.series_id_current ~= sid then
      target.count_tried = nil  -- resume on return to the series
      return
    end
    if not data then
      if ApiClient.is_deferred(err) or tostring(err):find('occupied', 1, true) then
        target.count_tried = nil  -- transient: retry on return
      end
      State.gc()
      if on_done then on_done() end
      return  -- endpoint failed: leave bare counts, stop the chain
    end
    local avail, expired, counted, unreleased = Series.count_parts(
      ApiParser.as_list(data, { 'parts', 'items', 'data' }), sid, target)
    if counted > 0 then
      target.avail_count, target.expired_count = avail, expired
      target.unreleased_count = unreleased
      target.counted_parts = counted
      target.total_parts = math.max(target.total_parts or 0, counted)
      target.sub = Series.volume_sub(target)
      Series.avail_cache_store(target)
      if Layout.invalidate_layout then Layout.invalidate_layout() end
      UI.avail_done_n = (UI.avail_done_n or 0) + 1
      -- progressive but throttled redraws (e-ink): first count,
      -- then every fourth; the final one always lands below
      if UI.avail_done_n == 1 or UI.avail_done_n % 4 == 0 then
        Input.refresh()
      end
    end
    State.gc()  -- raw parts reply is done with; rows were stripped
    Series.count_availability(gen, sid, on_done)  -- next visible volume
  end, { background = true, on_supersede = function()
    if UI.avail_counting == sid then UI.avail_counting = nil end
    target.count_tried = nil  -- interrupted: retry on return
  end })
end

Series.series_background = function(gen, sid)
  Series.count_availability(gen, sid, function()
    Volume.prefetch_volume_descs(gen, sid)
  end)
end

function Series.open_series(series_id, title, back, following, slug)
  if not series_id then State.status = 'No series id for that row.'; return end
  Browse.free_browse()  -- opening a series leaves Browse: free catalog
  State.preview_pages, State.desc_pages = {}, {}
  UI.preview_desc = {}
  local gen = Navigation.bump_gen()
  State.series_title = title or 'Series'
  State.series_id_current = series_id
  State.series_creator, State.series_desc = nil, nil
  UI.series_desc_tried, UI.series_desc_loading = nil, nil
  UI.desc_prefetching, UI.series_bg_again = nil, nil
  State.series_slug_current = slug and tostring(slug) or nil
  State.series_following = following
  State.series_back = back or 'home'
  State.series_rows, State.series_page = {}, 1
  State.current_vol, State.menu_part, State.menu_vol = nil, nil, nil
  State.screen = 'series'
  Navigation.set_loading('series')
  ApiClient.get_series_aggregate(series_id, 'Loading series...',
    function(data, err)
      if not Navigation.gen_current(gen)
        or State.series_id_current ~= series_id then return end
      if data then
        local rows = Series.build_series_rows(data, series_id)
        if #rows > 0 then
          State.series_rows = rows
          Series.avail_cache_apply(State.series_rows)
          Navigation.clear_loading('series')
          State.gc()  -- aggregate raw reply is done with
          Series.fetch_series_desc(gen, series_id, function()
            Series.series_background(gen, series_id)
          end)
          return
        end
      end
      ApiClient.get_series_volumes(series_id, 'Loading volumes...',
        function(data2, err2)
          if not Navigation.gen_current(gen)
            or State.series_id_current ~= series_id then return end
          Navigation.clear_loading('series')
          if data2 then
            State.series_rows = Series.build_series_rows(data2, series_id)
            Series.avail_cache_apply(State.series_rows)
            if #State.series_rows == 0 then
              UI.series_desc_tried = true
              State.status = 'No volumes in the reply.'
            else
              Series.fetch_series_desc(gen, series_id, function()
            Series.series_background(gen, series_id)
          end)
            end
          else
            UI.series_desc_tried = true
            State.status = 'Series failed: ' .. tostring(err2 or err)
          end
          State.gc()
        end)
    end)
end

return Series
