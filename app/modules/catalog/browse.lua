local State = require("modules.state")
local C = State.modules.config.C
local UI = State.UI
local ApiClient = State.modules.ApiClient
local ApiParser = State.modules.ApiParser
local Browse = State.modules.Browse
local Follows = State.modules.Follows
local Navigation = State.modules.Navigation
local Storage = State.modules.Storage
local Input = State.modules.Input
local Layout = State.modules.Layout

-- Free the Browse catalog + its index/seen/layout caches. Called
-- whenever Browse is left (tab switch, opening a series, search,
-- preview, download): returning to Browse reloads it, which is
-- the trade for not holding ~400 series while reading/downloading.
Browse.free_browse = function()
  local had = #State.browse_items > 0 or UI.browse_loading
  State.browse_items, State.browse_seen = {}, {}
  State.browse_page, State.browse_skip, State.browse_done = 1, 0, false
  State.browse_post_failed = false
  UI.browse_base_page, UI.browse_start_skip = 1, 0
  UI.browse_windows, UI.browse_total_pages = nil, nil
  UI.browse_next_window, UI.browse_prefetching = nil, nil
  UI.browse_all, UI.browse_loading, UI.browse_letter = nil, nil, nil
  UI.browse_wait, UI.browse_fraction = nil, nil
  UI.browse_index, UI.browse_index_n, UI.browse_index_items = nil, nil, nil
  UI.rail_target, UI.rail_target_frac = nil, nil
  State.clear_layout_caches()
  if had then State.gc() end
end

------------------------------------------------------------------ browse all series

-- Browse holds ONE window of C.BROWSE_PAGES pages at a time
-- (v0.4.7: holding the whole ~370-series catalog crashed paging
-- deep). A window is fetched with POST /series {type=NOVEL,
-- sort=AZ|NEWEST} in 50-series requests until it fills 10 pages
-- (overflow trimmed; the next window refetches from the first
-- trimmed item), then the previous window is freed. Reaching the
-- last loaded page prefetches the next window into a buffer;
-- paging past either end fetches that window (earlier windows
-- are refetched from recorded descriptors, never retained).
-- Rail jumps scan window by window, discarding as they go.
-- Pagination shows the current page only; browse_page is the
-- GLOBAL page, the window's first page is UI.browse_base_page.
Browse.browse_local_count = function()
  return Layout.page_count_items(State.browse_items, 'browse_list')
end
Browse.browse_local_page = function()
  local local_page = State.browse_page - (UI.browse_base_page or 1) + 1
  return math.max(1, math.min(Browse.browse_local_count(), local_page))
end
Browse.browse_last_loaded_page = function()
  return (UI.browse_base_page or 1) + Browse.browse_local_count() - 1
end

-- Total pages KNOWN so far (loaded window + recorded/prefetched
-- windows), and whether that total is exact (catalog end seen).
-- Pagination shows current/total-known with a + while more may
-- exist; the total grows as windows load.
Browse.browse_known_total = function()
  if UI.browse_total_pages then
    return UI.browse_total_pages, true
  end
  local known = Browse.browse_last_loaded_page()
  for _, w in ipairs(UI.browse_windows or {}) do
    known = math.max(known, (w.base_page or 1) + (w.pages or 1) - 1)
  end
  local nxt = UI.browse_next_window
  if nxt then
    known = math.max(known,
      (nxt.base_page or 1) + (nxt.pages or 1) - 1)
  end
  if State.browse_done then return Browse.browse_last_loaded_page(), true end
  return known, false
end

-- Record a window descriptor {start_skip, base_page, pages} so
-- paging back / fraction jumps can refetch it. Descriptors are
-- tiny; the windows themselves are never kept.
Browse.browse_record_window = function(win)
  UI.browse_windows = UI.browse_windows or {}
  for i, w in ipairs(UI.browse_windows) do
    if w.start_skip == win.start_skip then
      UI.browse_windows[i] = { start_skip = win.start_skip,
        base_page = win.base_page, pages = win.pages }
      return
    end
  end
  UI.browse_windows[#UI.browse_windows + 1] = {
    start_skip = win.start_skip, base_page = win.base_page,
    pages = win.pages }
  table.sort(UI.browse_windows,
    function(a, b) return a.start_skip < b.start_skip end)
  if win.done then
    UI.browse_total_pages = win.base_page + win.pages - 1
  end
end

-- Fetch one window starting at catalog offset start_skip whose
-- first page is global page base_page. cb(win) with
-- win={items, seen, start_skip, base_page, pages, next_skip,
-- done}, or cb(nil, err). Installs nothing.
function Browse.browse_fetch_window(start_skip, base_page, cb, background, force)
  local rows, positions, seen = {}, {}, {}
  local raw = 0          -- raw catalog items consumed
  local api_done = false
  local sort = UI.browse_sort or 'AZ'
  local function finish()
    -- trim to C.BROWSE_PAGES pages; the next window starts at
    -- the first trimmed item's catalog offset
    local starts = Layout.page_starts(rows, 'browse_list')
    -- next window starts right after the last kept item (the
    -- fetch may have consumed a full 50-item request past it)
    local pages = #starts
    local next_skip = (positions[#rows] or (start_skip - 1)) + 1
    local done = api_done
    if #starts > C.BROWSE_PAGES then
      local cut = starts[C.BROWSE_PAGES + 1]
      next_skip = positions[cut] or (start_skip + raw)
      for i = #rows, cut, -1 do
        seen[rows[i].id] = nil
        rows[i], positions[i] = nil, nil
      end
      pages, done = C.BROWSE_PAGES, false
      if Layout.invalidate_layout then Layout.invalidate_layout() end
    end
    if #rows == 0 then pages = 1 end
    cb({ items = rows, seen = seen, start_skip = start_skip,
      base_page = base_page, pages = pages,
      next_skip = next_skip, done = done })
  end
  local function chunk(tries)
    local skip = start_skip + raw
    local function handle(data, err)
      if not data then
        if ApiClient.offline or ApiClient.is_deferred(err) then
          if #rows > 0 then finish() else cb(nil, err) end
          return
        end
        if not State.browse_post_failed then
          -- SeriesQuery POST rejected: fall back to plain GET
          State.browse_post_failed = true
          chunk(tries)
          return
        end
        cb(nil, err)
        return
      end
      local list = ApiParser.as_list(data, { 'series', 'items', 'data' })
      for j, sr in ipairs(list) do
        local r = Follows.series_row(sr)
        if r and not seen[r.id] then
          seen[r.id] = true
          rows[#rows + 1] = r
          positions[#rows] = skip + j - 1
        end
      end
      local pg = type(data.pagination) == 'table'
        and data.pagination or {}
      if pg.lastPage == true or #list == 0 then api_done = true end
      -- the API pages by limit: a short non-final page still
      -- advances a full limit (positions above stay exact)
      raw = raw + ((not api_done and tonumber(pg.limit))
        or #list)
      if Layout.invalidate_layout then Layout.invalidate_layout() end
      if not api_done and tries > 1
          and Layout.page_count_items(rows, 'browse_list')
            < C.BROWSE_PAGES then
        chunk(tries - 1)
      else
        finish()
      end
    end
    local superseded = function()
      if UI.browse_loading then UI.browse_loading = nil end
      UI.browse_prefetching = nil
    end
    if State.browse_post_failed then
      ApiClient.list_series(50, skip, 'Loading series...',
        handle, { on_supersede = superseded,
          background = background, force_network = force })
    else
      ApiClient.query_series(50, skip,
        { type = 'NOVEL', sort = sort }, 'Loading series...', handle,
        { on_supersede = superseded, background = background, force_network = force })
    end
  end
  chunk(40)
end

-- Install a fetched window as the loaded one, landing on local
-- page `local_page` ('last' for its final page). The replaced
-- window is freed (only its descriptor survives).
Browse.browse_install = function(win, local_page)
  State.browse_items, State.browse_seen = win.items, win.seen
  State.browse_skip, State.browse_done = win.next_skip, win.done
  UI.browse_start_skip, UI.browse_base_page =
    win.start_skip, win.base_page
  UI.browse_next_window, UI.browse_prefetching = nil, nil
  UI.browse_index, UI.browse_index_n = nil, nil
  Browse.browse_record_window(win)
  local lp = local_page == 'last' and win.pages
    or math.max(1, math.min(win.pages, local_page or 1))
  State.browse_page = win.base_page + lp - 1
  if Layout.invalidate_layout then Layout.invalidate_layout() end
  State.gc()
end

-- Prefetch the next window once the user reaches the last
-- loaded page, so paging past the end is instant. The buffer
-- is one window of bare rows; it is dropped on any jump, sort
-- change, or leaving Browse.
Browse.browse_maybe_prefetch = function()
  if State.screen ~= 'browse' or State.browse_done or UI.browse_loading
      or UI.browse_prefetching or UI.browse_next_window
      or #State.browse_items == 0 then
    return
  end
  if Browse.browse_local_page() < Browse.browse_local_count() then return end
  UI.browse_prefetching = true
  local from_skip, sort = State.browse_skip, UI.browse_sort
  Browse.browse_fetch_window(State.browse_skip, Browse.browse_last_loaded_page() + 1,
    function(win)
      UI.browse_prefetching = nil
      if win and State.screen == 'browse' and State.browse_skip == from_skip
          and UI.browse_sort == sort then
        UI.browse_next_window = win
        Browse.browse_record_window(win)
      end
    end, true)  -- background: yields to any navigation
end

-- Fetch + install a window, landing per `land` (local page
-- number, 'last', or a letter to land on). cb(ok) after.
function Browse.browse_go_window(start_skip, base_page, land, cb, force)
  UI.browse_loading = true
  local gen = UI.gen
  Browse.browse_fetch_window(start_skip, base_page, function(win, err)
    UI.browse_loading = nil
    UI.browse_wait = nil
    if not Navigation.gen_current(gen) or State.screen ~= 'browse' then
      if cb then cb(false) end
      return
    end
    if not win then
      State.status = 'Browse failed: ' .. tostring(err)
      Navigation.clear_loading('browse')
      UI.rail_target, UI.rail_target_frac = nil, nil
      UI.browse_letter, UI.browse_fraction = nil, nil
      Input.refresh()
      if cb then cb(false) end
      return
    end
    local lp = land
    if type(land) == 'string' and #land == 1 then
      lp = Browse.browse_letter_page(win.items, land) or win.pages
    end
    Browse.browse_install(win, lp)
    Navigation.clear_loading('browse')
    Input.refresh()
    Browse.browse_maybe_prefetch()
    if cb then cb(true) end
  end, false, force)
end

function Browse.open_browse(force)
  local gen = Navigation.bump_gen()
  State.screen = 'browse'
  State.status = nil
  if #State.browse_items == 0 then Navigation.set_loading('browse') end
  Follows.ensure_follows(function()
    if not Navigation.gen_current(gen) then return end  -- switched away
    if #State.browse_items > 0 then
      Navigation.clear_loading('browse')
      Browse.browse_maybe_prefetch()
      Input.refresh()
    elseif not UI.browse_loading then
      Browse.browse_go_window(0, 1, 1, nil, force)
    end
  end)
end

-- Sort toggle: A-Z / Newest, persisted. Switching frees the
-- window and reloads from the start in the new order.
Browse.set_browse_sort = function(sort)
  if sort ~= 'AZ' and sort ~= 'NEWEST' then return end
  if UI.browse_sort == sort and #State.browse_items > 0 then return end
  UI.browse_sort = sort
  Storage.save_config()
  ApiClient.cancel_pending()
  Browse.free_browse()
  Browse.open_browse()
end

Browse.browse_initial = function(title)
  local c = tostring(title or ''):match('[%a%d]')
  return c and c:upper() or '#'
end

-- first item index per initial letter in the LOADED window
Browse.browse_letter_index = function()
  if UI.browse_index and UI.browse_index_n == #State.browse_items
    and UI.browse_index_items == State.browse_items then
    return UI.browse_index
  end
  local idx = {}
  for i, r in ipairs(State.browse_items) do
    local c = Browse.browse_initial(r.title)
    if c ~= '#' and not idx[c] then idx[c] = i end
  end
  UI.browse_index, UI.browse_index_n = idx, #State.browse_items
  UI.browse_index_items = State.browse_items
  return idx
end

-- local page holding the first item at/after `letter` in items,
-- or nil when the letter starts past these items
Browse.browse_letter_page = function(items, letter)
  local target = nil
  for i, r in ipairs(items) do
    if Browse.browse_initial(r.title) >= letter then
      target = i
      break
    end
  end
  if not target then return nil end
  local starts = Layout.page_starts(items, 'browse_list')
  for p = #starts, 1, -1 do
    if starts[p] <= target then return p end
  end
  return 1
end

-- Scan windows (discarding each) until `accept(win)` is true or
-- the catalog ends; the accepted/final window stays installed.
-- Starts at (start_skip, base_page); land is per browse_go_window.
function Browse.browse_scan(start_skip, base_page, accept, land, cb)
  UI.browse_loading = true
  local gen = UI.gen
  Browse.browse_fetch_window(start_skip, base_page, function(win, err)
    UI.browse_loading = nil
    if not Navigation.gen_current(gen) or State.screen ~= 'browse' then
      UI.browse_letter, UI.browse_fraction = nil, nil
      if cb then cb(false) end
      return
    end
    if not win then
      State.status = 'Browse failed: ' .. tostring(err)
      Navigation.clear_loading('browse')
      UI.rail_target, UI.rail_target_frac = nil, nil
      UI.browse_letter, UI.browse_fraction = nil, nil
      Input.refresh()
      if cb then cb(false) end
      return
    end
    Browse.browse_record_window(win)
    if accept(win) or win.done then
      local lp = land
      if type(land) == 'string' and #land == 1 then
        lp = Browse.browse_letter_page(win.items, land) or win.pages
      elseif land == 'scan_end' then
        lp = win.pages
      end
      Browse.browse_install(win, lp)
      Navigation.clear_loading('browse')
      Input.refresh()
      Browse.browse_maybe_prefetch()
      if cb then cb(true) end
    else
      -- discard this window and scan the next
      Browse.browse_scan(win.next_skip, win.base_page + win.pages,
        accept, land, cb)
    end
  end)
end

-- A-Z rail jump. Lands in the loaded window when the letter is
-- there; otherwise scans forward (or from the start, when the
-- letter is before the window) window by window. Returns true
-- when landed by return time, false while scanning.
Browse.browse_jump = function(letter)
  if #State.browse_items > 0 then
    local first = Browse.browse_initial(State.browse_items[1].title)
    local lp = Browse.browse_letter_page(State.browse_items, letter)
    if lp and first <= letter then
      State.browse_page = (UI.browse_base_page or 1) + lp - 1
      Browse.browse_maybe_prefetch()
      return true
    end
    if not lp and State.browse_done and first <= letter then
      State.browse_page = Browse.browse_last_loaded_page()
      return true
    end
  end
  UI.browse_letter = letter
  Navigation.set_loading('browse')
  local start_skip, base_page = 0, 1
  if #State.browse_items > 0
      and Browse.browse_initial(State.browse_items[1].title) <= letter
      and not State.browse_done then
    start_skip = State.browse_skip
    base_page = Browse.browse_last_loaded_page() + 1
  end
  local landed = false
  Browse.browse_scan(start_skip, base_page, function(win)
    return Browse.browse_letter_page(win.items, letter) ~= nil
  end, letter, function(ok)
    UI.browse_letter = nil
    landed = ok
  end)
  return landed
end

-- Newest rail fraction jump: 0 = start (+), 1 = end (-), dots
-- at 1/25 steps between. Total pages are learned by
-- scanning to the end once (descriptors recorded); after that
-- the target window is fetched directly.
Browse.browse_fraction = function(frac)
  frac = math.max(0, math.min(1, frac or 0))
  if frac == 0 then
    if (UI.browse_start_skip or 0) == 0 and #State.browse_items > 0 then
      State.browse_page = 1
      return true
    end
    UI.browse_fraction = frac
    Navigation.set_loading('browse')
    local landed = false
    Browse.browse_go_window(0, 1, 1, function(ok)
      UI.browse_fraction = nil
      landed = ok
    end)
    return landed
  end
  local function go_target()
    local total = UI.browse_total_pages or 1
    local target_page = math.floor((total - 1) * frac) + 1
    if frac == 1 then target_page = total end
    -- descriptor holding the target page (nearest at/below)
    local desc = nil
    for _, w in ipairs(UI.browse_windows or {}) do
      if w.base_page <= target_page then desc = w end
    end
    if not desc then desc = { start_skip = 0, base_page = 1,
      pages = C.BROWSE_PAGES } end
    local lp = math.max(1, target_page - desc.base_page + 1)
    if desc.start_skip == (UI.browse_start_skip or 0)
        and #State.browse_items > 0 then
      State.browse_page = desc.base_page
        + math.min(lp, Browse.browse_local_count()) - 1
      Browse.browse_maybe_prefetch()
      return true
    end
    UI.browse_fraction = frac
    Navigation.set_loading('browse')
    local landed = false
    Browse.browse_go_window(desc.start_skip, desc.base_page, lp,
      function(ok)
        UI.browse_fraction = nil
        landed = ok
      end)
    return landed
  end
  if UI.browse_total_pages then return go_target() end
  -- learn the catalog size: scan to the end, recording window
  -- descriptors, then jump to the fraction
  UI.browse_fraction = frac
  Navigation.set_loading('browse')
  local start_skip, base_page = 0, 1
  if #State.browse_items > 0 and not State.browse_done then
    start_skip = State.browse_skip
    base_page = Browse.browse_last_loaded_page() + 1
  end
  local landed = false
  Browse.browse_scan(start_skip, base_page, function() return false end,
    'scan_end', function(ok)
      if ok then landed = go_target() end
      UI.browse_fraction = nil
    end)
  return landed
end

function Browse.browse_next()
  if Browse.browse_local_page() < Browse.browse_local_count() then
    State.browse_page = State.browse_page + 1
    Browse.browse_maybe_prefetch()  -- reaching last page fetches next
  elseif not State.browse_done then
    if UI.browse_next_window then
      Browse.browse_install(UI.browse_next_window, 1)
      Browse.browse_maybe_prefetch()
    elseif UI.browse_prefetching or UI.browse_loading then
      UI.browse_wait = true  -- popup until the window lands
      Input.refresh()
      local function check()
        if State.screen ~= 'browse' then UI.browse_wait = nil; return end
        if UI.browse_next_window then
          UI.browse_wait = nil
          Browse.browse_install(UI.browse_next_window, 1)
          Input.refresh()
          Browse.browse_maybe_prefetch()
        elseif UI.browse_prefetching or UI.browse_loading then
          if ctx.after then
            pcall(function() ctx:after(250, check) end)
          end
        else
          UI.browse_wait = nil
          Browse.browse_next()
        end
      end
      check()
    else
      UI.browse_wait = true
      Input.refresh()
      Browse.browse_go_window(State.browse_skip,
        Browse.browse_last_loaded_page() + 1, 1)
    end
  end
end

function Browse.browse_prev()
  if Browse.browse_local_page() > 1 then
    State.browse_page = State.browse_page - 1
  elseif (UI.browse_base_page or 1) > 1 then
    -- paging back past the window: refetch the earlier window
    -- (descriptor if recorded, else estimate one window back)
    local desc = nil
    for _, w in ipairs(UI.browse_windows or {}) do
      if w.base_page < (UI.browse_base_page or 1) then desc = w end
    end
    local start_skip = desc and desc.start_skip
      or math.max(0, (UI.browse_start_skip or 0) - #State.browse_items)
    local base_page = desc and desc.base_page
      or math.max(1, (UI.browse_base_page or 1) - C.BROWSE_PAGES)
    UI.browse_wait = true
    Navigation.set_loading('browse')
    Input.refresh()
    Browse.browse_go_window(start_skip, base_page, 'last')
  end
end

-- compat: fetch + install the next window (rail-tap fallback)
function Browse.load_browse_more(on_done)
  if State.browse_done then if on_done then on_done() end; return end
  if UI.browse_loading then if on_done then on_done() end; return end
  Browse.browse_go_window(State.browse_skip, Browse.browse_last_loaded_page() + 1, 1,
    function() if on_done then on_done() end end)
end

return Browse
