-- J-Novel Club prepub downloader for XTOS Licorice (Xteink X4 Pro / X4 Classic).
-- Unofficial client for the labs.j-novel.club API (v2), using the reader's own
-- J-Novel Club subscription. Light-novel prepub parts only; manga parts are
-- DRM'd by the publisher and are not shown.
--
-- Patterns (ctx.net request shape, ctx.storage, ctx.input:text with secret=true,
-- font measuring, pointer/key input) follow the community apps in
-- github.com/omer-faruq-xteink/touch-licorice-apps (MIT); code here is original.
--
-- API shapes cross-checked against gvellut/jncep (GPL-3.0; facts only, no code copied).
-- v0.2.2: download-only flow. ctx.reader exposes reading statistics only;
-- there is no InkApp API to open a book in the stock reader, so a volume is
-- saved as an EPUB to Downloads and opened from there / the Bookshelf.
-- v0.2.3: tapping a part offers a short in-app preview (first pages only)
-- or the volume EPUB download.
-- v0.3.0: icon button bars, series/volume/part descriptions, no tap
-- instructions, all recent releases, browse all series.
-- v0.3.1: star marker on followed series in Recent/Browse/Search.
-- v0.3.2: home-screen-style icon bar (unboxed, evenly spaced, consistent
-- set, proper gear), left/right paging, roomier margins; Recent uses a
-- smaller window and salvage-parses a truncated events reply.
-- v0.3.3: "Get EPUB" renamed to "Download".
-- v0.3.4: Download is a down-arrow-into-tray icon, no text label.
-- v0.3.5: series screen lists volumes only (parts live on the volume
-- screen; they used to be interleaved and re-inserted on every volume
-- tap, corrupting the list). Two-line header titles, page count moved
-- to the bottom, follow toggle is a filled/outline star icon, volume
-- rows show part counts, thicker icon strokes, even description padding.
-- v0.3.6: Browse next-page crash fixed (page_count was a nil global in
-- browse_next: its local declaration sat below the caller, so the later
-- assignment filled the local, not the global the caller read). Browse
-- subtitle removed, Log out moved above the nav bar, and Settings gains
-- a download-folder choice (Books/Downloads/Documents/Public, default
-- Downloads) with a clear fallback to Downloads if the chosen folder
-- is not writable by the app.
-- v0.3.7: Desktop-weight icon/rule strokes; dynamic one/two-line header;
-- part rows carry preview/download icons and tap straight to preview
-- (no part menu); page indicator above the nav bar (nav is bottom-most);
-- tab/series/volume switches show a skeleton loading screen instead of
-- stale rows; " · " separators; download write-probe removed (it failed
-- on-device for every folder and blocked all UI.downloads -- the real EPUB
-- write is attempted, falling back to Downloads only on actual failure);
-- search term in the header; followed rows show their latest update and
-- a star; Recent loads one day at a time with a day stepper; read flags
-- parsed tolerantly (the v2 API appears not to expose progress -- the
-- PWA client dev said percentages aren't available, and the KOReader
-- plugin lists progress sync as roadmap), with local download history
-- as the caught-up proxy and downloaded markers; row height is dynamic
-- with equal padding above the title and below the sub-line, and lists
-- paginate by accumulated height.
-- v0.3.8: eye toggle on the login screen switches the password field
-- between hidden (default) and plain text for the next entry; the
-- choice is session-only and never persisted.
-- v0.4.0: page-back past page 1 goes back on sub-screens; thinner,
-- symmetric pagination arrows with bigger page numbers, moved into
-- the bottom row on series/volume/preview/description (back arrow
-- stays bottom-left); download icon / follow star move to the
-- header top-right and the info icon is gone (tap the description);
-- Recent date chevrons centered on the label; Browse A-Z rail shows
-- every other letter with tappable dots, bold current section, no
-- circle, shortened row dividers, loading feedback on rail/page
-- taps; Browse layout cached (row metrics, page starts, letter
-- index) so page turns don't re-measure the whole catalog; tab
-- switches and navigation work mid-load (generation counter +
-- request cancel, stale replies ignored; an EPUB download still
-- blocks taps so it can't be corrupted); empty search replies are
-- a clean empty state, not "unexpected reply"; settings facts one
-- per line; new light rounded-border icon.
-- v0.4.1: header action icon centered on the title block, back
-- arrow further left with pagination centered in the remaining
-- bottom space; pressed pagination highlight is the tapped
-- control only (no box) and clears after ~1s; « / » are single
-- tight double-chevron glyphs with equal gaps between glyphs;
-- follow star flips optimistically and reverts on failure;
-- Recent opens on the previous day when today has no releases;
-- Browse rail labels A D G J M P S V Y Z with tappable dots for
-- the skipped letters and space at both ends. MEMORY: list rows
-- hold only id/slug/title/following/latest-update (descriptions
-- are fetched on the series/volume/preview page that shows them
-- and freed on leaving it), the Browse catalog and layout/measure
-- caches are freed when leaving Browse, preview/download release
-- other caches first, and any download/preview/request error
-- resets the in-progress flags so navigation always works.
-- Error/status text stays ~15s. Completion text is spaced lines
-- with a padded Go to series button; Settings facts wrap within
-- the margins with more spacing and a maker blurb.
-- v0.5.0: availability line is "7 of 10 available · ongoing"
-- (denominator = planned totalParts), identical on the series
-- row and the volume header. Ongoing while any part is still
-- unreleased -- the API lists future parts, so counted ==
-- planned does NOT mean completed -- or fewer parts exist than
-- planned; completed only once every part has released.
-- Swipe up from the bottom strip (pagination/nav zone) returns
-- to the tab you came from; swipe up inside the rows pages.
-- v0.4.9: availability line counts existing parts (superseded
-- wording, see v0.5.0).
-- v0.4.8: Newest rail has as many spots as the A-Z rail (26:
-- + / 24 dots / -); Browse pagination is current/total-known
-- with a + while more may exist, the total growing as windows
-- load; only error popups stay 20s, confirmations/notices
-- dismiss after 5s; Followed latest-update sub-lines survive
-- the silent cache refresh (seeded from the Followed cache and
-- the Recent today/yesterday cache, never blanked by a failed
-- or empty events window; events fetch in 2-day windows so a
-- 100-event reply cap cannot drop the newest releases).
-- v0.4.7: Browse holds ONE 10-page window at a time (the whole
-- catalog in memory crashed paging deep): the next window is
-- fetched when requested or prefetched on reaching the last
-- loaded page, earlier windows are refetched when paging back,
-- rail jumps scan window by window discarding as they go, and
-- pagination shows the current page only. Browse sort toggle
-- A-Z / Newest (server sort; Newest rail is + / dots / - for
-- catalog fractions). Recent sub-lines keep the arc/part prefix
-- ("Arc 2 Volume 1 Part 14"). Settings radios tighter still;
-- skeleton lines are faint grey.
-- v0.4.6: popup padding roomier; series/volume description
-- space is reserved at a fixed height with skeleton lines while
-- it loads, so rows never shift under a tap when the text
-- arrives (short descriptions keep the same reserve); volume
-- descriptions prefetch in the background for the visible and
-- next pages when a series opens (bounded, stripped on leaving
-- the series); Followed titles and Recent today/yesterday are
-- cached in files on the card, render instantly, and refresh
-- silently in place. Logout clears those caches.
-- v0.4.5: notification/error popup centered on screen; preview
-- sub-header is series line 1 / volume line 2, each truncated to
-- one line; Browse loading popup hides once the first pages are
-- in and returns only for a not-yet-loaded jump; Settings radio
-- rows tighter; busy collisions fixed (background counting
-- yields to navigation, a foreground request refused as busy
-- retries instead of erroring); availability counts the visible
-- page first and caches counts in a file for a few hours (the
-- volume page always fresh-checks, purchases change counts);
-- Recent swipe/side buttons roll to the prev/next day at the
-- first/last page; swipe up/down pages like left/right; the
-- progress ring shows only for a volume download and steps per
-- file; completion body carries the full series name (header
-- is just "EPUB saved"). Documents folder confirmed writable
-- on-device.
-- v0.4.4: volume availability counts are fetched per volume
-- (counts only, part rows stripped) when the series reply carries
-- volumes without parts -- the on-device "8 parts" with no
-- available/expired suffix; description header shows the whole
-- title in a smaller font; preview header names series + volume
-- and preview text fills above the pagination; tapping a
-- truncated top title expands it (tap again collapses); ALL
-- bottom status text (busy/loading/errors/notices) is the popup
-- box (busy has no x and hides when done, errors keep x + 20s);
-- Settings folder choice is radio rows, Log out centered;
-- Browse renders loaded-so-far series as chunks arrive with
-- "+" totals while loading; rail drag removed (tap only -- it
-- broke the app and was too slow), paging swipes unchanged.
-- v0.4.3: download-folder choice returns in Settings
-- (Downloads/Documents/Public; Books stays out, confirmed
-- unwritable); content fills the freed bottom space on every
-- page (pagination stays put, equal spacing above it, rows and
-- preview/description text fill everything above); errors are a
-- bordered popup overlay with a blank background, an x to close,
-- and a 20s auto-dismiss (busy/loading stays inline); the
-- completion screen gets the header back arrow and a centered
-- Exit app button below the text (Go to series removed); volume
-- rows keep the full distinguishing title (arc/part included --
-- Bookworm numbering restarts per arc) and show how many parts
-- are available.
-- v0.4.2: back arrow moves to the top-left of the title on
-- series/volume/preview/description (pagination screen-centers
-- again, with bigger gaps for fat fingers); Browse rail shows
-- one dot between labeled letters, expands the letters adjacent
-- to the current one, bolds A on load, and supports touch-drag
-- (highlight follows the finger, jump lands on lift); Settings
-- gains an About footer (version / Developed by jpazer / Built
-- in conjunction with Muse (Meta AI)) under Log out, replacing
-- the longer blurb; icon is just a bold J on white (the
-- firmware draws its own rounded border).
-- v0.3.9: thin row dividers (header rule stays thick, end divider
-- kept), followed-update matching hardened, skeleton dividers, row
-- height truncation fix, rounder eye, 5-page full-height preview
-- without [image], fat-thumb targets, download progress circle,
-- succinct completion copy, folder choice removed (always Downloads;
-- Books confirmed unwritable on-device), Go to series / true back,
-- fixed sub-screen button slots, full-catalog Browse with A-Z rail,
-- double-arrow page jumps, followed count in the header.
-- v0.1: built without live API access (the build machine is Cloudflare-blocked),
-- so JSON parsing is deliberately tolerant of field-name variants and every
-- failure shows the HTTP status plus a snippet of the response body on screen.

local W, H = 480, 800     -- portrait default; sync_screen() reads the real size
local SIDE = 24           -- side margin, home-screen breathing room
local BTN_H = 76
local BTN_Y = H - BTN_H - 8   -- nav bar is the bottom-most element
-- C/UI/F group constants, v0.3.7 state and helpers: the main chunk is
-- near Lua's 200-local limit, so new names live in these tables.
local C = {
  VERSION = '0.5.0',  -- single source; manifest.json must match
  AVAIL_TTL = 4 * 3600,  -- availability count cache lifetime (sec)
  POPUP_PAD = 24,     -- roomier popup padding (was 16)
  DESC_LINES = 5,     -- fixed description reserve, in small lines
  DESC_PREFETCH_MAX = 12,  -- volume descriptions held at once
  HOME_CACHE_MAX = 100,    -- cached Followed / Recent rows per list
  FOLLOWS_CACHE_STALE = 3600,  -- background-refresh stars after this
  BUSY_RETRIES = 24,  -- foreground request refused as busy: retry
  BUSY_RETRY_MS = 250,
  FOLDERS = { 'Downloads', 'Documents', 'Public' },  -- Books: unwritable
  PAGE_H = 42,        -- page-indicator strip, ABOVE the nav bar (fat-thumb)
  ROW_PAD = 14,       -- equal padding above title / below sub-line
  ICON_LW = 4,        -- Desktop-weight icon strokes (kept)
  RULE_LW = 2,        -- row/body dividers back to thin
  HEAD_LW = 3,        -- header/title divider stays thicker
  LIST_GAP = 20,      -- breathing room: last row -> pagination strip
  DAY_STRIP_H = 56,   -- Recent day-selector strip height
  BROWSE_PAGES = 10,  -- Browse window size, in pages (memory bound)
  BROWSE_STRIP_H = 48, -- Browse sort-toggle strip height
  SKELETON_COLOR = 6, -- faint grey (0=white, 15=black); thin too
  PAGE_LW = 2,        -- pagination chevrons: thinner than icon strokes
  PAGE_GAP = 28,      -- equal gap between glyphs: «-to-‹ and ‹-to-label
                      -- (bigger for fat fingers; pagination centers)
  PAGE_DOUBLE_DX = 8, -- « is ONE tight glyph: its chevrons sit 8px apart
  HEAD_ICON_DX = 56,  -- header width reserved for the top-right icon
  HEAD_BACK_DX = 56,  -- header width reserved for top-left back arrow
  HEAD_BACK_W = 92,   -- fat tap zone for the header back arrow
  BACK_W = 88,        -- bottom back zone (done / settings-login only)
  RAIL_PAD = 20,      -- Browse rail: breathing room at top and bottom
  STATUS_MS = 20000,  -- error popup auto-dismisses after 20s
  NOTICE_MS = 5000,   -- confirmations/notices dismiss after 5s
  CONTENT_GAP = 8,    -- content-to-pagination gap = gap below it
  FLASH_MS = 1000,    -- pressed-state highlight clears after ~1s
}
local UI = { downloads = {}, downloaded_parts = {}, preview_desc = {},
  folder = 'Downloads',  -- chosen EPUB folder (Settings, persisted)
  browse_sort = 'AZ',    -- Browse order: 'AZ' | 'NEWEST' (persisted)
  browse_base_page = 1,  -- global page of the loaded Browse window
  browse_start_skip = 0, -- catalog offset of the window's first item
  gen = 0 }  -- navigation generation: stale load replies are ignored
local F = {}
local PAGE_Y = BTN_Y - C.PAGE_H
local API = 'https://labs.j-novel.club/app/v2'
local EMBED = 'https://labs.j-novel.club/embed/v2'
local UA = 'Mozilla/5.0 (Xteink J-Novel Club mini app)'

local screen = 'home'     -- login | home | search | browse | series | volume | preview | desc | done | settings
local PREVIEW_PAGES = 5   -- preview shows at most this many pages
local status = nil        -- line shown above the page strip / nav bar
local busy = nil          -- label while a request is in flight
-- UI.loading: screen showing skeleton rows while fetching
-- UI.search_term: shown in the search header
-- UI.recent_offset: Recent day, days from UTC today (nil = unchosen)
-- UI.downloads / UI.downloaded_parts / UI.downloads_loaded: local
-- download history (volume_id -> {date, parts={id->true}})
-- UI.show_password: plain-text password entry for the next login
-- attempt only; nil/false = hidden. Session-only, never saved.
local token = nil
local username = nil

local home_items = {}     -- recent/upcoming releases: {title, sub, part_id, series_id, launch, expiration}
local home_page = 1
local search_items = {}   -- series: {id, title, sub}
local search_page = 1
local series_title = ''
local series_rows = {}    -- {kind='vol'|'part', title, sub, part_id, locked, note}
local series_page = 1
local series_back = 'home'
local series_creator = nil    -- bare author string from the aggregate
local series_slug_current = nil  -- bare slug (star sync), never the raw object
local series_id_current = nil
local current_vol = nil       -- volume row shown on the volume screen
local volume_page = 1
local done_msg = nil      -- completion screen text after an EPUB download
local menu_part = nil     -- part row shown on the preview screen
local menu_vol = nil      -- its volume row (for the download icon), when known
local menu_back = 'series'  -- screen the preview returns to
local preview_pages = {}  -- paginated preview: list of line lists, <= PREVIEW_PAGES
local preview_page = 1
local preview_capped = false  -- true when the part continues past the preview
local browse_items = {}   -- ONE 10-page window of novel series
local browse_page = 1     -- GLOBAL page (window base + local page - 1)
local browse_skip = 0     -- catalog offset just past the window
local browse_done = false -- nothing past the loaded window
local browse_seen = {}    -- series ids in the loaded window
local browse_post_failed = false  -- SeriesQuery POST rejected; use GET
local series_desc = nil   -- description carried from the tapped row, if any
local series_following = nil  -- true/false when known, nil unknown
local follows_stale = false   -- reload followed list when returning home
local followed_keys = {}      -- followed series ids AND slugs -> true (star markers)
local followed_state = 'unknown'  -- unknown | loading | known | failed
local followed_waiters = {}   -- callbacks queued during a follows fetch
local desc_title, desc_pages, desc_page, desc_back = '', {}, 1, 'series'
local header_bottom  -- forward-declared; defined with the header drawing
local page_step      -- forward-declared; defined with input handling
-- page_count_items/page_info MUST be declared here: browse_next (above
-- the drawing code) calls page_count_items, and a local declared only
-- down there would leave browse_next reading a nil global (the v0.3.4
-- crash). Lists paginate by accumulated dynamic row height, so page
-- counts need the items and their row kind, not just a count.
local page_count_items, page_info

-- MEMORY (v0.4.1): on-device "draw ERR not enough memory" traced to
-- retained descriptions on every list row, the whole Browse catalog
-- plus per-row layout metrics, an unbounded measure cache, and a
-- page-starts cache keyed by list table (which kept old lists
-- alive). List rows now hold the bare minimum, descriptions load
-- only on the page that shows them, and these helpers free the
-- big caches whenever a tab/page is left or a preview/download
-- is about to load something large.
F.gc = function()
  pcall(function() collectgarbage('collect') end)
end

F.clear_layout_caches = function()
  UI.starts_cache, UI.starts_cache_n = nil, 0
  UI.metrics_cache, UI.metrics_cache_n = nil, 0
  if F.clear_measure_cache then F.clear_measure_cache() end
  UI.desc_cache_text, UI.desc_cache_lines = nil, nil
end

-- Free the Browse catalog + its index/seen/layout caches. Called
-- whenever Browse is left (tab switch, opening a series, search,
-- preview, download): returning to Browse reloads it, which is
-- the trade for not holding ~400 series while reading/downloading.
F.free_browse = function()
  local had = #browse_items > 0 or UI.browse_loading
  browse_items, browse_seen = {}, {}
  browse_page, browse_skip, browse_done = 1, 0, false
  browse_post_failed = false
  UI.browse_base_page, UI.browse_start_skip = 1, 0
  UI.browse_windows, UI.browse_total_pages = nil, nil
  UI.browse_next_window, UI.browse_prefetching = nil, nil
  UI.browse_all, UI.browse_loading, UI.browse_letter = nil, nil, nil
  UI.browse_wait, UI.browse_fraction = nil, nil
  UI.browse_index, UI.browse_index_n, UI.browse_index_items = nil, nil, nil
  UI.rail_target, UI.rail_target_frac = nil, nil
  F.clear_layout_caches()
  if had then F.gc() end
end

-- Before a preview/download loads a part: release every cache
-- that is not the current series/volume context. Search/Home
-- lists reload on the way back (search term / follows_stale are
-- kept, the rows are not).
F.release_other_caches = function()
  F.free_browse()
  search_items, search_page = {}, 1
  home_items, home_page = {}, 1
  follows_stale = true
  desc_pages, desc_page = {}, 1
  F.clear_layout_caches()
  F.gc()
end

------------------------------------------------------------------ small helpers

local function short(s, n)
  s = tostring(s or ''):gsub('%s+', ' ')
  if #s > n then return s:sub(1, math.max(1, n - 1)) .. '~' end
  return s
end

local function refresh() pcall(function() ctx:invalidate() end) end

-- Every navigation that starts (or abandons) a load bumps the
-- generation. Loaders capture it and their callbacks touch the
-- screen only if it is still current, so switching tabs mid-load
-- supersedes the in-flight request instead of being blocked by it.
F.bump_gen = function()
  UI.gen = (UI.gen or 0) + 1
  UI.flash = nil
  UI.title_expanded, UI.title_expanded_key = nil, nil
  return UI.gen
end
F.gen_current = function(gen) return gen == UI.gen end

local function now_sec()
  local ok, t = pcall(function() return ctx.clock:now() end)
  if ok and type(t) == 'table' and tonumber(t.epoch_sec) then
    return math.floor(tonumber(t.epoch_sec))
  end
  return 0
end

-- epoch seconds -> ISO date (UTC), civil-from-days algorithm, no os.date
local function iso_date(epoch)
  local days = math.floor(epoch / 86400)
  local z = days + 719468
  local era = math.floor(z / 146097)
  local doe = z - era * 146097
  local yoe = math.floor((doe - math.floor(doe / 1460) + math.floor(doe / 36524)
    - math.floor(doe / 146096)) / 365)
  local y = yoe + era * 400
  local doy = doe - (365 * yoe + math.floor(yoe / 4) - math.floor(yoe / 100))
  local mp = math.floor((5 * doy + 2) / 153)
  local d = doy - math.floor((153 * mp + 2) / 5) + 1
  local m = mp + (mp < 10 and 3 or -9)
  if m <= 2 then y = y + 1 end
  return string.format('%04d-%02d-%02d', y, m, d)
end

local function url_encode(s)
  return (tostring(s):gsub('[^A-Za-z0-9%-%._~]', function(c)
    return string.format('%%%02X', c:byte())
  end))
end

local function font(name)
  local F = ctx.fonts
  return F and F[name] or nil
end

local measure_cache, measure_cache_n = {}, 0
F.clear_measure_cache = function()
  measure_cache, measure_cache_n = {}, 0
end
local function measure(name, s)
  -- capped: fit() measures every substring it tries, and an
  -- unbounded cache of title/description strings was a memory sink
  if #s > 90 then
    local f = font(name)
    local ok, m = false, nil
    if f then ok, m = pcall(function() return f:measure(s) end) end
    return (ok and type(m) == 'number') and m
      or (#s * (name == 'small' and 9 or 11))
  end
  local key = name .. '\1' .. s
  local w = measure_cache[key]
  if w then return w end
  local f = font(name)
  local ok, m = false, nil
  if f then ok, m = pcall(function() return f:measure(s) end) end
  w = (ok and type(m) == 'number') and m or (#s * (name == 'small' and 9 or 11))
  if measure_cache_n >= 400 then F.clear_measure_cache() end
  measure_cache[key] = w
  measure_cache_n = measure_cache_n + 1
  return w
end

-- drop the last character (a whole UTF-8 sequence)
local function drop_last(s)
  return (s:gsub('[%z\1-\127\192-\255][\128-\191]*$', ''))
end

-- s cut to fit maxw pixels in font `name`, whole UTF-8 characters, "~" where
-- cut. Character-count truncation is not enough: 40 medium-font characters
-- are wider than the 480px screen, which clipped long titles on-device.
local function fit(s, name, maxw)
  s = tostring(s or ''):gsub('%s+', ' ')
  if measure(name, s) <= maxw then return s end
  while s ~= '' and measure(name, s .. '~') > maxw do s = drop_last(s) end
  return s .. '~'
end

local function line_height(name)
  local f = font(name)
  local ok, lh = false, nil
  if f then ok, lh = pcall(function() return f.line_height end) end
  if ok and tonumber(lh) then return tonumber(lh) end
  return name == 'large' and 38 or name == 'small' and 22 or 28
end

-- wrap a paragraph into lines of at most width px; appends strings to out
local function wrap_into(out, para, name, width)
  local line = ''
  for word in para:gmatch('%S+') do
    if measure(name, word) > width then
      if line ~= '' then out[#out + 1] = line; line = '' end
      local piece = ''
      for ch in word:gmatch('[%z\1-\127\194-\244][\128-\191]*') do
        if piece ~= '' and measure(name, piece .. ch) > width then
          out[#out + 1] = piece; piece = ch
        else
          piece = piece .. ch
        end
      end
      line = piece
    elseif line == '' then
      line = word
    elseif measure(name, line .. ' ' .. word) <= width then
      line = line .. ' ' .. word
    else
      out[#out + 1] = line; line = word
    end
  end
  if line ~= '' then out[#out + 1] = line end
end

------------------------------------------------------------------ storage

local function store_read(name)
  local ok, s = pcall(function() return ctx.storage:read(name) end)
  if ok and type(s) == 'string' and s ~= '' then return s end
  return nil
end

local function store_write(name, s)
  pcall(function() ctx.storage:write(name, s) end)
end

local function store_remove(name)
  pcall(function() ctx.storage:remove(name) end)
end

F.valid_folder = function(name)
  for _, f in ipairs(C.FOLDERS) do
    if f == name then return true end
  end
  return false
end

local function save_config()
  -- token, display name, chosen folder; never the password
  store_write('config.txt', 'token=' .. (token or '') .. '\nusername='
    .. (username or '') .. '\nfolder=' .. (UI.folder or 'Downloads')
    .. '\nbrowse_sort=' .. (UI.browse_sort or 'AZ') .. '\n')
end

local function load_config()
  local raw = store_read('config.txt')
  if not raw then return end
  for line in raw:gmatch('[^\n]+') do
    local k, v = line:match('^([^=]+)=(.*)$')
    if k == 'token' and v ~= '' then token = v
    elseif k == 'username' and v ~= '' then username = v
    elseif k == 'folder' and F.valid_folder(v) then UI.folder = v
    elseif k == 'browse_sort' and (v == 'AZ' or v == 'NEWEST') then
      UI.browse_sort = v
    end  -- a stale folder=Books line is ignored (unwritable)
  end
end

-- Local download history (volume id + included part ids + date), kept in
-- app storage across restarts AND logouts: it is device history, not
-- account state. One line per volume: volume_id \t series_id \t date
-- \t part_id,part_id,...
F.load_download_history = function()
  UI.downloads, UI.downloaded_parts = {}, {}
  UI.downloads_loaded = true
  local raw = store_read('downloads.txt')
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

F.ensure_download_history = function()
  if not UI.downloads_loaded then F.load_download_history() end
end

F.record_download = function(volume_id, series_id, part_ids)
  F.ensure_download_history()
  if not volume_id then return end
  local entry = UI.downloads[tostring(volume_id)]
    or { series_id = tostring(series_id or ''), parts = {} }
  entry.series_id = tostring(series_id or entry.series_id or '')
  entry.date = iso_date(now_sec())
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
  store_write('downloads.txt', table.concat(lines, '\n') .. '\n')
end

F.volume_downloaded = function(vrow)
  F.ensure_download_history()
  if vrow.volume_id and UI.downloads[tostring(vrow.volume_id)] then
    return true
  end
  for _, r in ipairs(vrow.parts_rows or {}) do
    if UI.downloaded_parts[tostring(r.part_id)] then return true end
  end
  return false
end

F.part_downloaded = function(r)
  F.ensure_download_history()
  return r.part_id ~= nil and UI.downloaded_parts[tostring(r.part_id)] == true
end

------------------------------------------------------------------ network

local pending = nil

local function body_snippet(body)
  if type(body) ~= 'string' then return '' end
  local s = body:gsub('<[^>]*>', ' '):gsub('%s+', ' ')
  return short(s, 90)
end

-- opts: {url, method, body, auth(bool), on_supersede(fn),
-- background(bool)}; on_done(resp_table) or
-- on_done(nil, err_text, status).
-- A new FOREGROUND request SUPERSEDES any in-flight one: the old
-- firmware job is cancelled (ctx.net:request returns a job with
-- cancel) and its late reply, if one still arrives, is ignored
-- by job identity. on_supersede lets the old caller clean up its
-- loading flags so the work can resume cleanly when the user
-- comes back. The one exception is an EPUB download: taps are
-- blocked while it runs (see tap), so nothing ever supersedes
-- its requests.
-- BACKGROUND requests (availability counting, description
-- prefetches) yield instead: they never start while a
-- foreground request is pending (their on_supersede runs so
-- they can resume later), and any foreground request supersedes
-- them -- counting must never collide with navigation.
-- Cancelling is asynchronous in the firmware: a request issued
-- right after a cancel can be refused outright as "busy"
-- (on-device: "Parts failed: could not ask: busy" after opening
-- a volume while counts were running). That refusal is retried
-- after a short delay instead of surfacing as an error; the
-- busy/loading popup stays up meanwhile. No user-facing error
-- ever says "busy".
local function request(opts, label, on_done)
  if opts.background and pending and not pending.background then
    if opts.on_supersede then pcall(opts.on_supersede) end
    return
  end
  if pending then
    local old = pending
    pending, busy = nil, nil
    if old.handle then
      pcall(function() old.handle:cancel() end)
    end
    if old.on_supersede then pcall(old.on_supersede) end
  end
  pcall(function() ctx.net:keep_wifi(5 * 60 * 1000) end)
  local headers = { ['Accept'] = 'application/json', ['User-Agent'] = UA }
  if opts.auth and token then headers['Authorization'] = 'Bearer ' .. token end
  local ropts = { url = opts.url, method = opts.method or 'GET', headers = headers,
                  timeout_ms = opts.timeout or 45000 }
  if opts.body then
    headers['Content-Type'] = 'application/json'
    headers['Content-Length'] = tostring(#opts.body)
    ropts.body = opts.body
  end
  busy = label
  local job = { on_supersede = opts.on_supersede,
    background = opts.background or nil, tries = 0 }
  pending = job
  refresh()
  local attempt
  local function fail(msg)
    if pending == job then pending, busy = nil, nil end
    local okd, e = pcall(on_done, nil, msg)
    if not okd then
      if F.reset_flags then F.reset_flags() end
      status = 'Error: ' .. short(e, 60)
    end
    refresh()
  end
  local function retry_or_fail(msg)
    -- refused as busy: the cancelled predecessor is still
    -- winding down in the firmware. Wait a beat and ask again;
    -- superseded meanwhile (pending ~= job) means just stop.
    job.tries = job.tries + 1
    if job.tries <= C.BUSY_RETRIES and ctx.after then
      local ok = pcall(function()
        ctx:after(C.BUSY_RETRY_MS, function()
          if pending == job then attempt() end
        end)
      end)
      if ok then return end
    end
    fail(msg)
  end
  attempt = function()
    local ok, handle, herr = pcall(function()
      return ctx.net:request(ropts, function(c, resp)
        if pending ~= job then return end
        if type(resp) == 'table' and resp.error
            and tostring(resp.error):lower():find('busy', 1, true)
            and (type(resp.body) ~= 'string' or resp.body == '') then
          retry_or_fail('network was occupied; tap again')
          return
        end
        pending, busy = nil, nil
        local okh, e = pcall(function()
          if type(resp) ~= 'table' then on_done(nil, 'no answer from network'); return end
          local code = tonumber(resp.status) or tonumber(resp.code)
          local body = type(resp.body) == 'string' and resp.body or ''
          if resp.error and body == '' then on_done(nil, tostring(resp.error), code); return end
          if code and code >= 400 then
            local msg
            if (code == 401 or code == 403) and opts.auth then
              msg = 'HTTP ' .. code .. ': login expired or rejected. Log in again (Settings).'
            elseif code == 503 and body:lower():find('cloudflare', 1, true) then
              msg = 'HTTP 503: Cloudflare blocked the request. Try again on home Wi-Fi.'
            else
              msg = 'HTTP ' .. code .. ': ' .. body_snippet(body)
            end
            on_done(nil, msg, code)
            return
          end
          on_done({ status = code, body = body, bytes = tonumber(resp.bytes),
            rerr = resp.error or resp.err })
        end)
        if not okh then
          -- a handler that dies (e.g. out of memory parsing) must
          -- not leave loading/download flags stuck: reset them all
          -- so navigation always works again
          if F.reset_flags then F.reset_flags() end
          status = 'Error: ' .. short(e, 60)
          F.gc()
        end
        refresh()
      end)
    end)
    if ok and handle then job.handle = handle; return end
    if not ok or (not handle and herr) then
      -- firmware refused the request outright: the callback will
      -- never fire. "busy" (a just-cancelled job still winding
      -- down) retries; anything else fails now, not hangs.
      local why = tostring(ok and herr or handle)
      if why:lower():find('busy', 1, true) then
        retry_or_fail('network was occupied; tap again')
      else
        fail('could not ask: ' .. short(why, 60))
      end
    end
  end
  attempt()
end

-- Abandon any in-flight request without starting a new one (tab
-- switch to Settings, Back out of a loading screen, log out).
F.cancel_pending = function()
  if not pending then return end
  local old = pending
  pending, busy = nil, nil
  if old.handle then pcall(function() old.handle:cancel() end) end
  if old.on_supersede then pcall(old.on_supersede) end
end

-- Salvage complete event objects from a truncated {"events":[...]} body.
-- The firmware caps a response at ~128 KB; a long events list arrives cut
-- off mid-object and plain JSON decoding fails, even though most events
-- are intact. Scan the array respecting strings/escapes, brace-match each
-- top-level object, and decode the ones that are whole.
local function salvage_events(body)
  if type(body) ~= 'string' then return nil end
  local arr = body:find('"events"', 1, true)
  if not arr then return nil end
  local i = body:find('[', arr, true)
  if not i then return nil end
  i = i + 1
  local events = {}
  while i <= #body do
    local c = body:sub(i, i)
    if c == ']' then break
    elseif c == '{' then
      local depth, in_str, esc, j = 0, false, false, i
      while j <= #body do
        local ch = body:sub(j, j)
        if in_str then
          if esc then esc = false
          elseif ch == '\\' then esc = true
          elseif ch == '"' then in_str = false end
        elseif ch == '"' then in_str = true
        elseif ch == '{' then depth = depth + 1
        elseif ch == '}' then
          depth = depth - 1
          if depth == 0 then break end
        end
        j = j + 1
      end
      if depth ~= 0 then break end  -- truncated tail object: stop here
      local okj, ev = pcall(function()
        return ctx.json:decode(body:sub(i, j)) end)
      if okj and type(ev) == 'table' then events[#events + 1] = ev end
      i = j + 1
    else
      i = i + 1
    end
  end
  if #events == 0 then return nil end
  return { events = events, salvaged = true }
end

-- GET JSON from the API; on_done(data_table) or on_done(nil, err, status).
-- opts.salvage_events: fall back to salvage_events() on a decode failure.
-- Decode a JSON reply body. An empty body, a bare [] / {} or null
-- is a valid EMPTY result (a search with no matches can come back
-- exactly like that), never an "unexpected reply" error. Only a
-- body that is present but unparseable is an error.
local function decode_reply(body)
  local trimmed = type(body) == 'string'
    and body:gsub('^%s+', ''):gsub('%s+$', '') or ''
  if trimmed == '' or trimmed == 'null' then return {} end
  local okj, data = pcall(function() return ctx.json:decode(body) end)
  if okj and type(data) == 'table' then return data end
  if okj and data == nil then return {} end  -- decoded null
  return nil
end

local function api_get(path, label, on_done, opts)
  local sep = path:find('?', 1, true) and '&' or '?'
  request({ url = API .. path .. sep .. 'format=json', auth = true,
    background = opts and opts.background,
    on_supersede = opts and opts.on_supersede }, label,
    function(resp, err, code)
    if not resp then on_done(nil, err, code); return end
    local data = decode_reply(resp.body)
    if not data then
      if opts and opts.salvage_events then
        data = salvage_events(resp.body)
        if data then on_done(data); return end
      end
      on_done(nil, 'unexpected reply (HTTP ' .. tostring(resp.status) .. ')')
      return
    end
    on_done(data)
  end)
end

local function api_post(path, body_table, label, on_done, opts)
  local okj, body = pcall(function() return ctx.json:encode(body_table) end)
  if not okj or type(body) ~= 'string' then on_done(nil, 'could not encode request'); return end
  local sep = path:find('?', 1, true) and '&' or '?'
  request({ url = API .. path .. sep .. 'format=json', method = 'POST',
      body = body, auth = true,
      background = opts and opts.background,
      on_supersede = opts and opts.on_supersede },
    label, function(resp, err, code)
      if not resp then on_done(nil, err, code); return end
      local data = decode_reply(resp.body)
      if not data then
        on_done(nil, 'unexpected reply (HTTP ' .. tostring(resp.status) .. ')')
        return
      end
      on_done(data)
    end)
end

------------------------------------------------------------------ tolerant field access

local function field(t, names)
  if type(t) ~= 'table' then return nil end
  for _, n in ipairs(names) do
    if t[n] ~= nil and t[n] ~= '' then return t[n] end
  end
  return nil
end

local function id_of(t)
  local v = field(t, { 'id', 'legacyId', 'slug' })
  if v == nil then return nil end
  return tostring(v)
end

local function title_of(t)
  local v = field(t, { 'title', 'name' })
  return v and tostring(v) or '(untitled)'
end

-- description/synopsis text from a series/volume/part object, HTML stripped;
-- nil when the API provides none (then nothing is shown, no placeholder)
local function desc_of(t)
  local v = field(t, { 'description', 'synopsis', 'summary', 'about' })
  if type(v) ~= 'string' then return nil end
  local txt = v:gsub('<[bB][rR][^>]*>', '\n')
    :gsub('</[pP]>', '\n\n'):gsub('<[^>]*>', '')
  txt = txt:gsub('&#(%d+);', function(n)
      n = tonumber(n)
      return (n and n >= 32 and n < 127) and string.char(n) or ' '
    end)
    :gsub('&nbsp;', ' '):gsub('&hellip;', '...')
    :gsub('&mdash;', '--'):gsub('&ndash;', '-')
    :gsub('&lsquo;', "'"):gsub('&rsquo;', "'")
    :gsub('&ldquo;', '"'):gsub('&rdquo;', '"')
    :gsub('&lt;', '<'):gsub('&gt;', '>'):gsub('&quot;', '"')
    :gsub('&apos;', "'"):gsub('&amp;', '&')
  txt = txt:gsub('[ \t]+', ' '):gsub(' *\n *', '\n'):gsub('\n\n\n+', '\n\n')
    :gsub('^%s+', ''):gsub('%s+$', '')
  if txt == '' then return nil end
  return txt
end

-- a response may be a bare array or an object wrapping one under some key
local function as_list(data, keys)
  if type(data) ~= 'table' then return {} end
  if #data > 0 then return data end
  for _, k in ipairs(keys) do
    if type(data[k]) == 'table' then return data[k] end
  end
  -- last resort: any array-valued field
  for _, v in pairs(data) do
    if type(v) == 'table' and #v > 0 then return v end
  end
  return {}
end

-- series.type is 'NOVEL' or 'MANGA' in the v2 API; anything else typed is not readable here
local function is_manga(t)
  local ty = field(t, { 'type', 'seriesType', 'kind' })
  return ty and tostring(ty):upper() ~= 'NOVEL'
end

-- ISO timestamp -> epoch seconds (approx, UTC); nil if unparseable
local function parse_time(s)
  if type(s) == 'number' then return s end
  if type(s) ~= 'string' then return nil end
  local y, mo, d, h, mi, sec = s:match('^(%d+)-(%d+)-(%d+)[T ](%d+):(%d+):(%d+)')
  if not y then
    y, mo, d = s:match('^(%d+)-(%d+)-(%d+)')
    h, mi, sec = 0, 0, 0
  end
  if not y then return nil end
  y, mo, d = tonumber(y), tonumber(mo), tonumber(d)
  -- days from civil (Howard Hinnant's algorithm)
  local yy = mo <= 2 and y - 1 or y
  local era = math.floor(yy / 400)
  local yoe = yy - era * 400
  local mp = mo > 2 and mo - 3 or mo + 9
  local doy = math.floor((153 * mp + 2) / 5) + d - 1
  local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy
  local days = era * 146097 + doe - 719468
  return days * 86400 + (tonumber(h) or 0) * 3600 + (tonumber(mi) or 0) * 60 + (tonumber(sec) or 0)
end

local function date_label(s)
  local t = parse_time(s)
  if not t then return '' end
  local today = iso_date(now_sec())
  local d = iso_date(t)
  if d == today then return 'today' end
  if d == iso_date(now_sec() + 86400) then return 'tomorrow' end
  if d == iso_date(now_sec() - 86400) then return 'yesterday' end
  return d:sub(6)  -- MM-DD
end

-- Prepub expiration is not reliably in the part payload (v2: null once expired,
-- otherwise the volume publishing date). The website computes it from the volume's
-- publishing date: the 15th at 10:00 UTC of the publishing month (next month when
-- publishing day >= 9), moved to Monday if that lands on a weekend.
local function expiration_epoch(volume)
  local pub = volume and field(volume, { 'publishing', 'publishingDate' })
  local pt = parse_time(pub)
  if not pt then return nil end
  local y, mo, d = tostring(pub):match('^(%d+)-(%d+)-(%d+)')
  y, mo, d = tonumber(y), tonumber(mo), tonumber(d)
  if d >= 9 then mo = mo + 1; if mo > 12 then mo = 1; y = y + 1 end end
  local exp = parse_time(string.format('%04d-%02d-15T10:00:00Z', y, mo))
  -- weekday of epoch day: 1970-01-01 was Thursday; 0=Sunday
  local wd = (math.floor(exp / 86400) + 4) % 7
  if wd == 0 then exp = exp + 86400        -- Sunday -> Monday 16th
  elseif wd == 6 then exp = exp + 2 * 86400 end  -- Saturday -> Monday 17th
  return exp
end

-- Read/completed state, parsed tolerantly. Evidence says the v2 API does
-- not expose reading progress (PWA client dev: "Progress percentages
-- aren't available"; KOReader JNC plugin lists progress sync as roadmap),
-- so these fields are probably absent -- but if a payload ever carries
-- them, label from them. No percentage is ever shown, only completed.
F.read_flag = function(t)
  if type(t) ~= 'table' then return false end
  for _, n in ipairs({ 'read', 'completed', 'finished', 'isRead',
      'is_read', 'readComplete', 'userRead', 'hasRead' }) do
    if t[n] == true then return true end
  end
  local prog = t.progress or t.completion or t.percentComplete
  if type(prog) == 'table' then
    if prog.completed == true or prog.finished == true then return true end
    prog = tonumber(prog.percent or prog.percentage)
  end
  if type(prog) == 'number' and prog >= 100 then return true end
  return false
end

-- Normalize one part-ish object into a bare row; ctx_series_id used
-- when part lacks its own. The description is stripped at parse
-- time (memory): it is kept only when keep_desc is set, i.e. the
-- parts of the one volume currently open, and freed on leaving it.
local function part_row(p, ctx_series_id, volume, keep_desc)
  if type(p) ~= 'table' then return nil end
  local part = type(p.part) == 'table' and p.part or p
  local series = (type(p.series) == 'table' and p.series)
    or (type(p.serie) == 'table' and p.serie) or nil
  local pid = id_of(part)
  if not pid then return nil end
  local launch = field(part, { 'launch', 'launchDate', 'releaseDate', 'date' })
    or field(p, { 'launch', 'date', 'start' })
  local now = now_sec()
  local lt = parse_time(launch)
  -- a direct expiry field, when the payload carries one, wins over
  -- the publishing-date computation (field names vary by endpoint)
  local exp_field = field(part, { 'expiration', 'expiry',
    'expirationDate', 'prepubExpiration', 'expiresAt', 'expires' })
    or field(p, { 'expiration', 'expiry', 'expirationDate' })
  local et = parse_time(exp_field) or expiration_epoch(volume)
  local expiration = et and iso_date(et) or nil
  local owned = volume and field(volume, { 'owned' }) == true
  local preview = field(part, { 'preview' }) == true
  local locked, note = false, nil
  if lt and now > 0 and lt > now + 3600 then
    locked, note = true, 'releases ' .. date_label(launch)
  elseif et and now > 0 and et < now and not owned and not preview then
    locked, note = true, 'expired ' .. date_label(expiration)
  elseif launch then
    note = date_label(launch)
  end
  local sub = {}
  if series then sub[#sub + 1] = title_of(series) end
  if note and note ~= '' then sub[#sub + 1] = note end
  if owned then sub[#sub + 1] = 'owned' end
  local ptitle = title_of(part)
  local subtitle = field(part, { 'subtitle', 'chapterTitle', 'chapter_title' })
  if subtitle then subtitle = tostring(subtitle) end
  if not subtitle or subtitle == ptitle then
    subtitle = ptitle:match('[Pp]art%s*%d+%s*[:%-]%s*(.+)$')
  end
  -- drop the repeated series prefix from the retained title
  local short_title = ptitle:match('([Vv]olume%s*%d+.*)$') or ptitle
  local read = F.read_flag(part) or F.read_flag(p)
    or F.read_flag(volume)
  return {
    kind = 'part',
    title = short_title,
    subtitle = subtitle,
    sub = table.concat(sub, ' · '),
    part_id = pid,
    series_id = (series and id_of(series)) or ctx_series_id
      or (field(part, { 'seriesId' }) and tostring(part.seriesId)),
    locked = locked,
    note = note,
    read = read or nil,
    desc = keep_desc and desc_of(part) or nil,
    desc_tried = keep_desc and true or nil,
  }
end

------------------------------------------------------------------ login

local function do_login(login, password)
  local gen = F.bump_gen()
  local body
  local okj, enc = pcall(function()
    return ctx.json:encode({ login = login, password = password, slim = true })
  end)
  if okj and type(enc) == 'string' then
    body = enc
  else
    local function esc(s)
      return '"' .. tostring(s):gsub('[\\"]', '\\%0'):gsub('\n', '\\n') .. '"'
    end
    body = '{"login":' .. esc(login) .. ',"password":' .. esc(password) .. ',"slim":true}'
  end
  request({ url = API .. '/auth/login?format=json', method = 'POST', body = body },
    'Logging in...', function(resp, err, code)
      if not F.gen_current(gen) then return end
      if not resp then
        status = 'Login failed: ' .. tostring(err)
        screen = 'login'
        return
      end
      local okd, data = pcall(function() return ctx.json:decode(resp.body) end)
      local tok = nil
      if okd and type(data) == 'table' then
        tok = field(data, { 'id', 'token', 'accessToken', 'access_token' })
        if not tok and type(data.user) == 'table' then
          tok = field(data.user, { 'id', 'token', 'accessToken' })
        end
        local un = field(data, { 'username' })
          or (type(data.user) == 'table' and field(data.user, { 'username', 'email' }))
        if un then username = tostring(un) end
      end
      if not tok then
        status = 'Login: no token in reply: ' .. body_snippet(resp.body)
        screen = 'login'
        return
      end
      token = tostring(tok)
      save_config()
      status = 'Logged in.'
      screen = 'home'
      api_get('/me', 'Checking account...', function(me)
        if not F.gen_current(gen) then return end
        if me then
          local un = field(me, { 'username', 'email' })
          if un then username = tostring(un); save_config() end
          local level = field(me, { 'level' })
          if level and tostring(level):upper() == 'USER' then
            status = 'Logged in, but this account shows no subscription (level USER): prepubs may not open.'
          end
        end
        load_home()
      end)
    end)
end

local function ask_login()
  ctx.input:text({ title = 'J-Novel Club email or username', text = username or '', max_bytes = 128 },
    function(c, login)
      if type(login) ~= 'string' or not login:match('%S') then refresh(); return end
      login = login:gsub('^%s+', ''):gsub('%s+$', '')
      local show = UI.show_password and true or false
      ctx.input:text({ title = show and 'Password' or 'Password (hidden)',
          text = '', max_bytes = 128, secret = not show },
        function(c2, password)
          UI.show_password = nil  -- one entry only; back to hidden
          if type(password) == 'string' and password ~= '' then
            do_login(login, password)
          end
          refresh()
        end)
      refresh()
    end)
end

local function log_out()
  F.bump_gen()
  F.cancel_pending()
  token, username = nil, nil
  save_config()
  home_items, search_items, series_rows = {}, {}, {}
  preview_pages, desc_pages = {}, {}
  series_desc, series_creator, series_slug_current = nil, nil, nil
  current_vol, menu_part, menu_vol = nil, nil, nil
  F.free_browse()
  if F.reset_flags then F.reset_flags() end
  followed_keys, followed_state = {}, 'unknown'
  UI.loading, UI.search_term, UI.recent_offset = nil, nil, nil
  UI.show_password = nil
  UI.series_desc_tried, UI.series_desc_loading = nil, nil
  UI.avail_cache, UI.avail_counting, UI.desc_prefetching = {}, nil, nil
  UI.follows_cache_epoch = nil
  -- account caches go with the account (titles, stars, counts
  -- can all differ per user); download history stays: it is
  -- device history, kept across logout
  store_remove('follows-cache.txt')
  store_remove('recent-cache.txt')
  store_remove('avail-cache.txt')
  screen = 'login'
  status = 'Logged out.'
end

------------------------------------------------------------------ home: followed series / recent

local home_mode = 'follows'  -- follows | recent

-- Normalize an id/slug/title for cross-referencing events to followed
-- rows. Root cause of missing update lines on-device: the events
-- payload's serie object and the follows payload disagree on identity
-- fields (new id vs legacyId vs slug), so exact id/slug matching
-- silently missed; a 7-day events reply can also truncate at the
-- ~128 KB cap, dropping the tail. Match on every identity variant
-- plus a slugified title, and fetch events in two smaller windows.
F.norm_key = function(v)
  if v == nil then return nil end
  local k = tostring(v):lower():gsub('[^%w]+', '-'):gsub('^-+', ''):gsub('-+$', '')
  return k ~= '' and k or nil
end
F.row_keys = function(r)
  local keys = {}
  for _, v in ipairs({ r.id, r.slug, r.legacy_id, r.title }) do
    local k = F.norm_key(v)
    if k then keys[#keys + 1] = k end
  end
  return keys
end

-- Bare list row: id/slug/title/following/latest-update (+ short
-- author sub-line). No description, no sort key, no raw object:
-- descriptions load on the series page, not in every list tab.
-- for_matching (follows/events cross-referencing) also keeps the
-- legacy id and author sub-line those flows match/fall back on.
local function series_row(sr, for_matching)
  if type(sr) ~= 'table' or is_manga(sr) then return nil end
  local sid = id_of(sr)
  if not sid then return nil end
  local sub = {}
  local creators = field(sr, { 'creators', 'author' })
  if type(creators) == 'table' then
    local names = {}
    for _, c in ipairs(creators) do
      local n = type(c) == 'table' and field(c, { 'name' }) or c
      if n then names[#names + 1] = tostring(n) end
    end
    if #names > 0 then sub[#sub + 1] = table.concat(names, ', ') end
  elseif creators then
    sub[#sub + 1] = tostring(creators)
  end
  local slug = field(sr, { 'slug' })
  slug = slug and tostring(slug) or nil
  local legacy = field(sr, { 'legacyId', 'legacy_id' })
  legacy = legacy and tostring(legacy) or nil
  local following = field(sr, { 'following' })
  if followed_keys[sid] or (slug and followed_keys[slug]) then
    following = true
  end
  -- a latest-update hint carried on the series object itself, when the
  -- API provides one (field names vary; parse tolerantly, show nothing
  -- rather than something wrong)
  local upd = nil
  local latest = field(sr, { 'latestPart', 'lastPart', 'latest_part' })
  if type(latest) == 'table' then
    local lt = title_of(latest)
    upd = F.event_what and F.event_what(lt) or lt
    local when = date_label(field(latest,
      { 'launch', 'launchDate', 'releaseDate', 'date' }))
    if upd and when ~= '' then upd = upd .. ' · ' .. when end
  end
  if not upd then
    local when = date_label(field(sr, { 'lastRelease', 'latestRelease',
      'lastPartLaunch', 'updated', 'lastUpdated' }))
    if when ~= '' then upd = 'updated ' .. when end
  end
  local author_sub = table.concat(sub, ' · ')
  return { id = sid, slug = slug,
    legacy_id = for_matching and legacy or nil,
    title = title_of(sr),
    sub = author_sub ~= '' and author_sub or (upd or ''),
    author_sub = for_matching and author_sub or nil,
    update_sub = upd,
    following = following,
    read = F.read_flag(sr) or nil }
end

-- Is this row's series followed? The object's own `following` field, or
-- a match (id or slug) against the cached followed list.
local function row_followed(r)
  if type(r) ~= 'table' then return false end
  if r.following == true then return true end
  if r.id and followed_keys[tostring(r.id)] then return true end
  if r.slug and followed_keys[tostring(r.slug)] then return true end
  return false
end

-- Reflect a follow/unfollow in every cached list (star markers, and the
-- `following` carried into the series screen) without a refetch.
local function sync_follow_state(series_id, slug, value)
  local changed = false
  if series_id then
    if value and not followed_keys[tostring(series_id)] then
      followed_keys[tostring(series_id)] = true; changed = true
    elseif not value and followed_keys[tostring(series_id)] then
      followed_keys[tostring(series_id)] = nil; changed = true
    end
  end
  if slug then
    if value and not followed_keys[tostring(slug)] then
      followed_keys[tostring(slug)] = true; changed = true
    elseif not value and followed_keys[tostring(slug)] then
      followed_keys[tostring(slug)] = nil; changed = true
    end
  end
  for _, list in ipairs({ home_items, search_items, browse_items }) do
    for _, r in ipairs(list) do
      if ((series_id and tostring(r.id) == tostring(series_id))
        or (slug and r.slug and tostring(r.slug) == tostring(slug)))
        and r.following ~= value then
        r.following = value
        changed = true
      end
    end
  end
  -- star reserve changes row layout, but only when something
  -- actually flipped (optimistic flip + success confirm is one)
  if changed and F.invalidate_layout then F.invalidate_layout() end
end

------------------------------------------------------------------ home caches
-- Followed titles and Recent (today + yesterday, UTC) cached in
-- app storage on the card, NOT memory: both tabs render instantly
-- from the file, then refresh silently and update in place.
-- Only bare row fields are stored (id/slug/title/sub/star/read),
-- capped per list; the file is read only for the list being
-- shown. Logout removes both files (see log_out), and the
-- Followed file carries its owner's name so a different account
-- never sees the previous one's list.
F.cache_field = function(v, max)
  local s = tostring(v or ''):gsub('[\t\r\n]+', ' ')
  if #s > (max or 300) then s = s:sub(1, max or 300) end
  return s
end

F.follows_cache_write = function(rows)
  local lines = { 'owner\t' .. F.cache_field(username, 128)
    .. '\t' .. now_sec() }
  for i, r in ipairs(rows or {}) do
    if i > C.HOME_CACHE_MAX then break end
    lines[#lines + 1] = table.concat({
      F.cache_field(r.id, 128), F.cache_field(r.slug, 128),
      F.cache_field(r.legacy_id, 128), F.cache_field(r.title),
      F.cache_field(r.sub, 200), F.cache_field(r.author_sub, 200),
      F.cache_field(r.update_sub, 200), r.read and '1' or '0',
      F.cache_field(r.update_part_id, 128),
    }, '\t')
  end
  UI.follows_cache_epoch = now_sec()
  store_write('follows-cache.txt', table.concat(lines, '\n') .. '\n')
end

-- Returns rows (possibly empty), epoch; nil when no usable cache.
F.follows_cache_read = function()
  local raw = store_read('follows-cache.txt')
  if not raw then return nil end
  local rows, epoch, first = {}, nil, true
  for line in raw:gmatch('[^\n]+') do
    if first then
      first = false
      local owner, ep = line:match('^owner\t([^\t]*)\t(%d+)$')
      if not owner then return nil end
      if owner ~= '' and username and owner ~= username then
        return nil  -- another account's cache
      end
      epoch = tonumber(ep)
    elseif #rows < C.HOME_CACHE_MAX then
      local id, slug, legacy, title, sub, author, upd, read, upid =
        line:match('^([^\t]+)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t'
          .. '([^\t]*)\t([^\t]*)\t([^\t]*)\t([01])\t([^\t]*)$')
      if not id then  -- pre-v0.4.8 line: no update part id
        id, slug, legacy, title, sub, author, upd, read =
          line:match('^([^\t]+)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t'
            .. '([^\t]*)\t([^\t]*)\t([^\t]*)\t([01])$')
      end
      if id then
        rows[#rows + 1] = {
          id = id, slug = slug ~= '' and slug or nil,
          legacy_id = legacy ~= '' and legacy or nil,
          title = title, sub = sub,
          author_sub = author ~= '' and author or nil,
          update_sub = upd ~= '' and upd or nil,
          update_part_id = upid ~= '' and upid or nil,
          following = true, read = read == '1' or nil }
      end
    end
  end
  if first then return nil end  -- empty file
  return rows, epoch
end

-- Populate followed keys/state from the cache (star markers
-- without waiting for the network). Returns the cached rows.
F.follows_cache_apply = function()
  local rows, epoch = F.follows_cache_read()
  if not rows then return nil end
  followed_keys = {}
  for _, r in ipairs(rows) do
    followed_keys[r.id] = true
    if r.slug then followed_keys[r.slug] = true end
  end
  followed_state = 'known'
  UI.follows_cache_epoch = epoch
  return rows
end

-- Drop one series from the cached Followed list (unfollow), so
-- the instant render never resurrects it before the refresh.
F.follows_cache_remove = function(series_id, slug)
  local rows = F.follows_cache_read()
  if not rows then return end
  local kept = {}
  for _, r in ipairs(rows) do
    if tostring(r.id) ~= tostring(series_id)
        and not (slug and r.slug
          and tostring(r.slug) == tostring(slug)) then
      kept[#kept + 1] = r
    end
  end
  if #kept ~= #rows then F.follows_cache_write(kept) end
end

-- Seed latest-update sub-lines onto followed rows from the
-- Followed cache and the Recent today/yesterday cache. The
-- silent refresh must never blank a known update: a failed or
-- empty events window used to overwrite the cached sub-lines
-- with author/blank and then cache THAT (on-device: Followed
-- rows with no sub-line at all, even for yesterday's release).
-- A seeded update hides only when positively caught up (read
-- flag, or its part already downloaded in-app).
F.seed_follow_updates = function(rows, cached)
  if not rows or #rows == 0 then return rows end
  local by_key, recent_by_key = {}, {}
  for _, r in ipairs(cached or {}) do
    for _, k in ipairs(F.row_keys(r)) do by_key[k] = r end
  end
  local today, yesterday = F.recent_cache_dates()
  for _, day in ipairs({ { today, 'today' },
      { yesterday, 'yesterday' } }) do
    local rrows = F.recent_cache_read(day[1])
    for _, r in ipairs(rrows or {}) do
      if r.sub and r.sub ~= '' then
        local upd = r.sub:find(' · ', 1, true) and r.sub
          or (r.sub .. ' · ' .. day[2])
        for _, k in ipairs(F.row_keys(r)) do
          if not recent_by_key[k] then
            recent_by_key[k] = upd  -- today wins over yesterday
          end
        end
      end
    end
  end
  F.ensure_download_history()
  for _, r in ipairs(rows) do
    local c = nil
    for _, k in ipairs(F.row_keys(r)) do
      if by_key[k] then c = by_key[k]; break end
    end
    if c then
      if not r.author_sub and c.author_sub then
        r.author_sub = c.author_sub
      end
      if not r.update_sub and c.update_sub then
        r.update_sub = c.update_sub
        r.update_part_id = c.update_part_id
      end
      if (not r.sub or r.sub == '') and c.sub and c.sub ~= '' then
        r.sub = c.sub
      end
    end
    local caught_up = r.read or (r.update_part_id
      and UI.downloaded_parts[tostring(r.update_part_id)])
    if caught_up then
      if c and r.sub == c.update_sub then r.sub = '' end
      r.update_sub, r.update_part_id = nil, nil
    elseif not r.update_sub then
      for _, k in ipairs(F.row_keys(r)) do
        if recent_by_key[k] then
          r.update_sub = recent_by_key[k]
          break
        end
      end
    end
    r.sub = r.update_sub or r.author_sub or r.sub or ''
  end
  return rows
end

-- Recent cache: one line per row, date first; only UTC today
-- and yesterday are ever kept, so the stale day rolls off by
-- itself at midnight. An empty day is a marker line (date +
-- epoch, no row) so an explicit step to it renders instantly.
F.recent_cache_dates = function()
  local today = math.floor(now_sec() / 86400) * 86400
  return iso_date(today), iso_date(today - 86400)
end

F.recent_cache_write = function(date, rows)
  local today, yesterday = F.recent_cache_dates()
  if date ~= today and date ~= yesterday then return end
  local kept = {}
  local raw = store_read('recent-cache.txt')
  if raw then
    for line in raw:gmatch('[^\n]+') do
      local d = line:match('^([^\t]+)\t')
      if d and d ~= date and (d == today or d == yesterday) then
        kept[#kept + 1] = line
      end
    end
  end
  local lines = { date .. '\t' .. now_sec() .. '\t'
    .. F.cache_field(username, 128) }
  for i, r in ipairs(rows or {}) do
    if i > C.HOME_CACHE_MAX then break end
    lines[#lines + 1] = table.concat({
      date, F.cache_field(r.id, 128), F.cache_field(r.slug, 128),
      F.cache_field(r.title), F.cache_field(r.sub, 200),
      row_followed(r) and '1' or '0', r.read and '1' or '0',
    }, '\t')
  end
  for _, l in ipairs(kept) do lines[#lines + 1] = l end
  store_write('recent-cache.txt', table.concat(lines, '\n') .. '\n')
end

-- Rows for one date (possibly empty), epoch; nil when uncached
-- or the date is no longer today/yesterday.
F.recent_cache_read = function(date)
  local today, yesterday = F.recent_cache_dates()
  if date ~= today and date ~= yesterday then return nil end
  local raw = store_read('recent-cache.txt')
  if not raw then return nil end
  local rows, epoch = nil, nil
  for line in raw:gmatch('[^\n]+') do
    local d, ep, owner = line:match('^([^\t]+)\t(%d+)\t?([^\t]*)$')
    if d == date then
      if owner ~= '' and username and owner ~= username then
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
        if followed_state == 'known' then
          r.following = (followed_keys[r.id]
            or (r.slug and followed_keys[r.slug])) and true or nil
        end
        rows[#rows + 1] = r
      end
    end
  end
  return rows, epoch
end

-- Fetch the followed list once and cache its ids/slugs for star markers
-- in Recent/Browse/Search. on_done(rows) on success, on_done(nil, err)
-- on failure. force=true refetches even when already known.
-- opts.silent: no busy popup (cached rows are already on screen);
-- opts.background: yields to navigation; opts.keep_known: a
-- failed/superseded refresh keeps the cached keys/state instead
-- of forgetting them.
local function fetch_follows(force, on_done, opts)
  opts = opts or {}
  if followed_state == 'known' and not force then
    if on_done then on_done(home_mode == 'follows' and home_items or {}) end
    return
  end
  if followed_state == 'loading' and not force then
    -- tag the waiter with the current generation: if the user
    -- switches away before this lands, the waiter is dropped
    -- instead of yanking them back to the old tab
    if on_done then
      followed_waiters[#followed_waiters + 1] =
        { gen = UI.gen, fn = on_done }
    end
    return
  end
  followed_state = 'loading'
  local fetch_id = (UI.follow_fetch_id or 0) + 1
  UI.follow_fetch_id = fetch_id
  local function run_waiters(rows, err)
    local waiters = followed_waiters
    followed_waiters = {}
    for _, w in ipairs(waiters) do
      if w.gen == UI.gen then w.fn(rows, err) end
    end
  end
  api_post('/series?limit=100&skip=0', { only_follows = true },
    not opts.silent and 'Loading followed series...' or nil,
    function(data, err)
      if UI.follow_fetch_id ~= fetch_id then return end  -- replaced
      if not data then
        followed_state = opts.keep_known and 'known' or 'failed'
        if on_done then on_done(nil, err) end
        run_waiters(nil, err)
        return
      end
      local rows = {}
      for _, sr in ipairs(as_list(data, { 'series', 'items', 'data' })) do
        local r = series_row(sr, true)
        if r then
          r.following = true
          rows[#rows + 1] = r
        end
      end
      followed_keys = {}
      for _, r in ipairs(rows) do
        followed_keys[r.id] = true
        if r.slug then followed_keys[r.slug] = true end
      end
      followed_state = 'known'
      UI.follows_cache_epoch = now_sec()
      -- star/unstar anything already on screen (a background
      -- refresh updates markers in place, both ways)
      for _, list in ipairs({ home_items, search_items, browse_items }) do
        for _, r in ipairs(list) do
          local f = followed_keys[r.id]
            or (r.slug and followed_keys[r.slug])
          if (f and true or nil) ~= r.following then
            r.following = f and true or nil
            if F.invalidate_layout then F.invalidate_layout() end
          end
        end
      end
      -- cache (keys/state/stars) updates even if the user switched
      -- away; screen-touching continuations are generation-guarded
      -- by their callers and by run_waiters
      if on_done then on_done(rows) end
      run_waiters(rows)
    end, { background = opts.background,
      on_supersede = function()
      -- superseded by an unrelated navigation: forget the fetch so
      -- the next ensure_follows retries instead of queueing forever
      -- (unless cached keys are on screen: keep those). A force
      -- refetch bumps fetch_id first, so this no-ops then.
      if UI.follow_fetch_id == fetch_id then
        followed_state = opts.keep_known and 'known' or 'unknown'
        followed_waiters = {}
      end
    end })
end

-- Make sure followed state is known (or known-unavailable) before a
-- discovery list loads, so stars are right on first paint. A failed
-- fetch doesn't block the list; markers then rely on each object's own
-- `following` field.
local function ensure_follows(on_done)
  if followed_state == 'known' or followed_state == 'failed' then
    on_done()
  elseif F.follows_cache_apply() then
    on_done()  -- cached stars now; refreshed in the background
  else
    fetch_follows(false, function() on_done() end)
  end
end

-- Refresh followed keys/stars silently when the cache is stale
-- (e.g. after Recent renders from its cache). Background: any
-- navigation supersedes it and the cached state is kept.
F.refresh_follows_stale = function()
  if followed_state ~= 'known' then return end
  if UI.follows_cache_epoch
      and now_sec() - UI.follows_cache_epoch
        <= C.FOLLOWS_CACHE_STALE then
    return
  end
  fetch_follows(true, function() refresh() end,
    { silent = true, background = true, keep_known = true })
end

-- Immediately replace the current list with a skeleton loading screen:
-- switching tabs must never leave the previous tab's rows on screen
-- while the new data loads.
F.set_loading = function(scr)
  UI.loading = scr
  status = nil
  refresh()
end

F.clear_loading = function(scr)
  if UI.loading == scr then UI.loading = nil end
end

-- "Arc 2 Volume 1 Part 14" / "Part 1 Volume 1 Part 8" out of an
-- event or part title, arc/part prefix KEPT (v0.4.7: Recent
-- sub-lines dropped it, so restarted numbering read as the
-- wrong volume). Tolerant of title shapes; nil when no volume
-- or part marker is present.
F.event_what = function(text)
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
F.parse_events = function(data, for_matching)
  local rows = {}
  for _, ev in ipairs(as_list(data, { 'events', 'items', 'data' })) do
    if type(ev) == 'table' then
      local details = tostring(field(ev, { 'details' }) or '')
      local sr = (type(ev.serie) == 'table' and ev.serie)
        or (type(ev.series) == 'table' and ev.series) or nil
      if sr and (details == '' or details:find('Prepub', 1, true)) then
        local r = series_row(sr, for_matching)
        if r then
          local part = type(ev.part) == 'table' and ev.part or nil
          -- the event name carries "...: Arc 2 Volume 1 Part 14"
          -- (seen live; arc/part prefix kept, v0.4.7)
          local evname = tostring(field(ev, { 'name', 'title' }) or '')
          local what = F.event_what(evname)
          if not what and type(ev.volume) == 'table' then
            -- volume object on the event: its full label (arc
            -- kept, series prefix stripped) + the part number
            local vt = title_of(ev.volume)
            if r.title ~= '' and vt:sub(1, #r.title) == r.title then
              vt = vt:sub(#r.title + 1):gsub('^%s*[:%-]?%s*', '')
            end
            local pn = evname:match('[Pp]art%s*(%d+)')
              or (part and title_of(part):match('[Pp]art%s*(%d+)'))
            if vt ~= '' then
              what = vt .. (pn and (' Part ' .. pn) or '')
            end
          end
          if not what and part then
            local pt = title_of(part)
            what = F.event_what(pt) or pt
          elseif not what and details:find('[Pp]art%s*%d+') then
            what = F.event_what(details)
          end
          what = (what and what ~= '') and what or 'new part'
          r.sub = what
          r.update_sub = nil
          r.launch_t = parse_time(field(ev, { 'launch' })) or 0
          if for_matching then
            r.what = what
            r.part_id = part and id_of(part) or nil
          end
          local rd = r.read or F.read_flag(ev) or F.read_flag(part)
          r.read = rd or nil
          rows[#rows + 1] = r
        end
      end
    end
  end
  table.sort(rows, function(a, b) return a.launch_t > b.launch_t end)
  return rows
end

F.events_path = function(from_epoch, to_epoch)
  local from = iso_date(from_epoch) .. 'T00:00:00.000Z'
  local to = iso_date(to_epoch) .. 'T00:00:00.000Z'
  return '/events?limit=100&start_date=' .. url_encode(from)
    .. '&end_date=' .. url_encode(to)
end

-- POST /series {"only_follows":true} -> {series=[...], pagination={...}}
-- Each followed row's sub-line is its most recent update ("Volume 3
-- Part 5 · yesterday") from one events fetch cross-referenced by series
-- id/slug -- no per-series requests. The update line is hidden when the
-- latest part is already read (API flag, if ever present) or already
-- downloaded in this app (local history as the caught-up proxy); the
-- author line shows instead. Unknown update -> author line, never a guess.
local function load_follows()
  F.free_browse()  -- leaving Browse frees its catalog
  local gen = F.bump_gen()
  home_mode = 'follows'
  screen = 'home'
  -- instant render from the card cache; the refresh below is
  -- silent and updates the rows in place (page preserved, so
  -- nothing shifts under a tap). No cache -> skeleton as before.
  local cached = F.follows_cache_apply()
  if cached then
    F.seed_follow_updates(cached, cached)
    home_items, home_page = cached, 1
    UI.loading = nil
    status = #cached == 0
      and 'No followed novel series. Use Search, or Recent.'
      or nil
    refresh()
  else
    home_items, home_page = {}, 1
    F.set_loading('home')
  end
  fetch_follows(true, function(rows, err)
    if not F.gen_current(gen) then return end  -- switched away
    if not rows then
      F.clear_loading('home')
      if not cached then  -- cached rows stay up quietly
        status = 'Follows failed: ' .. tostring(err)
      end
      return
    end
    local function finish()
      if not F.gen_current(gen) or home_mode ~= 'follows' then return end
      F.follows_cache_write(rows)
      home_items = rows
      home_page = math.max(1, math.min(
        page_count_items(rows, 'series_list'), home_page))
      F.clear_loading('home')
      status = #rows == 0
        and 'No followed novel series. Use Search, or Recent.'
        or nil
      if F.invalidate_layout then F.invalidate_layout() end
      refresh()
      F.gc()
    end
    F.seed_follow_updates(rows, cached)
    if #rows == 0 then finish(); return end
    local now = now_sec()
    -- 2-day windows: a 4-day window can hit the events limit /
    -- ~128 KB cap and drop the newest releases from the tail
    local collected, windows_left = {}, 4
    local function events_done()
      local latest = {}
      for _, ev in ipairs(collected) do
        for _, k in ipairs(F.row_keys(ev)) do
          local cur = latest[k]
          if not cur or (ev.launch_t or 0) > (cur.launch_t or 0) then
            latest[k] = ev
          end
        end
      end
      F.ensure_download_history()
      for _, r in ipairs(rows) do
        local ev = nil
        for _, k in ipairs(F.row_keys(r)) do
          if latest[k] then ev = latest[k]; break end
        end
        if ev then
          local caught_up = ev.read or r.read
            or (ev.part_id and UI.downloaded_parts[tostring(ev.part_id)])
          if caught_up then
            r.update_sub, r.update_part_id = nil, nil
          else
            local when = ev.launch_t > 0
              and date_label(iso_date(ev.launch_t)) or ''
            r.update_sub = ev.what
              .. (when ~= '' and (' · ' .. when) or '')
            r.update_part_id = ev.part_id
          end
        end
        -- no event matched (window failed/empty/older than the
        -- fetch): keep the seeded cached update, never blank it
        r.sub = r.update_sub or r.author_sub or r.sub or ''
      end
      finish()
    end
    local function fetch_window(i)
      local wins = { { now - 7 * 86400, now - 5 * 86400 },
                     { now - 5 * 86400, now - 3 * 86400 },
                     { now - 3 * 86400, now - 86400 },
                     { now - 86400, now + 86400 } }
      if i > #wins then events_done(); return end
      api_get(F.events_path(wins[i][1], wins[i][2]),
        not cached and 'Loading latest updates...' or nil,
        function(data)
          if not F.gen_current(gen) then return end
          if data then
            for _, ev in ipairs(F.parse_events(data, true)) do
              collected[#collected + 1] = ev
            end
          end
          windows_left = windows_left - 1
          if windows_left > 0 then fetch_window(i + 1)
          else events_done() end
        end, { salvage_events = true })
    end
    fetch_window(1)
  end, { silent = cached ~= nil, keep_known = cached ~= nil })
end

-- Recent loads ONE day at a time: the events window is that single day,
-- small enough to arrive whole under the firmware's ~128 KB cap (the
-- salvage parser stays as a safety net). A day stepper (‹ Sat Dec 19 ›)
-- steps back/forward; forward stops at today. Releases are dated in
-- UTC, so in the small UTC hours (US evening, when today's UTC-dated
-- releases have not happened yet) the default day is yesterday UTC --
-- the label always shows weekday + date so there is no ambiguity.
C.WEEKDAYS = { 'Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat' }
C.MONTHS = { 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec' }

F.recent_day_epoch = function(offset)
  local now = now_sec()
  return math.floor(now / 86400) * 86400 + (offset or 0) * 86400
end

F.recent_day_label = function(offset)
  local epoch = F.recent_day_epoch(offset)
  local days = math.floor(epoch / 86400)
  local wd = C.WEEKDAYS[(days + 4) % 7 + 1]  -- 1970-01-01 was Thursday
  local iso = iso_date(epoch)
  local mo, d = iso:match('^%d+-(%d+)-(%d+)$')
  return wd .. ' ' .. C.MONTHS[tonumber(mo)] .. ' ' .. tonumber(d)
end

F.recent_default_offset = function()
  local hour = math.floor(now_sec() % 86400 / 3600)
  return hour < 6 and -1 or 0
end

-- auto=true only for a fresh open of Recent (tab tap / stepper
-- middle reset): if the current/default day has no releases yet,
-- open on the previous day instead. The stepper shows that date
-- and can step forward to today (explicit steps never fall back,
-- so an empty today stays visible when asked for).
local function load_recent(offset, auto)
  F.free_browse()  -- leaving Browse frees its catalog
  local gen = F.bump_gen()
  home_mode = 'recent'
  screen = 'home'
  if offset ~= nil then
    UI.recent_offset = math.min(0, offset)
  elseif auto or UI.recent_offset == nil then
    UI.recent_offset = F.recent_default_offset()
  end
  local day = F.recent_day_epoch(UI.recent_offset)
  local label = F.recent_day_label(UI.recent_offset)
  if followed_state ~= 'known' and followed_state ~= 'failed' then
    F.follows_cache_apply()  -- instant stars, if cached
  end
  -- instant render from the card cache (today/yesterday only);
  -- the refresh below is silent and updates in place. An empty
  -- cached day does not satisfy a fresh open: auto still checks
  -- for releases, then falls back to the previous day.
  local cached = F.recent_cache_read(iso_date(day))
  if auto and cached and #cached == 0 then cached = nil end
  local land_last = UI.recent_land_last
  if cached then
    home_items = cached
    home_page = land_last
      and page_count_items(cached, 'series_list') or 1
    UI.recent_land_last = nil
    UI.loading = nil
    status = #cached == 0
      and ('No prepub releases on ' .. label .. '.') or nil
    refresh()
  else
    home_items, home_page = {}, 1
    F.set_loading('home')
  end
  if followed_state ~= 'known' and followed_state ~= 'failed' then
    ensure_follows(function()
      load_recent(UI.recent_offset, auto) end)
    return
  end
  api_get(F.events_path(day, day + 86400),
    not cached and 'Loading recent releases...' or nil,
    function(data, err)
      if not F.gen_current(gen) or home_mode ~= 'recent' then return end
      if not data then
        F.clear_loading('home')
        if not cached then  -- cached rows stay up quietly
          status = 'Recent failed: ' .. tostring(err)
        end
        return
      end
      local rows = {}
      for _, r in ipairs(F.parse_events(data)) do
        -- keep only the selected day (launch dates are UTC); a missing
        -- launch is kept rather than silently dropped
        if r.launch_t == 0 or iso_date(r.launch_t) == iso_date(day) then
          r.launch_t = nil  -- bare row: day filter is done with it
          rows[#rows + 1] = r
        end
      end
      F.recent_cache_write(iso_date(day), rows)
      if auto and #rows == 0 then
        load_recent(UI.recent_offset - 1, false)
        return
      end
      F.clear_loading('home')
      home_items = rows
      -- rolling back a day lands on its last page, like paging
      -- back through one continuous list; a cache refresh keeps
      -- the page being read instead of snapping back to 1
      if land_last then
        home_page = page_count_items(rows, 'series_list')
      elseif cached then
        home_page = math.max(1, math.min(
          page_count_items(rows, 'series_list'), home_page))
      else
        home_page = 1
      end
      UI.recent_land_last = nil
      if #rows == 0 then
        status = 'No prepub releases on ' .. label .. '.'
      elseif data.salvaged then
        status = 'Recent list may be incomplete (reply was cut off).'
      else
        status = nil
      end
      if F.invalidate_layout then F.invalidate_layout() end
      refresh()
      F.gc()
      F.refresh_follows_stale()
    end, { salvage_events = true })
end

function load_home()
  if not token then screen = 'login'; return end
  if home_mode == 'recent' then load_recent() else load_follows() end
end

------------------------------------------------------------------ search series

-- Server-side search via POST /series SeriesQuery {query,type,sort};
-- fallback pages GET /series (limit/skip, pagination.lastPage) matching
-- titles locally. Capped so a search stays finite.
local function do_search(q)
  F.free_browse()  -- leaving Browse frees its catalog
  local gen = F.bump_gen()
  UI.search_term = q
  search_items, search_page, screen = {}, 1, 'search'
  F.set_loading('search')
  if followed_state ~= 'known' and followed_state ~= 'failed' then
    ensure_follows(function() do_search(q) end)
    return
  end
  local ql = q:lower()
  local rows = {}
  local local_page
  local function finish()
    if not F.gen_current(gen) then return end
    search_items, search_page, screen = rows, 1, 'search'
    F.clear_loading('search')
    status = #rows == 0 and 'No novel series matched. Try fewer words.' or nil
    F.gc()
  end
  -- SeriesQuery proto: query / type / sort / only_follows / only_catchups.
  -- Try the server-side search first; fall back to paging GET /series and
  -- matching titles locally if the JSON API rejects it.
  local function server_page(skip, pages_left)
    api_post('/series?limit=100&skip=' .. skip,
      { query = q, type = 'NOVEL', sort = 'AZ' }, 'Searching...',
      function(data, err)
        if not F.gen_current(gen) then return end
        if not data then
          if skip == 0 and #rows == 0 then local_page(0, 12)
          else finish() end
          return
        end
        local list = as_list(data, { 'series', 'items', 'data' })
        for _, sr in ipairs(list) do
          local r = series_row(sr)
          if r then rows[#rows + 1] = r end
        end
        local pg = type(data.pagination) == 'table' and data.pagination or {}
        if pg.lastPage ~= true and #list > 0 and pages_left > 1
          and #rows < 200 then
          server_page(skip + (tonumber(pg.limit) or #list), pages_left - 1)
        else
          finish()
        end
      end)
  end
  local_page = function(skip, pages_left)
    api_get('/series?limit=100&skip=' .. skip, 'Searching...', function(data, err)
      if not F.gen_current(gen) then return end
      if not data then
        if #rows > 0 then finish()
        else
          F.clear_loading('search')
          status = 'Search failed: ' .. tostring(err)
        end
        return
      end
      local list = as_list(data, { 'series', 'items', 'data' })
      for _, sr in ipairs(list) do
        local r = series_row(sr)
        if r and r.title:lower():find(ql, 1, true) then rows[#rows + 1] = r end
      end
      local pg = type(data.pagination) == 'table' and data.pagination or {}
      if pg.lastPage ~= true and #list > 0 and pages_left > 1 and #rows < 60 then
        local_page(skip + (tonumber(pg.limit) or #list), pages_left - 1)
      else
        finish()
      end
    end)
  end
  server_page(0, 3)
end

local function ask_search()
  ctx.input:text({ title = 'Search series by title', text = '', max_bytes = 128 },
    function(c, q)
      if type(q) == 'string' and q:match('%S') then
        do_search(q:gsub('^%s+', ''):gsub('%s+$', ''))
      end
      refresh()
    end)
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
F.browse_local_count = function()
  return page_count_items(browse_items, 'browse_list')
end
F.browse_local_page = function()
  local local_page = browse_page - (UI.browse_base_page or 1) + 1
  return math.max(1, math.min(F.browse_local_count(), local_page))
end
F.browse_last_loaded_page = function()
  return (UI.browse_base_page or 1) + F.browse_local_count() - 1
end

-- Total pages KNOWN so far (loaded window + recorded/prefetched
-- windows), and whether that total is exact (catalog end seen).
-- Pagination shows current/total-known with a + while more may
-- exist; the total grows as windows load.
F.browse_known_total = function()
  if UI.browse_total_pages then
    return UI.browse_total_pages, true
  end
  local known = F.browse_last_loaded_page()
  for _, w in ipairs(UI.browse_windows or {}) do
    known = math.max(known, (w.base_page or 1) + (w.pages or 1) - 1)
  end
  local nxt = UI.browse_next_window
  if nxt then
    known = math.max(known,
      (nxt.base_page or 1) + (nxt.pages or 1) - 1)
  end
  if browse_done then return F.browse_last_loaded_page(), true end
  return known, false
end

-- Record a window descriptor {start_skip, base_page, pages} so
-- paging back / fraction jumps can refetch it. Descriptors are
-- tiny; the windows themselves are never kept.
F.browse_record_window = function(win)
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
local function browse_fetch_window(start_skip, base_page, cb, background)
  local rows, positions, seen = {}, {}, {}
  local raw = 0          -- raw catalog items consumed
  local api_done = false
  local sort = UI.browse_sort or 'AZ'
  local function finish()
    -- trim to C.BROWSE_PAGES pages; the next window starts at
    -- the first trimmed item's catalog offset
    local starts = F.page_starts(rows, 'browse_list')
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
      if F.invalidate_layout then F.invalidate_layout() end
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
        if not browse_post_failed then
          -- SeriesQuery POST rejected: fall back to plain GET
          browse_post_failed = true
          chunk(tries)
          return
        end
        cb(nil, err)
        return
      end
      local list = as_list(data, { 'series', 'items', 'data' })
      for j, sr in ipairs(list) do
        local r = series_row(sr)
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
      if F.invalidate_layout then F.invalidate_layout() end
      if not api_done and tries > 1
          and page_count_items(rows, 'browse_list')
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
    if browse_post_failed then
      api_get('/series?limit=50&skip=' .. skip, 'Loading series...',
        handle, { on_supersede = superseded,
          background = background })
    else
      api_post('/series?limit=50&skip=' .. skip,
        { type = 'NOVEL', sort = sort }, 'Loading series...', handle,
        { on_supersede = superseded, background = background })
    end
  end
  chunk(40)
end

-- Install a fetched window as the loaded one, landing on local
-- page `local_page` ('last' for its final page). The replaced
-- window is freed (only its descriptor survives).
F.browse_install = function(win, local_page)
  browse_items, browse_seen = win.items, win.seen
  browse_skip, browse_done = win.next_skip, win.done
  UI.browse_start_skip, UI.browse_base_page =
    win.start_skip, win.base_page
  UI.browse_next_window, UI.browse_prefetching = nil, nil
  UI.browse_index, UI.browse_index_n = nil, nil
  F.browse_record_window(win)
  local lp = local_page == 'last' and win.pages
    or math.max(1, math.min(win.pages, local_page or 1))
  browse_page = win.base_page + lp - 1
  if F.invalidate_layout then F.invalidate_layout() end
  F.gc()
end

-- Prefetch the next window once the user reaches the last
-- loaded page, so paging past the end is instant. The buffer
-- is one window of bare rows; it is dropped on any jump, sort
-- change, or leaving Browse.
F.browse_maybe_prefetch = function()
  if screen ~= 'browse' or browse_done or UI.browse_loading
      or UI.browse_prefetching or UI.browse_next_window
      or #browse_items == 0 then
    return
  end
  if F.browse_local_page() < F.browse_local_count() then return end
  UI.browse_prefetching = true
  local from_skip, sort = browse_skip, UI.browse_sort
  browse_fetch_window(browse_skip, F.browse_last_loaded_page() + 1,
    function(win)
      UI.browse_prefetching = nil
      if win and screen == 'browse' and browse_skip == from_skip
          and UI.browse_sort == sort then
        UI.browse_next_window = win
        F.browse_record_window(win)
      end
    end, true)  -- background: yields to any navigation
end

-- Fetch + install a window, landing per `land` (local page
-- number, 'last', or a letter to land on). cb(ok) after.
local function browse_go_window(start_skip, base_page, land, cb)
  UI.browse_loading = true
  local gen = UI.gen
  browse_fetch_window(start_skip, base_page, function(win, err)
    UI.browse_loading = nil
    UI.browse_wait = nil
    if not F.gen_current(gen) or screen ~= 'browse' then
      if cb then cb(false) end
      return
    end
    if not win then
      status = 'Browse failed: ' .. tostring(err)
      F.clear_loading('browse')
      UI.rail_target, UI.rail_target_frac = nil, nil
      UI.browse_letter, UI.browse_fraction = nil, nil
      refresh()
      if cb then cb(false) end
      return
    end
    local lp = land
    if type(land) == 'string' and #land == 1 then
      lp = F.browse_letter_page(win.items, land) or win.pages
    end
    F.browse_install(win, lp)
    F.clear_loading('browse')
    refresh()
    F.browse_maybe_prefetch()
    if cb then cb(true) end
  end)
end

local function open_browse()
  local gen = F.bump_gen()
  screen = 'browse'
  status = nil
  if #browse_items == 0 then F.set_loading('browse') end
  ensure_follows(function()
    if not F.gen_current(gen) then return end  -- switched away
    if #browse_items > 0 then
      F.clear_loading('browse')
      F.browse_maybe_prefetch()
      refresh()
    elseif not UI.browse_loading then
      browse_go_window(0, 1, 1)
    end
  end)
end

-- Sort toggle: A-Z / Newest, persisted. Switching frees the
-- window and reloads from the start in the new order.
F.set_browse_sort = function(sort)
  if sort ~= 'AZ' and sort ~= 'NEWEST' then return end
  if UI.browse_sort == sort and #browse_items > 0 then return end
  UI.browse_sort = sort
  save_config()
  F.cancel_pending()
  F.free_browse()
  open_browse()
end

F.browse_initial = function(title)
  local c = tostring(title or ''):match('[%a%d]')
  return c and c:upper() or '#'
end

-- first item index per initial letter in the LOADED window
F.browse_letter_index = function()
  if UI.browse_index and UI.browse_index_n == #browse_items
    and UI.browse_index_items == browse_items then
    return UI.browse_index
  end
  local idx = {}
  for i, r in ipairs(browse_items) do
    local c = F.browse_initial(r.title)
    if c ~= '#' and not idx[c] then idx[c] = i end
  end
  UI.browse_index, UI.browse_index_n = idx, #browse_items
  UI.browse_index_items = browse_items
  return idx
end

-- local page holding the first item at/after `letter` in items,
-- or nil when the letter starts past these items
F.browse_letter_page = function(items, letter)
  local target = nil
  for i, r in ipairs(items) do
    if F.browse_initial(r.title) >= letter then
      target = i
      break
    end
  end
  if not target then return nil end
  local starts = F.page_starts(items, 'browse_list')
  for p = #starts, 1, -1 do
    if starts[p] <= target then return p end
  end
  return 1
end

-- Scan windows (discarding each) until `accept(win)` is true or
-- the catalog ends; the accepted/final window stays installed.
-- Starts at (start_skip, base_page); land is per browse_go_window.
local function browse_scan(start_skip, base_page, accept, land, cb)
  UI.browse_loading = true
  local gen = UI.gen
  browse_fetch_window(start_skip, base_page, function(win, err)
    UI.browse_loading = nil
    if not F.gen_current(gen) or screen ~= 'browse' then
      UI.browse_letter, UI.browse_fraction = nil, nil
      if cb then cb(false) end
      return
    end
    if not win then
      status = 'Browse failed: ' .. tostring(err)
      F.clear_loading('browse')
      UI.rail_target, UI.rail_target_frac = nil, nil
      UI.browse_letter, UI.browse_fraction = nil, nil
      refresh()
      if cb then cb(false) end
      return
    end
    F.browse_record_window(win)
    if accept(win) or win.done then
      local lp = land
      if type(land) == 'string' and #land == 1 then
        lp = F.browse_letter_page(win.items, land) or win.pages
      elseif land == 'scan_end' then
        lp = win.pages
      end
      F.browse_install(win, lp)
      F.clear_loading('browse')
      refresh()
      F.browse_maybe_prefetch()
      if cb then cb(true) end
    else
      -- discard this window and scan the next
      browse_scan(win.next_skip, win.base_page + win.pages,
        accept, land, cb)
    end
  end)
end

-- A-Z rail jump. Lands in the loaded window when the letter is
-- there; otherwise scans forward (or from the start, when the
-- letter is before the window) window by window. Returns true
-- when landed by return time, false while scanning.
F.browse_jump = function(letter)
  if #browse_items > 0 then
    local first = F.browse_initial(browse_items[1].title)
    local lp = F.browse_letter_page(browse_items, letter)
    if lp and first <= letter then
      browse_page = (UI.browse_base_page or 1) + lp - 1
      F.browse_maybe_prefetch()
      return true
    end
    if not lp and browse_done and first <= letter then
      browse_page = F.browse_last_loaded_page()
      return true
    end
  end
  UI.browse_letter = letter
  F.set_loading('browse')
  local start_skip, base_page = 0, 1
  if #browse_items > 0
      and F.browse_initial(browse_items[1].title) <= letter
      and not browse_done then
    start_skip = browse_skip
    base_page = F.browse_last_loaded_page() + 1
  end
  local landed = false
  browse_scan(start_skip, base_page, function(win)
    return F.browse_letter_page(win.items, letter) ~= nil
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
F.browse_fraction = function(frac)
  frac = math.max(0, math.min(1, frac or 0))
  if frac == 0 then
    if (UI.browse_start_skip or 0) == 0 and #browse_items > 0 then
      browse_page = 1
      return true
    end
    UI.browse_fraction = frac
    F.set_loading('browse')
    local landed = false
    browse_go_window(0, 1, 1, function(ok)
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
        and #browse_items > 0 then
      browse_page = desc.base_page
        + math.min(lp, F.browse_local_count()) - 1
      F.browse_maybe_prefetch()
      return true
    end
    UI.browse_fraction = frac
    F.set_loading('browse')
    local landed = false
    browse_go_window(desc.start_skip, desc.base_page, lp,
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
  F.set_loading('browse')
  local start_skip, base_page = 0, 1
  if #browse_items > 0 and not browse_done then
    start_skip = browse_skip
    base_page = F.browse_last_loaded_page() + 1
  end
  local landed = false
  browse_scan(start_skip, base_page, function() return false end,
    'scan_end', function(ok)
      if ok then landed = go_target() end
      UI.browse_fraction = nil
    end)
  return landed
end

local function browse_next()
  if F.browse_local_page() < F.browse_local_count() then
    browse_page = browse_page + 1
    F.browse_maybe_prefetch()  -- reaching last page fetches next
  elseif not browse_done then
    if UI.browse_next_window then
      F.browse_install(UI.browse_next_window, 1)
      F.browse_maybe_prefetch()
    elseif UI.browse_prefetching or UI.browse_loading then
      UI.browse_wait = true  -- popup until the window lands
      refresh()
      local function check()
        if screen ~= 'browse' then UI.browse_wait = nil; return end
        if UI.browse_next_window then
          UI.browse_wait = nil
          F.browse_install(UI.browse_next_window, 1)
          refresh()
          F.browse_maybe_prefetch()
        elseif UI.browse_prefetching or UI.browse_loading then
          if ctx.after then
            pcall(function() ctx:after(250, check) end)
          end
        else
          UI.browse_wait = nil
          browse_next()
        end
      end
      check()
    else
      UI.browse_wait = true
      refresh()
      browse_go_window(browse_skip,
        F.browse_last_loaded_page() + 1, 1)
    end
  end
end

local function browse_prev()
  if F.browse_local_page() > 1 then
    browse_page = browse_page - 1
  elseif (UI.browse_base_page or 1) > 1 then
    -- paging back past the window: refetch the earlier window
    -- (descriptor if recorded, else estimate one window back)
    local desc = nil
    for _, w in ipairs(UI.browse_windows or {}) do
      if w.base_page < (UI.browse_base_page or 1) then desc = w end
    end
    local start_skip = desc and desc.start_skip
      or math.max(0, (UI.browse_start_skip or 0) - #browse_items)
    local base_page = desc and desc.base_page
      or math.max(1, (UI.browse_base_page or 1) - C.BROWSE_PAGES)
    UI.browse_wait = true
    F.set_loading('browse')
    refresh()
    browse_go_window(start_skip, base_page, 'last')
  end
end

-- compat: fetch + install the next window (rail-tap fallback)
local function load_browse_more(on_done)
  if browse_done then if on_done then on_done() end; return end
  if UI.browse_loading then if on_done then on_done() end; return end
  browse_go_window(browse_skip, F.browse_last_loaded_page() + 1, 1,
    function() if on_done then on_done() end end)
end


------------------------------------------------------------------ series: volumes and parts

-- sub-line for a volume row: how many parts, and how many are
-- readable now. Counts come from parts embedded in the series
-- reply, from a count field on the volume, or from the silent
-- per-volume count fetch (F.count_availability) -- which keeps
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
F.avail_line = function(avail, counted, planned, expired, unreleased)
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
F.count_rows = function(parts)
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

local function volume_sub(vrow)
  local parts = vrow.parts_rows or {}
  local planned = vrow.total_parts
  if #parts > 0 then planned = math.max(planned or 0, #parts) end
  if not planned or planned == 0 then return '' end
  local avail, expired, counted = vrow.avail_count,
    vrow.expired_count, vrow.counted_parts
  local unreleased = vrow.unreleased_count
  if avail == nil and #parts > 0 then
    avail, expired, unreleased = F.count_rows(parts)
    counted = #parts
  end
  if avail == nil then
    -- counts not fetched yet: planned total is all we know
    return planned .. (planned == 1 and ' part' or ' parts')
  end
  return F.avail_line(avail, counted or planned, planned,
    expired, unreleased)
end

-- Count readable/expired parts in a raw parts list WITHOUT
-- retaining any part row: transient rows are built, counted and
-- dropped (stripped-field discipline; only numbers survive).
F.count_parts = function(list, series_id, vrow)
  local rows, seen = {}, {}
  for _, p in ipairs(list or {}) do
    local r = part_row(p, series_id, vrow)
    if r and not seen[r.part_id] then
      seen[r.part_id] = true
      rows[#rows + 1] = r
    end
  end
  local avail, expired, unreleased = F.count_rows(rows)
  return avail, expired, #rows, unreleased
end

-- Distinguishing volume label: full title minus the repeated
-- series prefix (arc/part kept), plus a separate subtitle field
-- when the API carries one. Shared by rows, EPUB filename/title,
-- and the completion message so restarted numbering (Bookworm
-- Part 1 Volume 1 vs Part 2 Volume 1) never collides.
F.volume_label = function(r)
  local t = tostring(r.title or '')
  if series_title ~= '' and t:sub(1, #series_title) == series_title then
    local rest = t:sub(#series_title + 1):gsub('^%s*[:%-]?%s*', '')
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
F.creator_string = function(t)
  local creators = type(t) == 'table'
    and field(t, { 'creators', 'author' }) or nil
  if type(creators) == 'table' then
    local first = nil
    for _, c in ipairs(creators) do
      if type(c) == 'table' then
        local name, role = field(c, { 'name' }), field(c, { 'role' })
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
F.cover_string = function(t)
  if type(t) ~= 'table' then return nil end
  if type(t.cover) == 'table' then
    local u = field(t.cover, { 'coverUrl', 'url', 'src' })
    if u then return tostring(u) end
  end
  local u = field(t, { 'coverUrl', 'cover', 'thumbnail', 'image' })
  if type(u) == 'string' and u:match('^https?://') then return u end
  return nil
end

-- Series screen rows are VOLUMES ONLY. Parts live in each volume row's
-- parts_rows and show on the volume screen. (v0.3.4 interleaved parts
-- into this list and load_volume_parts inserted them again on every
-- tap, so the list grew duplicate part rows and pages each visit.)
local function build_series_rows(data, series_id)
  local rows = {}
  local volumes = as_list(data, { 'volumes' })
  if type(data) == 'table' and type(data.series) == 'table' then
    -- detail page: keep only bare strings, never the raw object.
    -- This is the one description held, for the open series only.
    series_title = title_of(data.series)
    series_desc = desc_of(data.series) or series_desc
    if series_desc then UI.series_desc_tried = true end
    local slug = field(data.series, { 'slug' })
    if slug then series_slug_current = tostring(slug) end
    series_creator = F.creator_string(data.series) or series_creator
    local f = field(data.series, { 'following' })
    if f ~= nil then series_following = f == true end
  end
  if #volumes == 0 and type(data) == 'table' and type(data.parts) == 'table' then
    -- parts-only reply (no volume grouping): list the parts directly
    for _, p in ipairs(data.parts) do
      local r = part_row(p, series_id)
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
      local total = tonumber(field(vol,
        { 'totalParts', 'total_parts', 'partCount', 'partsCount', 'numParts' }))
      local pub = field(vol, { 'publishing', 'publishingDate' })
      local vnum = field(vol, { 'volumeNumber', 'number', 'num' })
      local vrow = {
        kind = 'vol', title = title_of(vol), sub = '',
        read = F.read_flag(vol) or nil,
        volume_id = id_of(vol), series_id = series_id,
        total_parts = total, loaded = false, parts_rows = {},
        -- bare fields the volume/download pages need; the raw
        -- volume object and its description are NOT retained
        -- (description is fetched when the volume opens)
        publishing = pub and tostring(pub) or nil,
        -- bare arc/subtitle string when the API carries one
        -- separately from the title (distinguishes restarted
        -- volume numbering); the raw object is never retained
        subtitle = (function()
          local s = field(vol, { 'subtitle', 'arc', 'arcTitle',
            'arc_title', 'partTitle', 'part_title' })
          return s and tostring(s) or nil
        end)(),
        owned = field(vol, { 'owned' }) == true or nil,
        creator = F.creator_string(vol),
        cover_url = F.cover_string(vol),
        vol_num = tonumber(vnum) and math.floor(tonumber(vnum)) or nil,
      }
      local seen = {}
      for _, p in ipairs(parts) do
        local r = part_row(p, series_id, vrow)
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
          F.count_rows(vrow.parts_rows)
        vrow.avail_count, vrow.expired_count = avail, expired
        vrow.unreleased_count = unreleased
        vrow.counted_parts = #vrow.parts_rows
      else
        -- a count carried on the volume object itself, if any
        local ac = tonumber(field(vol, { 'availableParts',
          'readableParts', 'availableCount', 'partsAvailable' }))
        if ac then
          vrow.avail_count = math.floor(ac)
          vrow.counted_parts = total
          vrow.expired_count = 0
        end
      end
      vrow.sub = volume_sub(vrow)
      rows[#rows + 1] = vrow
    end
  end
  return rows
end

-- Description detail, fetched only on the page that shows it and
-- tolerant of failure (no description is a fine outcome; an error
-- status for a missing synopsis is not). Silent: no busy label.
F.fetch_series_desc = function(gen, sid, on_done)
  if series_desc or UI.series_desc_tried then
    UI.series_desc_tried = true
    if on_done then on_done() end
    return
  end
  if UI.series_desc_loading then return end  -- its on_done runs
  UI.series_desc_loading = true
  api_get('/series/' .. url_encode(sid), nil, function(data)
    UI.series_desc_loading = nil
    if not F.gen_current(gen) or series_id_current ~= sid then
      if on_done then on_done() end
      return
    end
    -- resolved either way: with a description the fixed reserve
    -- stays; without one it collapses instead of skeletoning
    -- forever
    UI.series_desc_tried = true
    if data then
      local sr = type(data.series) == 'table' and data.series or data
      series_desc = desc_of(sr) or series_desc
      local slug = field(sr, { 'slug' })
      if slug then series_slug_current = tostring(slug) end
      series_creator = F.creator_string(sr) or series_creator
      local f = field(sr, { 'following' })
      if f ~= nil then series_following = f == true end
    end
    F.gc()
    refresh()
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
-- its parts (F.open_volume). Only the open series' counts are
-- kept in memory (UI.avail_cache, numbers only); the file is
-- pruned to fresh entries and capped on every write.
F.avail_cache_read = function()
  local map, now = {}, now_sec()
  local raw = store_read('avail-cache.txt')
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

F.avail_cache_flush = function()
  local map = F.avail_cache_read()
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
  store_write('avail-cache.txt', table.concat(lines, '\n') .. '\n')
end

-- Remember one row's counts (in memory + file). flush=false
-- batches: the caller flushes once.
F.avail_cache_store = function(row, flush)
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
    epoch = now_sec() }
  if flush ~= false then F.avail_cache_flush() end
end

-- Apply fresh cached counts to a series' volume rows; rows that
-- arrived WITH counts (aggregate parts) refresh the cache.
-- UI.avail_cache ends holding only this series' counts.
F.avail_cache_apply = function(rows)
  local map = F.avail_cache_read()
  UI.avail_cache = {}
  local changed = false
  for _, r in ipairs(rows or {}) do
    if r.kind == 'vol' and r.volume_id then
      local vid = tostring(r.volume_id)
      if r.avail_count ~= nil and (r.counted_parts or 0) > 0 then
        F.avail_cache_store(r, false)
        changed = true
      elseif map[vid] then
        local e = map[vid]
        UI.avail_cache[vid] = e
        r.avail_count, r.expired_count = e.avail, e.expired
        r.unreleased_count = e.unreleased
        r.counted_parts = e.counted
        r.total_parts = math.max(r.total_parts or 0, e.total)
        r.sub = volume_sub(r)
      end
    end
  end
  if changed then F.avail_cache_flush() end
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
F.count_availability = function(gen, sid, on_done)
  if screen ~= 'series' or series_id_current ~= sid
    or not F.gen_current(gen) then return end
  if UI.avail_counting == sid then return end
  if UI.desc_prefetching == sid then
    UI.series_bg_again = true  -- prefetch chain re-runs us after
    return
  end
  if pending and not pending.background then return end
  local target = nil
  local visible = F.page_rows
    and F.page_rows(series_rows, series_page, 'series_rows') or {}
  for _, pr in ipairs(visible) do
    local r = pr.item
    if r.kind == 'vol' and r.volume_id and r.avail_count == nil
      and not r.count_tried and (r.total_parts or 0) > 0
      and #(r.parts_rows or {}) == 0 then
      target = r; break
    end
  end
  if not target then
    if UI.avail_done_n then UI.avail_done_n = nil; refresh() end
    if on_done then on_done() end
    return
  end
  UI.avail_counting = sid
  target.count_tried = true
  api_get('/volumes/' .. url_encode(target.volume_id)
    .. '/parts?limit=100', nil, function(data, err)
    if UI.avail_counting == sid then UI.avail_counting = nil end
    if not F.gen_current(gen) or screen ~= 'series'
      or series_id_current ~= sid then
      target.count_tried = nil  -- resume on return to the series
      return
    end
    if not data then
      if tostring(err):find('occupied', 1, true) then
        target.count_tried = nil  -- transient: retry on return
      end
      F.gc()
      if on_done then on_done() end
      return  -- endpoint failed: leave bare counts, stop the chain
    end
    local avail, expired, counted, unreleased = F.count_parts(
      as_list(data, { 'parts', 'items', 'data' }), sid, target)
    if counted > 0 then
      target.avail_count, target.expired_count = avail, expired
      target.unreleased_count = unreleased
      target.counted_parts = counted
      target.total_parts = math.max(target.total_parts or 0, counted)
      target.sub = volume_sub(target)
      F.avail_cache_store(target)
      if F.invalidate_layout then F.invalidate_layout() end
      UI.avail_done_n = (UI.avail_done_n or 0) + 1
      -- progressive but throttled redraws (e-ink): first count,
      -- then every fourth; the final one always lands below
      if UI.avail_done_n == 1 or UI.avail_done_n % 4 == 0 then
        refresh()
      end
    end
    F.gc()  -- raw parts reply is done with; rows were stripped
    F.count_availability(gen, sid, on_done)  -- next visible volume
  end, { background = true, on_supersede = function()
    if UI.avail_counting == sid then UI.avail_counting = nil end
    target.count_tried = nil  -- interrupted: retry on return
  end })
end

F.fetch_volume_desc = function(row, gen, on_done)
  if row.desc or row.desc_tried or not row.volume_id then
    if on_done then on_done() end
    return
  end
  row.desc_tried = true
  row.desc_loading = true
  api_get('/volumes/' .. url_encode(row.volume_id), nil,
    function(data)
      row.desc_loading = nil
      if data then
        local vol = type(data.volume) == 'table' and data.volume or data
        row.desc = desc_of(vol) or row.desc
        row.creator = row.creator or F.creator_string(vol)
        row.cover_url = row.cover_url or F.cover_string(vol)
        local pub = field(vol, { 'publishing', 'publishingDate' })
        if pub and not row.publishing then
          row.publishing = tostring(pub)
        end
        if field(vol, { 'owned' }) == true then row.owned = true end
      end
      F.gc()
      if on_done then on_done() end
      refresh()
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
F.trim_volume_descs = function()
  local keep = {}
  if current_vol then keep[current_vol] = true end
  if F.page_rows then
    for _, page in ipairs({ series_page, series_page + 1 }) do
      for _, pr in ipairs(F.page_rows(
          series_rows, page, 'series_rows')) do
        keep[pr.item] = true
      end
    end
  end
  local held = 0
  for _, r in ipairs(series_rows) do
    if r.desc then held = held + 1 end
  end
  if held <= C.DESC_PREFETCH_MAX then return end
  for _, r in ipairs(series_rows) do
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
-- F.trim_volume_descs. Runs after visible-page counting.
F.prefetch_volume_descs = function(gen, sid)
  if screen ~= 'series' or series_id_current ~= sid
    or not F.gen_current(gen) then return end
  if UI.desc_prefetching == sid then return end
  if UI.avail_counting == sid then
    UI.series_bg_again = true
    return
  end
  if pending and not pending.background then return end
  local target = nil
  for _, page in ipairs({ series_page, series_page + 1 }) do
    for _, pr in ipairs(F.page_rows(
        series_rows, page, 'series_rows')) do
      local r = pr.item
      if r.kind == 'vol' and r.volume_id
          and not r.desc and not r.desc_tried then
        target = r; break
      end
    end
    if target then break end
  end
  if not target then
    F.trim_volume_descs()
    if UI.series_bg_again then
      UI.series_bg_again = nil
      F.series_background(gen, sid)
    end
    return
  end
  UI.desc_prefetching = sid
  F.fetch_volume_desc(target, gen, function()
    if UI.desc_prefetching == sid then
      UI.desc_prefetching = nil
    end
    if screen ~= 'series' or series_id_current ~= sid
        or not F.gen_current(gen) then
      return  -- navigation won; resumes on return
    end
    if pending and not pending.background then return end
    F.trim_volume_descs()
    F.prefetch_volume_descs(gen, sid)
  end)
end

-- Series-screen background work, in order: count the visible
-- page's availability, then prefetch visible/next volume
-- descriptions. Either chain yields to navigation.
F.series_background = function(gen, sid)
  F.count_availability(gen, sid, function()
    F.prefetch_volume_descs(gen, sid)
  end)
end

local function open_series(series_id, title, back, following, slug)
  if not series_id then status = 'No series id for that row.'; return end
  F.free_browse()  -- opening a series leaves Browse: free catalog
  preview_pages, desc_pages = {}, {}
  UI.preview_desc = {}
  local gen = F.bump_gen()
  series_title = title or 'Series'
  series_id_current = series_id
  series_creator, series_desc = nil, nil
  UI.series_desc_tried, UI.series_desc_loading = nil, nil
  UI.desc_prefetching, UI.series_bg_again = nil, nil
  series_slug_current = slug and tostring(slug) or nil
  series_following = following
  series_back = back or 'home'
  series_rows, series_page = {}, 1
  current_vol, menu_part, menu_vol = nil, nil, nil
  screen = 'series'
  F.set_loading('series')
  api_get('/series/' .. url_encode(series_id) .. '/aggregate', 'Loading series...',
    function(data, err)
      if not F.gen_current(gen)
        or series_id_current ~= series_id then return end
      if data then
        local rows = build_series_rows(data, series_id)
        if #rows > 0 then
          series_rows = rows
          F.avail_cache_apply(series_rows)
          F.clear_loading('series')
          F.gc()  -- aggregate raw reply is done with
          F.fetch_series_desc(gen, series_id, function()
            F.series_background(gen, series_id)
          end)
          return
        end
      end
      api_get('/series/' .. url_encode(series_id) .. '/volumes?limit=100', 'Loading volumes...',
        function(data2, err2)
          if not F.gen_current(gen)
            or series_id_current ~= series_id then return end
          F.clear_loading('series')
          if data2 then
            series_rows = build_series_rows(data2, series_id)
            F.avail_cache_apply(series_rows)
            if #series_rows == 0 then
              UI.series_desc_tried = true
              status = 'No volumes in the reply.'
            else
              F.fetch_series_desc(gen, series_id, function()
            F.series_background(gen, series_id)
          end)
            end
          else
            UI.series_desc_tried = true
            status = 'Series failed: ' .. tostring(err2 or err)
          end
          F.gc()
        end)
    end)
end

-- Fetch a volume's parts into its own parts_rows, REPLACING whatever
-- was there (deduped by part id). Never touches series_rows: the series
-- list is volumes only and must come back from Back exactly as it was.
-- Runs on EVERY volume open (fresh check): buying a part on the
-- J-Novel site makes it readable, so cached/aggregate counts can
-- under-report. A failed refresh keeps the rows already shown.
local function load_volume_parts(row, on_done)
  if not row.volume_id then
    F.clear_loading('volume')
    UI.volume_refreshing = nil
    status = 'No volume id.'
    if on_done then on_done(false) end
    return
  end
  local gen = UI.gen
  local finished = false
  local function finish(ok)
    if finished then return end
    finished = true
    if current_vol == row then UI.volume_refreshing = nil end
    if on_done then on_done(ok) end
  end
  api_get('/volumes/' .. url_encode(row.volume_id) .. '/parts?limit=100', 'Loading parts...',
    function(data, err)
      local current = F.gen_current(gen) and screen == 'volume'
        and current_vol == row
      if current then F.clear_loading('volume') end
      if not data then
        -- refresh failed but rows are already on screen: keep
        -- them quietly; only an empty volume gets the error
        if current and #(row.parts_rows or {}) == 0 then
          status = 'Parts failed: ' .. tostring(err)
        end
        F.gc()
        finish(false)
        return
      end
      local fresh, seen = {}, {}
      for _, p in ipairs(as_list(data, { 'parts', 'items', 'data' })) do
        local r = part_row(p, row.series_id, row, true)  -- open volume: part descs kept, freed on leaving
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
        local avail, expired, unreleased = F.count_rows(fresh)
        row.avail_count, row.expired_count = avail, expired
        row.unreleased_count = unreleased
        row.counted_parts = #fresh
        row.total_parts = math.max(row.total_parts or 0, #fresh)
        F.avail_cache_store(row)  -- fresh counts refresh the cache
      end
      row.sub = volume_sub(row)
      if current and #fresh == 0 then
        status = 'No parts in the reply for that volume.'
      end
      F.gc()
      finish(true)
    end, { on_supersede = function() finish(false) end })
end

-- Free the one volume's descriptions (its own + its parts').
F.strip_volume_desc = function(row)
  if not row then return end
  row.desc, row.desc_tried, row.desc_loading = nil, nil, nil
  for _, r in ipairs(row.parts_rows or {}) do
    r.desc, r.desc_tried = nil, nil
  end
  UI.desc_cache_text, UI.desc_cache_lines = nil, nil
end

-- Free only a volume's PART descriptions; its own description
-- stays prefetched (bounded by F.trim_volume_descs) so
-- returning to the volume never shifts rows.
F.strip_part_descs = function(row)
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
F.open_volume = function(row)
  UI.title_expanded, UI.title_expanded_key = nil, nil
  for _, r in ipairs(series_rows) do
    if r ~= row then F.strip_part_descs(r) end
  end
  current_vol, volume_page, screen = row, 1, 'volume'
  F.trim_volume_descs()
  status = nil
  local gen = F.bump_gen()
  F.cancel_pending()
  UI.volume_refreshing = true
  if #(row.parts_rows or {}) == 0 then F.set_loading('volume') end
  load_volume_parts(row, function(ok)
    if screen == 'volume' and current_vol == row then
      F.fetch_volume_desc(row, gen)
    end
  end)
end

-- Follow/unfollow: PUT /me/follow/{id} to follow, DELETE to unfollow
-- (confirmed in gvellut/jncep's client; no body). The star flips
-- immediately (optimistic) and reverts if the request fails; a
-- 409 means the server already has us following, so sync to that.
local function toggle_follow()
  if not series_id_current or UI.follow_pending then return end
  local sid = series_id_current
  local slug = series_slug_current
  local prev = series_following
  local want = not prev
  -- optimistic: flip the star (and list markers) right away,
  -- while the request is still processing
  UI.follow_pending = sid
  series_following = want
  sync_follow_state(sid, slug, want)
  refresh()
  local function revert()
    if UI.follow_pending == sid then UI.follow_pending = nil end
    if series_id_current == sid then series_following = prev end
    sync_follow_state(sid, slug, prev)
  end
  request({ url = API .. '/me/follow/' .. url_encode(sid),
      method = want and 'PUT' or 'DELETE', auth = true,
      on_supersede = revert },
    want and 'Following...' or 'Unfollowing...', function(resp, err, code)
      if UI.follow_pending == sid then UI.follow_pending = nil end
      local msg
      if resp or code == 409 then
        local final = want or code == 409
        if series_id_current == sid then series_following = final end
        sync_follow_state(sid, slug, final)
        follows_stale = true
        if not final then F.follows_cache_remove(sid, slug) end
        msg = final and 'Following this series.' or 'Unfollowed.'
      else
        revert()  -- failed: change the star back
        msg = (want and 'Follow failed: ' or 'Unfollow failed: ')
          .. tostring(err)
      end
      if screen == 'series' and series_id_current == sid then
        if UI.loading == 'series' then
          -- the toggle superseded the aggregate load; restart it
          -- so the volume list still arrives
          open_series(sid, series_title, series_back,
            series_following, slug)
        end
        status = msg
        -- a count fetch superseded by the toggle resumes now
        F.series_background(UI.gen, sid)
      end
      refresh()
    end)
end

local function back_home()
  screen = 'home'
  if follows_stale then
    follows_stale = false
    load_home()
  end
end

------------------------------------------------------------------ XHTML helpers

local function utf8_char(n)
  if n < 128 then return string.char(n) end
  if n < 2048 then
    return string.char(192 + math.floor(n / 64), 128 + n % 64)
  end
  if n < 65536 then
    return string.char(224 + math.floor(n / 4096),
      128 + math.floor(n / 64) % 64, 128 + n % 64)
  end
  return string.char(240 + math.floor(n / 262144),
    128 + math.floor(n / 4096) % 64, 128 + math.floor(n / 64) % 64, 128 + n % 64)
end

------------------------------------------------------------------ EPUB download
-- Assemble a volume's available prepub parts into an EPUB on the card, the
-- way desktop tools do: fetch each part's XHTML, localize its images, wrap
-- with container/OPF/nav. The ZIP is stored (uncompressed) and written
-- incrementally to Downloads, one part at a time, so memory stays bounded
-- by a single part. Behaviour mirrors gvellut/jncep (facts only).

local epub_job = nil

local function xml_escape(s)
  return (tostring(s or ''):gsub('[&<>"]', {
    ['&'] = '&amp;', ['<'] = '&lt;', ['>'] = '&gt;', ['"'] = '&quot;' }))
end

-- a name the card accepts (FAT): no / \ : * ? " < > | or controls, no
-- trailing dot/space, capped on a UTF-8 boundary, extension kept
local function safe_filename(name, max)
  max = max or 110
  local s = tostring(name or ''):gsub('[%z\1-\31\127\\/:%*%?"<>|]', '_')
  s = s:gsub('^[%. ]+', ''):gsub('[%. ]+$', '')
  if #s > max then
    local ext = s:match('(%.[^.]+)$') or ''
    if #ext > 10 then ext = '' end
    local cut = max - #ext
    while cut > 0 do
      local b = s:byte(cut + 1) or 0
      if b >= 0x80 and b < 0xC0 then cut = cut - 1 else break end
    end
    s = s:sub(1, cut):gsub('[%. ]+$', '') .. ext
  end
  if s == '' then s = 'book.epub' end
  return s
end

-- CRC32 kept as two 16-bit halves: firmware integers may be 32-bit, and a
-- signed CRC would break shifts/comparisons. All values here stay < 2^31.
local crc_table = nil
local function crc32(data)
  if not crc_table then
    crc_table = {}
    for i = 0, 255 do
      local hi, lo = 0, i
      for _ = 1, 8 do
        local odd = lo % 2 == 1
        lo = (hi % 2) * 32768 + lo // 2
        hi = hi // 2
        if odd then hi = hi ~ 0xEDB8; lo = lo ~ 0x8320 end
      end
      crc_table[i] = { hi, lo }
    end
  end
  local hi, lo = 0xFFFF, 0xFFFF
  for i = 1, #data do
    local t = crc_table[(lo % 256) ~ data:byte(i)]
    local shifted_lo = (hi % 256) * 256 + lo // 256
    hi = t[1] ~ (hi // 256)
    lo = t[2] ~ shifted_lo
  end
  return hi ~ 0xFFFF, lo ~ 0xFFFF
end

local function u16le(n) return string.char(n % 256, (n // 256) % 256) end
local function u32le(n)
  return string.char(n % 256, (n // 256) % 256, (n // 65536) % 256,
    (n // 16777216) % 256)
end
local function crc_bytes(hi, lo)
  return string.char(lo % 256, lo // 256, hi % 256, hi // 256)
end

-- append bytes to the job's target file, chunked under the largest write
local function epub_write(job, data)
  local pos = 1
  while pos <= #data do
    local chunk = data:sub(pos, pos + 199999)
    local ok, res, err = pcall(function()
      if job.started then return job.folder:append(job.target, chunk)
      else return job.folder:write(job.target, chunk) end
    end)
    if not ok or res == false or (res == nil and err ~= nil) then
      job.write_error = tostring(err or res or 'io_error')
      return nil, job.write_error
    end
    job.started = true
    job.offset = job.offset + #chunk
    pos = pos + #chunk
  end
  return true
end

-- one stored ZIP entry; records central-directory info in job.entries
local function zip_entry(job, name, data)
  local hi, lo = crc32(data)
  local header = 'PK\3\4' .. u16le(20) .. u16le(0x0800) .. u16le(0)
    .. u16le(0) .. u16le(33)  -- 1980-01-01
    .. crc_bytes(hi, lo) .. u32le(#data) .. u32le(#data)
    .. u16le(#name) .. u16le(0) .. name
  local offset = job.offset
  local ok, err = epub_write(job, header)
  if not ok then return nil, err end
  ok, err = epub_write(job, data)
  if not ok then return nil, err end
  job.entries[#job.entries + 1] =
    { name = name, hi = hi, lo = lo, size = #data, offset = offset }
  return true
end

local function zip_finish(job)
  local cd_offset = job.offset
  for _, e in ipairs(job.entries) do
    local rec = 'PK\1\2' .. u16le(20) .. u16le(20) .. u16le(0x0800)
      .. u16le(0) .. u16le(0) .. u16le(33)
      .. crc_bytes(e.hi, e.lo) .. u32le(e.size) .. u32le(e.size)
      .. u16le(#e.name) .. u16le(0) .. u16le(0) .. u16le(0) .. u16le(0)
      .. u32le(0) .. u32le(e.offset) .. e.name
    local ok, err = epub_write(job, rec)
    if not ok then return nil, err end
  end
  local cd_size = job.offset - cd_offset
  local count = #job.entries
  return epub_write(job, 'PK\5\6' .. u16le(0) .. u16le(0)
    .. u16le(count) .. u16le(count) .. u32le(cd_size) .. u32le(cd_offset)
    .. u16le(0))
end

-- named entities XML does not define -> numeric references
local ENTITY_CODE = {
  nbsp = 160, mdash = 8212, ndash = 8211, hellip = 8230, lsquo = 8216,
  rsquo = 8217, ldquo = 8220, rdquo = 8221, laquo = 171, raquo = 187,
  copy = 169, reg = 174, trade = 8482, deg = 176, middot = 183,
  bull = 8226, eacute = 233, agrave = 224, ccedil = 231, ouml = 246,
  uuml = 252, auml = 228, szlig = 223, yen = 165, pound = 163, euro = 8364,
  hearts = 9829, star = 9733, check = 10003, cross = 10007,
}

-- decorative glyphs some reader fonts lack -> ** (as desktop tools replace)
local DECORATIVE = { 0x2671, 0x25C6, 0x1F3F6, 0x25C7, 0x2605, 0x25BC,
  0x25B3, 0x25EF, 0x273D, 0x2725 }

-- part XHTML -> well-formed body content: extract <body>, drop scripts,
-- fix entities and void tags, localize image URLs via img_map (url->file)
local function clean_part_xhtml(html, img_map)
  local s = tostring(html or '')
  local body = s:match('<body[^>]*>(.*)</body>')
  if body then s = body end
  s = s:gsub('<script[%s>].-</script>', '')
  s = s:gsub('<style[%s>].-</style>', '')
  s = s:gsub('<%?xml[^>]*%?>', '')
  s = s:gsub('<!DOCTYPE[^>]*>', '')
  -- Only images actually downloaded into the EPUB (img_map url -> local
  -- file) may stay. Anything else -- failed download, unsupported format
  -- (webp), remote link -- is removed outright: left in, the stock reader
  -- renders a big "Unsupported format" box for it.
  s = s:gsub('<img[^>]*>', function(tag)
    local src = tag:match('src%s*=%s*"([^"]+)"')
      or tag:match("src%s*=%s*'([^']+)'")
    local file = src and (img_map or {})[src]
    if not file then return '' end
    local pat = src:gsub('([%^%$%(%)%%%.%[%]%*%+%-%?])', '%%%1')
    return (tag:gsub(pat, file))
  end)
  s = s:gsub('<link[^>]*>', '')
  s = s:gsub('<source[^>]*>', '')
  s = s:gsub('<video[%s>].-</video>', '')
  s = s:gsub('<audio[%s>].-</audio>', '')
  s = s:gsub('<iframe[%s>].-</iframe>', '')
  s = s:gsub('<object[%s>].-</object>', '')
  s = s:gsub('<embed[^>]*>', '')
  for _, cp in ipairs(DECORATIVE) do
    local ch = utf8_char(cp)
    local pat = ch:gsub('([%^%$%(%)%%%.%[%]%*%+%-%?])', '%%%1')
    s = s:gsub(pat, '**')
  end
  s = s:gsub('&([a-zA-Z][a-zA-Z0-9]*);', function(name)
    if name == 'amp' or name == 'lt' or name == 'gt' or name == 'quot'
      or name == 'apos' then
      return '&' .. name .. ';'
    end
    local code = ENTITY_CODE[name]
    if code then return '&#' .. code .. ';' end
    return '&amp;' .. name .. ';'
  end)
  for _, tag in ipairs({ 'br', 'hr', 'img', 'meta', 'link', 'input', 'col' }) do
    s = s:gsub('<' .. tag .. '([^>]*)>', function(attrs)
      if attrs:sub(-1) == '/' then return '<' .. tag .. attrs .. '>' end
      return '<' .. tag .. attrs .. '/>'
    end)
  end
  s = s:gsub('[%z\1-\8\11\12\14-\31]', '')
  return s
end

local function part_document(title, body_inner)
  return '<?xml version="1.0" encoding="utf-8"?>\n'
    .. '<html xmlns="http://www.w3.org/1999/xhtml"><head><title>'
    .. xml_escape(title) .. '</title></head><body>\n'
    .. body_inner .. '\n</body></html>\n'
end

local function image_urls(html)
  local urls, seen = {}, {}
  for url in tostring(html or ''):gmatch('<img[^>]-src%s*=%s*"([^"]+)"') do
    if not seen[url] then seen[url] = true; urls[#urls + 1] = url end
  end
  for url in tostring(html or ''):gmatch("<img[^>]-src%s*=%s*'([^']+)'") do
    if not seen[url] then seen[url] = true; urls[#urls + 1] = url end
  end
  return urls
end

local function creator_of(vol)
  if type(vol) == 'table' and vol.creator then return vol.creator end
  return F.creator_string(vol) or series_creator or 'Unknown Author'
end

local function cover_url_of(vol)
  if type(vol) == 'table' and vol.cover_url then return vol.cover_url end
  return F.cover_string(vol)
end

local function volume_number(vol_row)
  if vol_row.vol_num then return vol_row.vol_num end
  local m = tostring(vol_row.title or ''):match('[Vv]olume%s*(%d+)')
    or tostring(vol_row.title or ''):match('[Vv]ol%.?%s*(%d+)')
  return m and tonumber(m) or nil
end

local CONTAINER_XML = '<?xml version="1.0" encoding="utf-8"?>\n'
  .. '<container version="1.0"'
  .. ' xmlns="urn:oasis:names:tc:opendocument:xmlns:container">'
  .. '<rootfiles><rootfile full-path="OEBPS/content.opf"'
  .. ' media-type="application/oebps-package+xml"/></rootfiles></container>\n'

local function build_opf(job)
  local items, spine = {}, {}
  for _, m in ipairs(job.manifest) do
    items[#items + 1] = '<item id="' .. m.id .. '" href="' .. m.href
      .. '" media-type="' .. m.media .. '"'
      .. (m.properties and (' properties="' .. m.properties .. '"') or '')
      .. '/>'
  end
  for _, id in ipairs(job.spine) do
    spine[#spine + 1] = '<itemref idref="' .. id .. '"/>'
  end
  local modified = iso_date(now_sec()) .. 'T00:00:00Z'
  local desc = job.description
    and ('<dc:description>' .. xml_escape(job.description)
      .. '</dc:description>') or ''
  return '<?xml version="1.0" encoding="utf-8"?>\n'
    .. '<package xmlns="http://www.idpf.org/2007/opf" version="3.0"'
    .. ' unique-identifier="bookid">'
    .. '<metadata xmlns:dc="http://purl.org/dc/elements/1.1/">'
    .. '<dc:identifier id="bookid">' .. xml_escape(job.identifier)
    .. '</dc:identifier>'
    .. '<dc:title>' .. xml_escape(job.book_title) .. '</dc:title>'
    .. '<dc:creator>' .. xml_escape(job.creator) .. '</dc:creator>'
    .. '<dc:language>en</dc:language>' .. desc
    .. '<meta property="dcterms:modified">' .. modified .. '</meta>'
    .. (job.has_cover and '<meta name="cover" content="cover-img"/>' or '')
    .. '</metadata><manifest>' .. table.concat(items)
    .. '</manifest><spine toc="ncx">' .. table.concat(spine)
    .. '</spine></package>\n'
end

local function build_nav(job)
  local lis = {}
  for _, p in ipairs(job.parts_done) do
    lis[#lis + 1] = '<li><a href="' .. p.file .. '">'
      .. xml_escape(p.title) .. '</a></li>'
  end
  return '<?xml version="1.0" encoding="utf-8"?>\n'
    .. '<html xmlns="http://www.w3.org/1999/xhtml"'
    .. ' xmlns:epub="http://www.idpf.org/2007/ops"><head><title>Contents'
    .. '</title></head><body><nav epub:type="toc"><h1>Contents</h1><ol>'
    .. table.concat(lis) .. '</ol></nav></body></html>\n'
end

local function build_ncx(job)
  local points = {}
  for i, p in ipairs(job.parts_done) do
    points[#points + 1] = '<navPoint id="np' .. i .. '" playOrder="' .. i
      .. '"><navLabel><text>' .. xml_escape(p.title)
      .. '</text></navLabel><content src="' .. p.file .. '"/></navPoint>'
  end
  return '<?xml version="1.0" encoding="utf-8"?>\n'
    .. '<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/" version="2005-1">'
    .. '<head><meta name="dtb:uid" content="'
    .. xml_escape(job.identifier) .. '"/></head><docTitle><text>'
    .. xml_escape(job.book_title) .. '</text></docTitle><navMap>'
    .. table.concat(points) .. '</navMap></ncx>\n'
end

local start_epub  -- forward declaration

-- Any error, anywhere, resets every in-progress flag: a failed
-- download/preview/request must never leave navigation stuck
-- (on-device, a failed download left the in-progress flag set).
F.reset_flags = function()
  if epub_job and epub_job.started then
    pcall(function() epub_job.folder:remove(epub_job.target) end)
  end
  epub_job, busy = nil, nil
  if pending and pending.handle then
    pcall(function() pending.handle:cancel() end)
  end
  pending = nil
  UI.loading, UI.dl_progress, UI.dl_pending = nil, nil, nil
  UI.browse_loading, UI.page_pending, UI.page_queue = nil, nil, nil
  UI.rail_target, UI.flash, UI.follow_pending = nil, nil, nil
  UI.rail_target_frac, UI.browse_letter = nil, nil
  UI.browse_fraction, UI.browse_prefetching = nil, nil
  UI.browse_next_window = nil
  UI.volume_refreshing, UI.browse_wait = nil, nil
  F.clear_layout_caches()
  F.gc()
end

local function epub_abort(job, msg)
  if msg:find('failed writing', 1, true) then
    -- no silent fallback: say so, and where to switch folders
    msg = msg .. ' The ' .. job.folder_name
      .. ' folder may not be writable by this app; you can'
      .. ' choose another folder in Settings.'
  end
  if job.started then pcall(function() job.folder:remove(job.target) end) end
  epub_job, busy = nil, nil
  UI.dl_progress, UI.dl_pending, UI.loading = nil, nil, nil
  status = msg
  F.gc()
  refresh()
end

local function epub_finish(job)
  local ok, err = zip_entry(job, 'OEBPS/nav.xhtml', build_nav(job))
  if ok then ok, err = zip_entry(job, 'OEBPS/toc.ncx', build_ncx(job)) end
  if ok then ok, err = zip_entry(job, 'OEBPS/content.opf', build_opf(job)) end
  if ok then ok, err = zip_finish(job) end
  if not ok then
    epub_abort(job, 'EPUB failed writing to ' .. job.folder_name .. ': ' .. tostring(err) .. ' Nothing was saved.')
    return
  end
  local segs = {}
  if job.parts_seg then segs[#segs + 1] = job.parts_seg end
  if job.img_failures > 0 then
    segs[#segs + 1] = job.img_failures
      .. (job.img_failures == 1 and ' image' or ' images') .. ' omitted'
  end
  epub_job, busy = nil, nil
  UI.dl_progress, UI.dl_pending, UI.loading = nil, nil, nil
  local part_ids = {}
  for _, p in ipairs(job.parts_done) do
    if p.part_id then part_ids[#part_ids + 1] = p.part_id end
  end
  F.record_download(job.volume_id, job.series_id, part_ids)
  -- full series name in the body (wraps, readable); the header
  -- is just "EPUB saved" -- no truncated series name up there
  done_msg = ((job.series_title and job.series_title ~= '')
      and (job.series_title .. '\n') or '')
    .. (job.vol_label or 'EPUB')
    .. ' saved to ' .. job.folder_name
    .. (#segs > 0 and ('\n' .. table.concat(segs, ' · ')) or '')
    .. '\nExit the app to open it from your Bookshelf.'
  UI.done_back = job.back_screen or 'volume'
  UI.done_vol = job.vol_row
  status = nil
  screen = 'done'
  F.gc()
  refresh()
end

-- Image format from magic bytes, not the URL: the CDN's /webp/ -> /jpg/
-- rewrite can still return webp, which the stock reader cannot render
-- ("Unsupported format"). Only JPEG/PNG/GIF are kept.
local function image_format(body)
  if type(body) ~= 'string' or #body < 12 then return nil end
  if body:sub(1, 3) == '\255\216\255' then return 'jpg', 'image/jpeg' end
  if body:sub(1, 8) == '\137PNG\r\n\26\10' then
    return 'png', 'image/png'
  end
  if body:sub(1, 4) == 'GIF8' then return 'gif', 'image/gif' end
  return nil
end

-- fetch one image (CDN, no auth; webp -> jpg like desktop tools), write it
-- as a ZIP entry; on_done(file_name, media_type) or on_done(nil) -- never
-- fatal. base_name has no extension; it comes from the actual bytes.
local function epub_fetch_image(job, url, base_name, on_done)
  local fetch_url = url:gsub('/webp/', '/jpg/', 1)
  request({ url = fetch_url, timeout = 60000 },
    'EPUB: image...', function(resp)
      local ext, media
      if resp then ext, media = image_format(resp.body) end
      if not resp or not ext or #resp.body < 100
        or (resp.bytes and resp.bytes > #resp.body) then
        on_done(nil)
        return
      end
      local file_name = base_name .. '.' .. ext
      local ok = zip_entry(job, 'OEBPS/' .. file_name, resp.body)
      if not ok then
        job.write_error = nil  -- image omission is not a folder failure
        on_done(nil)
        return
      end
      on_done(file_name, media)
    end)
end

local epub_next_part  -- forward declaration

-- Download progress ring: shown ONLY for a volume download
-- (header icon, no trigger part) -- downloading from a part row
-- shows no ring on the volume page, just the busy popup. The
-- ring steps per FILE (cover, each part text, each
-- illustration), not per part, so a volume with one available
-- part still progresses in increments. files_total grows as
-- illustrations are discovered in each part.
F.dl_progress_update = function(job)
  UI.dl_progress = {
    vol_id = job.volume_id, part_id = job.trigger_part,
    ring = job.trigger_part == nil or nil,
    frac = math.min(1, (job.files_done or 0)
      / math.max(1, job.files_total or 1)) }
end
F.dl_file_done = function(job)
  job.files_done = (job.files_done or 0) + 1
  F.dl_progress_update(job)
  refresh()
end

local function epub_part_images(job, row, html, urls, i, img_map)
  if i > #urls then
    local file = 'part_' .. row.num .. '.xhtml'
    local doc = part_document(row.title, clean_part_xhtml(html, img_map))
    local ok, err = zip_entry(job, 'OEBPS/' .. file, doc)
    if not ok then
      epub_abort(job, 'EPUB failed writing to ' .. job.folder_name .. ': ' .. tostring(err) .. ' Nothing was saved.')
      return
    end
    job.manifest[#job.manifest + 1] =
      { id = 'part' .. row.num, href = file,
        media = 'application/xhtml+xml' }
    job.spine[#job.spine + 1] = 'part' .. row.num
    job.parts_done[#job.parts_done + 1] =
      { file = file, title = row.title, part_id = row.part_id }
    F.gc()  -- part XHTML/images are done with
    refresh()
    epub_next_part(job)
    return
  end
  local url = urls[i]
  if job.img_map[url] then
    img_map[url] = job.img_map[url]
    epub_part_images(job, row, html, urls, i + 1, img_map)
    return
  end
  job.img_count = job.img_count + 1
  local file_name = 'images/img_' .. job.img_count
  busy = 'EPUB: part ' .. job.idx .. ' of ' .. #job.parts
    .. ', image ' .. i .. ' of ' .. #urls .. '...'
  refresh()
  epub_fetch_image(job, url, file_name, function(saved, media)
    if saved then
      job.img_map[url] = saved
      img_map[url] = saved
      job.manifest[#job.manifest + 1] =
        { id = 'img' .. job.img_count, href = saved, media = media }
    else
      job.img_failures = job.img_failures + 1
    end
    F.dl_file_done(job)
    epub_part_images(job, row, html, urls, i + 1, img_map)
  end)
end

epub_next_part = function(job)
  job.idx = job.idx + 1
  F.dl_progress_update(job)
  local row = job.parts[job.idx]
  if not row then epub_finish(job); return end
  busy = 'EPUB: downloading part ' .. job.idx .. ' of ' .. #job.parts
    .. ' (' .. short(row.title, 32) .. ')...'
  refresh()
  local url = EMBED .. '/' .. url_encode(row.part_id) .. '/data.xhtml'
  request({ url = url, auth = true, timeout = 60000 }, busy,
    function(resp, err)
      if not resp then
        epub_abort(job, 'EPUB stopped at part ' .. job.idx .. ' of '
          .. #job.parts .. ': ' .. tostring(err)
          .. ' Nothing was saved.')
        return
      end
      if resp.bytes and resp.bytes > #resp.body then
        epub_abort(job, 'EPUB stopped: part ' .. job.idx
          .. ' is larger than the reader\'s ~128 KB response limit. '
          .. 'Nothing was saved.')
        return
      end
      if #resp.body < 40 then
        epub_abort(job, 'EPUB stopped: part ' .. job.idx
          .. ' came back empty: ' .. body_snippet(resp.body)
          .. ' Nothing was saved.')
        return
      end
      pcall(function() ctx.budget:extend() end)
      local urls = image_urls(resp.body)
      local fresh_imgs = 0
      for _, u in ipairs(urls) do
        if not job.img_map[u] then fresh_imgs = fresh_imgs + 1 end
      end
      job.files_total = (job.files_total or 0) + fresh_imgs
      F.dl_file_done(job)  -- the part text itself is one file
      epub_part_images(job, row, resp.body, urls, 1, {})
    end)
end

-- Saves to the folder chosen in Settings (Downloads default;
-- Documents/Public offered, Books never -- confirmed unwritable
-- on-device). No silent fallback: a write failure is a clear
-- error popup and the user can switch folders. trigger_part
-- marks which row's download icon becomes the progress circle.
local function begin_epub(vol_row, trigger_part, back_screen,
    available, locked, rows)
  local folder_name = F.valid_folder(UI.folder) and UI.folder
    or 'Downloads'
  local okf, folder = pcall(function()
    return ctx.files:folder(folder_name) end)
  if not okf or not folder then
    UI.dl_pending, UI.dl_progress, busy = nil, nil, nil
    status = 'The ' .. folder_name .. ' folder is not available'
      .. ' to this app. You can choose another folder in Settings.'
    return
  end
  local num = volume_number(vol_row)
  local vol_label = F.volume_label(vol_row)
  local book_title = (series_title ~= ''
      and vol_label:sub(1, #series_title) ~= series_title)
    and (series_title .. ' - ' .. vol_label) or vol_label
  local target = safe_filename(book_title .. '.epub')
  local function exists(p)
    local ok, v = pcall(function() return folder:exists(p) end)
    return ok and v == true
  end
  if exists(target) then
    local stem = target:gsub('%.epub$', '')
    for i = 2, 99 do
      local cand = stem .. ' (' .. i .. ').epub'
      if not exists(cand) then target = cand; break end
    end
  end
  local total = vol_row.total_parts or #rows
  local parts_seg = nil
  if locked > 0 or total > #available then
    local first, last = available[1].num, available[#available].num
    if #available == 1 then
      parts_seg = 'Part ' .. first .. ' of ' .. total
    elseif last - first + 1 == #available then
      parts_seg = 'Parts ' .. first .. '-' .. last .. ' of ' .. total
    else
      parts_seg = #available .. ' of ' .. total .. ' parts'
    end
  end
  local job = {
    folder = folder, folder_name = folder_name,
    vol_row = vol_row, volume_id = vol_row.volume_id, vol_num = num,
    vol_label = vol_label,
    trigger_part = trigger_part, back_screen = back_screen or screen,
    series_id = vol_row.series_id or series_id_current,
    target = target, started = false, offset = 0,
    entries = {}, manifest = {}, spine = {}, parts = available, idx = 0,
    parts_done = {}, img_map = {}, img_count = 0, img_failures = 0,
    book_title = book_title, creator = creator_of(vol_row),
    description = vol_row.desc,
    identifier = 'urn:jnovel:' .. tostring(series_id_current or 'series')
      .. '-' .. tostring(vol_row.volume_id or 'volume')
      .. '-' .. tostring(now_sec()),
    parts_seg = parts_seg, has_cover = false, cover_tried = false,
    series_title = series_title,
    files_done = 0, files_total = #available,
  }
  epub_job = job
  F.dl_progress_update(job)
  job.manifest[#job.manifest + 1] =
    { id = 'nav', href = 'nav.xhtml', media = 'application/xhtml+xml',
      properties = 'nav' }
  job.manifest[#job.manifest + 1] =
    { id = 'ncx', href = 'toc.ncx', media = 'application/x-dtbncx+xml' }
  local ok, err = zip_entry(job, 'mimetype', 'application/epub+zip')
  if ok then ok, err = zip_entry(job, 'META-INF/container.xml', CONTAINER_XML) end
  if not ok then
    epub_abort(job, 'EPUB failed writing to ' .. job.folder_name .. ': ' .. tostring(err) .. ' Nothing was saved.')
    return
  end
  busy = 'EPUB: starting...'
  refresh()
  local cover_url = cover_url_of(vol_row)
  if not cover_url then epub_next_part(job); return end
  job.files_total = job.files_total + 1
  F.dl_progress_update(job)
  job.cover_tried = true
  busy = 'EPUB: cover...'
  refresh()
  epub_fetch_image(job, cover_url, 'cover', function(saved, media)
    if saved then
      job.has_cover = true
      job.manifest[#job.manifest + 1] =
        { id = 'cover-img', href = saved, media = media,
          properties = 'cover-image' }
      local cover_doc = part_document('Cover',
        '<div><img src="' .. saved .. '" alt="Cover"/></div>')
      local okc, errc = zip_entry(job, 'OEBPS/cover.xhtml', cover_doc)
      if not okc then
        epub_abort(job, 'EPUB failed writing to ' .. job.folder_name .. ': ' .. tostring(errc) .. ' Nothing was saved.')
        return
      end
      job.manifest[#job.manifest + 1] =
        { id = 'cover', href = 'cover.xhtml',
          media = 'application/xhtml+xml' }
      job.spine[#job.spine + 1] = 'cover'
    end
    F.dl_file_done(job)
    epub_next_part(job)
  end)
end

start_epub = function(vol_row, trigger_part, back_screen)
  if epub_job or UI.dl_pending then
    status = 'An EPUB download is already running.'
    return
  end
  local rows = vol_row.parts_rows or {}
  local available, locked = {}, 0
  for _, r in ipairs(rows) do
    if r.locked then locked = locked + 1
    else available[#available + 1] = r end
  end
  if #available == 0 then
    UI.dl_pending, UI.dl_progress, busy = nil, nil, nil
    status = 'No readable parts in this volume yet (all unreleased or '
      .. 'expired), so there is nothing to put in an EPUB.'
    return
  end
  -- release other caches before loading parts; part descriptions
  -- go too (preview can refetch one), the volume description is
  -- kept/fetched for the EPUB metadata
  F.release_other_caches()
  for _, r in ipairs(rows) do r.desc, r.desc_tried = nil, nil end
  UI.dl_pending = true
  UI.dl_progress = { vol_id = vol_row.volume_id,
    part_id = trigger_part, ring = trigger_part == nil or nil,
    frac = 0 }
  busy = 'EPUB: starting...'
  refresh()
  F.fetch_volume_desc(vol_row, UI.gen, function()
    UI.dl_pending = nil
    local ok, e = pcall(begin_epub, vol_row, trigger_part,
      back_screen, available, locked, rows)
    if not ok then
      F.reset_flags()
      status = 'EPUB failed: ' .. short(e, 60)
        .. ' Nothing was saved.'
      refresh()
    end
  end)
end

------------------------------------------------------------------ part preview
-- Tapping a part row (or its eye icon) opens the preview directly
-- (first PREVIEW_PAGES pages, in-app); its download icon UI.downloads the
-- whole volume. There is no part menu screen. The preview fetches the same
-- part XHTML the EPUB builder uses and strips it to text; images become
-- [image] markers and are not downloaded. Nothing is cached: each preview
-- fetches fresh, which also means a part truncated by the ~128 KB response
-- limit still previews fine -- only its first pages are shown anyway.

local function part_short_label(r)
  local n = tostring(r.title or ''):match('[Pp]art%s*(%d+)') or r.num
  return n and ('Part ' .. n) or tostring(r.title or 'Part')
end

-- why a locked part cannot be previewed, in plain words
local function locked_reason(r)
  local note = tostring(r.note or '')
  if note:match('^expired') then
    return 'Preview unavailable: this part ' .. note
      .. ' (past its prepub window).'
  elseif note:match('^releases') then
    return 'Preview unavailable: this part ' .. note .. '.'
  end
  return 'Preview unavailable for this part.'
end

-- UI.preview_desc: part description lines, top of preview page 1

-- part XHTML -> list of paragraph strings
local function xhtml_to_paragraphs(html)
  local s = tostring(html or '')
  local body = s:match('<body[^>]*>(.*)</body>')
  if body then s = body end
  s = s:gsub('<head[%s>].-</head>', '')
  s = s:gsub('<script[%s>].-</script>', '')
  s = s:gsub('<style[%s>].-</style>', '')
  s = s:gsub('<img[^>]*>', '\n\n')
  s = s:gsub('<br[^>]*>', '\n')
  s = s:gsub('<hr[^>]*>', '\n\n* * *\n\n')
  s = s:gsub('</[pP]>', '\n\n')
  s = s:gsub('</[hH][1-6]>', '\n\n')
  s = s:gsub('</[lL][iI]>', '\n')
  s = s:gsub('</[dD][iI][vV]>', '\n\n')
  s = s:gsub('</blockquote>', '\n\n')
  s = s:gsub('<[^>]*>', '')
  -- entities: numeric first, then named
  s = s:gsub('&#x([0-9a-fA-F]+);', function(hex)
    local n = tonumber(hex, 16)
    return (n and n > 0 and n < 0x110000) and utf8_char(n) or ''
  end)
  s = s:gsub('&#(%d+);', function(dec)
    local n = tonumber(dec)
    return (n and n > 0 and n < 0x110000) and utf8_char(n) or ''
  end)
  s = s:gsub('&([a-zA-Z][a-zA-Z0-9]*);', function(name)
    if name == 'amp' then return '&' end
    if name == 'lt' then return '<' end
    if name == 'gt' then return '>' end
    if name == 'quot' then return '"' end
    if name == 'apos' then return "'" end
    if name == 'nbsp' then return ' ' end
    local code = ENTITY_CODE[name]
    return code and utf8_char(code) or ('&' .. name .. ';')
  end)
  s = s:gsub('[%z\1-\8\11\12\14-\31]', '')
  local paras = {}
  for para in (s .. '\n\n'):gmatch('(.-)\n\n') do
    local lines = {}
    for raw in (para .. '\n'):gmatch('(.-)\n') do
      local line = raw:gsub('%s+', ' '):gsub('^ ', ''):gsub(' $', '')
      if line ~= '' then lines[#lines + 1] = line end
    end
    if #lines > 0 then paras[#paras + 1] = table.concat(lines, '\n') end
  end
  return paras
end

-- paragraphs -> at most PREVIEW_PAGES pages of wrapped lines.
-- Returns pages, capped (true when text continues past the preview).
-- Text fills everything above the pagination;
-- the part-description block (extra_top) is reserved on page 1
-- ONLY -- reserving it on every page left empty space above
-- the pagination on pages 2-5 -- and only the LAST page
-- reserves room for the end-of-preview card.
local function preview_paginate(paras, extra_top)
  local lh = line_height('medium') + 6
  local top = header_bottom() + 22
  local function lines_in(height)
    -- last line's text (lh - 6 tall) must end in the height
    return math.max(3, math.floor((height + 6) / lh))
  end
  -- sub-screen content bottom (list_bottom is defined later)
  local content_bottom = BTN_Y - C.CONTENT_GAP
  local per = lines_in(content_bottom - top)
  local per_first = lines_in(content_bottom - top - (extra_top or 0))
  local per_last = lines_in(BTN_Y - 72 - 8 - top)  -- end card
  local limit = per_first + per * (PREVIEW_PAGES - 2) + per_last
  local lines = {}
  local capped = false
  for _, para in ipairs(paras) do
    if #lines > 0 then lines[#lines + 1] = '' end
    for line in (para .. '\n'):gmatch('(.-)\n') do
      wrap_into(lines, line, 'medium', W - 2 * SIDE)
      if #lines > limit then capped = true; break end
    end
    if capped then break end
  end
  if #lines > limit then capped = true end
  local pages, i = {}, 1
  for p = 1, PREVIEW_PAGES do
    local cap = p == 1 and per_first
      or (p < PREVIEW_PAGES and per or per_last)
    local page = {}
    for _ = 1, cap do
      if i > #lines then break end
      page[#page + 1] = lines[i]; i = i + 1
    end
    if #page == 0 then break end
    pages[#pages + 1] = page
  end
  if #pages == 0 then pages = { { '(no text in this part)' } } end
  return pages, capped
end

-- Open a part's preview directly. Locked (expired/unreleased) parts
-- stay on the list with the reason shown; the download icon remains
-- available on the row either way.
local function start_preview(part, vol, back)
  part = part or menu_part
  if not part then return end
  menu_part = part
  if vol then menu_vol = vol end
  if back then menu_back = back end
  if part.locked then
    status = locked_reason(part)
    return
  end
  -- release other caches before loading the part text
  F.release_other_caches()
  preview_pages, preview_page, preview_capped = {}, 1, false
  screen = 'preview'
  local gen = F.bump_gen()
  F.set_loading('preview')
  local function set_preview_desc()
    UI.preview_desc = {}
    if not part.desc then return end
    local wrapped = {}
    for para in (part.desc .. '\n\n'):gmatch('(.-)\n\n') do
      wrap_into(wrapped, para:gsub('%s+', ' '), 'small', W - 2 * SIDE)
    end
    for i = 1, math.min(3, #wrapped) do
      UI.preview_desc[i] = wrapped[i]
    end
    if #wrapped > 3 then
      UI.preview_desc[3] = fit(UI.preview_desc[3] .. ' ...',
        'small', W - 2 * SIDE)
    end
  end
  local function fetch_xhtml()
    if not F.gen_current(gen) or screen ~= 'preview'
      or UI.dl_pending or epub_job then
      if UI.loading == 'preview' then UI.loading = nil end
      return
    end
    set_preview_desc()
    local url = EMBED .. '/' .. url_encode(part.part_id) .. '/data.xhtml'
    request({ url = url, auth = true, timeout = 60000,
        on_supersede = function()
          if UI.loading == 'preview' then UI.loading = nil end
        end },
      'Loading preview...', function(resp, err)
        if not F.gen_current(gen) then return end  -- backed out
        F.clear_loading('preview')
        if not resp or #resp.body < 40 then
          -- any preview error resets the in-progress flags and
          -- returns to the list: navigation always works
          UI.dl_progress, UI.dl_pending, busy = nil, nil, nil
          preview_pages, preview_page = {}, 1
          status = not resp
            and ('Preview failed: ' .. tostring(err))
            or ('Preview failed: part came back empty: '
              .. body_snippet(resp.body))
          screen = menu_back
          F.gc()
          return
        end
        -- a truncated body (resp.bytes > #resp.body) is fine here: the
        -- preview only needs the first pages
        local extra = #UI.preview_desc > 0
          and (#UI.preview_desc * (line_height('small') + 2) + 18) or 0
        preview_pages, preview_capped =
          preview_paginate(xhtml_to_paragraphs(resp.body), extra)
        preview_page = 1
        status = nil
        screen = 'preview'
        F.gc()
      end)
  end
  if part.desc or part.desc_tried then
    fetch_xhtml()
  else
    -- part description loads on this page only, tolerant of
    -- failure (the preview itself is what matters)
    part.desc_tried = true
    api_get('/parts/' .. url_encode(part.part_id), nil,
      function(data)
        if data then
          local pr = type(data.part) == 'table' and data.part or data
          part.desc = desc_of(pr) or part.desc
        end
        fetch_xhtml()
      end, { on_supersede = fetch_xhtml })
  end
end

-- Download icon on a part row / in the preview: the volume EPUB flow
local function menu_get_epub()
  if not menu_vol then
    status = 'No volume known for this part, so there is nothing to download.'
    return
  end
  current_vol = menu_vol
  local from = screen
  if screen == 'preview' then screen = 'volume'; volume_page = 1 end
  if UI.loading == 'preview' or UI.loading == 'volume' then
    UI.loading = nil
  end
  start_epub(menu_vol, menu_part and menu_part.part_id, from)
end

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
F.header_action = function()
  if screen == 'series' then
    return series_following and 'star_filled' or 'star_outline'
  elseif screen == 'volume' and current_vol then
    return 'download'
  elseif screen == 'preview' and menu_vol then
    return 'download'
  end
  return nil
end
F.header_icon_cx = function() return W - SIDE - 20 end
F.header_reserve = function()
  return F.header_action() and C.HEAD_ICON_DX or 0
end
-- Back arrow top-left of the title on sub-screens (where it
-- belongs; the bottom row is then pagination's alone). The
-- title shifts right past it and wraps in the width left
-- between the back arrow and the top-right action icon.
F.header_left_reserve = function()
  return (F.has_header_back and F.has_header_back())
    and C.HEAD_BACK_DX or 0
end
F.header_back_cx = function() return SIDE + 18 end

-- Header layout, one source for drawing, height and tap zones.
-- Classic: large title, at most two lines, truncated with "~"
-- past that; one-line subtitle. Two whole-title cases use the
-- smaller medium font and wrap without truncation: the
-- description page (its header is the whole title, always) and
-- a truncated top title the user tapped to expand (tap again
-- collapses; list rows are unaffected). The preview subtitle
-- (series + volume) wraps to two small lines instead of
-- truncating the volume away.
F.header_key = function(title)
  return screen .. '\1' .. tostring(title or '')
end
F.header_layout = function(title, sub, reserve, left, opts)
  reserve = reserve or F.header_reserve()
  left = left or F.header_left_reserve()
  opts = opts or {}
  local width = W - 2 * SIDE - reserve - left
  local whole = opts.whole or opts.expanded
  local tfont = whole and 'medium' or 'large'
  local tlines = {}
  wrap_into(tlines, tostring(title or ''), tfont, width)
  if #tlines == 0 then tlines = { '' } end
  local truncated = false
  if not whole and #tlines > 2 then
    truncated = true
    tlines[2] = fit(tlines[2] .. ' ' .. table.concat(tlines, ' ', 3),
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
          sub_lines[#sub_lines + 1] = fit(seg, 'small', width)
        end
      end
    elseif opts.wrap_sub then
      wrap_into(sub_lines, tostring(sub), 'small', width)
      if #sub_lines > 2 then
        sub_lines[2] = fit(sub_lines[2] .. ' '
          .. table.concat(sub_lines, ' ', 3), 'small', width)
        for i = #sub_lines, 3, -1 do sub_lines[i] = nil end
      end
    else
      sub_lines = { fit(sub, 'small', width) }
    end
  end
  local sub_h = #sub_lines > 0
    and (6 + #sub_lines * line_height('small')
      + (#sub_lines - 1) * 2 + 6) or 12
  return {
    title_lines = tlines, title_font = tfont,
    sub_lines = sub_lines, truncated = truncated,
    expanded = opts.expanded and true or false,
    reserve = reserve, left = left, width = width,
    bottom = 24 + #tlines * line_height(tfont) + sub_h,
  }
end
-- layout options for the screen actually showing
F.current_header_opts = function(title)
  return {
    whole = screen == 'desc',
    wrap_sub = screen == 'preview',
    expanded = UI.title_expanded
      and UI.title_expanded_key == F.header_key(title) or nil,
  }
end
F.current_header_layout = function(title, sub)
  return F.header_layout(title, sub, F.header_reserve(),
    F.header_left_reserve(), F.current_header_opts(title))
end

-- Dynamic header height: one title line when the title fits, two only
-- when wrapping needs it -- no reserved second line, so the reclaimed
-- space goes to the rows/description below.
local function header_bottom_for(title, sub, reserve, left, opts)
  return F.header_layout(title, sub, reserve, left, opts).bottom
end

-- title/subtitle for the current screen (single source for draw + layout)
local function current_header()
  if screen == 'login' then
    return 'J-Novel Club', 'prepub EPUB downloader (unofficial)'
  elseif screen == 'home' then
    if home_mode == 'recent' then return 'Recent releases', '' end
    local sub = username or ''
    if UI.loading ~= 'home' and #home_items > 0 then
      sub = sub ~= '' and (sub .. ' · ' .. #home_items .. ' series')
        or (#home_items .. ' series')
    end
    return 'Followed series', sub
  elseif screen == 'search' then
    local term = UI.search_term and ('"' .. UI.search_term .. '"') or ''
    if UI.loading == 'search' then return 'Search results', term end
    return 'Search results',
      term ~= '' and (term .. ' · ' .. #search_items .. ' series')
        or (#search_items .. ' series')
  elseif screen == 'browse' then
    -- sort state in the header; the strip below toggles it.
    -- No series total: only one window is ever loaded.
    return 'Browse series',
      UI.browse_sort == 'NEWEST' and 'Sort: Newest' or 'Sort: A-Z'
  elseif screen == 'series' then
    return series_title, ''  -- follow state is the star button, not a subtitle
  elseif screen == 'volume' and current_vol then
    local counted = #(current_vol.parts_rows or {})
    local avail, expired, unreleased =
      F.count_rows(current_vol.parts_rows)
    return current_vol.title,
      F.avail_line(avail, counted, current_vol.total_parts,
        expired, unreleased)
  elseif screen == 'preview' and menu_part then
    -- series on line 1, volume on line 2 under "Part N preview"
    -- (each truncated to fit; page count is in the pagination)
    local bits = {}
    if series_title ~= '' then bits[#bits + 1] = series_title end
    if menu_vol then
      local vl = F.volume_label(menu_vol)
      if vl ~= '' and vl ~= series_title then
        bits[#bits + 1] = vl
      end
    end
    return part_short_label(menu_part) .. ' preview',
      table.concat(bits, '\n')
  elseif screen == 'desc' then
    return desc_title,
      #desc_pages > 1 and ('page ' .. desc_page .. ' of ' .. #desc_pages) or ''
  elseif screen == 'done' then
    return 'EPUB saved', ''
  elseif screen == 'settings' then
    return 'Settings',
      username and ('logged in as ' .. username) or 'not logged in'
  end
  return '', ''
end

header_bottom = function()
  local title, sub = current_header()
  return F.current_header_layout(title, sub).bottom
end

-- Header action icon vertically centered with the whole title
-- block (title lines + subtitle), not just the first title line:
-- on volume/preview the subtitle made it sit visibly high.
F.header_icon_cy = function()
  local title, sub = current_header()
  local L = F.current_header_layout(title, sub)
  local content_bottom = L.bottom - (#L.sub_lines > 0 and 6 or 12)
  return math.floor((24 + content_bottom) / 2)
end

local function draw_header(gg, title, sub)
  local L = F.current_header_layout(title, sub)
  local y = 24
  for _, l in ipairs(L.title_lines) do
    gg:text(SIDE + L.left, y, l, { font = font(L.title_font) })
    y = y + line_height(L.title_font)
  end
  if #L.sub_lines > 0 then
    y = y + 6
    for _, l in ipairs(L.sub_lines) do
      gg:text(SIDE + L.left, y, l, { font = font('small') })
      y = y + line_height('small') + 2
    end
  end
  gg:line(SIDE, L.bottom, W - SIDE, L.bottom,
    { line_width = C.HEAD_LW })
end

-- Recent day selector strip under the header: ‹ Sat Dec 19 ›, tap a
-- side to step a day, tap the middle for the default day. Forward
-- stops at today (no right chevron then).
local function recent_strip_y()
  return header_bottom()
end
local function draw_recent_strip(gg)
  local y = recent_strip_y()
  local cy = y + math.floor(C.DAY_STRIP_H / 2)
  local label = F.recent_day_label(UI.recent_offset or F.recent_default_offset())
  local tw = measure('medium', label)
  -- label vertically centered in the strip, chevrons centered on
  -- the same line (they used to sit ~5px low against the text)
  gg:text(math.floor((W - tw) / 2),
    cy - math.floor(line_height('medium') / 2), label,
    { font = font('medium') })
  local lw = { line_width = C.ICON_LW }
  local lx = math.floor(W / 2 - tw / 2) - 34
  gg:line(lx + 6, cy - 10, lx - 5, cy, lw)
  gg:line(lx - 5, cy, lx + 6, cy + 10, lw)
  if (UI.recent_offset or 0) < 0 then
    local rx = math.floor(W / 2 + tw / 2) + 34
    gg:line(rx - 6, cy - 10, rx + 5, cy, lw)
    gg:line(rx + 5, cy, rx - 6, cy + 10, lw)
  end
  gg:line(SIDE, y + C.DAY_STRIP_H, W - SIDE, y + C.DAY_STRIP_H,
    { line_width = C.RULE_LW })
end

-- ALL status text is a centered popup overlay: bordered box,
-- blank background, drawn over the content (which fills the
-- freed bottom space). Errors/notices (status) keep the x to
-- close and auto-dismiss (errors 20s, notices 5s); busy text is the
-- same popup without an x and hides itself when the work
-- finishes (busy clears). A status describing an ongoing
-- operation (busy/pending/download) is never auto-cleared.
-- Only errors stay 20s; confirmations/notices (Following this
-- series., Logged in., empty states, still-loading...) dismiss
-- after 5s.
F.status_is_error = function(text)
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
F.status_ms = function(text)
  return F.status_is_error(text) and C.STATUS_MS or C.NOTICE_MS
end

F.status_watch = function()
  if not status or status == '' or busy or pending or epub_job
    or UI.dl_pending then
    UI.status_seen = nil
    return
  end
  if UI.status_seen == status then return end
  UI.status_seen = status
  local seen = status
  pcall(function()
    ctx:after(F.status_ms(seen), function()
      if status == seen and not busy and not pending and not epub_job
        and not UI.dl_pending then
        status = nil
        UI.status_seen = nil
        refresh()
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
F.popup_layout = function()
  local text = (busy and busy ~= '') and busy or status
  if not text or text == '' then return nil end
  local is_busy = type(busy) == 'string' and busy ~= ''
  if is_busy and screen == 'browse' and busy == 'Loading series...'
      and #browse_items > 0 and not UI.browse_letter
      and not UI.browse_wait and not UI.browse_fraction
      and F.browse_local_count() >= 3 then
    return nil  -- first pages in: background load stays quiet
  end
  local pad, close_w = C.POPUP_PAD, is_busy and 0 or 52
  local w = W - 2 * SIDE
  local lines = {}
  wrap_into(lines, text, 'small', w - pad * 2 - close_w)
  while #lines > 5 do table.remove(lines) end
  local lh = line_height('small') + 2
  local h = pad * 2 + #lines * lh - 2
  local y = math.floor((H - h) / 2)
  return {
    x = SIDE, y = y, w = w, h = h, pad = pad,
    lines = lines, lh = lh, busy = is_busy or nil,
    text = text,
    close = not is_busy and {
      x = SIDE + w - close_w, y = y,
      w = close_w, h = 56 } or nil,
  }
end

F.draw_popup = function(gg)
  local P = F.popup_layout()
  if not P then return end
  gg:rect(P.x, P.y, P.w, P.h, { fill = true, color = 0 })
  gg:rect(P.x, P.y, P.w, P.h, { line_width = C.HEAD_LW })
  local y = P.y + P.pad
  for _, l in ipairs(P.lines) do
    gg:text(P.x + P.pad, y, l, { font = font('small') })
    y = y + P.lh
  end
  if P.close then  -- busy/loading popup has no x
    local cx = P.close.x + math.floor(P.close.w / 2)
    local cy = P.y + P.pad + math.floor(line_height('small') / 2)
    local lw = { line_width = C.ICON_LW }
    gg:line(cx - 9, cy - 9, cx + 9, cy + 9, lw)
    gg:line(cx + 9, cy - 9, cx - 9, cy + 9, lw)
  end
end

-- Sub-screens (series/volume/preview/description) carry their
-- pagination in the bottom row (back arrow is top-left in the
-- header now), so their content runs down to the bottom row.
-- Main tabs keep pagination in its strip above the nav bar.
F.is_sub = function()
  return screen == 'series' or screen == 'volume'
    or screen == 'preview' or screen == 'desc'
end
-- header back arrow: sub-screens plus the completion screen
F.has_header_back = function()
  return F.is_sub() or screen == 'done'
end
F.page_strip_y = function()
  return F.is_sub() and BTN_Y or PAGE_Y
end

-- Content fills everything above the pagination: pagination
-- stays at its height, with the same spacing above it as below
-- it (CONTENT_GAP, the strip's bottom margin), and rows/text
-- fill the rest. Busy/status are popup overlays and reserve
-- nothing.
local function list_bottom()
  return F.page_strip_y() - C.CONTENT_GAP
end

-- description shown at the top of the series / volume screens: up to 5
-- small-font lines; tapping the block opens the full text on
-- the desc screen. The block's height is RESERVED at a fixed
-- C.DESC_LINES from the moment the screen opens, with skeleton
-- lines while the text loads: rows used to shift down when the
-- description arrived, right under a tap aimed at a volume or
-- part. A short description keeps the same reserve; only a
-- confirmed "no description" collapses it.
local function current_desc()
  if screen == 'series' then
    return series_desc
  elseif screen == 'volume' and current_vol then
    return current_vol.desc
  end
  return nil
end

-- Is the fixed description reserve up on this screen?
F.desc_reserved = function()
  if screen == 'series' then
    return series_desc ~= nil or not UI.series_desc_tried
  elseif screen == 'volume' and current_vol then
    return current_vol.desc ~= nil
      or current_vol.desc_loading
      or not current_vol.desc_tried
  end
  return false
end

-- wrapped lines for the one open description only; freed with
-- the layout caches when the page is left
local function desc_block_lines()
  local d = current_desc()
  if not d then return {} end
  if d ~= UI.desc_cache_text then
    UI.desc_cache_text = d
    UI.desc_cache_lines = {}
    for para in (d .. '\n\n'):gmatch('(.-)\n\n') do
      wrap_into(UI.desc_cache_lines, para:gsub('%s+', ' '),
        'small', W - 2 * SIDE)
      if #UI.desc_cache_lines > C.DESC_LINES then break end
    end
  end
  local lines = UI.desc_cache_lines
  local out = {}
  for i = 1, math.min(C.DESC_LINES, #lines) do out[i] = lines[i] end
  if #lines > C.DESC_LINES then
    out[C.DESC_LINES] = fit(out[C.DESC_LINES] .. ' ...',
      'small', W - 2 * SIDE)
  end
  return out
end

local DESC_PAD = 16  -- same gap above and below the description text

local function desc_rule_y()
  if not F.desc_reserved() then return nil end
  local n = C.DESC_LINES
  local lh = line_height('small')
  -- fixed reserve: n lines of lh with 2px leading between them,
  -- whether the text is loading, short, or full
  return header_bottom() + DESC_PAD + n * lh + (n - 1) * 2 + DESC_PAD
end

-- Rows start right at the header/description rule: each row carries
-- its own equal top padding, so no extra gap is added here.
local function list_top()
  if screen == 'home' and home_mode == 'recent' then
    return recent_strip_y() + C.DAY_STRIP_H
  end
  if screen == 'browse' then
    return header_bottom() + C.BROWSE_STRIP_H
  end
  local rule = desc_rule_y()
  if rule then return rule end
  return header_bottom()
end

local function draw_desc_block(gg)
  if not F.desc_reserved() then return end
  local lines = desc_block_lines()
  local y = header_bottom() + DESC_PAD
  if #lines == 0 then
    -- skeleton lines in the reserved space while it loads
    local widths = { 0.92, 0.98, 0.85, 0.95, 0.55 }
    for i = 1, C.DESC_LINES do
      gg:rect(SIDE, y + 4,
        math.floor((W - 2 * SIDE) * (widths[i] or 0.8)), 12,
        { line_width = 1, color = C.SKELETON_COLOR })
      y = y + line_height('small') + 2
    end
  else
    for _, l in ipairs(lines) do
      gg:text(SIDE, y, l, { font = font('small') })
      y = y + line_height('small') + 2
    end
  end
  gg:line(SIDE, desc_rule_y(), W - SIDE, desc_rule_y(),
    { line_width = C.RULE_LW })
end

-- full description page(s)
local function open_desc()
  local d = current_desc()
  if not d then return end
  desc_title = screen == 'volume' and current_vol.title or series_title
  desc_back = screen
  UI.title_expanded, UI.title_expanded_key = nil, nil
  screen = 'desc'  -- desc header height governs the page fill
  local lh = line_height('medium') + 6
  local per = math.max(4, math.floor(
    (BTN_Y - C.CONTENT_GAP - header_bottom() - 22) / lh))
  local lines = {}
  for para in (d .. '\n\n'):gmatch('(.-)\n\n') do
    if #lines > 0 then lines[#lines + 1] = '' end
    for line in (para .. '\n'):gmatch('(.-)\n') do
      wrap_into(lines, line, 'medium', W - 2 * SIDE)
    end
  end
  desc_pages = {}
  for i = 1, #lines, per do
    local page = {}
    for j = i, math.min(#lines, i + per - 1) do page[#page + 1] = lines[j] end
    desc_pages[#desc_pages + 1] = page
  end
  if #desc_pages == 0 then desc_pages = { {} } end
  desc_page = 1
end

-- row labels lead with what distinguishes the row. Part titles from the API
-- repeat the whole series+volume title ("The Villainess Speaks Not: Volume
-- 1 Part 3"), so every row looked identical with the part number cut off.
local function row_label(r)
  if r.kind == 'vol' then
    return F.volume_label(r)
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

local function row_sub(r)
  local sub = tostring(r.sub or '')
  if series_title ~= '' and sub:sub(1, #series_title) == series_title then
    sub = sub:sub(#series_title + 1):gsub('^%s*·%s*', '')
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
local function draw_body(gg, text)
  local y = header_bottom() + 30
  local bottom = list_bottom()
  for para in (tostring(text or '') .. '\n\n'):gmatch('(.-)\n\n') do
    local lines = {}
    wrap_into(lines, para:gsub('%s+', ' '), 'medium', W - 2 * SIDE)
    for _, l in ipairs(lines) do
      if y + line_height('medium') > bottom then return end
      gg:text(SIDE, y, l, { font = font('medium') })
      y = y + line_height('medium') + 6
    end
    y = y + 14
  end
end

-- Completion screen: each segment on its own spaced line(s),
-- then a centered Exit app button below the text (leaving to
-- open the book is the useful action here). Back arrow is
-- top-left in the header like everywhere else; no bottom bar.
-- One layout function feeds drawing and tap hit-testing.
F.done_layout = function()
  local y = header_bottom() + 56
  local lines = {}
  for seg in (tostring(done_msg or '') .. '\n'):gmatch('(.-)\n') do
    if seg ~= '' then
      local wrapped = {}
      wrap_into(wrapped, seg, 'medium', W - 2 * SIDE)
      for _, l in ipairs(wrapped) do
        lines[#lines + 1] = { text = l, x = SIDE, y = y }
        y = y + line_height('medium') + 8
      end
      y = y + 30  -- clear space between segments
    end
  end
  local bw, bh = 220, 64
  return {
    lines = lines,
    exit = { x = math.floor((W - bw) / 2), y = y + 6, w = bw, h = bh },
  }
end

F.draw_done = function(gg)
  local L = F.done_layout()
  for _, l in ipairs(L.lines) do
    gg:text(l.x, l.y, l.text, { font = font('medium') })
  end
  local b = L.exit
  gg:rect(b.x, b.y, b.w, b.h, { line_width = C.RULE_LW })
  local tw = measure('medium', 'Exit app')
  gg:text(b.x + math.floor((b.w - tw) / 2),
    b.y + math.floor((b.h - line_height('medium')) / 2), 'Exit app',
    { font = font('medium') })
end

-- Settings body: the bookshelf line, the download-folder
-- radio choice, centered Log out above the navigation bar,
-- and an About footer under Log out / above the nav. One
-- layout function feeds both drawing and tap hit-testing.
local function settings_layout()
  local width = W - 2 * SIDE
  local lh = line_height('small')
  local folder = F.valid_folder(UI.folder) and UI.folder
    or 'Downloads'
  local facts = {
    'Open downloaded books from the Xteink Bookshelf.',
  }
  local lines = {}
  local y = header_bottom() + 40
  local note_y = y
  for _, fact in ipairs(facts) do
    local wrapped = {}
    wrap_into(wrapped, fact, 'small', width)
    for _, l in ipairs(wrapped) do
      lines[#lines + 1] = { text = l, x = SIDE, y = y }
      y = y + lh + 8
    end
    y = y + 20
  end
  y = y + 28  -- clear space after the text, before the controls
  -- download-folder choice: radio rows (circle + label, filled
  -- dot on the selected one), Downloads / Documents / Public
  -- (Books confirmed unwritable on-device, never offered),
  -- persisted, default Downloads.
  lines[#lines + 1] = { text = 'Save EPUBs to:', x = SIDE, y = y }
  y = y + lh + 20
  local folder_buttons = {}
  for _, name in ipairs(C.FOLDERS) do
    -- tighter still (v0.4.7); 42px rows keep a usable target
    folder_buttons[#folder_buttons + 1] = {
      name = name, selected = name == folder,
      x = SIDE, y = y, w = width, h = 42,
      cx = SIDE + 18, cy = y + 21, r = 12,
      label_x = SIDE + 48,
    }
    y = y + 44
  end
  y = y - 2
  local logout = token and {
      x = math.floor((W - 220) / 2), y = y + 32, w = 220, h = 64 }
    or nil
  -- About footer, anchored above the nav bar
  local footer_texts = {
    'Version ' .. C.VERSION,
    'Developed by jpazer',
    'Built in conjunction with Muse (Meta AI)',
  }
  local footer = {}
  local fy = BTN_Y - 18 - #footer_texts * (lh + 6)
  for _, t in ipairs(footer_texts) do
    local line = { text = t, x = SIDE, y = fy, footer = true }
    footer[#footer + 1] = line
    lines[#lines + 1] = line
    fy = fy + lh + 6
  end
  return {
    note_y = note_y,
    lines = lines,
    footer = footer,
    logout = logout,
    folder = folder,
    folder_buttons = folder_buttons,
  }
end

local function draw_settings(gg)
  local L = settings_layout()
  for _, l in ipairs(L.lines) do
    gg:text(l.x, l.y, l.text, { font = font('small') })
  end
  for _, b in ipairs(L.folder_buttons) do
    -- radio: circle outline, filled dot when selected, label
    gg:circle(b.cx, b.cy, b.r,
      { line_width = b.selected and C.HEAD_LW or C.RULE_LW })
    if b.selected then
      gg:circle(b.cx, b.cy, 5, { fill = true })
    end
    gg:text(b.label_x,
      b.cy - math.floor(line_height('medium') / 2),
      b.name, { font = font('medium') })
  end
  if L.logout then
    local b = L.logout
    gg:rect(b.x, b.y, b.w, b.h, { line_width = C.RULE_LW })
    local tw = measure('medium', 'Log out')
    gg:text(b.x + math.floor((b.w - tw) / 2),
      b.y + math.floor((b.h - line_height('medium')) / 2), 'Log out',
      { font = font('medium') })
  end
end

-- Login screen eye toggle: slashed eye = password hidden (default),
-- open eye = plain text for the next entry. The firmware keyboard is
-- modal with no built-in show option, so the toggle lives here,
-- above the status band / page strip / nav bar. One layout function
-- feeds both drawing and tap hit-testing.
local function login_layout()
  return { toggle = { x = SIDE, y = list_bottom() - 80, w = 320, h = 66 } }
end

local function draw_login_toggle(gg)
  local b = login_layout().toggle
  local cy = b.y + math.floor(b.h / 2)
  F.draw_eye(gg, b.x + 20, cy, not UI.show_password)
  local label = UI.show_password and 'Hide password' or 'Show password'
  gg:text(b.x + 52, cy - math.floor(line_height('medium') / 2), label,
    { font = font('medium') })
end

-- small filled star marking a followed series
local function star_points(cx, cy, outer)
  local pts = {}
  for i = 0, 9 do
    local r = (i % 2 == 0) and outer or outer * 0.42
    local a = -math.pi / 2 + i * math.pi / 5
    pts[#pts + 1] = math.floor(cx + r * math.cos(a) + 0.5)
    pts[#pts + 1] = math.floor(cy + r * math.sin(a) + 0.5)
  end
  return pts
end

local function draw_star(gg, cx, cy)
  gg:polygon(star_points(cx, cy, 11), { fill = true })
end

-- Part-row icon columns at the right edge (tap targets ~44px wide):
-- downloaded check, preview eye, download. Icons center vertically in
-- the dynamic row height.
C.PART_ICON_DX = { check = 152, eye = 92, download = 30 }
F.part_icon_x = function(name)
  return W - SIDE - C.PART_ICON_DX[name]
end

F.draw_eye = function(gg, cx, cy, locked)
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

F.draw_progress = function(gg, cx, cy, frac)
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

F.draw_check = function(gg, cx, cy)
  local lw = { line_width = C.ICON_LW }
  gg:line(cx - 11, cy, cx - 3, cy + 8, lw)
  gg:line(cx - 3, cy + 8, cx + 12, cy - 9, lw)
end

F.draw_download_small = function(gg, cx, cy)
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
F.row_render = function(kind, r)
  if kind == 'series_list' then return r.title, r.sub end
  return row_label(r), row_sub(r)
end

F.row_reserve = function(kind, r)
  if kind == 'browse_list' then
    return 44 + (row_followed(r) and 40 or 0)  -- A-Z rail + star
  elseif kind == 'series_list' then
    return row_followed(r) and 40 or 0
  elseif kind == 'parts' or r.kind == 'part' then
    return C.PART_ICON_DX.check + 26
  elseif r.kind == 'vol' then
    return 44  -- downloaded-check column, kept aligned either way
  end
  return 0
end

UI.layout_ver = 0
F.invalidate_layout = function()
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
F.row_metrics = function(kind, r, retain)
  local cache = UI.metrics_cache
  if retain ~= false and cache and cache[r]
    and cache[r].kind == kind then
    return cache[r].m
  end
  UI.metrics_computed = (UI.metrics_computed or 0) + 1
  local title, sub = F.row_render(kind, r)
  local reserve = F.row_reserve(kind, r)
  local text_w = W - 2 * SIDE - reserve
  local tlines = {}
  wrap_into(tlines, tostring(title or ''), 'medium', text_w)
  if #tlines == 0 then tlines = { '' } end
  if #tlines > 2 then
    -- Truncated titles: the drawn second line is fit() of the whole
    -- remainder. Height must count exactly the drawn lines (2), and
    -- the fit must not re-wrap: fit() guarantees one line <= text_w.
    -- (The big-gap bug: height reserved for the untruncated wrap
    -- while drawing showed the truncated 2 lines.)
    tlines[2] = fit(table.concat(tlines, ' ', 2), 'medium', text_w)
    for i = #tlines, 3, -1 do tlines[i] = nil end
  end
  local title_h = #tlines * line_height('medium')
    + (#tlines - 1) * 2
  local sub_h = (sub and sub ~= '')
    and (6 + line_height('small')) or 0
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
F.page_starts = function(items, kind)
  local avail = math.max(60, list_bottom() - list_top())
  local hit = UI.starts_cache
  if hit and hit.items == items and hit.kind == kind
    and hit.n == #items and hit.avail == avail and hit.w == W
    and hit.ver == UI.layout_ver then
    return hit.starts
  end
  local starts, used = { 1 }, 0
  for i, r in ipairs(items) do
    local h = F.row_metrics(kind, r, false).h
    if used > 0 and used + h > avail then
      starts[#starts + 1] = i
      used = 0
    end
    used = used + h
  end
  UI.starts_cache = { items = items, kind = kind, n = #items,
    avail = avail, w = W, ver = UI.layout_ver, starts = starts }
  UI.starts_cache_n = 1
  return starts
end

page_count_items = function(items, kind)
  if #items == 0 then return 1 end
  return #F.page_starts(items, kind)
end

-- rows on `page` with their top offsets: { {item, y, h}, ... }
F.page_rows = function(items, page, kind)
  local starts = F.page_starts(items, kind)
  page = math.max(1, math.min(#starts, page))
  local first = starts[page]
  local last = (starts[page + 1] or (#items + 1)) - 1
  local out, y = {}, list_top()
  for i = first, last do
    local h = F.row_metrics(kind, items[i]).h
    out[#out + 1] = { item = items[i], index = i, y = y, h = h }
    y = y + h
  end
  return out
end

local function draw_rows(gg, items, page, kind)
  if UI.loading == screen then
    -- skeleton bars with divider lines like real rows; the only
    -- "Loading..." text is the bottom status/busy line
    local y = list_top()
    local div_end = screen == 'browse' and (W - SIDE - 44)
      or (W - SIDE)
    while y + 72 <= list_bottom() do
      gg:rect(SIDE, y + C.ROW_PAD,
        math.floor((W - 2 * SIDE) * 0.72), 16,
        { line_width = 1, color = C.SKELETON_COLOR })
      gg:rect(SIDE, y + C.ROW_PAD + 26,
        math.floor((W - 2 * SIDE) * 0.45), 12,
        { line_width = 1, color = C.SKELETON_COLOR })
      gg:line(SIDE, y + 72, div_end, y + 72,
        { line_width = C.RULE_LW })
      y = y + 72
    end
    return
  end
  for _, pr in ipairs(F.page_rows(items, page, kind)) do
    local r, y = pr.item, pr.y
    local m = F.row_metrics(kind, r)
    local ty = y + C.ROW_PAD
    for _, l in ipairs(m.tlines) do
      gg:text(SIDE, ty, l, { font = font('medium') })
      ty = ty + line_height('medium') + 2
    end
    if m.sub and m.sub ~= '' then
      gg:text(SIDE, ty - 2 + 6, fit(m.sub, 'small', m.text_w),
        { font = font('small') })
    end
    local cy = y + math.floor(pr.h / 2)
    if kind == 'series_list' or kind == 'browse_list' then
      if row_followed(r) then
        draw_star(gg, W - SIDE - (kind == 'browse_list' and 60 or 16), cy)
      end
    elseif kind == 'parts' or r.kind == 'part' then
      if F.part_downloaded(r) then
        F.draw_check(gg, F.part_icon_x('check'), cy)
      end
      F.draw_eye(gg, F.part_icon_x('eye'), cy, r.locked)
      -- no ring on part rows: it belongs to a volume download
      -- only (header icon); a part download shows the popup
      F.draw_download_small(gg, F.part_icon_x('download'), cy)
    elseif r.kind == 'vol' and F.volume_downloaded(r) then
      F.draw_check(gg, W - SIDE - 20, cy)
    end
    -- end divider kept (user likes it), thin; on Browse it stops
    -- short of the A-Z rail instead of running underneath it
    gg:line(SIDE, y + pr.h,
      kind == 'browse_list' and (W - SIDE - 44) or (W - SIDE),
      y + pr.h, { line_width = C.RULE_LW })
  end
  if #items == 0 and not busy then
    gg:text(SIDE, list_top() + 24, 'Nothing here yet.',
      { font = font('medium') })
  end
end

-- Rail: A-Z mode shows base letters every three (A D G J M P S
-- V Y) plus Z, ONE dot between labeled letters, adjacent
-- letters expanded, current bold (A on load). Newest mode shows
-- + at the top, - at the bottom, and 24 dots between (26 spots,
-- same as A-Z; fraction catalog jumps). Tap only (drag removed
-- v0.4.4); every slot keeps its tap mapping.
F.rail_geometry = function(n)
  local top, bottom = list_top(), list_bottom()
  local pad = C.RAIL_PAD
  local slot = math.max(8, (bottom - top - 2 * pad) / (n or 26))
  return top + pad, slot
end
F.rail_letter_at = function(y)
  local top, slot = F.rail_geometry(26)
  local i = math.max(1, math.min(26,
    math.floor((y - top) / slot) + 1))
  return string.char(string.byte('A') + i - 1)
end
F.rail_fraction_at = function(y)
  -- as many spots as the A-Z rail: 26 (+ / 24 dots / -)
  local top, slot = F.rail_geometry(26)
  local i = math.max(1, math.min(26,
    math.floor((y - top) / slot) + 1))
  return (i - 1) / 25
end
F.rail_current = function()
  if UI.rail_target then return UI.rail_target end
  if #browse_items > 0 then
    local starts = F.page_starts(browse_items, 'browse_list')
    local first = browse_items[starts[F.browse_local_page()] or 1]
    local cur = first and F.browse_initial(first.title) or nil
    if cur then return cur end
  end
  return 'A'
end
F.rail_current_frac = function()
  if UI.rail_target_frac ~= nil then return UI.rail_target_frac end
  if UI.browse_total_pages and UI.browse_total_pages > 1 then
    local f = (browse_page - 1) / (UI.browse_total_pages - 1)
    return math.floor(f * 25 + 0.5) / 25
  end
  if browse_page <= 1 then return 0 end
  if browse_done
      and browse_page >= F.browse_last_loaded_page() then
    return 1
  end
  return nil
end
F.rail_entries = function()
  local entries = {}
  if UI.browse_sort == 'NEWEST' then
    -- 26 spots like A-Z: + at the top, - at the bottom,
    -- 24 dots evenly spaced between
    local top, slot = F.rail_geometry(26)
    local cur = F.rail_current_frac()
    for i = 1, 26 do
      local frac = (i - 1) / 25
      entries[i] = {
        frac = frac,
        label = i == 1 and '+' or i == 26 and '-' or '.',
        cx = W - SIDE - 18,
        cy = top + math.floor(slot * (i - 0.5)),
        slot_h = slot, current = cur == frac,
      }
    end
    return entries
  end
  local top, slot = F.rail_geometry(26)
  local cur = F.rail_current()
  local cur_i = string.byte(cur) - string.byte('A') + 1
  for i = 1, 26 do
    local letter = string.char(string.byte('A') + i - 1)
    local labeled = (i - 1) % 3 == 0 or letter == 'Z'
      or math.abs(i - cur_i) <= 1
    entries[i] = {
      letter = letter,
      label = labeled and letter or nil,  -- nil = skipped
      cx = W - SIDE - 18,
      cy = top + math.floor(slot * (i - 0.5)),
      slot_h = slot,
      current = letter == cur,
    }
  end
  return entries
end
-- One dot per gap between consecutive labeled letters, centered
-- in the gap (A-Z mode; Newest dots are entries themselves).
F.rail_dots = function(entries)
  entries = entries or F.rail_entries()
  if UI.browse_sort == 'NEWEST' then return {} end
  local dots, prev = {}, nil
  for i, e in ipairs(entries) do
    if e.label then
      if prev and i - prev > 1 then
        dots[#dots + 1] = {
          cx = e.cx,
          cy = math.floor((entries[prev].cy + e.cy) / 2),
          letter = entries[math.floor((prev + i) / 2)].letter,
        }
      end
      prev = i
    end
  end
  return dots
end

F.draw_browse_rail = function(gg)
  local entries = F.rail_entries()
  for _, d in ipairs(F.rail_dots(entries)) do
    gg:circle(d.cx, d.cy, 3, { fill = true })
  end
  for _, e in ipairs(entries) do
    if e.label == '.' then
      gg:circle(e.cx, e.cy, e.current and 5 or 3, { fill = true })
    elseif e.label then
      if e.current then
        -- bold: larger font, double-struck (no bold face on device)
        local tw = measure('medium', e.label)
        local x = e.cx - math.floor(tw / 2)
        local y = e.cy - math.floor(line_height('medium') / 2)
        gg:text(x, y, e.label, { font = font('medium') })
        gg:text(x + 1, y, e.label, { font = font('medium') })
      else
        local tw = measure('small', e.label)
        gg:text(e.cx - math.floor(tw / 2),
          e.cy - math.floor(line_height('small') / 2), e.label,
          { font = font('small') })
      end
    end
  end
end

-- Browse sort strip under the header: two fat options, the
-- selected one dotted + double-struck. One layout for draw+tap.
F.browse_strip_layout = function()
  local y = header_bottom()
  local opts = {
    { sort = 'AZ', label = 'A-Z' },
    { sort = 'NEWEST', label = 'Newest' },
  }
  local w = math.floor((W - 2 * SIDE) / 2)
  for i, o in ipairs(opts) do
    o.x = SIDE + (i - 1) * w
    o.y, o.w, o.h = y, w, C.BROWSE_STRIP_H
    o.selected = (UI.browse_sort or 'AZ') == o.sort
  end
  return { y = y, h = C.BROWSE_STRIP_H, options = opts }
end
F.draw_browse_strip = function(gg)
  local L = F.browse_strip_layout()
  for _, o in ipairs(L.options) do
    local tw = measure('medium', o.label)
    local cx = o.x + math.floor(o.w / 2)
    local ty = o.y + math.floor(
      (o.h - line_height('medium')) / 2) - 4
    gg:text(cx - math.floor(tw / 2), ty, o.label,
      { font = font('medium') })
    if o.selected then
      gg:text(cx - math.floor(tw / 2) + 1, ty, o.label,
        { font = font('medium') })
      gg:circle(cx, o.y + o.h - 9, 4, { fill = true })
    end
  end
  gg:line(SIDE, L.y + L.h, W - SIDE, L.y + L.h,
    { line_width = C.RULE_LW })
end

local buttons = {}  -- rebuilt each draw: {label, fn, icon, active}

-- Drawn vector icons in the Licorice Desktop style: bold lines matching
-- the Desktop's icon/card stroke weight, no boxes. Unicode glyph
-- coverage in the system font is uncertain, so no glyph icons.
local function draw_icon(gg, name, cx, cy)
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
    gg:polygon(star_points(cx, cy, 17), { fill = true })
  elseif name == 'star_outline' then  -- not following
    gg:polygon(star_points(cx, cy, 17), lw)
  elseif name == 'eye' then
    F.draw_eye(gg, cx, cy, false)
  elseif name == 'check' then
    F.draw_check(gg, cx, cy)
  end
end

-- Top-right header action: follow star (series) or download
-- (volume/preview; the progress circle while a VOLUME download
-- runs -- a part-row download shows no ring).
F.draw_header_action = function(gg)
  local action = F.header_action()
  if not action then return end
  local cx, cy = F.header_icon_cx(), F.header_icon_cy()
  if action == 'download' and UI.dl_progress
      and UI.dl_progress.ring then
    F.draw_progress(gg, cx, cy, UI.dl_progress.frac)
  else
    draw_icon(gg, action, cx, cy)
  end
end

-- Back arrow top-left of the title on sub-screens, vertically
-- centered with the title block like the action icon.
F.draw_header_back = function(gg)
  if not F.has_header_back() then return end
  draw_icon(gg, 'back', F.header_back_cx(), F.header_icon_cy())
end

-- Bottom bar, home-screen style: no boxes around icons, every button in
-- an equal slot spread across the full width, generous tap targets.
-- Text buttons keep a light outline with proper padding. The
-- current section gets a dot under its icon. Rects are stored on
-- the buttons for tap hit-testing. Sub-screens/done: the back
-- arrow sits further left (its own narrow zone) and everything
-- Sub-screens/done have no bottom buttons: back is in
-- the header, Exit app sits below the completion text.
local function draw_buttons(gg)
  local n = #buttons
  if n == 0 then return end
  local fixed = buttons[1] and buttons[1][5] ~= nil
  local cy = fixed and (BTN_Y + math.floor(BTN_H / 2))
    or (BTN_Y + math.floor(BTN_H / 2) - 4)
  for i, b in ipairs(buttons) do
    local x, bw
    if fixed and b[5] == 1 then
      x, bw = 0, C.BACK_W
    elseif fixed then
      x, bw = C.BACK_W, W - C.BACK_W
    else
      local slot = W / n
      x = math.floor(slot * (i - 1))
      bw = math.floor(slot * i) - x
    end
    b.x, b.w = x, bw
    local cx = x + math.floor(bw / 2)
    if b[3] then
      draw_icon(gg, b[3], cx, cy)
      if b[4] then gg:circle(cx, cy + 26, 4, { fill = true }) end
    else
      local label, fname = b[1], 'medium'
      if measure(fname, label) > bw - 64 then fname = 'small' end
      label = fit(label, fname, bw - 64)
      local tw = measure(fname, label)
      local box_w = math.min(bw - 16, math.max(tw + 56, 120))
      local box_x = cx - math.floor(box_w / 2)
      gg:rect(box_x, BTN_Y + 10, box_w, BTN_H - 20,
        { line_width = C.RULE_LW })
      local ty = BTN_Y + 10
        + math.floor((BTN_H - 20 - line_height(fname)) / 2)
      gg:text(cx - math.floor(tw / 2), ty, label, { font = font(fname) })
    end
  end
end

-- No Prev/Next buttons: paging is left/right swipe or the side buttons,
-- like turning pages. A small "2/5" at the bottom, flanked by
-- left/right chevrons, shows there is more either way.
page_info = function()
  if screen == 'home' then
    return home_page, page_count_items(home_items, 'series_list')
  elseif screen == 'search' then
    return search_page, page_count_items(search_items, 'series_list')
  elseif screen == 'browse' then
    return browse_page, F.browse_last_loaded_page()
  elseif screen == 'series' then
    return series_page, page_count_items(series_rows, 'series_rows')
  elseif screen == 'volume' and current_vol then
    return volume_page,
      page_count_items(current_vol.parts_rows or {}, 'parts')
  elseif screen == 'preview' then return preview_page, #preview_pages
  elseif screen == 'desc' then return desc_page, #desc_pages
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
F.page_layout = function()
  local page, count = page_info()
  if not page or not count then return nil end
  if count <= 1 and not F.is_sub() and screen ~= 'browse' then
    return nil
  end
  -- Browse: current/total-known, + while more may exist (the
  -- total grows as windows load; plain once the end is known).
  -- Elsewhere n/m as before.
  local label
  if screen == 'browse' then
    local known, exact = F.browse_known_total()
    label = page .. '/' .. known .. (exact and '' or '+')
  else
    label = page .. '/' .. count
  end
  local label_w = measure('medium', label)
  local center_x = W / 2
  local label_x = math.floor(center_x - label_w / 2)
  local strip_y = F.page_strip_y()
  local cy = F.is_sub() and (BTN_Y + math.floor(BTN_H / 2))
    or (PAGE_Y + math.floor(C.PAGE_H / 2))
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
    label_y = cy - math.floor(line_height('medium') / 2),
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

local function draw_page_indicator(gg)
  local L = F.page_layout()
  if not L then return end
  -- pressed state: the tapped control only, thickened -- no box
  -- around the page numbers (or anything else)
  local kind = UI.flash and UI.flash.screen == screen
    and UI.flash.kind or nil
  gg:text(L.label_x, L.label_y, L.label, { font = font('medium') })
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

local function build_buttons()
  buttons = {}
  local function add(label, fn, icon, active, slot)
    buttons[#buttons + 1] = { label, fn, icon, active, slot }
  end
  -- The main sections share one consistent icon bar, same icons in the
  -- same order on every main screen (the set used to change per screen,
  -- which read as different functions). The current section gets a dot;
  -- tapping it again refreshes that section (no separate Refresh icon:
  -- it overlapped confusingly with Recent's clock).
  local function main_bar(current)
    add('Follows', function()
      screen = 'home'; load_follows()
    end, 'follows', current == 'follows')
    add('Recent', function()
      screen = 'home'
      -- fresh open: default day, previous day if it is empty
      load_recent(nil, true)
    end, 'recent', current == 'recent')
    add('Browse', function()
      if screen == 'browse' then  -- re-tap refreshes the list
        F.cancel_pending()
        F.free_browse()
      end
      open_browse()
    end, 'browse', current == 'browse')
    add('Search', ask_search, 'search', current == 'search')
    add('Settings', function()
      -- switching tabs mid-load is allowed: abandon the load;
      -- leaving Browse frees its catalog
      F.bump_gen()
      F.cancel_pending()
      F.free_browse()
      UI.loading = nil
      screen = 'settings'
    end, 'settings', current == 'settings')
  end
  if screen == 'login' then
    add('Log in', ask_login)
  elseif screen == 'home' then
    main_bar(home_mode == 'recent' and 'recent' or 'follows')
  elseif screen == 'search' then
    main_bar('search')
  elseif screen == 'browse' then
    main_bar('browse')
  elseif screen == 'series' or screen == 'volume'
    or screen == 'preview' or screen == 'desc' then
    -- no bottom buttons: back arrow top-left in the header,
    -- action icon top-right, pagination screen-centered below
  elseif screen == 'done' then
    -- no bottom bar: header back arrow + Exit app below the text
  -- (settings-login keeps its fixed slots)
  elseif screen == 'settings' then
    if token then
      main_bar('settings')  -- Log out lives above the bar (draw_settings)
    else
      add('Back', function() screen = 'login' end, 'back', nil, 1)
      add('Log in', ask_login, nil, nil, 3)
    end
  end
end

-- read the real screen size (community apps do this every draw); layout
-- follows W/H instead of assuming 480x800
local function sync_screen()
  local okw, w = pcall(function() return tonumber(ctx.screen.width) end)
  local okh, h = pcall(function() return tonumber(ctx.screen.height) end)
  w, h = (okw and w and w > 0) and w or 480, (okh and h and h > 0) and h or 800
  if w == W and h == H then return end
  W, H = w, h
  BTN_Y = H - BTN_H - 8
  PAGE_Y = BTN_Y - C.PAGE_H
  F.clear_measure_cache()
  if F.invalidate_layout then F.invalidate_layout() end
end

function on_draw(c, gg)
  if not gg then return end
  sync_screen()
  local ok, e = pcall(function()
    gg:clear(0)
    local htitle, hsub = current_header()
    if htitle ~= '' then draw_header(gg, htitle, hsub) end
    F.draw_header_action(gg)
    F.draw_header_back(gg)
    if screen == 'login' then
      draw_body(gg, 'Log in with your J-Novel Club account to download the '
        .. 'prepub parts your subscription covers as EPUBs for the regular '
        .. 'reader. Only a login token is kept on the card, never your '
        .. 'password.')
      draw_login_toggle(gg)
    elseif screen == 'home' then
      if home_mode == 'recent' then draw_recent_strip(gg) end
      draw_rows(gg, home_items, home_page, 'series_list')
    elseif screen == 'search' then
      draw_rows(gg, search_items, search_page, 'series_list')
    elseif screen == 'browse' then
      F.draw_browse_strip(gg)
      draw_rows(gg, browse_items, F.browse_local_page(),
        'browse_list')
      F.draw_browse_rail(gg)  -- stays up during rail-jump skeleton
    elseif screen == 'series' then
      draw_desc_block(gg)
      draw_rows(gg, series_rows, series_page, 'series_rows')
    elseif screen == 'volume' and current_vol then
      draw_desc_block(gg)
      draw_rows(gg, current_vol.parts_rows or {}, volume_page, 'parts')
    elseif screen == 'preview' and menu_part then
      local y = header_bottom() + 22
      if UI.loading == 'preview' then
        for _ = 1, 8 do
          gg:rect(SIDE, y, math.floor((W - 2 * SIDE) * 0.85), 14,
            { line_width = 1, color = C.SKELETON_COLOR })
          y = y + 40
        end
      elseif preview_page == 1 and #UI.preview_desc > 0 then
        for _, l in ipairs(UI.preview_desc) do
          gg:text(SIDE, y, l, { font = font('small') })
          y = y + line_height('small') + 2
        end
        y = y + 16
      end
      local lh = line_height('medium') + 6
      for _, l in ipairs(preview_pages[preview_page] or {}) do
        if l ~= '' then
          gg:text(SIDE, y, l, { font = font('medium') })
        end
        y = y + lh
      end
      if #preview_pages > 0 and preview_page >= #preview_pages then
        local card_y = BTN_Y - 72
        gg:rect(SIDE, card_y, W - 2 * SIDE, 58,
          { line_width = C.RULE_LW })
        local msg = preview_capped
          and 'End of preview.'
          or 'End of part.'
        local wrapped = {}
        wrap_into(wrapped, msg, 'medium', W - 2 * SIDE - 32)
        local cy = card_y + 12
        for _, l in ipairs(wrapped) do
          gg:text(SIDE + 16, cy, l, { font = font('medium') })
          cy = cy + line_height('medium') + 4
        end
      end
    elseif screen == 'desc' then
      local y = header_bottom() + 22
      local lh = line_height('medium') + 6
      for _, l in ipairs(desc_pages[desc_page] or {}) do
        if l ~= '' then gg:text(SIDE, y, l, { font = font('medium') }) end
        y = y + lh
      end
    elseif screen == 'done' then
      F.draw_done(gg)
    elseif screen == 'settings' then
      draw_settings(gg)
    end
    F.status_watch()
    draw_page_indicator(gg)
    build_buttons()
    draw_buttons(gg)
    F.draw_popup(gg)  -- status/busy popup overlays everything
  end)
  if not ok then
    -- draw failure (e.g. not enough memory): shed every cache
    -- and reset in-progress flags so the next draw / navigation
    -- works, instead of wedging on the error screen
    if F.reset_flags then F.reset_flags() end
    if screen ~= 'browse' then F.free_browse() end
    pcall(function()
      gg:text(8, H - 60, fit('draw ERR ' .. tostring(e), 'small', W - 16),
        { font = font('small') })
    end)
  end
end

------------------------------------------------------------------ input

local function row_at(items, page, y, kind)
  if y < list_top() or y >= list_bottom() then return nil, nil end
  for _, pr in ipairs(F.page_rows(items, page, kind)) do
    if y >= pr.y and y < pr.y + pr.h then
      return pr.item, pr.index
    end
  end
  return nil, nil
end

-- Part row tap zones: download icon at the far right, eye icon next to
-- it, row body (including the downloaded check) opens the preview.
-- Locked parts show why preview is unavailable; download still works.
local function part_tap(r, vol, back, x)
  menu_part, menu_vol, menu_back = r, vol, back
  if UI.volume_refreshing and screen == 'volume' then
    status = 'Still loading parts...'
    return
  end
  if x >= F.part_icon_x('download') - 31 then
    if UI.loading == 'volume' then
      status = 'Still loading parts...'
    else
      menu_get_epub()
    end
  else
    start_preview(r, vol, back)
  end
end

-- Back from a sub-screen, exactly like the back arrow. Abandons
-- any in-flight load for the screen being left (generation bump +
-- cancel), except description, which sits over its origin screen
-- while that screen may still be loading behind it.
F.sub_back = function()
  local from = screen
  if from == 'desc' then
    screen = desc_back
    desc_pages, desc_page = {}, 1  -- free the description pages
    return true
  end
  if not F.is_sub() then return false end
  F.bump_gen()
  F.cancel_pending()
  if UI.loading == from then UI.loading = nil end
  status = nil
  if from == 'preview' then
    preview_pages, preview_page = {}, 1
    UI.preview_desc = {}
    screen = menu_back
  elseif from == 'volume' then
    UI.volume_refreshing = nil
    F.strip_part_descs(current_vol)  -- volume desc stays prefetched
    screen = 'series'
  elseif from == 'series' then
    -- leaving the series frees its rows/descriptions; reopening
    -- refetches. Search/Home rows released by a preview/download
    -- reload on the way back.
    series_rows, series_page = {}, 1
    series_desc, series_creator = nil, nil
    UI.series_desc_tried, UI.series_desc_loading = nil, nil
    UI.desc_prefetching, UI.series_bg_again = nil, nil
    current_vol, menu_part, menu_vol = nil, nil, nil
    preview_pages, desc_pages = {}, {}
    F.clear_layout_caches()
    if series_back == 'home' then back_home()
    elseif series_back == 'browse' then open_browse()  -- reloads
    elseif series_back == 'search' and #search_items == 0
      and UI.search_term then
      do_search(UI.search_term)
    else screen = series_back end
    F.gc()
  end
  if screen == 'series' and series_id_current then
    -- description/counts/prefetch interrupted by a volume or
    -- preview visit resume here
    local gen, sid = UI.gen, series_id_current
    F.fetch_series_desc(gen, sid, function()
      F.series_background(gen, sid)
    end)
  end
  return true
end

-- Immediate page-turn feedback: thicken ONLY the tapped control
-- (‹, ›, «, or » -- no box around the numbers), land the turn,
-- and clear the pressed state after ~1s. On Browse -- the slow
-- screen -- the turn is deferred a beat via ctx:after so the
-- feedback frame paints before the heavier page render.
F.page_feedback = function(dir, apply, kind)
  local flash = { dir = dir, screen = screen,
    kind = kind or (dir < 0 and 'prev' or 'next') }
  UI.flash = flash
  refresh()
  if screen == 'browse' and ctx.after then
    UI.page_queue = UI.page_queue or {}
    UI.page_queue[#UI.page_queue + 1] =
      { fn = apply, gen = UI.gen, screen = screen }
    if not UI.page_pending then
      UI.page_pending = true
      local function land()
        UI.page_pending = nil
        local queue = UI.page_queue
        UI.page_queue = nil
        for _, q in ipairs(queue or {}) do
          if q.gen == UI.gen and q.screen == screen then
            local ok, e = pcall(q.fn)
            if not ok then
              F.reset_flags()
              status = 'Error: ' .. short(e, 60)
            end
          end
        end
        refresh()
      end
      local ok = pcall(function() ctx:after(60, land) end)
      if not ok then land() end
    end
  else
    local ok, e = pcall(apply)
    if not ok then
      F.reset_flags()
      status = 'Error: ' .. short(e, 60)
    end
  end
  -- pressed state goes away after about a second
  if ctx.after then
    pcall(function()
      ctx:after(C.FLASH_MS, function()
        if UI.flash == flash then
          UI.flash = nil
          refresh()
        end
      end)
    end)
  end
end

-- Pagination tap zones from the drawn layout: fat targets around
-- each glyph, label halves step. « on page 1 is a no-op (it
-- does NOT go back); ‹ on page 1 of a sub-screen goes back.
F.page_tap = function(x)
  local L = F.page_layout()
  if not L then return end
  if x < L.jump_prev_edge then F.page_jump(-1)
  elseif x < L.center_x then page_step(-1)
  elseif x < L.jump_next_edge then page_step(1)
  else F.page_jump(1) end
end

-- Rail tap: skeleton + bold target immediately, then the jump
-- lands a beat later (or after scanning windows), so a tap
-- never looks ignored while Browse thinks. A jump failure
-- clears the loading/target flags: navigation always works.
F.rail_tap = function(letter)
  UI.rail_target = letter
  F.set_loading('browse')
  refresh()
  local function apply()
    if screen ~= 'browse' then
      UI.rail_target = nil
      if UI.loading == 'browse' then UI.loading = nil end
      return
    end
    local ok, jumped = pcall(F.browse_jump, letter)
    if not ok then
      F.clear_loading('browse')
      UI.rail_target = nil
      UI.browse_letter = nil
      F.clear_layout_caches()
      status = 'Browse jump failed: ' .. short(jumped, 60)
      F.gc()
    elseif jumped or not UI.browse_loading then
      F.clear_loading('browse')
      UI.rail_target = nil
    end
    -- else: scanning windows; completion clears the skeleton
    -- via browse_scan, and the target stays bold meanwhile.
    -- Clear the bold target once the scan lands:
    if UI.browse_loading and ctx.after then
      local function watch()
        if screen == 'browse' and UI.rail_target == letter
            and not UI.browse_loading and not UI.browse_letter then
          UI.rail_target = nil
          F.clear_loading('browse')
          refresh()
        elseif screen == 'browse'
            and UI.rail_target == letter then
          pcall(function() ctx:after(300, watch) end)
        end
      end
      pcall(function() ctx:after(300, watch) end)
    end
    refresh()
  end
  if ctx.after then
    local ok = pcall(function() ctx:after(60, apply) end)
    if not ok then apply() end
  else
    apply()
  end
end

F.rail_tap_fraction = function(frac)
  UI.rail_target_frac = frac
  F.set_loading('browse')
  refresh()
  local function apply()
    if screen ~= 'browse' then
      UI.rail_target_frac = nil
      if UI.loading == 'browse' then UI.loading = nil end
      return
    end
    local ok, jumped = pcall(F.browse_fraction, frac)
    if not ok then
      F.clear_loading('browse')
      UI.rail_target_frac = nil
      UI.browse_fraction = nil
      F.clear_layout_caches()
      status = 'Browse jump failed: ' .. short(jumped, 60)
      F.gc()
    elseif jumped or not UI.browse_loading then
      F.clear_loading('browse')
      UI.rail_target_frac = nil
    elseif ctx.after then
      local function watch()
        if screen == 'browse'
            and UI.rail_target_frac == frac
            and not UI.browse_loading
            and UI.browse_fraction == nil then
          UI.rail_target_frac = nil
          F.clear_loading('browse')
          refresh()
        elseif screen == 'browse'
            and UI.rail_target_frac == frac then
          pcall(function() ctx:after(300, watch) end)
        end
      end
      pcall(function() ctx:after(300, watch) end)
    end
    refresh()
  end
  if ctx.after then
    local ok = pcall(function() ctx:after(60, apply) end)
    if not ok then apply() end
  else
    apply()
  end
end

local function tap(x, y)
  -- popup x closes it, even mid-download (fat target)
  local P = F.popup_layout()
  if P and P.close and x >= P.close.x and x < P.close.x + P.close.w
      and y >= P.close.y and y < P.close.y + P.close.h then
    status = nil
    UI.status_seen = nil
    return
  end
  if (epub_job or UI.dl_pending) and not pending and not busy then
    -- stale in-progress flag (a download died without cleaning
    -- up): reset it instead of blocking navigation forever
    F.reset_flags()
  end
  if epub_job or UI.dl_pending then
    -- the one blocking case: navigating away mid-EPUB could
    -- corrupt the half-written file / lose the completion screen
    status = 'EPUB download in progress - wait for it to finish.'
    return
  end
  -- NOTE: a pending load no longer blocks taps. Tab switches,
  -- back, and opening another series supersede it (generation
  -- counter + request cancel); stale replies are ignored.
  if y >= BTN_Y then
    if F.is_sub() then
      -- bottom row is pagination alone, screen-centered
      -- (back arrow is top-left in the header)
      F.page_tap(x)
      return
    end
    -- nav bar, bottom-most on main screens
    local n = #buttons
    if n == 0 then return end
    local best, best_d = nil, nil
    for i, b in ipairs(buttons) do
      if b.x then
        local d = x < b.x and (b.x - x)
          or (x > b.x + b.w and (x - b.x - b.w) or 0)
        if not best_d or d < best_d then best, best_d = i, d end
      end
    end
    if not best then
      best = math.max(1, math.min(n, math.floor(x / (W / n)) + 1))
    end
    if buttons[best] then status = nil; buttons[best][2]() end
    return
  end
  if y >= PAGE_Y and not F.is_sub() then
    F.page_tap(x)
    return
  end
  -- header back arrow, top-left of the title, fat target
  if F.has_header_back() and x < C.HEAD_BACK_W
      and y < header_bottom() + 6 then
    status = nil
    if screen == 'done' then screen = UI.done_back or 'volume'
    else F.sub_back() end
    return
  end
  -- Top title bar only: tapping a truncated title expands the
  -- whole title (smaller font); tapping it again collapses.
  -- The back-arrow zone (handled above) and the star/download
  -- zone (right) never toggle; list rows are unchanged.
  if y < header_bottom() + 6 then
    local htitle, hsub = current_header()
    local HL = F.current_header_layout(htitle, hsub)
    local left_edge = F.has_header_back() and C.HEAD_BACK_W or SIDE
    local right_edge = F.header_action() and (W - 92) or (W - SIDE)
    if (HL.truncated or HL.expanded)
      and x >= left_edge and x < right_edge then
      if HL.expanded then
        UI.title_expanded, UI.title_expanded_key = nil, nil
      else
        UI.title_expanded = true
        UI.title_expanded_key = F.header_key(htitle)
      end
      if F.invalidate_layout then F.invalidate_layout() end
      return
    end
  end
  if screen == 'done' then
    local b = F.done_layout().exit
    if x >= b.x and x < b.x + b.w and y >= b.y and y < b.y + b.h then
      pcall(function() ctx:quit() end)
    end
    return
  end
  -- header action icon (follow star / download), fat target
  local action = F.header_action()
  if action and x >= W - 92 and y < header_bottom() + 6 then
    status = nil
    if action == 'download' then
      if screen == 'preview' then
        menu_get_epub()
      elseif UI.loading == 'volume' or UI.volume_refreshing then
        status = 'Still loading parts...'
      elseif current_vol then
        if UI.loading == 'volume' then UI.loading = nil end
        start_epub(current_vol)
      end
    else
      toggle_follow()
    end
    return
  end
  if screen == 'login' then
    local b = login_layout().toggle
    if x >= b.x and x < b.x + b.w and y >= b.y and y < b.y + b.h then
      UI.show_password = not UI.show_password or nil
      status = nil
    end
  elseif screen == 'settings' then
    local L = settings_layout()
    for _, fb in ipairs(L.folder_buttons) do
      if x >= fb.x and x < fb.x + fb.w
          and y >= fb.y and y < fb.y + fb.h then
        UI.folder = fb.name
        save_config()  -- persisted across restarts
        status = nil
        return
      end
    end
    local b = L.logout
    if b and x >= b.x and x < b.x + b.w and y >= b.y and y < b.y + b.h then
      status = nil
      log_out()
      return
    end
  elseif screen == 'home' and home_mode == 'recent'
    and y >= recent_strip_y() and y < recent_strip_y() + C.DAY_STRIP_H then
    local cur = UI.recent_offset or F.recent_default_offset()
    if x < W / 3 then
      load_recent(cur - 1)
    elseif x > 2 * W / 3 then
      if cur < 0 then load_recent(cur + 1) end
    else
      load_recent(nil, true)  -- middle: fresh-open default day
    end
  elseif (screen == 'series' or screen == 'volume') and current_desc()
    and y >= header_bottom() and y < list_top() then
    open_desc()
  elseif screen == 'home' then
    local r = row_at(home_items, home_page, y, 'series_list')
    if r then open_series(r.id, r.title, 'home', r.following, r.slug) end
  elseif screen == 'search' then
    local r = row_at(search_items, search_page, y, 'series_list')
    if r then open_series(r.id, r.title, 'search', r.following, r.slug) end
  elseif screen == 'browse'
      and y >= header_bottom() and y < list_top() then
    -- sort strip: A-Z / Newest
    for _, o in ipairs(F.browse_strip_layout().options) do
      if x >= o.x and x < o.x + o.w then
        status = nil
        F.set_browse_sort(o.sort)
        return
      end
    end
  elseif screen == 'browse' and x >= W - 52
      and y >= list_top() and y < list_bottom() then
    if UI.browse_sort == 'NEWEST' then
      F.rail_tap_fraction(F.rail_fraction_at(y))
    else
      F.rail_tap(F.rail_letter_at(y))  -- dots jump skipped letters
    end
  elseif screen == 'browse' then
    local r = row_at(browse_items, F.browse_local_page(), y,
      'browse_list')
    if r then open_series(r.id, r.title, 'browse', r.following, r.slug) end
  elseif screen == 'series' then
    local r = row_at(series_rows, series_page, y, 'series_rows')
    if r and r.kind == 'part' then
      part_tap(r, r.vol_row, 'series', x)
    elseif r then
      F.open_volume(r)
    end
  elseif screen == 'volume' and current_vol then
    local r = row_at(current_vol.parts_rows or {}, volume_page, y, 'parts')
    if r then part_tap(r, current_vol, 'volume', x) end
  elseif screen == 'preview' then
    -- through page_step so page 1 left-tap goes back like ‹
    page_step(x > W / 2 and 1 or -1)
  end
end

F.page_step_apply = function(delta)
  if screen == 'home' then
    home_page = math.max(1, math.min(
      page_count_items(home_items, 'series_list'), home_page + delta))
  elseif screen == 'search' then
    search_page = math.max(1, math.min(
      page_count_items(search_items, 'series_list'), search_page + delta))
  elseif screen == 'browse' then
    if delta > 0 then browse_next() else browse_prev() end
  elseif screen == 'desc' then
    desc_page = math.max(1, math.min(#desc_pages, desc_page + delta))
  elseif screen == 'series' then
    series_page = math.max(1, math.min(
      page_count_items(series_rows, 'series_rows'), series_page + delta))
    -- count the newly visible volumes (visible-page-first)
    if series_id_current then
      F.series_background(UI.gen, series_id_current)
    end
  elseif screen == 'volume' and current_vol then
    volume_page = math.max(1, math.min(
      page_count_items(current_vol.parts_rows or {}, 'parts'),
      volume_page + delta))
  elseif screen == 'preview' then
    preview_page = math.max(1, math.min(#preview_pages, preview_page + delta))
  end
end

-- ‹ / swipe-right / side-button back on page 1 of a sub-screen
-- navigates back exactly like the back arrow. On main tabs (no
-- back target) it is a no-op. « is jump-to-start only: on page 1
-- it does nothing and never goes back.
page_step = function(delta)
  local page, count = page_info()
  if not page then return end
  if screen == 'home' and home_mode == 'recent' then
    if UI.loading == 'home' then return end
    local cur = UI.recent_offset or F.recent_default_offset()
    if delta < 0 and page <= 1 then
      -- first page: roll to the previous day (explicit step,
      -- never the fresh-open empty-day fallback)
      UI.recent_land_last = true
      load_recent(cur - 1)
      return
    end
    if delta > 0 and count and page >= count then
      if cur < 0 then load_recent(cur + 1) end  -- next day
      return  -- today is the last day there is
    end
  end
  if delta < 0 and page <= 1 then
    if F.is_sub() then F.sub_back() end
    return
  end
  if delta > 0 and count and page >= count
    and screen ~= 'browse' then
    return  -- already at the end (Browse may fetch more)
  end
  F.page_feedback(delta, function() F.page_step_apply(delta) end,
    delta < 0 and 'prev' or 'next')
end

F.page_jump = function(dir)
  local page, count = page_info()
  if not page or not count then return end
  local target = dir < 0 and 1 or count
  if target == page then return end  -- « on page 1: no-op, no back
  F.page_feedback(dir, function()
    if screen == 'home' then home_page = target
    elseif screen == 'search' then search_page = target
    elseif screen == 'browse' then
      if dir < 0 and (UI.browse_base_page or 1) > 1 then
        F.set_loading('browse')
        browse_go_window(0, 1, 1)
      else
        browse_page = target
        F.browse_maybe_prefetch()
      end
    elseif screen == 'desc' then desc_page = target
    elseif screen == 'series' then
      series_page = target
      if series_id_current then
        F.series_background(UI.gen, series_id_current)
      end
    elseif screen == 'volume' then volume_page = target
    elseif screen == 'preview' then preview_page = target end
  end, dir < 0 and 'jump_prev' or 'jump_next')
end

local function go_back()
  if F.is_sub() then return F.sub_back() end
  if screen == 'done' then screen = UI.done_back or 'volume'
  elseif screen == 'search' or screen == 'browse'
    or screen == 'settings' then
    F.bump_gen()
    F.cancel_pending()
    F.free_browse()
    UI.loading = nil
    if token then back_home() else screen = 'login' end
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
F.swipe_to_tab = function()
  if epub_job or UI.dl_pending then
    status = 'EPUB download in progress - wait for it to finish.'
    return
  end
  if screen == 'done' then screen = UI.done_back or 'volume' end
  local guard = 0
  while F.is_sub() and guard < 6 do
    if not F.sub_back() then break end
    guard = guard + 1
  end
end

function on_input(c, ev)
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
        if ev.phase == 'up' then page_step(1) end
      elseif g == 'swipe_up' then
        if ev.phase == 'up' then
          if UI.touch_down_y and UI.touch_down_y >= PAGE_Y
              and F.is_sub() then
            F.swipe_to_tab()
          else
            page_step(1)
          end
        end
      elseif g == 'swipe_right' or g == 'swipe_down' then
        if ev.phase == 'up' then page_step(-1) end
      elseif ev.phase == 'up' then
        tap(ev.x or 0, ev.y or 0)
      end
      if ev.phase == 'up' then UI.touch_down_y = nil end
    elseif ev.type == 'key' then
      if ev.phase ~= 'up' and ev.phase ~= nil then return end
      local k = ev.key
      if k == 'back' then
        if not go_back() then handled = false end
      elseif k == 'right' or k == 'down' then
        page_step(1)
      elseif k == 'left' or k == 'up' then
        page_step(-1)
      end
    end
  end)
  if not ok then
    if F.reset_flags then F.reset_flags() end
    status = 'Error: ' .. short(e, 60)
  end
  refresh()
  return handled
end

function on_load(c)
  local ok, e = pcall(function()
    load_config()
    F.load_download_history()
    if token then
      screen = 'home'
      load_home()
    else
      screen = 'login'
    end
  end)
  if not ok then status = 'Error: ' .. short(e, 60) end
end

function on_leave()
  pcall(function() ctx.net:keep_wifi(1) end)
end
