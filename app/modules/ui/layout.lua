local State = require("modules.state")
local C = State.modules.config.C
local UI = State.UI
local Browse = State.modules.Browse
local Follows = State.modules.Follows
local Series = State.modules.Series
local Config = State.modules.config
local Navigation = State.modules.Navigation
local Preview = State.modules.Preview
local HomeScreen = State.modules.HomeScreen
local Layout = State.modules.Layout
local Text = State.modules.Text

------------------------------------------------------------------ drawing

-- Header: title wraps to two lines before truncating (a one-line
-- "Ascendance of a B~" told her nothing), subtitle under it when the
-- screen has one, rule below. The page count lives at the bottom now,
-- so the title gets the full width. header_bottom() is where the rule
-- sits; everything below the header lays out from it.
-- The sub-screen action icon lives top-right in the header now:
-- follow star on series, download on volume/preview. No info icon
-- anywhere (tapping the description opens it). The title wraps in
-- the width left of the icon so two-line titles clear it.
Layout.header_action = function()
  if State.screen == 'series' then
    return State.series_following and 'star_filled' or 'star_outline'
  elseif State.screen == 'volume' and State.current_vol
      and State.token and not State.modules.ApiClient.auth_rejected
      and State.current_vol.owned == true then
    return 'download'
  elseif State.screen == 'preview' and State.menu_vol then
    return 'download'
  end
  return nil
end
Layout.header_icon_cx = function() return State.W - Config.SIDE - 20 end
Layout.header_reserve = function()
  return Layout.header_action() and C.HEAD_ICON_DX or 0
end
-- Back arrow top-left of the title on sub-screens (where it
-- belongs; the bottom row is then pagination's alone). The
-- title shifts right past it and wraps in the width left
-- between the back arrow and the top-right action icon.
Layout.header_left_reserve = function()
  return (Navigation.has_header_back and Navigation.has_header_back())
    and C.HEAD_BACK_DX or 0
end
Layout.header_back_cx = function() return Config.SIDE + 18 end

-- Header layout, one source for drawing, height and tap zones.
-- Classic: large title, at most two lines, truncated with "~"
-- past that; one-line subtitle. Two whole-title cases use the
-- smaller medium font and wrap without truncation: the
-- description page (its header is the whole title, always) and
-- a truncated top title the user tapped to expand (tap again
-- collapses; list rows are unaffected). The preview subtitle
-- (series + volume) wraps to two small lines instead of
-- truncating the volume away.
Layout.header_key = function(title)
  return State.screen .. '\1' .. tostring(title or '')
end
Layout.header_layout = function(title, sub, reserve, left, opts)
  reserve = reserve or Layout.header_reserve()
  left = left or Layout.header_left_reserve()
  opts = opts or {}
  local width = State.W - 2 * Config.SIDE - reserve - left
  local whole = opts.whole or opts.expanded
  local tfont = whole and 'medium' or 'large'
  local tlines = {}
  Text.wrap_into(tlines, tostring(title or ''), tfont, width)
  if #tlines == 0 then tlines = { '' } end
  local truncated = false
  if not whole and #tlines > 2 then
    truncated = true
    tlines[2] = Text.fit(tlines[2] .. ' ' .. table.concat(tlines, ' ', 3),
      'large', width)
    for i = #tlines, 3, -1 do tlines[i] = nil end
  end
  local sub_lines = {}
  if sub and sub ~= '' then
    if tostring(sub):find('\n', 1, true) then
      -- explicit lines (preview: series / volume): each one
      -- truncated to fit its own line, never wrapped together
      for seg in (tostring(sub) .. '\n'):gmatch('(.-)\n') do
        if seg ~= '' then
          sub_lines[#sub_lines + 1] = Text.fit(seg, 'small', width)
        end
      end
    elseif opts.wrap_sub then
      Text.wrap_into(sub_lines, tostring(sub), 'small', width)
      if #sub_lines > 2 then
        sub_lines[2] = Text.fit(sub_lines[2] .. ' '
          .. table.concat(sub_lines, ' ', 3), 'small', width)
        for i = #sub_lines, 3, -1 do sub_lines[i] = nil end
      end
    else
      sub_lines = { Text.fit(sub, 'small', width) }
    end
  end
  local sub_h = #sub_lines > 0
    and (6 + #sub_lines * Text.line_height('small')
      + (#sub_lines - 1) * 2 + 6) or 12
  return {
    title_lines = tlines, title_font = tfont,
    sub_lines = sub_lines, truncated = truncated,
    expanded = opts.expanded and true or false,
    reserve = reserve, left = left, width = width,
    bottom = 24 + #tlines * Text.line_height(tfont) + sub_h,
  }
end
-- layout options for the screen actually showing
Layout.current_header_opts = function(title)
  return {
    whole = State.screen == 'desc',
    wrap_sub = State.screen == 'preview',
    expanded = UI.title_expanded
      and UI.title_expanded_key == Layout.header_key(title) or nil,
  }
end
Layout.current_header_layout = function(title, sub)
  return Layout.header_layout(title, sub, Layout.header_reserve(),
    Layout.header_left_reserve(), Layout.current_header_opts(title))
end

-- Dynamic header height: one title line when the title fits, two only
-- when wrapping needs it -- no reserved second line, so the reclaimed
-- space goes to the rows/description below.
function Layout.header_bottom_for(title, sub, reserve, left, opts)
  return Layout.header_layout(title, sub, reserve, left, opts).bottom
end

-- title/subtitle for the current screen (single source for draw + layout)
function Layout.current_header()
  if State.screen == 'login' then
    return 'J-Novel Club', 'prepub EPUB downloader (unofficial)'
  elseif State.screen == 'home' then
    if State.home_mode == 'recent' then return 'Recent releases', '' end
    local sub = State.username or ''
    if UI.loading ~= 'home' and #State.home_items > 0 then
      sub = sub ~= '' and (sub .. ' · ' .. #State.home_items .. ' series')
        or (#State.home_items .. ' series')
    end
    return 'Followed series', sub
  elseif State.screen == 'search' then
    local term = UI.search_term and ('"' .. UI.search_term .. '"') or ''
    if UI.loading == 'search' then return 'Search results', term end
    return 'Search results',
      term ~= '' and (term .. ' · ' .. #State.search_items .. ' series')
        or (#State.search_items .. ' series')
  elseif State.screen == 'browse' then
    -- sort state in the header; the strip below toggles it.
    -- No series total: only one window is ever loaded.
    return 'Browse series',
      UI.browse_sort == 'NEWEST' and 'Sort: Newest' or 'Sort: A-Z'
  elseif State.screen == 'series' then
    return State.series_title, ''  -- follow state is the star button, not a subtitle
  elseif State.screen == 'volume' and State.current_vol then
    local counted = #(State.current_vol.parts_rows or {})
    local avail, expired, unreleased =
      Series.count_rows(State.current_vol.parts_rows)
    return State.current_vol.title,
      Series.avail_line(avail, counted, State.current_vol.total_parts,
        expired, unreleased)
  elseif State.screen == 'preview' and State.menu_part then
    -- series on line 1, volume on line 2 under "Part N preview"
    -- (each truncated to fit; page count is in the pagination)
    local bits = {}
    if State.series_title ~= '' then bits[#bits + 1] = State.series_title end
    if State.menu_vol then
      local vl = Series.volume_label(State.menu_vol)
      if vl ~= '' and vl ~= State.series_title then
        bits[#bits + 1] = vl
      end
    end
    return Preview.part_short_label(State.menu_part) .. ' preview',
      table.concat(bits, '\n')
  elseif State.screen == 'desc' then
    return State.desc_title,
      #State.desc_pages > 1 and ('page ' .. State.desc_page .. ' of ' .. #State.desc_pages) or ''
  elseif State.screen == 'done' then
    return 'EPUB saved', ''
  elseif State.screen == 'settings' then
    return 'Settings',
      State.username and ('logged in as ' .. State.username) or 'not logged in'
  end
  return '', ''
end

-- Keep offline/cached status in the existing subtitle layout, not a
-- modal popup. Show it on metadata screens without changing controls.
local normal_header = Layout.current_header
function Layout.current_header()
  local title, sub = normal_header()
  local api = State.modules.ApiClient
  if State.screen == 'home' or State.screen == 'browse' or State.screen == 'search'
      or State.screen == 'series' or State.screen == 'volume' then
    local flag = api.offline and 'Offline' or
      (api.cached_gen == UI.gen and 'Cached' or nil)
    if flag then sub = flag .. ((sub and sub ~= '') and (' | ' .. sub) or '') end
  end
  return title, sub
end

Layout.header_bottom = function()
  local title, sub = Layout.current_header()
  return Layout.current_header_layout(title, sub).bottom
end

-- Header action icon vertically centered with the whole title
-- block (title lines + subtitle), not just the first title line:
-- on volume/preview the subtitle made it sit visibly high.
Layout.header_icon_cy = function()
  local title, sub = Layout.current_header()
  local L = Layout.current_header_layout(title, sub)
  local content_bottom = L.bottom - (#L.sub_lines > 0 and 6 or 12)
  return math.floor((24 + content_bottom) / 2)
end

function Layout.draw_header(gg, title, sub)
  local L = Layout.current_header_layout(title, sub)
  local y = 24
  for _, l in ipairs(L.title_lines) do
    gg:text(Config.SIDE + L.left, y, l, { font = Text.font(L.title_font) })
    y = y + Text.line_height(L.title_font)
  end
  if #L.sub_lines > 0 then
    y = y + 6
    for _, l in ipairs(L.sub_lines) do
      gg:text(Config.SIDE + L.left, y, l, { font = Text.font('small') })
      y = y + Text.line_height('small') + 2
    end
  end
  gg:line(Config.SIDE, L.bottom, State.W - Config.SIDE, L.bottom,
    { line_width = C.HEAD_LW })
end

function Layout.list_bottom()
  return Navigation.page_strip_y() - C.CONTENT_GAP
end

-- description shown at the top of the series / volume screens: up to 5
-- small-font lines; tapping the block opens the full text on
-- the desc screen. The block's height is RESERVED at a fixed
-- C.DESC_LINES from the moment the screen opens, with skeleton
-- lines while the text loads: rows used to shift down when the
-- description arrived, right under a tap aimed at a volume or
-- part. A short description keeps the same reserve; only a
-- confirmed "no description" collapses it.
function Layout.current_desc()
  if State.screen == 'series' then
    return State.series_desc
  elseif State.screen == 'volume' and State.current_vol then
    return State.current_vol.desc
  end
  return nil
end

-- Is the fixed description reserve up on this screen?
Layout.desc_reserved = function()
  if State.screen == 'series' then
    return State.series_desc ~= nil or not UI.series_desc_tried
  elseif State.screen == 'volume' and State.current_vol then
    return State.current_vol.desc ~= nil
      or State.current_vol.desc_loading
      or not State.current_vol.desc_tried
  end
  return false
end

-- wrapped lines for the one open description only; freed with
-- the layout caches when the page is left
function Layout.desc_block_lines()
  local d = Layout.current_desc()
  if not d then return {} end
  if d ~= UI.desc_cache_text then
    UI.desc_cache_text = d
    UI.desc_cache_lines = {}
    for para in (d .. '\n\n'):gmatch('(.-)\n\n') do
      Text.wrap_into(UI.desc_cache_lines, para:gsub('%s+', ' '),
        'small', State.W - 2 * Config.SIDE)
      if #UI.desc_cache_lines > C.DESC_LINES then break end
    end
  end
  local lines = UI.desc_cache_lines
  local out = {}
  for i = 1, math.min(C.DESC_LINES, #lines) do out[i] = lines[i] end
  if #lines > C.DESC_LINES then
    out[C.DESC_LINES] = Text.fit(out[C.DESC_LINES] .. ' ...',
      'small', State.W - 2 * Config.SIDE)
  end
  return out
end

Layout.DESC_PAD = 16  -- same gap above and below the description text

function Layout.desc_rule_y()
  if not Layout.desc_reserved() then return nil end
  local n = C.DESC_LINES
  local lh = Text.line_height('small')
  -- fixed reserve: n lines of lh with 2px leading between them,
  -- whether the text is loading, short, or full
  return Layout.header_bottom() + Layout.DESC_PAD + n * lh + (n - 1) * 2 + Layout.DESC_PAD
end

-- Rows start right at the header/description rule: each row carries
-- its own equal top padding, so no extra gap is added here.
function Layout.list_top()
  if State.screen == 'home' and State.home_mode == 'recent' then
    return HomeScreen.recent_strip_y() + C.DAY_STRIP_H
  end
  if State.screen == 'browse' then
    return Layout.header_bottom() + C.BROWSE_STRIP_H
  end
  local rule = Layout.desc_rule_y()
  if rule then return rule end
  return Layout.header_bottom()
end

function Layout.draw_desc_block(gg)
  if not Layout.desc_reserved() then return end
  local lines = Layout.desc_block_lines()
  local y = Layout.header_bottom() + Layout.DESC_PAD
  if #lines == 0 then
    -- skeleton lines in the reserved space while it loads
    local widths = { 0.92, 0.98, 0.85, 0.95, 0.55 }
    for i = 1, C.DESC_LINES do
      gg:rect(Config.SIDE, y + 4,
        math.floor((State.W - 2 * Config.SIDE) * (widths[i] or 0.8)), 12,
        { line_width = 1, color = C.SKELETON_COLOR })
      y = y + Text.line_height('small') + 2
    end
  else
    for _, l in ipairs(lines) do
      gg:text(Config.SIDE, y, l, { font = Text.font('small') })
      y = y + Text.line_height('small') + 2
    end
  end
  gg:line(Config.SIDE, Layout.desc_rule_y(), State.W - Config.SIDE, Layout.desc_rule_y(),
    { line_width = C.RULE_LW })
end

-- full description page(s)
function Layout.open_desc()
  local d = Layout.current_desc()
  if not d then return end
  State.desc_title = State.screen == 'volume' and State.current_vol.title or State.series_title
  State.desc_back = State.screen
  UI.title_expanded, UI.title_expanded_key = nil, nil
  State.screen = 'desc'  -- desc header height governs the page fill
  local lh = Text.line_height('medium') + 6
  local per = math.max(4, math.floor(
    (State.BTN_Y - C.CONTENT_GAP - Layout.header_bottom() - 22) / lh))
  local lines = {}
  for para in (d .. '\n\n'):gmatch('(.-)\n\n') do
    if #lines > 0 then lines[#lines + 1] = '' end
    for line in (para .. '\n'):gmatch('(.-)\n') do
      Text.wrap_into(lines, line, 'medium', State.W - 2 * Config.SIDE)
    end
  end
  State.desc_pages = {}
  for i = 1, #lines, per do
    local page = {}
    for j = i, math.min(#lines, i + per - 1) do page[#page + 1] = lines[j] end
    State.desc_pages[#State.desc_pages + 1] = page
  end
  if #State.desc_pages == 0 then State.desc_pages = { {} } end
  State.desc_page = 1
end

-- row labels lead with what distinguishes the row. Part titles from the API
-- repeat the whole series+volume title ("The Villainess Speaks Not: Volume
-- 1 Part 3"), so every row looked identical with the part number cut off.
function Layout.row_label(r)
  if r.kind == 'vol' then
    return Series.volume_label(r)
  elseif r.kind == 'part' then
    local n = tostring(r.title or ''):match('[Pp]art%s*(%d+)') or r.num
    local label = n and ('Part ' .. n) or tostring(r.title or '')
    if r.subtitle and r.subtitle ~= '' and r.subtitle ~= label then
      label = label .. ': ' .. r.subtitle
    end
    return label
  end
  return r.title
end

function Layout.row_sub(r)
  local sub = tostring(r.sub or '')
  if State.series_title ~= '' and sub:sub(1, #State.series_title) == State.series_title then
    sub = sub:sub(#State.series_title + 1):gsub('^%s*·%s*', '')
      :gsub('^%s*%-%s*', '')
  end
  -- read/downloaded labels ride on the sub-line, " · " separated
  local bits = {}
  if sub ~= '' then bits[#bits + 1] = sub end
  if r.read then bits[#bits + 1] = 'read' end
  -- downloaded state is the checkmark icon; no redundant word
  return table.concat(bits, ' · ')
end

-- wrapped body text that stops above the status band / button bar
Layout.row_render = function(kind, r)
  if kind == 'series_list' then return r.title, r.sub end
  return Layout.row_label(r), Layout.row_sub(r)
end

Layout.row_reserve = function(kind, r)
  if kind == 'browse_list' then
    return 44 + (Follows.row_followed(r) and 40 or 0)  -- A-Z rail + star
  elseif kind == 'series_list' then
    return Follows.row_followed(r) and 40 or 0
  elseif kind == 'parts' or r.kind == 'part' then
    return C.PART_ICON_DX.check + 26
  elseif r.kind == 'vol' then
    return 44  -- downloaded-check column, kept aligned either way
  end
  return 0
end

UI.layout_ver = 0
Layout.invalidate_layout = function()
  UI.layout_ver = (UI.layout_ver or 0) + 1
  UI.starts_cache, UI.starts_cache_n = nil, 0
  UI.metrics_cache, UI.metrics_cache_n = nil, 0
end

-- Dynamic row height from content: title lines (1-2) + sub-line when
-- present, with C.ROW_PAD above the title and the same C.ROW_PAD below
-- the last line, so spacing is equal on top and bottom in every row.
-- Metrics are retained only for rows actually drawn (a page or
-- so, capped): retaining them for a whole 400-series catalog was
-- part of the out-of-memory draw failure. Height-only passes
-- (page_starts) compute transiently and retain nothing per row.
Layout.row_metrics = function(kind, r, retain)
  local cache = UI.metrics_cache
  if retain ~= false and cache and cache[r]
    and cache[r].kind == kind then
    return cache[r].m
  end
  UI.metrics_computed = (UI.metrics_computed or 0) + 1
  local title, sub = Layout.row_render(kind, r)
  local reserve = Layout.row_reserve(kind, r)
  local text_w = State.W - 2 * Config.SIDE - reserve
  local tlines = {}
  Text.wrap_into(tlines, tostring(title or ''), 'medium', text_w)
  if #tlines == 0 then tlines = { '' } end
  if #tlines > 2 then
    -- Truncated titles: the drawn second line is fit() of the whole
    -- remainder. Height must count exactly the drawn lines (2), and
    -- the fit must not re-wrap: fit() guarantees one line <= text_w.
    -- (The big-gap bug: height reserved for the untruncated wrap
    -- while drawing showed the truncated 2 lines.)
    tlines[2] = Text.fit(table.concat(tlines, ' ', 2), 'medium', text_w)
    for i = #tlines, 3, -1 do tlines[i] = nil end
  end
  local title_h = #tlines * Text.line_height('medium')
    + (#tlines - 1) * 2
  local sub_h = (sub and sub ~= '')
    and (6 + Text.line_height('small')) or 0
  local m = {
    title = title, sub = sub, tlines = tlines, text_w = text_w,
    h = C.ROW_PAD * 2 + title_h + sub_h,
  }
  if retain ~= false then
    if not cache or (UI.metrics_cache_n or 0) >= 40 then
      cache, UI.metrics_cache, UI.metrics_cache_n = {}, nil, 0
      UI.metrics_cache = cache
    end
    if not cache[r] then
      UI.metrics_cache_n = (UI.metrics_cache_n or 0) + 1
    end
    cache[r] = { kind = kind, m = m }
  end
  return m
end

-- Paginate by accumulated height. Returns array of 1-based start
-- indices per page. ONE cache entry (the current list): the old
-- cache was keyed by list table, which kept every old list (and
-- its rows) alive. The key covers everything pagination depends
-- on (list identity+size, kind, available height -- which folds
-- in header/description/status changes -- screen width, and a
-- layout version bumped when star reserves or contents change),
-- so repeat draws and page turns are O(rows on the page).
Layout.page_starts = function(items, kind)
  local avail = math.max(60, Layout.list_bottom() - Layout.list_top())
  local hit = UI.starts_cache
  if hit and hit.items == items and hit.kind == kind
    and hit.n == #items and hit.avail == avail and hit.w == State.W
    and hit.ver == UI.layout_ver then
    return hit.starts
  end
  local starts, used = { 1 }, 0
  for i, r in ipairs(items) do
    local h = Layout.row_metrics(kind, r, false).h
    if used > 0 and used + h > avail then
      starts[#starts + 1] = i
      used = 0
    end
    used = used + h
  end
  UI.starts_cache = { items = items, kind = kind, n = #items,
    avail = avail, w = State.W, ver = UI.layout_ver, starts = starts }
  UI.starts_cache_n = 1
  return starts
end

Layout.page_count_items = function(items, kind)
  if #items == 0 then return 1 end
  return #Layout.page_starts(items, kind)
end

-- rows on `page` with their top offsets: { {item, y, h}, ... }
Layout.page_rows = function(items, page, kind)
  local starts = Layout.page_starts(items, kind)
  page = math.max(1, math.min(#starts, page))
  local first = starts[page]
  local last = (starts[page + 1] or (#items + 1)) - 1
  local out, y = {}, Layout.list_top()
  for i = first, last do
    local h = Layout.row_metrics(kind, items[i]).h
    out[#out + 1] = { item = items[i], index = i, y = y, h = h }
    y = y + h
  end
  return out
end

Layout.page_info = function()
  if State.screen == 'home' then
    return State.home_page, Layout.page_count_items(State.home_items, 'series_list')
  elseif State.screen == 'search' then
    return State.search_page, Layout.page_count_items(State.search_items, 'series_list')
  elseif State.screen == 'browse' then
    return State.browse_page, Browse.browse_last_loaded_page()
  elseif State.screen == 'series' then
    return State.series_page, Layout.page_count_items(State.series_rows, 'series_rows')
  elseif State.screen == 'volume' and State.current_vol then
    return State.volume_page,
      Layout.page_count_items(State.current_vol.parts_rows or {}, 'parts')
  elseif State.screen == 'preview' then return State.preview_page, #State.preview_pages
  elseif State.screen == 'desc' then return State.desc_page, #State.desc_pages
  end
  return nil
end

-- Pagination layout, shared by drawing and tap zones:
-- « ‹ [n/m] › » where « and » are single tight double-chevron
-- glyphs. The gap between glyphs is equal everywhere: the
-- «-to-‹ gap equals the ‹-to-numbers gap (mirrored on the
-- right) -- not equal spacing between every individual arrow.
-- Screen-centered everywhere (the back arrow moved to the
-- header top-left). Both sides always draw so the strip
-- is symmetric and stable; on a sub-screen's page 1 the ‹ is
-- live (it goes back), elsewhere end arrows are no-ops.
Layout.page_layout = function()
  local page, count = Layout.page_info()
  if not page or not count then return nil end
  if count <= 1 and not Navigation.is_sub() and State.screen ~= 'browse' then
    return nil
  end
  -- Browse: current/total-known, + while more may exist (the
  -- total grows as windows load; plain once the end is known).
  -- Elsewhere n/m as before.
  local label
  if State.screen == 'browse' then
    local known, exact = Browse.browse_known_total()
    label = page .. '/' .. known .. (exact and '' or '+')
  else
    label = page .. '/' .. count
  end
  local label_w = Text.measure('medium', label)
  local center_x = State.W / 2
  local label_x = math.floor(center_x - label_w / 2)
  local strip_y = Navigation.page_strip_y()
  local cy = Navigation.is_sub() and (State.BTN_Y + math.floor(Config.BTN_H / 2))
    or (State.PAGE_Y + math.floor(C.PAGE_H / 2))
  local half = 5  -- single chevron half-width (10px glyph)
  local dbl_half = half + C.PAGE_DOUBLE_DX / 2  -- « glyph half-width
  local prev_cx = label_x - C.PAGE_GAP - half
  local next_cx = label_x + label_w + C.PAGE_GAP + half
  local jump_prev_cx = prev_cx - half - C.PAGE_GAP - dbl_half
  local jump_next_cx = next_cx + half + C.PAGE_GAP + dbl_half
  local d = C.PAGE_DOUBLE_DX / 2
  return {
    page = page, count = count, label = label,
    label_x = label_x, label_w = label_w, center_x = center_x,
    label_y = cy - math.floor(Text.line_height('medium') / 2),
    cy = cy, strip_y = strip_y,
    prev_cx = prev_cx, next_cx = next_cx,
    jump_prev_cx = jump_prev_cx,  -- « glyph center
    jump_prev_inner_cx = jump_prev_cx + d,
    jump_prev_outer_cx = jump_prev_cx - d,
    jump_next_cx = jump_next_cx,  -- » glyph center
    jump_next_inner_cx = jump_next_cx - d,
    jump_next_outer_cx = jump_next_cx + d,
    -- tap-zone edges at the middle of each glyph gap
    jump_prev_edge = prev_cx - half - C.PAGE_GAP / 2,
    jump_next_edge = next_cx + half + C.PAGE_GAP / 2,
    gap = C.PAGE_GAP,
  }
end

-- read the real screen size (community apps do this every draw); layout
-- follows W/H instead of assuming 480x800
function Layout.sync_screen()
  local okw, w = pcall(function() return tonumber(ctx.screen.width) end)
  local okh, h = pcall(function() return tonumber(ctx.screen.height) end)
  w, h = (okw and w and w > 0) and w or 480, (okh and h and h > 0) and h or 800
  if w == State.W and h == State.H then return end
  State.W, State.H = w, h
  State.BTN_Y = State.H - Config.BTN_H - 8
  State.PAGE_Y = State.BTN_Y - C.PAGE_H
  Text.clear_measure_cache()
  if Layout.invalidate_layout then Layout.invalidate_layout() end
end

return Layout
