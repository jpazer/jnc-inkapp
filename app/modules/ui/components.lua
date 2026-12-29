local State = require("modules.state")
local C = State.modules.config.C
local UI = State.UI
local ApiClient = State.modules.ApiClient
local Browse = State.modules.Browse
local Follows = State.modules.Follows
local Recent = State.modules.Recent
local Search = State.modules.Search
local Config = State.modules.config
local Downloader = State.modules.Downloader
local Navigation = State.modules.Navigation
local BrowseScreen = State.modules.BrowseScreen
local HomeScreen = State.modules.HomeScreen
local LoginScreen = State.modules.LoginScreen
local PreviewScreen = State.modules.PreviewScreen
local SearchScreen = State.modules.SearchScreen
local SeriesScreen = State.modules.SeriesScreen
local SettingsScreen = State.modules.SettingsScreen
local VolumeScreen = State.modules.VolumeScreen
local Storage = State.modules.Storage
local Components = State.modules.Components
local Input = State.modules.Input
local Layout = State.modules.Layout
local Text = State.modules.Text

Components.status_is_error = function(text)
  local t = tostring(text or ''):lower()
  for _, pat in ipairs({ 'failed', 'error', 'not available',
      'no token', 'may not be writable', 'nothing was saved',
      'login expired', 'cloudflare blocked', 'could not',
      'unexpected reply', 'network was occupied',
      'no series id', 'no volume id', 'nothing to download',
      'preview unavailable' }) do
    if t:find(pat, 1, true) then return true end
  end
  return false
end
Components.status_ms = function(text)
  return Components.status_is_error(text) and C.STATUS_MS or C.NOTICE_MS
end

Components.status_watch = function()
  -- The disabled full-book action is explicitly dismissible using the
  -- existing popup close button, rather than timed away.
  if State.status and State.status == Downloader.BOOK_DOWNLOAD_NOTICE then
    UI.status_seen = nil
    return
  end
  if not State.status or State.status == '' or State.busy or ApiClient.pending or Downloader.epub_job
    or UI.dl_pending then
    UI.status_seen = nil
    return
  end
  if UI.status_seen == State.status then return end
  UI.status_seen = State.status
  local seen = State.status
  pcall(function()
    ctx:after(Components.status_ms(seen), function()
      if State.status == seen and not State.busy and not ApiClient.pending and not Downloader.epub_job
        and not UI.dl_pending then
        State.status = nil
        UI.status_seen = nil
        Input.refresh()
      end
    end)
  end)
end

-- No inline status band any more: busy/loading/status all go
-- to the popup, so content always fills to the pagination.

-- Popup geometry, shared by drawing and the x tap target.
-- CENTERED on the screen, overlaying the content. Busy/loading
-- takes the box while work runs (no x; it hides when done);
-- otherwise status (error/notice) shows with its x.
-- Browse exception: once the first pages of the catalog are in,
-- the "Loading series..." popup hides while the rest loads in
-- the background; it comes back only when the user jumps to a
-- letter/page that has not loaded yet (UI.browse_letter /
-- UI.browse_wait), and hides again when that lands.
Components.popup_layout = function()
  local text = (State.busy and State.busy ~= '') and State.busy or State.status
  if not text or text == '' then return nil end
  local is_busy = type(State.busy) == 'string' and State.busy ~= ''
  if is_busy and State.screen == 'browse' and State.busy == 'Loading series...'
      and #State.browse_items > 0 and not UI.browse_letter
      and not UI.browse_wait and not UI.browse_fraction
      and Browse.browse_local_count() >= 3 then
    return nil  -- first pages in: background load stays quiet
  end
  local pad, close_w = C.POPUP_PAD, is_busy and 0 or 52
  local w = State.W - 2 * Config.SIDE
  local lines = {}
  Text.wrap_into(lines, text, 'small', w - pad * 2 - close_w)
  while #lines > 5 do table.remove(lines) end
  local lh = Text.line_height('small') + 2
  local h = pad * 2 + #lines * lh - 2
  local y = math.floor((State.H - h) / 2)
  return {
    x = Config.SIDE, y = y, w = w, h = h, pad = pad,
    lines = lines, lh = lh, busy = is_busy or nil,
    text = text,
    close = not is_busy and {
      x = Config.SIDE + w - close_w, y = y,
      w = close_w, h = 56 } or nil,
  }
end

Components.draw_popup = function(gg)
  local P = Components.popup_layout()
  if not P then return end
  gg:rect(P.x, P.y, P.w, P.h, { fill = true, color = 0 })
  gg:rect(P.x, P.y, P.w, P.h, { line_width = C.HEAD_LW })
  local y = P.y + P.pad
  for _, l in ipairs(P.lines) do
    gg:text(P.x + P.pad, y, l, { font = Text.font('small') })
    y = y + P.lh
  end
  if P.close then  -- busy/loading popup has no x
    local cx = P.close.x + math.floor(P.close.w / 2)
    local cy = P.y + P.pad + math.floor(Text.line_height('small') / 2)
    local lw = { line_width = C.ICON_LW }
    gg:line(cx - 9, cy - 9, cx + 9, cy + 9, lw)
    gg:line(cx + 9, cy - 9, cx - 9, cy + 9, lw)
  end
end
function Components.draw_body(gg, text)
  local y = Layout.header_bottom() + 30
  local bottom = Layout.list_bottom()
  for para in (tostring(text or '') .. '\n\n'):gmatch('(.-)\n\n') do
    local lines = {}
    Text.wrap_into(lines, para:gsub('%s+', ' '), 'medium', State.W - 2 * Config.SIDE)
    for _, l in ipairs(lines) do
      if y + Text.line_height('medium') > bottom then return end
      gg:text(Config.SIDE, y, l, { font = Text.font('medium') })
      y = y + Text.line_height('medium') + 6
    end
    y = y + 14
  end
end

-- Completion screen: each segment on its own spaced line(s),
-- then a centered Exit app button below the text (leaving to
-- open the book is the useful action here). Back arrow is
-- top-left in the header like everywhere else; no bottom bar.
-- One layout function feeds drawing and tap hit-testing.
Components.done_layout = function()
  local y = Layout.header_bottom() + 56
  local lines = {}
  for seg in (tostring(State.done_msg or '') .. '\n'):gmatch('(.-)\n') do
    if seg ~= '' then
      local wrapped = {}
      Text.wrap_into(wrapped, seg, 'medium', State.W - 2 * Config.SIDE)
      for _, l in ipairs(wrapped) do
        lines[#lines + 1] = { text = l, x = Config.SIDE, y = y }
        y = y + Text.line_height('medium') + 8
      end
      y = y + 30  -- clear space between segments
    end
  end
  local bw, bh = 220, 64
  return {
    lines = lines,
    exit = { x = math.floor((State.W - bw) / 2), y = y + 6, w = bw, h = bh },
  }
end

Components.draw_done = function(gg)
  local L = Components.done_layout()
  for _, l in ipairs(L.lines) do
    gg:text(l.x, l.y, l.text, { font = Text.font('medium') })
  end
  local b = L.exit
  gg:rect(b.x, b.y, b.w, b.h, { line_width = C.RULE_LW })
  local tw = Text.measure('medium', 'Exit app')
  gg:text(b.x + math.floor((b.w - tw) / 2),
    b.y + math.floor((b.h - Text.line_height('medium')) / 2), 'Exit app',
    { font = Text.font('medium') })
end
-- small filled star marking a followed series
function Components.star_points(cx, cy, outer)
  local pts = {}
  for i = 0, 9 do
    local r = (i % 2 == 0) and outer or outer * 0.42
    local a = -math.pi / 2 + i * math.pi / 5
    pts[#pts + 1] = math.floor(cx + r * math.cos(a) + 0.5)
    pts[#pts + 1] = math.floor(cy + r * math.sin(a) + 0.5)
  end
  return pts
end

function Components.draw_star(gg, cx, cy)
  gg:polygon(Components.star_points(cx, cy, 11), { fill = true })
end

-- Part-row icon columns at the right edge (tap targets ~44px wide):
-- downloaded check, preview eye, download. Icons center vertically in
-- the dynamic row height.
C.PART_ICON_DX = { check = 152, eye = 92, download = 30 }
Components.part_icon_x = function(name)
  return State.W - Config.SIDE - C.PART_ICON_DX[name]
end

Components.draw_eye = function(gg, cx, cy, locked)
  -- rounder almond (curved lids, not a diamond) + ring pupil, so its
  -- visual weight matches the download icon instead of reading darker
  local lw = { line_width = C.ICON_LW }
  local upper = { -17, 0, -12, -6, -5, -10, 5, -10, 12, -6, 17, 0 }
  local lower = { 17, 0, 12, 6, 5, 10, -5, 10, -12, 6, -17, 0 }
  for _, pts in ipairs({ upper, lower }) do
    for i = 1, #pts - 2, 2 do
      gg:line(cx + pts[i], cy + pts[i + 1],
        cx + pts[i + 2], cy + pts[i + 3], lw)
    end
  end
  if locked then
    gg:line(cx - 14, cy + 12, cx + 14, cy - 12, lw)
  else
    gg:circle(cx, cy, 5, lw)  -- ring pupil, not filled
  end
end

Components.draw_progress = function(gg, cx, cy, frac)
  gg:circle(cx, cy, 14, { line_width = 2 })
  local steps = math.max(1, math.floor(24 * math.min(1, frac or 0)))
  local px, py = cx, cy - 14
  for i = 1, steps do
    local a = -math.pi / 2 + (i / 24) * 2 * math.pi
    local x = math.floor(cx + 14 * math.cos(a) + 0.5)
    local y = math.floor(cy + 14 * math.sin(a) + 0.5)
    gg:line(px, py, x, y, { line_width = C.ICON_LW })
    px, py = x, y
  end
end

Components.draw_check = function(gg, cx, cy)
  local lw = { line_width = C.ICON_LW }
  gg:line(cx - 11, cy, cx - 3, cy + 8, lw)
  gg:line(cx - 3, cy + 8, cx + 12, cy - 9, lw)
end

Components.draw_download_small = function(gg, cx, cy)
  local lw = { line_width = C.ICON_LW }
  gg:line(cx, cy - 14, cx, cy + 5, lw)
  gg:line(cx, cy + 5, cx - 8, cy - 3, lw)
  gg:line(cx, cy + 5, cx + 8, cy - 3, lw)
  gg:line(cx - 14, cy + 2, cx - 14, cy + 14, lw)
  gg:line(cx - 14, cy + 14, cx + 14, cy + 14, lw)
  gg:line(cx + 14, cy + 14, cx + 14, cy + 2, lw)
end

-- Row kinds drive rendering + right-edge reserve width:
--   series_list: title/sub + followed star
--   series_rows: volumes (downloaded check) or parts (icons)
--   parts:       part rows with check/eye/download icons
function Components.draw_rows(gg, items, page, kind)
  if UI.loading == State.screen then
    -- skeleton bars with divider lines like real rows; the only
    -- "Loading..." text is the bottom status/busy line
    local y = Layout.list_top()
    local div_end = State.screen == 'browse' and (State.W - Config.SIDE - 44)
      or (State.W - Config.SIDE)
    while y + 72 <= Layout.list_bottom() do
      gg:rect(Config.SIDE, y + C.ROW_PAD,
        math.floor((State.W - 2 * Config.SIDE) * 0.72), 16,
        { line_width = 1, color = C.SKELETON_COLOR })
      gg:rect(Config.SIDE, y + C.ROW_PAD + 26,
        math.floor((State.W - 2 * Config.SIDE) * 0.45), 12,
        { line_width = 1, color = C.SKELETON_COLOR })
      gg:line(Config.SIDE, y + 72, div_end, y + 72,
        { line_width = C.RULE_LW })
      y = y + 72
    end
    return
  end
  for _, pr in ipairs(Layout.page_rows(items, page, kind)) do
    local r, y = pr.item, pr.y
    local m = Layout.row_metrics(kind, r)
    local ty = y + C.ROW_PAD
    for _, l in ipairs(m.tlines) do
      gg:text(Config.SIDE, ty, l, { font = Text.font('medium') })
      ty = ty + Text.line_height('medium') + 2
    end
    if m.sub and m.sub ~= '' then
      gg:text(Config.SIDE, ty - 2 + 6, Text.fit(m.sub, 'small', m.text_w),
        { font = Text.font('small') })
    end
    local cy = y + math.floor(pr.h / 2)
    if kind == 'series_list' or kind == 'browse_list' then
      if Follows.row_followed(r) then
        Components.draw_star(gg, State.W - Config.SIDE - (kind == 'browse_list' and 60 or 16), cy)
      end
    elseif kind == 'parts' or r.kind == 'part' then
      if Storage.part_downloaded(r) then
        Components.draw_check(gg, Components.part_icon_x('check'), cy)
      end
      Components.draw_eye(gg, Components.part_icon_x('eye'), cy, r.locked)
      -- no ring on part rows: it belongs to a volume download
      -- only (header icon); a part download shows the popup
      Components.draw_download_small(gg, Components.part_icon_x('download'), cy)
    elseif r.kind == 'vol' and Storage.volume_downloaded(r) then
      Components.draw_check(gg, State.W - Config.SIDE - 20, cy)
    end
    -- end divider kept (user likes it), thin; on Browse it stops
    -- short of the A-Z rail instead of running underneath it
    gg:line(Config.SIDE, y + pr.h,
      kind == 'browse_list' and (State.W - Config.SIDE - 44) or (State.W - Config.SIDE),
      y + pr.h, { line_width = C.RULE_LW })
  end
  if #items == 0 and not State.busy then
    gg:text(Config.SIDE, Layout.list_top() + 24, 'Nothing here yet.',
      { font = Text.font('medium') })
  end
end

Components.buttons = {}  -- rebuilt each draw: {label, fn, icon, active}

-- Drawn vector icons in the Licorice Desktop style: bold lines matching
-- the Desktop's icon/card stroke weight, no boxes. Unicode glyph
-- coverage in the system font is uncertain, so no glyph icons.
function Components.draw_icon(gg, name, cx, cy)
  local lw = { line_width = C.ICON_LW }
  if name == 'follows' then  -- books on a shelf, like the home screen
    gg:rect(cx - 14, cy - 13, 7, 26, lw)
    gg:rect(cx - 5, cy - 16, 7, 29, lw)
    gg:line(cx + 6, cy + 13, cx + 13, cy - 12, lw)
    gg:line(cx + 13, cy - 12, cx + 17, cy - 10, lw)
    gg:line(cx + 17, cy - 10, cx + 10, cy + 15, lw)
    gg:line(cx - 16, cy + 16, cx + 17, cy + 16, lw)
  elseif name == 'recent' then  -- clock
    gg:circle(cx, cy, 15, lw)
    gg:line(cx, cy, cx, cy - 9, lw)
    gg:line(cx, cy, cx + 7, cy + 3, lw)
  elseif name == 'browse' then  -- 4-square grid, like the home screen
    for _, dx in ipairs({ -15, 3 }) do
      for _, dy in ipairs({ -15, 3 }) do
        gg:rect(cx + dx, cy + dy, 12, 12, lw)
      end
    end
  elseif name == 'search' then  -- magnifier
    gg:circle(cx - 4, cy - 4, 11, lw)
    gg:line(cx + 4, cy + 4, cx + 15, cy + 15, lw)
  elseif name == 'settings' then  -- gear: toothed outline + center hole
    local pts = {}
    local teeth = 8
    for i = 0, teeth * 4 - 1 do
      local phase = i % 4
      local r = (phase == 1 or phase == 2) and 16 or 11.5
      local a = i * math.pi / (teeth * 2) - math.pi / 2
      pts[#pts + 1] = math.floor(cx + r * math.cos(a) + 0.5)
      pts[#pts + 1] = math.floor(cy + r * math.sin(a) + 0.5)
    end
    gg:polygon(pts, lw)
    gg:circle(cx, cy, 5, lw)
  elseif name == 'back' then
    gg:line(cx + 14, cy, cx - 14, cy, lw)
    gg:line(cx - 14, cy, cx - 5, cy - 9, lw)
    gg:line(cx - 14, cy, cx - 5, cy + 9, lw)
  elseif name == 'download' then  -- down arrow into an open tray
    gg:line(cx, cy - 16, cx, cy + 7, lw)
    gg:line(cx, cy + 7, cx - 9, cy - 2, lw)
    gg:line(cx, cy + 7, cx + 9, cy - 2, lw)
    gg:line(cx - 16, cy + 3, cx - 16, cy + 16, lw)
    gg:line(cx - 16, cy + 16, cx + 16, cy + 16, lw)
    gg:line(cx + 16, cy + 16, cx + 16, cy + 3, lw)
  elseif name == 'star_filled' then  -- following
    gg:polygon(Components.star_points(cx, cy, 17), { fill = true })
  elseif name == 'star_outline' then  -- not following
    gg:polygon(Components.star_points(cx, cy, 17), lw)
  elseif name == 'eye' then
    Components.draw_eye(gg, cx, cy, false)
  elseif name == 'check' then
    Components.draw_check(gg, cx, cy)
  end
end

-- Top-right header action: follow star (series) or download
-- (volume/preview; the progress circle while a VOLUME download
-- runs -- a part-row download shows no ring).
Components.draw_header_action = function(gg)
  local action = Layout.header_action()
  if not action then return end
  local cx, cy = Layout.header_icon_cx(), Layout.header_icon_cy()
  if action == 'download' and UI.dl_progress
      and UI.dl_progress.ring then
    Components.draw_progress(gg, cx, cy, UI.dl_progress.frac)
  else
    Components.draw_icon(gg, action, cx, cy)
  end
end

-- Back arrow top-left of the title on sub-screens, vertically
-- centered with the title block like the action icon.
Components.draw_header_back = function(gg)
  if not Navigation.has_header_back() then return end
  Components.draw_icon(gg, 'back', Layout.header_back_cx(), Layout.header_icon_cy())
end

-- Bottom bar, home-screen style: no boxes around icons, every button in
-- an equal slot spread across the full width, generous tap targets.
-- Text buttons keep a light outline with proper padding. The
-- current section gets a dot under its icon. Rects are stored on
-- the buttons for tap hit-testing. Sub-screens/done: the back
-- arrow sits further left (its own narrow zone) and everything
-- Sub-screens/done have no bottom buttons: back is in
-- the header, Exit app sits below the completion text.
function Components.draw_buttons(gg)
  local n = #Components.buttons
  if n == 0 then return end
  local fixed = Components.buttons[1] and Components.buttons[1][5] ~= nil
  local cy = fixed and (State.BTN_Y + math.floor(Config.BTN_H / 2))
    or (State.BTN_Y + math.floor(Config.BTN_H / 2) - 4)
  for i, b in ipairs(Components.buttons) do
    local x, bw
    if fixed and b[5] == 1 then
      x, bw = 0, C.BACK_W
    elseif fixed then
      x, bw = C.BACK_W, State.W - C.BACK_W
    else
      local slot = State.W / n
      x = math.floor(slot * (i - 1))
      bw = math.floor(slot * i) - x
    end
    b.x, b.w = x, bw
    local cx = x + math.floor(bw / 2)
    if b[3] then
      Components.draw_icon(gg, b[3], cx, cy)
      if b[4] then gg:circle(cx, cy + 26, 4, { fill = true }) end
    else
      local label, fname = b[1], 'medium'
      if Text.measure(fname, label) > bw - 64 then fname = 'small' end
      label = Text.fit(label, fname, bw - 64)
      local tw = Text.measure(fname, label)
      local box_w = math.min(bw - 16, math.max(tw + 56, 120))
      local box_x = cx - math.floor(box_w / 2)
      gg:rect(box_x, State.BTN_Y + 10, box_w, Config.BTN_H - 20,
        { line_width = C.RULE_LW })
      local ty = State.BTN_Y + 10
        + math.floor((Config.BTN_H - 20 - Text.line_height(fname)) / 2)
      gg:text(cx - math.floor(tw / 2), ty, label, { font = Text.font(fname) })
    end
  end
end

-- No Prev/Next buttons: paging is left/right swipe or the side buttons,
-- like turning pages. A small "2/5" at the bottom, flanked by
-- left/right chevrons, shows there is more either way.
function Components.draw_page_indicator(gg)
  local L = Layout.page_layout()
  if not L then return end
  -- pressed state: the tapped control only, thickened -- no box
  -- around the page numbers (or anything else)
  local kind = UI.flash and UI.flash.screen == State.screen
    and UI.flash.kind or nil
  gg:text(L.label_x, L.label_y, L.label, { font = Text.font('medium') })
  local function chev(cx, dir, pressed)
    local lw = { line_width = pressed and C.ICON_LW or C.PAGE_LW }
    gg:line(cx - dir * 5, L.cy - 9, cx + dir * 5, L.cy, lw)
    gg:line(cx + dir * 5, L.cy, cx - dir * 5, L.cy + 9, lw)
  end
  chev(L.prev_cx, -1, kind == 'prev')
  chev(L.jump_prev_inner_cx, -1, kind == 'jump_prev')  -- «
  chev(L.jump_prev_outer_cx, -1, kind == 'jump_prev')
  chev(L.next_cx, 1, kind == 'next')
  chev(L.jump_next_inner_cx, 1, kind == 'jump_next')  -- »
  chev(L.jump_next_outer_cx, 1, kind == 'jump_next')
end

function Components.build_buttons()
  Components.buttons = {}
  local function add(label, fn, icon, active, slot)
    Components.buttons[#Components.buttons + 1] = { label, fn, icon, active, slot }
  end
  -- The main sections share one consistent icon bar, same icons in the
  -- same order on every main screen (the set used to change per screen,
  -- which read as different functions). The current section gets a dot;
  -- tapping it again refreshes that section (no separate Refresh icon:
  -- it overlapped confusingly with Recent's clock).
  local function main_bar(current)
    add('Follows', function()
      State.screen = 'home'; Follows.load_follows(current == 'follows')
    end, 'follows', current == 'follows')
    add('Recent', function()
      State.screen = 'home'
      -- fresh open: default day, previous day if it is empty
      Recent.load_recent(nil, true, current == 'recent')
    end, 'recent', current == 'recent')
    add('Browse', function()
      if State.screen == 'browse' then  -- re-tap refreshes the list
        ApiClient.cancel_pending()
        Browse.free_browse()
      end
      Browse.open_browse(current == 'browse')
    end, 'browse', current == 'browse')
    add('Search', Search.ask_search, 'search', current == 'search')
    add('Settings', function()
      -- switching tabs mid-load is allowed: abandon the load;
      -- leaving Browse frees its catalog
      Navigation.bump_gen()
      ApiClient.cancel_pending()
      Browse.free_browse()
      UI.loading = nil
      State.screen = 'settings'
    end, 'settings', current == 'settings')
  end
  if State.screen == 'login' then
    add('Log in', LoginScreen.ask_login)
  elseif State.screen == 'home' then
    main_bar(State.home_mode == 'recent' and 'recent' or 'follows')
  elseif State.screen == 'search' then
    main_bar('search')
  elseif State.screen == 'browse' then
    main_bar('browse')
  elseif State.screen == 'series' or State.screen == 'volume'
    or State.screen == 'preview' or State.screen == 'desc' then
    -- no bottom buttons: back arrow top-left in the header,
    -- action icon top-right, pagination screen-centered below
  elseif State.screen == 'done' then
    -- no bottom bar: header back arrow + Exit app below the text
  -- (settings-login keeps its fixed slots)
  elseif State.screen == 'settings' then
    if State.token then
      main_bar('settings')  -- Log out lives above the bar (draw_settings)
    else
      add('Back', function() State.screen = 'login' end, 'back', nil, 1)
      add('Log in', LoginScreen.ask_login, nil, nil, 3)
    end
  end
end

function Components.on_draw(c, gg)
  if not gg then return end
  Layout.sync_screen()
  local ok, e = pcall(function()
    gg:clear(0)
    local htitle, hsub = Layout.current_header()
    if htitle ~= '' then Layout.draw_header(gg, htitle, hsub) end
    Components.draw_header_action(gg)
    Components.draw_header_back(gg)
    if State.screen == 'login' then
      LoginScreen.draw(gg)
    elseif State.screen == 'home' then
      HomeScreen.draw(gg)
    elseif State.screen == 'search' then
      SearchScreen.draw(gg)
    elseif State.screen == 'browse' then
      BrowseScreen.draw(gg)
    elseif State.screen == 'series' then
      SeriesScreen.draw(gg)
    elseif State.screen == 'volume' and State.current_vol then
      VolumeScreen.draw(gg)
    elseif State.screen == 'preview' and State.menu_part then
      PreviewScreen.draw(gg)
    elseif State.screen == 'desc' then
      local y = Layout.header_bottom() + 22
      local lh = Text.line_height('medium') + 6
      for _, l in ipairs(State.desc_pages[State.desc_page] or {}) do
        if l ~= '' then gg:text(Config.SIDE, y, l, { font = Text.font('medium') }) end
        y = y + lh
      end
    elseif State.screen == 'done' then
      Components.draw_done(gg)
    elseif State.screen == 'settings' then
      SettingsScreen.draw(gg)
    end
    Components.status_watch()
    Components.draw_page_indicator(gg)
    Components.build_buttons()
    Components.draw_buttons(gg)
    Components.draw_popup(gg)  -- status/busy popup overlays everything
  end)
  if not ok then
    -- draw failure (e.g. not enough memory): shed every cache
    -- and reset in-progress flags so the next draw / navigation
    -- works, instead of wedging on the error screen
    if State.reset_operation_flags then State.reset_operation_flags() end
    if State.screen ~= 'browse' then Browse.free_browse() end
    pcall(function()
      gg:text(8, State.H - 60, Text.fit('draw ERR ' .. tostring(e), 'small', State.W - 16),
        { font = Text.font('small') })
    end)
  end
end

return Components
