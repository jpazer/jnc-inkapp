local State = require("modules.state")
local UI = State.UI
local ApiClient = State.modules.ApiClient
local Browse = State.modules.Browse
local Recent = State.modules.Recent
local Search = State.modules.Search
local Series = State.modules.Series
local Volume = State.modules.Volume
local Downloader = State.modules.Downloader
local Navigation = State.modules.Navigation
local Input = State.modules.Input
local Layout = State.modules.Layout

-- Every navigation that starts (or abandons) a load bumps the
-- generation. Loaders capture it and their callbacks touch the
-- screen only if it is still current, so switching tabs mid-load
-- supersedes the in-flight request instead of being blocked by it.
Navigation.bump_gen = function()
  UI.gen = (UI.gen or 0) + 1
  UI.flash = nil
  UI.title_expanded, UI.title_expanded_key = nil, nil
  return UI.gen
end
Navigation.gen_current = function(gen) return gen == UI.gen end

-- Immediately replace the current list with a skeleton loading screen:
-- switching tabs must never leave the previous tab's rows on screen
-- while the new data loads.
Navigation.set_loading = function(scr)
  UI.loading = scr
  State.status = nil
  Input.refresh()
end

Navigation.clear_loading = function(scr)
  if UI.loading == scr then UI.loading = nil end
end

function Navigation.back_home()
  State.screen = 'home'
  if State.follows_stale then
    State.follows_stale = false
    Recent.load_home()
  end
end

-- Sub-screens (series/volume/preview/description) carry their
-- pagination in the bottom row (back arrow is top-left in the
-- header now), so their content runs down to the bottom row.
-- Main tabs keep pagination in its strip above the nav bar.
Navigation.is_sub = function()
  return State.screen == 'series' or State.screen == 'volume'
    or State.screen == 'preview' or State.screen == 'desc'
end
-- header back arrow: sub-screens plus the completion screen
Navigation.has_header_back = function()
  return Navigation.is_sub() or State.screen == 'done'
end
Navigation.page_strip_y = function()
  return Navigation.is_sub() and State.BTN_Y or State.PAGE_Y
end

-- Back from a sub-screen, exactly like the back arrow. Abandons
-- any in-flight load for the screen being left (generation bump +
-- cancel), except description, which sits over its origin screen
-- while that screen may still be loading behind it.
Navigation.sub_back = function()
  local from = State.screen
  if from == 'desc' then
    State.screen = State.desc_back
    State.desc_pages, State.desc_page = {}, 1  -- free the description pages
    return true
  end
  if not Navigation.is_sub() then return false end
  Navigation.bump_gen()
  ApiClient.cancel_pending()
  if UI.loading == from then UI.loading = nil end
  State.status = nil
  if from == 'preview' then
    State.preview_pages, State.preview_page = {}, 1
    UI.preview_desc = {}
    State.screen = State.menu_back
  elseif from == 'volume' then
    UI.volume_refreshing = nil
    Volume.strip_part_descs(State.current_vol)  -- volume desc stays prefetched
    State.screen = 'series'
  elseif from == 'series' then
    -- leaving the series frees its rows/descriptions; reopening
    -- refetches. Search/Home rows released by a preview/download
    -- reload on the way back.
    State.series_rows, State.series_page = {}, 1
    State.series_desc, State.series_creator = nil, nil
    UI.series_desc_tried, UI.series_desc_loading = nil, nil
    UI.desc_prefetching, UI.series_bg_again = nil, nil
    State.current_vol, State.menu_part, State.menu_vol = nil, nil, nil
    State.preview_pages, State.desc_pages = {}, {}
    State.clear_layout_caches()
    if State.series_back == 'home' then Navigation.back_home()
    elseif State.series_back == 'browse' then Browse.open_browse()  -- reloads
    elseif State.series_back == 'search' and #State.search_items == 0
      and UI.search_term then
      Search.do_search(UI.search_term)
    else State.screen = State.series_back end
    State.gc()
  end
  if State.screen == 'series' and State.series_id_current then
    -- description/counts/prefetch interrupted by a volume or
    -- preview visit resume here
    local gen, sid = UI.gen, State.series_id_current
    Series.fetch_series_desc(gen, sid, function()
      Series.series_background(gen, sid)
    end)
  end
  return true
end
Navigation.page_step_apply = function(delta)
  if State.screen == 'home' then
    State.home_page = math.max(1, math.min(
      Layout.page_count_items(State.home_items, 'series_list'), State.home_page + delta))
  elseif State.screen == 'search' then
    State.search_page = math.max(1, math.min(
      Layout.page_count_items(State.search_items, 'series_list'), State.search_page + delta))
  elseif State.screen == 'browse' then
    if delta > 0 then Browse.browse_next() else Browse.browse_prev() end
  elseif State.screen == 'desc' then
    State.desc_page = math.max(1, math.min(#State.desc_pages, State.desc_page + delta))
  elseif State.screen == 'series' then
    State.series_page = math.max(1, math.min(
      Layout.page_count_items(State.series_rows, 'series_rows'), State.series_page + delta))
    -- count the newly visible volumes (visible-page-first)
    if State.series_id_current then
      Series.series_background(UI.gen, State.series_id_current)
    end
  elseif State.screen == 'volume' and State.current_vol then
    State.volume_page = math.max(1, math.min(
      Layout.page_count_items(State.current_vol.parts_rows or {}, 'parts'),
      State.volume_page + delta))
  elseif State.screen == 'preview' then
    State.preview_page = math.max(1, math.min(#State.preview_pages, State.preview_page + delta))
  end
end

-- ‹ / swipe-right / side-button back on page 1 of a sub-screen
-- navigates back exactly like the back arrow. On main tabs (no
-- back target) it is a no-op. « is jump-to-start only: on page 1
-- it does nothing and never goes back.
Navigation.page_step = function(delta)
  local page, count = Layout.page_info()
  if not page then return end
  if State.screen == 'home' and State.home_mode == 'recent' then
    if UI.loading == 'home' then return end
    local cur = UI.recent_offset or Recent.recent_default_offset()
    if delta < 0 and page <= 1 then
      -- first page: roll to the previous day (explicit step,
      -- never the fresh-open empty-day fallback)
      UI.recent_land_last = true
      Recent.load_recent(cur - 1)
      return
    end
    if delta > 0 and count and page >= count then
      if cur < 0 then Recent.load_recent(cur + 1) end  -- next day
      return  -- today is the last day there is
    end
  end
  if delta < 0 and page <= 1 then
    if Navigation.is_sub() then Navigation.sub_back() end
    return
  end
  if delta > 0 and count and page >= count
    and State.screen ~= 'browse' then
    return  -- already at the end (Browse may fetch more)
  end
  Input.page_feedback(delta, function() Navigation.page_step_apply(delta) end,
    delta < 0 and 'prev' or 'next')
end

Navigation.page_jump = function(dir)
  local page, count = Layout.page_info()
  if not page or not count then return end
  local target = dir < 0 and 1 or count
  if target == page then return end  -- « on page 1: no-op, no back
  Input.page_feedback(dir, function()
    if State.screen == 'home' then State.home_page = target
    elseif State.screen == 'search' then State.search_page = target
    elseif State.screen == 'browse' then
      if dir < 0 and (UI.browse_base_page or 1) > 1 then
        Navigation.set_loading('browse')
        Browse.browse_go_window(0, 1, 1)
      else
        State.browse_page = target
        Browse.browse_maybe_prefetch()
      end
    elseif State.screen == 'desc' then State.desc_page = target
    elseif State.screen == 'series' then
      State.series_page = target
      if State.series_id_current then
        Series.series_background(UI.gen, State.series_id_current)
      end
    elseif State.screen == 'volume' then State.volume_page = target
    elseif State.screen == 'preview' then State.preview_page = target end
  end, dir < 0 and 'jump_prev' or 'jump_next')
end

function Navigation.go_back()
  if Navigation.is_sub() then return Navigation.sub_back() end
  if State.screen == 'done' then State.screen = UI.done_back or 'volume'
  elseif State.screen == 'search' or State.screen == 'browse'
    or State.screen == 'settings' then
    Navigation.bump_gen()
    ApiClient.cancel_pending()
    Browse.free_browse()
    UI.loading = nil
    if State.token then Navigation.back_home() else State.screen = 'login' end
  else
    return false
  end
  return true
end

-- Rail is tap-only (v0.4.4): touch-drag on the rail broke the
-- app and was too slow, so there is no move-event handling
-- at all -- a tap on the rail jumps (see tap), and paging
-- swipes work exactly as elsewhere.

-- Swipe up from the bottom strip returns to the tab the
-- sub-screen was opened from, however deep (preview -> volume
-- -> series -> tab), reusing the back-arrow path each step.
Navigation.swipe_to_tab = function()
  if Downloader.epub_job or UI.dl_pending then
    State.status = 'EPUB download in progress - wait for it to finish.'
    return
  end
  if State.screen == 'done' then State.screen = UI.done_back or 'volume' end
  local guard = 0
  while Navigation.is_sub() and guard < 6 do
    if not Navigation.sub_back() then break end
    guard = guard + 1
  end
end

return Navigation
