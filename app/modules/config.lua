-- Application constants.
local Config = {}

Config.SIDE = 24           -- side margin, home-screen breathing room
Config.BTN_H = 76
Config.C = {
  VERSION = '0.7.0',  -- single source; manifest.json must match
  CACHE_MAX_BYTES = 128 * 1024 * 1024, -- L2 ceiling; firmware quota still applies
  CACHE_MAX_BODY = 128 * 1024,         -- one complete JSON response
  CACHE_RAM_BYTES = 64 * 1024,         -- one small raw response, never decoded tables
  CACHE_MAX_ENTRIES = 239,             -- 2 files/entry; room for config/history/index
  AVAIL_TTL = 4 * 3600,  -- availability count cache lifetime (sec)
  POPUP_PAD = 24,     -- roomier popup padding (was 16)
  DESC_LINES = 5,     -- fixed description reserve, in small lines
  DESC_PREFETCH_MAX = 12,  -- volume descriptions held at once
  HOME_CACHE_MAX = 100,    -- cached Followed / Recent rows per list
  FOLLOWS_CACHE_STALE = 3600,  -- background-refresh stars after this
  PART_RETENTION_MAX_HOURS = 72,
  PART_RETENTION_DEFAULT_HOURS = 72,
  WIFI_LEASE_MS = 30000,  -- radio lease per actual HTTP attempt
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
Config.UA = 'JNC-InkApp/' .. Config.C.VERSION
  .. ' (Xteink X4 Pro; Licorice; Unofficial; +https://github.com/Alluneve/jnc-inkapp)'

Config.PREVIEW_PAGES = 5   -- preview shows at most this many pages

Config.C.WEEKDAYS = { 'Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat' }
Config.C.MONTHS = { 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec' }

return Config
