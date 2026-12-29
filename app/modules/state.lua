-- Shared mutable state for the original application.
local State = {}
local Config = require("modules.config")
local C = Config.C

-- Preallocated module tables permit the original bidirectional feature calls
-- without recursive require calls. index.lua loads implementations before callbacks.
State.modules = {
  config = Config,
  ApiClient = {},
  ApiCache = {},
  ApiParser = {},
  Authentication = {},
  Browse = {},
  Follows = {},
  Recent = {},
  Search = {},
  Series = {},
  Volume = {},
  EpubBuilder = {},
  Downloader = {},
  Xhtml = {},
  EpubZip = {},
  Navigation = {},
  Preview = {},
  BrowseScreen = {},
  HomeScreen = {},
  LoginScreen = {},
  PreviewScreen = {},
  SearchScreen = {},
  SeriesScreen = {},
  SettingsScreen = {},
  VolumeScreen = {},
  Storage = {},
  Components = {},
  Input = {},
  Layout = {},
  DateTime = {},
  Text = {},
}
local Browse = State.modules.Browse
local Text = State.modules.Text

State.W, State.H = 480, 800     -- portrait default; sync_screen() reads the real size
State.BTN_Y = State.H - Config.BTN_H - 8   -- nav bar is the bottom-most element
State.UI = { downloads = {}, downloaded_parts = {}, preview_desc = {},
  folder = 'Downloads',  -- chosen EPUB folder (Settings, persisted)
  browse_sort = 'AZ',    -- Browse order: 'AZ' | 'NEWEST' (persisted)
  browse_base_page = 1,  -- global page of the loaded Browse window
  browse_start_skip = 0, -- catalog offset of the window's first item
  gen = 0 }  -- navigation generation: stale load replies are ignored

local UI = State.UI
State.PAGE_Y = State.BTN_Y - C.PAGE_H
State.screen = 'home'     -- login | home | search | browse | series | volume | preview | desc | done | settings
State.status = nil        -- line shown above the page strip / nav bar
State.busy = nil          -- label while a request is in flight
-- UI.loading: screen showing skeleton rows while fetching
-- UI.search_term: shown in the search header
-- UI.recent_offset: Recent day, days from UTC today (nil = unchosen)
-- UI.downloads / UI.downloaded_parts / UI.downloads_loaded: local
-- download history (volume_id -> {date, parts={id->true}})
-- UI.show_password: plain-text password entry for the next login
-- attempt only; nil/false = hidden. Session-only, never saved.
State.token = nil
State.username = nil

State.home_items = {}     -- recent/upcoming releases: {title, sub, part_id, series_id, launch, expiration}
State.home_page = 1
State.search_items = {}   -- series: {id, title, sub}
State.search_page = 1
State.series_title = ''
State.series_rows = {}    -- {kind='vol'|'part', title, sub, part_id, locked, note}
State.series_page = 1
State.series_back = 'home'
State.series_creator = nil    -- bare author string from the aggregate
State.series_slug_current = nil  -- bare slug (star sync), never the raw object
State.series_id_current = nil
State.current_vol = nil       -- volume row shown on the volume screen
State.volume_page = 1
State.done_msg = nil      -- completion screen text after an EPUB download
State.menu_part = nil     -- part row shown on the preview screen
State.menu_vol = nil      -- its volume row (for the download icon), when known
State.menu_back = 'series'  -- screen the preview returns to
State.preview_pages = {}  -- paginated preview: list of line lists, <= PREVIEW_PAGES
State.preview_page = 1
State.preview_capped = false  -- true when the part continues past the preview
State.browse_items = {}   -- ONE 10-page window of novel series
State.browse_page = 1     -- GLOBAL page (window base + local page - 1)
State.browse_skip = 0     -- catalog offset just past the window
State.browse_done = false -- nothing past the loaded window
State.browse_seen = {}    -- series ids in the loaded window
State.browse_post_failed = false  -- SeriesQuery POST rejected; use GET
State.series_desc = nil   -- description carried from the tapped row, if any
State.series_following = nil  -- true/false when known, nil unknown
State.follows_stale = false   -- reload followed list when returning home
State.followed_keys = {}      -- followed series ids AND slugs -> true (star markers)
State.followed_state = 'unknown'  -- unknown | loading | known | failed
State.followed_waiters = {}   -- callbacks queued during a follows fetch
State.desc_title, State.desc_pages, State.desc_page, State.desc_back = '', {}, 1, 'series'

-- MEMORY (v0.4.1): on-device "draw ERR not enough memory" traced to
-- retained descriptions on every list row, the whole Browse catalog
-- plus per-row layout metrics, an unbounded measure cache, and a
-- page-starts cache keyed by list table (which kept old lists
-- alive). List rows now hold the bare minimum, descriptions load
-- only on the page that shows them, and these helpers free the
-- big caches whenever a tab/page is left or a preview/download
-- is about to load something large.
State.gc = function()
  pcall(function() collectgarbage('collect') end)
end

State.clear_layout_caches = function()
  UI.starts_cache, UI.starts_cache_n = nil, 0
  UI.metrics_cache, UI.metrics_cache_n = nil, 0
  if Text.clear_measure_cache then Text.clear_measure_cache() end
  UI.desc_cache_text, UI.desc_cache_lines = nil, nil
end

-- Before a preview/download loads a part: release every cache
-- that is not the current series/volume context. Search/Home
-- lists reload on the way back (search term / follows_stale are
-- kept, the rows are not).
State.release_other_caches = function()
  Browse.free_browse()
  State.search_items, State.search_page = {}, 1
  State.home_items, State.home_page = {}, 1
  State.follows_stale = true
  State.desc_pages, State.desc_page = {}, 1
  State.clear_layout_caches()
  State.gc()
end

-- Shared UI recovery; not an EPUB-specific operation.
State.reset_operation_flags = function()
  local downloader = State.modules.Downloader
  if downloader.cancel_part_download then pcall(downloader.cancel_part_download) end
  downloader.epub_job, State.busy = nil, nil
  State.modules.ApiClient.cancel_pending(true)
  UI.loading, UI.dl_progress, UI.dl_pending = nil, nil, nil
  UI.browse_loading, UI.page_pending, UI.page_queue = nil, nil, nil
  UI.rail_target, UI.flash, UI.follow_pending = nil, nil, nil
  UI.rail_target_frac, UI.browse_letter = nil, nil
  UI.browse_fraction, UI.browse_prefetching = nil, nil
  UI.browse_next_window = nil
  UI.volume_refreshing, UI.browse_wait = nil, nil
  State.clear_layout_caches()
  State.gc()
end

return State
