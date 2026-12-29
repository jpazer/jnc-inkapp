local State = require("modules.state")
local C = State.modules.config.C
local UI = State.UI
local ApiClient = State.modules.ApiClient
local ApiParser = State.modules.ApiParser
local Series = State.modules.Series
local Volume = State.modules.Volume
local Navigation = State.modules.Navigation
local Input = State.modules.Input
local Layout = State.modules.Layout
local Text = State.modules.Text

Volume.fetch_volume_desc = function(row, gen, on_done)
  if row.desc or row.desc_tried or not row.volume_id then
    if on_done then on_done() end
    return
  end
  row.desc_tried = true
  row.desc_loading = true
  ApiClient.get_volume(row.volume_id, nil,
    function(data, err)
      row.desc_loading = nil
      if ApiClient.is_deferred(err) then
        row.desc_tried = nil
        if on_done then on_done(err) end
        return
      end
      if data then
        local vol = type(data.volume) == 'table' and data.volume or data
        row.desc = ApiParser.desc_of(vol) or row.desc
        row.creator = row.creator or Series.creator_string(vol)
        row.cover_url = row.cover_url or Series.cover_string(vol)
        local pub = ApiParser.field(vol, { 'publishing', 'publishingDate' })
        if pub and not row.publishing then
          row.publishing = tostring(pub)
        end
        local owned = ApiParser.field(vol, { 'owned' })
        if type(owned) == 'boolean' and row.owned ~= owned then
          row.owned = owned
          Layout.invalidate_layout()
        end
      end
      State.gc()
      if on_done then on_done() end
      Input.refresh()
    end, { background = true, on_supersede = function()
      -- superseded: not tried yet (a later open/prefetch
      -- retries), but still run the continuation so no
      -- in-progress flag (e.g. download) is left stuck
      row.desc_tried, row.desc_loading = nil, nil
      if on_done then on_done() end
    end })
end

-- Bound retained volume descriptions: keep the visible/next
-- pages (and the open volume), strip the rest back to
-- refetchable. Leaving the series frees the rows entirely.
Volume.trim_volume_descs = function()
  local keep = {}
  if State.current_vol then keep[State.current_vol] = true end
  if Layout.page_rows then
    for _, page in ipairs({ State.series_page, State.series_page + 1 }) do
      for _, pr in ipairs(Layout.page_rows(
          State.series_rows, page, 'series_rows')) do
        keep[pr.item] = true
      end
    end
  end
  local held = 0
  for _, r in ipairs(State.series_rows) do
    if r.desc then held = held + 1 end
  end
  if held <= C.DESC_PREFETCH_MAX then return end
  for _, r in ipairs(State.series_rows) do
    if held <= C.DESC_PREFETCH_MAX then break end
    if r.desc and not keep[r] then
      r.desc, r.desc_tried = nil, nil
      held = held - 1
    end
  end
end

-- Prefetch volume descriptions for the visible and next pages
-- when a series opens, so opening a volume shows its
-- description immediately instead of shifting rows when it
-- lands. Background chain like counting: yields to any
-- navigation, resumes on return/paging, bounded by
-- Volume.trim_volume_descs. Runs after visible-page counting.
Volume.prefetch_volume_descs = function(gen, sid)
  if State.screen ~= 'series' or State.series_id_current ~= sid
    or not Navigation.gen_current(gen) then return end
  if UI.desc_prefetching == sid then return end
  if UI.avail_counting == sid then
    UI.series_bg_again = true
    return
  end
  if ApiClient.pending and not ApiClient.pending.background then return end
  local target = nil
  for _, page in ipairs({ State.series_page, State.series_page + 1 }) do
    for _, pr in ipairs(Layout.page_rows(
        State.series_rows, page, 'series_rows')) do
      local r = pr.item
      if r.kind == 'vol' and r.volume_id
          and not r.desc and not r.desc_tried then
        target = r; break
      end
    end
    if target then break end
  end
  if not target then
    Volume.trim_volume_descs()
    if UI.series_bg_again then
      UI.series_bg_again = nil
      Series.series_background(gen, sid)
    end
    return
  end
  UI.desc_prefetching = sid
  Volume.fetch_volume_desc(target, gen, function(err)
    if UI.desc_prefetching == sid then
      UI.desc_prefetching = nil
    end
    if ApiClient.is_deferred(err) then return end
    if State.screen ~= 'series' or State.series_id_current ~= sid
        or not Navigation.gen_current(gen) then
      return  -- navigation won; resumes on return
    end
    if ApiClient.pending and not ApiClient.pending.background then return end
    Volume.trim_volume_descs()
    Volume.prefetch_volume_descs(gen, sid)
  end)
end

-- Series-screen background work, in order: count the visible
-- page's availability, then prefetch visible/next volume
-- descriptions. Either chain yields to navigation.
-- Fetch a volume's parts into its own parts_rows, REPLACING whatever
-- was there (deduped by part id). Never touches series_rows: the series
-- list is volumes only and must come back from Back exactly as it was.
-- Runs on EVERY volume open (fresh check): buying a part on the
-- J-Novel site makes it readable, so cached/aggregate counts can
-- under-report. A failed refresh keeps the rows already shown.
function Volume.load_volume_parts(row, on_done)
  if not row.volume_id then
    Navigation.clear_loading('volume')
    UI.volume_refreshing = nil
    State.status = 'No volume id.'
    if on_done then on_done(false) end
    return
  end
  local gen = UI.gen
  local finished = false
  local function finish(ok)
    if finished then return end
    finished = true
    if State.current_vol == row then UI.volume_refreshing = nil end
    if on_done then on_done(ok) end
  end
  ApiClient.get_volume_parts(row.volume_id, 'Loading parts...',
    function(data, err)
      local current = Navigation.gen_current(gen) and State.screen == 'volume'
        and State.current_vol == row
      if current then Navigation.clear_loading('volume') end
      if not data then
        -- refresh failed but rows are already on screen: keep
        -- them quietly; only an empty volume gets the error
        if current and #(row.parts_rows or {}) == 0 then
          State.status = 'Parts failed: ' .. tostring(err)
        end
        State.gc()
        finish(false)
        return
      end
      local fresh, seen = {}, {}
      for _, p in ipairs(ApiParser.as_list(data, { 'parts', 'items', 'data' })) do
        local r = ApiParser.part_row(p, row.series_id, row, true)  -- open volume: part descs kept, freed on leaving
        if r and not seen[r.part_id] then
          seen[r.part_id] = true
          r.num = #fresh + 1
          r.vol_row = row
          fresh[#fresh + 1] = r
        end
      end
      if #fresh == 0 and #(row.parts_rows or {}) > 0 then
        finish(false)  -- empty reply: keep what is shown
        return
      end
      row.parts_rows = fresh
      row.loaded = true
      if #fresh > 0 then
        local avail, expired, unreleased = Series.count_rows(fresh)
        row.avail_count, row.expired_count = avail, expired
        row.unreleased_count = unreleased
        row.counted_parts = #fresh
        row.total_parts = math.max(row.total_parts or 0, #fresh)
        Series.avail_cache_store(row)  -- fresh counts refresh the cache
      end
      row.sub = Series.volume_sub(row)
      if current and #fresh == 0 then
        State.status = 'No parts in the reply for that volume.'
      end
      State.gc()
      finish(true)
    end, { on_supersede = function() finish(false) end })
end

-- Free the one volume's descriptions (its own + its parts').
Volume.strip_volume_desc = function(row)
  if not row then return end
  row.desc, row.desc_tried, row.desc_loading = nil, nil, nil
  for _, r in ipairs(row.parts_rows or {}) do
    r.desc, r.desc_tried = nil, nil
  end
  UI.desc_cache_text, UI.desc_cache_lines = nil, nil
end

-- Free only a volume's PART descriptions; its own description
-- stays prefetched (bounded by Volume.trim_volume_descs) so
-- returning to the volume never shifts rows.
Volume.strip_part_descs = function(row)
  if not row then return end
  for _, r in ipairs(row.parts_rows or {}) do
    r.desc, r.desc_tried = nil, nil
  end
end

-- Open a volume immediately and ALWAYS fresh-check its parts
-- (purchases on the site change availability). Rows already
-- known stay on screen while the refresh runs (skeleton only
-- when there is nothing to show); taps on parts wait for the
-- refresh so a just-bought part is never acted on stale.
-- Background counting yields: the generation bump + cancel
-- supersede it, and the parts request retries past the
-- firmware's busy window instead of erroring.
Volume.open_volume = function(row)
  UI.title_expanded, UI.title_expanded_key = nil, nil
  for _, r in ipairs(State.series_rows) do
    if r ~= row then Volume.strip_part_descs(r) end
  end
  State.current_vol, State.volume_page, State.screen = row, 1, 'volume'
  Volume.trim_volume_descs()
  State.status = nil
  local gen = Navigation.bump_gen()
  ApiClient.cancel_pending()
  UI.volume_refreshing = true
  if #(row.parts_rows or {}) == 0 then Navigation.set_loading('volume') end
  Volume.load_volume_parts(row, function(ok)
    if State.screen == 'volume' and State.current_vol == row then
      Volume.fetch_volume_desc(row, gen)
    end
  end)
end

return Volume
