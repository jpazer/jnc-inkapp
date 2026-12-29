local State = require("modules.state")
local C = State.modules.config.C
local UI = State.UI
local Recent = State.modules.Recent
local Series = State.modules.Series
local Config = State.modules.config
local HomeScreen = State.modules.HomeScreen
local Components = State.modules.Components
local Input = State.modules.Input
local Layout = State.modules.Layout
local Text = State.modules.Text

-- Recent day selector strip under the header: ‹ Sat Dec 19 ›, tap a
-- Content fills everything above the pagination: pagination
-- stays at its height, with the same spacing above it as below
-- it (CONTENT_GAP, the strip's bottom margin), and rows/text
-- fill the rest. Busy/status are popup overlays and reserve
-- nothing.
-- side to step a day, tap the middle for the default day. Forward
-- stops at today (no right chevron then).
function HomeScreen.recent_strip_y()
  return Layout.header_bottom()
end
function HomeScreen.draw_recent_strip(gg)
  local y = HomeScreen.recent_strip_y()
  local cy = y + math.floor(C.DAY_STRIP_H / 2)
  local label = Recent.recent_day_label(UI.recent_offset or Recent.recent_default_offset())
  local tw = Text.measure('medium', label)
  -- label vertically centered in the strip, chevrons centered on
  -- the same line (they used to sit ~5px low against the text)
  gg:text(math.floor((State.W - tw) / 2),
    cy - math.floor(Text.line_height('medium') / 2), label,
    { font = Text.font('medium') })
  local lw = { line_width = C.ICON_LW }
  local lx = math.floor(State.W / 2 - tw / 2) - 34
  gg:line(lx + 6, cy - 10, lx - 5, cy, lw)
  gg:line(lx - 5, cy, lx + 6, cy + 10, lw)
  if (UI.recent_offset or 0) < 0 then
    local rx = math.floor(State.W / 2 + tw / 2) + 34
    gg:line(rx - 6, cy - 10, rx + 5, cy, lw)
    gg:line(rx + 5, cy, rx - 6, cy + 10, lw)
  end
  gg:line(Config.SIDE, y + C.DAY_STRIP_H, State.W - Config.SIDE, y + C.DAY_STRIP_H,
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

function HomeScreen.draw(gg)
  if State.home_mode == 'recent' then HomeScreen.draw_recent_strip(gg) end
  Components.draw_rows(gg, State.home_items, State.home_page, 'series_list')
end

function HomeScreen.tap(x, y)
  local r = Input.row_at(State.home_items, State.home_page, y, 'series_list')
  if r then Series.open_series(r.id, r.title, 'home', r.following, r.slug) end
end

function HomeScreen.tap_recent(x, y)
  local cur = UI.recent_offset or Recent.recent_default_offset()
  if x < State.W / 3 then
    Recent.load_recent(cur - 1)
  elseif x > 2 * State.W / 3 then
    if cur < 0 then Recent.load_recent(cur + 1) end
  else
    Recent.load_recent(nil, true)  -- middle: fresh-open default day
  end
end

return HomeScreen
