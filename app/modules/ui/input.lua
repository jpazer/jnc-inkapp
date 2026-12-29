local State = require("modules.state")
local C = State.modules.config.C
local UI = State.UI
local ApiClient = State.modules.ApiClient
local Browse = State.modules.Browse
local Follows = State.modules.Follows
local Config = State.modules.config
local Downloader = State.modules.Downloader
local Navigation = State.modules.Navigation
local Preview = State.modules.Preview
local BrowseScreen = State.modules.BrowseScreen
local HomeScreen = State.modules.HomeScreen
local LoginScreen = State.modules.LoginScreen
local PreviewScreen = State.modules.PreviewScreen
local SearchScreen = State.modules.SearchScreen
local SeriesScreen = State.modules.SeriesScreen
local SettingsScreen = State.modules.SettingsScreen
local VolumeScreen = State.modules.VolumeScreen
local Components = State.modules.Components
local Input = State.modules.Input
local Layout = State.modules.Layout
local Text = State.modules.Text

function Input.refresh() pcall(function() ctx:invalidate() end) end

------------------------------------------------------------------ input

function Input.row_at(items, page, y, kind)
  if y < Layout.list_top() or y >= Layout.list_bottom() then return nil, nil end
  for _, pr in ipairs(Layout.page_rows(items, page, kind)) do
    if y >= pr.y and y < pr.y + pr.h then
      return pr.item, pr.index
    end
  end
  return nil, nil
end

-- Part row tap zones: download icon at the far right, eye icon next to
-- it, row body (including the downloaded check) opens the preview.
-- Locked parts cannot enter the temporary download path.
function Input.part_tap(r, vol, back, x)
  State.menu_part, State.menu_vol, State.menu_back = r, vol, back
  if UI.volume_refreshing and State.screen == 'volume' then
    State.status = 'Still loading parts...'
    return
  end
  if x >= Components.part_icon_x('download') - 31 then
    if UI.loading == 'volume' then
      State.status = 'Still loading parts...'
    else
      Preview.menu_get_epub()
    end
  else
    Preview.start_preview(r, vol, back)
  end
end

-- Immediate page-turn feedback: thicken ONLY the tapped control
-- (‹, ›, «, or » -- no box around the numbers), land the turn,
-- and clear the pressed state after ~1s. On Browse -- the slow
-- screen -- the turn is deferred a beat via ctx:after so the
-- feedback frame paints before the heavier page render.
Input.page_feedback = function(dir, apply, kind)
  local flash = { dir = dir, screen = State.screen,
    kind = kind or (dir < 0 and 'prev' or 'next') }
  UI.flash = flash
  Input.refresh()
  if State.screen == 'browse' and ctx.after then
    UI.page_queue = UI.page_queue or {}
    UI.page_queue[#UI.page_queue + 1] =
      { fn = apply, gen = UI.gen, screen = State.screen }
    if not UI.page_pending then
      UI.page_pending = true
      local function land()
        UI.page_pending = nil
        local queue = UI.page_queue
        UI.page_queue = nil
        for _, q in ipairs(queue or {}) do
          if q.gen == UI.gen and q.screen == State.screen then
            local ok, e = pcall(q.fn)
            if not ok then
              State.reset_operation_flags()
              State.status = 'Error: ' .. Text.short(e, 60)
            end
          end
        end
        Input.refresh()
      end
      local ok = pcall(function() ctx:after(60, land) end)
      if not ok then land() end
    end
  else
    local ok, e = pcall(apply)
    if not ok then
      State.reset_operation_flags()
      State.status = 'Error: ' .. Text.short(e, 60)
    end
  end
  -- pressed state goes away after about a second
  if ctx.after then
    pcall(function()
      ctx:after(C.FLASH_MS, function()
        if UI.flash == flash then
          UI.flash = nil
          Input.refresh()
        end
      end)
    end)
  end
end

-- Pagination tap zones from the drawn layout: fat targets around
-- each glyph, label halves step. « on page 1 is a no-op (it
-- does NOT go back); ‹ on page 1 of a sub-screen goes back.
Input.page_tap = function(x)
  local L = Layout.page_layout()
  if not L then return end
  if x < L.jump_prev_edge then Navigation.page_jump(-1)
  elseif x < L.center_x then Navigation.page_step(-1)
  elseif x < L.jump_next_edge then Navigation.page_step(1)
  else Navigation.page_jump(1) end
end

-- Rail tap: skeleton + bold target immediately, then the jump
-- lands a beat later (or after scanning windows), so a tap
-- never looks ignored while Browse thinks. A jump failure
-- clears the loading/target flags: navigation always works.
Input.rail_tap = function(letter)
  UI.rail_target = letter
  Navigation.set_loading('browse')
  Input.refresh()
  local function apply()
    if State.screen ~= 'browse' then
      UI.rail_target = nil
      if UI.loading == 'browse' then UI.loading = nil end
      return
    end
    local ok, jumped = pcall(Browse.browse_jump, letter)
    if not ok then
      Navigation.clear_loading('browse')
      UI.rail_target = nil
      UI.browse_letter = nil
      State.clear_layout_caches()
      State.status = 'Browse jump failed: ' .. Text.short(jumped, 60)
      State.gc()
    elseif jumped or not UI.browse_loading then
      Navigation.clear_loading('browse')
      UI.rail_target = nil
    end
    -- else: scanning windows; completion clears the skeleton
    -- via browse_scan, and the target stays bold meanwhile.
    -- Clear the bold target once the scan lands:
    if UI.browse_loading and ctx.after then
      local function watch()
        if State.screen == 'browse' and UI.rail_target == letter
            and not UI.browse_loading and not UI.browse_letter then
          UI.rail_target = nil
          Navigation.clear_loading('browse')
          Input.refresh()
        elseif State.screen == 'browse'
            and UI.rail_target == letter then
          pcall(function() ctx:after(300, watch) end)
        end
      end
      pcall(function() ctx:after(300, watch) end)
    end
    Input.refresh()
  end
  if ctx.after then
    local ok = pcall(function() ctx:after(60, apply) end)
    if not ok then apply() end
  else
    apply()
  end
end

Input.rail_tap_fraction = function(frac)
  UI.rail_target_frac = frac
  Navigation.set_loading('browse')
  Input.refresh()
  local function apply()
    if State.screen ~= 'browse' then
      UI.rail_target_frac = nil
      if UI.loading == 'browse' then UI.loading = nil end
      return
    end
    local ok, jumped = pcall(Browse.browse_fraction, frac)
    if not ok then
      Navigation.clear_loading('browse')
      UI.rail_target_frac = nil
      UI.browse_fraction = nil
      State.clear_layout_caches()
      State.status = 'Browse jump failed: ' .. Text.short(jumped, 60)
      State.gc()
    elseif jumped or not UI.browse_loading then
      Navigation.clear_loading('browse')
      UI.rail_target_frac = nil
    elseif ctx.after then
      local function watch()
        if State.screen == 'browse'
            and UI.rail_target_frac == frac
            and not UI.browse_loading
            and UI.browse_fraction == nil then
          UI.rail_target_frac = nil
          Navigation.clear_loading('browse')
          Input.refresh()
        elseif State.screen == 'browse'
            and UI.rail_target_frac == frac then
          pcall(function() ctx:after(300, watch) end)
        end
      end
      pcall(function() ctx:after(300, watch) end)
    end
    Input.refresh()
  end
  if ctx.after then
    local ok = pcall(function() ctx:after(60, apply) end)
    if not ok then apply() end
  else
    apply()
  end
end

function Input.tap(x, y)
  -- popup x closes it, even mid-download (fat target)
  local P = Components.popup_layout()
  if P and P.close and x >= P.close.x and x < P.close.x + P.close.w
      and y >= P.close.y and y < P.close.y + P.close.h then
    State.status = nil
    UI.status_seen = nil
    return
  end
  if (Downloader.epub_job or UI.dl_pending) and not ApiClient.pending and not State.busy then
    -- stale in-progress flag (a download died without cleaning
    -- up): reset it instead of blocking navigation forever
    State.reset_operation_flags()
  end
  if Downloader.epub_job or UI.dl_pending then
    -- the one blocking case: navigating away mid-EPUB could
    -- corrupt the half-written file / lose the completion screen
    State.status = 'EPUB download in progress - wait for it to finish.'
    return
  end
  -- NOTE: a pending load no longer blocks taps. Tab switches,
  -- back, and opening another series supersede it (generation
  -- counter + request cancel); stale replies are ignored.
  if y >= State.BTN_Y then
    if Navigation.is_sub() then
      -- bottom row is pagination alone, screen-centered
      -- (back arrow is top-left in the header)
      Input.page_tap(x)
      return
    end
    -- nav bar, bottom-most on main screens
    local n = #Components.buttons
    if n == 0 then return end
    local best, best_d = nil, nil
    for i, b in ipairs(Components.buttons) do
      if b.x then
        local d = x < b.x and (b.x - x)
          or (x > b.x + b.w and (x - b.x - b.w) or 0)
        if not best_d or d < best_d then best, best_d = i, d end
      end
    end
    if not best then
      best = math.max(1, math.min(n, math.floor(x / (State.W / n)) + 1))
    end
    if Components.buttons[best] then State.status = nil; Components.buttons[best][2]() end
    return
  end
  if y >= State.PAGE_Y and not Navigation.is_sub() then
    Input.page_tap(x)
    return
  end
  -- header back arrow, top-left of the title, fat target
  if Navigation.has_header_back() and x < C.HEAD_BACK_W
      and y < Layout.header_bottom() + 6 then
    State.status = nil
    if State.screen == 'done' then State.screen = UI.done_back or 'volume'
    else Navigation.sub_back() end
    return
  end
  -- Top title bar only: tapping a truncated title expands the
  -- whole title (smaller font); tapping it again collapses.
  -- The back-arrow zone (handled above) and the star/download
  -- zone (right) never toggle; list rows are unchanged.
  if y < Layout.header_bottom() + 6 then
    local htitle, hsub = Layout.current_header()
    local HL = Layout.current_header_layout(htitle, hsub)
    local left_edge = Navigation.has_header_back() and C.HEAD_BACK_W or Config.SIDE
    local right_edge = Layout.header_action() and (State.W - 92) or (State.W - Config.SIDE)
    if (HL.truncated or HL.expanded)
      and x >= left_edge and x < right_edge then
      if HL.expanded then
        UI.title_expanded, UI.title_expanded_key = nil, nil
      else
        UI.title_expanded = true
        UI.title_expanded_key = Layout.header_key(htitle)
      end
      if Layout.invalidate_layout then Layout.invalidate_layout() end
      return
    end
  end
  if State.screen == 'done' then
    local b = Components.done_layout().exit
    if x >= b.x and x < b.x + b.w and y >= b.y and y < b.y + b.h then
      pcall(function() ctx:quit() end)
    end
    return
  end
  -- header action icon (follow star / download), fat target
  local action = Layout.header_action()
  if action and x >= State.W - 92 and y < Layout.header_bottom() + 6 then
    State.status = nil
    if action == 'download' then
      if State.screen == 'preview' then
        Preview.menu_get_epub()
      elseif State.screen == 'volume' and State.current_vol then
        -- Disabled full-book action: a local notice only. Part preview
        -- and download actions are deliberately separate.
        Downloader.download_book(State.current_vol)
      end
    else
      Follows.toggle_follow()
    end
    return
  end
  if State.screen == 'login' then
    LoginScreen.tap(x, y)
  elseif State.screen == 'settings' then
    SettingsScreen.tap(x, y)
  elseif State.screen == 'home' and State.home_mode == 'recent'
    and y >= HomeScreen.recent_strip_y() and y < HomeScreen.recent_strip_y() + C.DAY_STRIP_H then
    HomeScreen.tap_recent(x, y)
  elseif (State.screen == 'series' or State.screen == 'volume') and Layout.current_desc()
    and y >= Layout.header_bottom() and y < Layout.list_top() then
    Layout.open_desc()
  elseif State.screen == 'home' then
    HomeScreen.tap(x, y)
  elseif State.screen == 'search' then
    SearchScreen.tap(x, y)
  elseif State.screen == 'browse'
      and y >= Layout.header_bottom() and y < Layout.list_top() then
    BrowseScreen.tap_sort(x, y)
  elseif State.screen == 'browse' and x >= State.W - 52
      and y >= Layout.list_top() and y < Layout.list_bottom() then
    BrowseScreen.tap_rail(x, y)
  elseif State.screen == 'browse' then
    BrowseScreen.tap(x, y)
  elseif State.screen == 'series' then
    SeriesScreen.tap(x, y)
  elseif State.screen == 'volume' and State.current_vol then
    VolumeScreen.tap(x, y)
  elseif State.screen == 'preview' then
    PreviewScreen.tap(x, y)
  end
end

function Input.on_input(c, ev)
  UI.flash = nil  -- pressed feedback ends at the next input
  local handled = true
  local ok, e = pcall(function()
    if type(ev) ~= 'table' then return end
    if ev.type == 'pointer' then
      local g = ev.gesture
      if ev.phase == 'down' then
        UI.touch_down_y = ev.y
      end
      -- e-reader paging: swipe left = next page, right =
      -- previous; swipe down = previous. Swipe up pages too,
      -- UNLESS it starts in the bottom strip (pagination/nav
      -- zone): that returns to the tab you came from.
      if g == 'swipe_left' then
        if ev.phase == 'up' then Navigation.page_step(1) end
      elseif g == 'swipe_up' then
        if ev.phase == 'up' then
          if UI.touch_down_y and UI.touch_down_y >= State.PAGE_Y
              and Navigation.is_sub() then
            Navigation.swipe_to_tab()
          else
            Navigation.page_step(1)
          end
        end
      elseif g == 'swipe_right' or g == 'swipe_down' then
        if ev.phase == 'up' then Navigation.page_step(-1) end
      elseif ev.phase == 'up' then
        Input.tap(ev.x or 0, ev.y or 0)
      end
      if ev.phase == 'up' then UI.touch_down_y = nil end
    elseif ev.type == 'key' then
      if ev.phase ~= 'up' and ev.phase ~= nil then return end
      local k = ev.key
      if k == 'back' then
        if not Navigation.go_back() then handled = false end
      elseif k == 'right' or k == 'down' then
        Navigation.page_step(1)
      elseif k == 'left' or k == 'up' then
        Navigation.page_step(-1)
      end
    end
  end)
  if not ok then
    if State.reset_operation_flags then State.reset_operation_flags() end
    State.status = 'Error: ' .. Text.short(e, 60)
  end
  Input.refresh()
  return handled
end

return Input
