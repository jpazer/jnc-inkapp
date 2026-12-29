local State = require("modules.state")
local C = State.modules.config.C
local UI = State.UI
local ApiClient = State.modules.ApiClient
local ApiParser = State.modules.ApiParser
local Browse = State.modules.Browse
local Follows = State.modules.Follows
local Recent = State.modules.Recent
local Navigation = State.modules.Navigation
local Storage = State.modules.Storage
local Input = State.modules.Input
local Layout = State.modules.Layout
local DateTime = State.modules.DateTime
local Text = State.modules.Text

-- Recent cache: one line per row, date first; only UTC today
-- and yesterday are ever kept, so the stale day rolls off by
-- itself at midnight. An empty day is a marker line (date +
-- epoch, no row) so an explicit step to it renders instantly.
Recent.recent_cache_dates = function()
  local today = math.floor(DateTime.now_sec() / 86400) * 86400
  return DateTime.iso_date(today), DateTime.iso_date(today - 86400)
end

Recent.recent_cache_write = function(date, rows)
  local today, yesterday = Recent.recent_cache_dates()
  if date ~= today and date ~= yesterday then return end
  local kept = {}
  local raw = Storage.store_read('recent-cache.txt')
  if raw then
    for line in raw:gmatch('[^\n]+') do
      local d = line:match('^([^\t]+)\t')
      if d and d ~= date and (d == today or d == yesterday) then
        kept[#kept + 1] = line
      end
    end
  end
  local lines = { date .. '\t' .. DateTime.now_sec() .. '\t'
    .. Follows.cache_field(State.username, 128) }
  for i, r in ipairs(rows or {}) do
    if i > C.HOME_CACHE_MAX then break end
    lines[#lines + 1] = table.concat({
      date, Follows.cache_field(r.id, 128), Follows.cache_field(r.slug, 128),
      Follows.cache_field(r.title), Follows.cache_field(r.sub, 200),
      Follows.row_followed(r) and '1' or '0', r.read and '1' or '0',
    }, '\t')
  end
  for _, l in ipairs(kept) do lines[#lines + 1] = l end
  Storage.store_write('recent-cache.txt', table.concat(lines, '\n') .. '\n')
end

-- Rows for one date (possibly empty), epoch; nil when uncached
-- or the date is no longer today/yesterday.
Recent.recent_cache_read = function(date)
  local today, yesterday = Recent.recent_cache_dates()
  if date ~= today and date ~= yesterday then return nil end
  local raw = Storage.store_read('recent-cache.txt')
  if not raw then return nil end
  local rows, epoch = nil, nil
  for line in raw:gmatch('[^\n]+') do
    local d, ep, owner = line:match('^([^\t]+)\t(%d+)\t?([^\t]*)$')
    if d == date then
      if owner ~= '' and State.username and owner ~= State.username then
        return nil  -- another account's cache
      end
      rows, epoch = {}, tonumber(ep)
    elseif rows and #rows < C.HOME_CACHE_MAX then
      local rd, id, slug, title, sub, following, read =
        line:match('^([^\t]+)\t([^\t]+)\t([^\t]*)\t([^\t]*)\t'
          .. '([^\t]*)\t([01])\t([01])$')
      if rd == date and id then
        local r = { id = id, slug = slug ~= '' and slug or nil,
          title = title, sub = sub,
          following = following == '1' or nil,
          read = read == '1' or nil }
        -- star state follows the (fresher) followed keys when
        -- they are known, not the cached flag
        if State.followed_state == 'known' then
          r.following = (State.followed_keys[r.id]
            or (r.slug and State.followed_keys[r.slug])) and true or nil
        end
        rows[#rows + 1] = r
      end
    end
  end
  return rows, epoch
end

-- "Arc 2 Volume 1 Part 14" / "Part 1 Volume 1 Part 8" out of an
-- event or part title, arc/part prefix KEPT (v0.4.7: Recent
-- sub-lines dropped it, so restarted numbering read as the
-- wrong volume). Tolerant of title shapes; nil when no volume
-- or part marker is present.
Recent.event_what = function(text)
  local t = tostring(text or '')
  if t == '' then return nil end
  -- after the last ": " when that tail starts with the marker
  local tail = t:match(': ([^:]*)$')
  if tail and (tail:match('^[Aa]rc%s*%d') or tail:match('^[Pp]art%s*%d')
      or tail:match('^[Vv]olume%s*%d')) then
    return tail
  end
  return t:match('([Aa]rc%s*%d+.-[Vv]olume%s*%d+.*)$')
    or t:match('([Pp]art%s*%d+%s+[Vv]olume%s*%d+.*)$')
    or t:match('([Vv]olume%s*%d+.*)$')
    or t:match('([Pp]art%s*%d+.*)$')
end

-- Parse an /events reply into bare release rows (newest first).
-- Shared by Recent (one day) and the followed list's latest-update
-- sub-lines; only the matching flow keeps what/part_id/legacy_id.
Recent.parse_events = function(data, for_matching)
  local rows = {}
  for _, ev in ipairs(ApiParser.as_list(data, { 'events', 'items', 'data' })) do
    if type(ev) == 'table' then
      local details = tostring(ApiParser.field(ev, { 'details' }) or '')
      local sr = (type(ev.serie) == 'table' and ev.serie)
        or (type(ev.series) == 'table' and ev.series) or nil
      if sr and (details == '' or details:find('Prepub', 1, true)) then
        local r = Follows.series_row(sr, for_matching)
        if r then
          local part = type(ev.part) == 'table' and ev.part or nil
          -- the event name carries "...: Arc 2 Volume 1 Part 14"
          -- (seen live; arc/part prefix kept, v0.4.7)
          local evname = tostring(ApiParser.field(ev, { 'name', 'title' }) or '')
          local what = Recent.event_what(evname)
          if not what and type(ev.volume) == 'table' then
            -- volume object on the event: its full label (arc
            -- kept, series prefix stripped) + the part number
            local vt = ApiParser.title_of(ev.volume)
            if r.title ~= '' and vt:sub(1, #r.title) == r.title then
              vt = vt:sub(#r.title + 1):gsub('^%s*[:%-]?%s*', '')
            end
            local pn = evname:match('[Pp]art%s*(%d+)')
              or (part and ApiParser.title_of(part):match('[Pp]art%s*(%d+)'))
            if vt ~= '' then
              what = vt .. (pn and (' Part ' .. pn) or '')
            end
          end
          if not what and part then
            local pt = ApiParser.title_of(part)
            what = Recent.event_what(pt) or pt
          elseif not what and details:find('[Pp]art%s*%d+') then
            what = Recent.event_what(details)
          end
          what = (what and what ~= '') and what or 'new part'
          r.sub = what
          r.update_sub = nil
          r.launch_t = DateTime.parse_time(ApiParser.field(ev, { 'launch' })) or 0
          if for_matching then
            r.what = what
            r.part_id = part and ApiParser.id_of(part) or nil
          end
          local rd = r.read or ApiParser.read_flag(ev) or ApiParser.read_flag(part)
          r.read = rd or nil
          rows[#rows + 1] = r
        end
      end
    end
  end
  table.sort(rows, function(a, b) return a.launch_t > b.launch_t end)
  return rows
end



-- Recent loads ONE day at a time: the events window is that single day,
-- small enough to arrive whole under the firmware's ~128 KB cap (the
-- salvage parser stays as a safety net). A day stepper (‹ Sat Dec 19 ›)
-- steps back/forward; forward stops at today. Releases are dated in
-- UTC, so in the small UTC hours (US evening, when today's UTC-dated
-- releases have not happened yet) the default day is yesterday UTC --
-- the label always shows weekday + date so there is no ambiguity.

Recent.recent_day_epoch = function(offset)
  local now = DateTime.now_sec()
  return math.floor(now / 86400) * 86400 + (offset or 0) * 86400
end

Recent.recent_day_label = function(offset)
  local epoch = Recent.recent_day_epoch(offset)
  local days = math.floor(epoch / 86400)
  local wd = C.WEEKDAYS[(days + 4) % 7 + 1]  -- 1970-01-01 was Thursday
  local iso = DateTime.iso_date(epoch)
  local mo, d = iso:match('^%d+-(%d+)-(%d+)$')
  return wd .. ' ' .. C.MONTHS[tonumber(mo)] .. ' ' .. tonumber(d)
end

Recent.recent_default_offset = function()
  local hour = math.floor(DateTime.now_sec() % 86400 / 3600)
  return hour < 6 and -1 or 0
end

-- auto=true only for a fresh open of Recent (tab tap / stepper
-- middle reset): if the current/default day has no releases yet,
-- open on the previous day instead. The stepper shows that date
-- and can step forward to today (explicit steps never fall back,
-- so an empty today stays visible when asked for).
function Recent.load_recent(offset, auto, force)
  Browse.free_browse()  -- leaving Browse frees its catalog
  local gen = Navigation.bump_gen()
  State.home_mode = 'recent'
  State.screen = 'home'
  if offset ~= nil then
    UI.recent_offset = math.min(0, offset)
  elseif auto or UI.recent_offset == nil then
    UI.recent_offset = Recent.recent_default_offset()
  end
  local day = Recent.recent_day_epoch(UI.recent_offset)
  local label = Recent.recent_day_label(UI.recent_offset)
  if State.followed_state ~= 'known' and State.followed_state ~= 'failed' then
    Follows.follows_cache_apply()  -- instant stars, if cached
  end
  -- instant render from the card cache (today/yesterday only);
  -- refresh silently only during a live lease or on explicit refresh.
  -- An empty cached day is usable too.
  local cached = Recent.recent_cache_read(DateTime.iso_date(day))
  -- An empty day is also a valid snapshot. On an offline/cache-only
  -- open, prefer a cached previous day if there is one.
  if auto and cached and #cached == 0 and not force then
    local prev = Recent.recent_cache_read(DateTime.iso_date(day - 86400))
    if prev then Recent.load_recent(UI.recent_offset - 1, false); return end
  end
  local land_last = UI.recent_land_last
  if cached then
    State.home_items = cached
    State.home_page = land_last
      and Layout.page_count_items(cached, 'series_list') or 1
    UI.recent_land_last = nil
    UI.loading = nil
    State.status = #cached == 0
      and ('No prepub releases on ' .. label .. '.') or nil
    ApiClient.cached_gen = gen
    Input.refresh()
    if not force and not ApiClient.wifi_lease_active() then return end
  else
    State.home_items, State.home_page = {}, 1
    Navigation.set_loading('home')
  end
  if State.followed_state ~= 'known' and State.followed_state ~= 'failed' then
    Follows.ensure_follows(function()
      Recent.load_recent(UI.recent_offset, auto, force) end)
    return
  end
  ApiClient.get_events(day, day + 86400,
    not cached and 'Loading recent releases...' or nil,
    function(data, err)
      if not Navigation.gen_current(gen) or State.home_mode ~= 'recent' then return end
      if not data then
        Navigation.clear_loading('home')
        if not cached then  -- cached rows stay up quietly
          State.status = 'Recent failed: ' .. tostring(err)
        end
        return
      end
      local rows = {}
      for _, r in ipairs(Recent.parse_events(data)) do
        -- keep only the selected day (launch dates are UTC); a missing
        -- launch is kept rather than silently dropped
        if r.launch_t == 0 or DateTime.iso_date(r.launch_t) == DateTime.iso_date(day) then
          r.launch_t = nil  -- bare row: day filter is done with it
          rows[#rows + 1] = r
        end
      end
      Recent.recent_cache_write(DateTime.iso_date(day), rows)
      if force and not ApiClient.offline then ApiClient.cached_gen = nil end
      if auto and #rows == 0 then
        Recent.load_recent(UI.recent_offset - 1, false)
        return
      end
      Navigation.clear_loading('home')
      State.home_items = rows
      -- rolling back a day lands on its last page, like paging
      -- back through one continuous list; a cache refresh keeps
      -- the page being read instead of snapping back to 1
      if land_last then
        State.home_page = Layout.page_count_items(rows, 'series_list')
      elseif cached then
        State.home_page = math.max(1, math.min(
          Layout.page_count_items(rows, 'series_list'), State.home_page))
      else
        State.home_page = 1
      end
      UI.recent_land_last = nil
      if #rows == 0 then
        State.status = 'No prepub releases on ' .. label .. '.'
      elseif data.salvaged then
        State.status = 'Recent list may be incomplete (reply was cut off).'
      else
        State.status = nil
      end
      if Layout.invalidate_layout then Layout.invalidate_layout() end
      Input.refresh()
      State.gc()
      Follows.refresh_follows_stale()
    end, { salvage_events = true, background = cached ~= nil and not force,
      force_network = force })
end

function Recent.load_home()
  if not State.token then State.screen = 'login'; return end
  if State.home_mode == 'recent' then Recent.load_recent() else Follows.load_follows() end
end

return Recent
