local State = require("modules.state")
local C = State.modules.config.C
local UI = State.UI
local Authentication = State.modules.Authentication
local Config = State.modules.config
local SettingsScreen = State.modules.SettingsScreen
local Storage = State.modules.Storage
local Input = State.modules.Input
local Layout = State.modules.Layout
local Text = State.modules.Text

-- Settings body: part retention, Log out, and About footer.
-- Download folders are no longer user-selectable. The new
-- download implementation will use fixed JBooks/JParts roots.
function SettingsScreen.settings_layout()
  local width = State.W - 2 * Config.SIDE
  local lh = Text.line_height('small')
  local facts = {
    'Temporary parts are saved to Downloads/JParts.',
    'Temporary part retention: 1 to 72 hours.'
  }
  local lines = {}
  local y = Layout.header_bottom() + 40
  local note_y = y
  for _, fact in ipairs(facts) do
    local wrapped = {}
    Text.wrap_into(wrapped, fact, 'small', width)
    for _, l in ipairs(wrapped) do
      lines[#lines + 1] = { text = l, x = Config.SIDE, y = y }
      y = y + lh + 8
    end
    y = y + 20
  end
  y = y + 28  -- clear space after the text, before the controls
  local retention = {
    x = Config.SIDE, y = y, w = width, h = 52,
    label = 'Part retention: ' .. Storage.part_retention_hours(UI.part_retention_hours) .. ' h',
  }
  y = y + retention.h
  local logout = State.token and {
      x = math.floor((State.W - 220) / 2), y = y + 32, w = 220, h = 64 }
    or nil
  -- About footer, anchored above the nav bar
  local footer_texts = {
    'Version ' .. C.VERSION,
    'Developed by Alluneve, jpazer'
  }
  local footer = {}
  local fy = State.BTN_Y - 18 - #footer_texts * (lh + 6)
  for _, t in ipairs(footer_texts) do
    local line = { text = t, x = Config.SIDE, y = fy, footer = true }
    footer[#footer + 1] = line
    lines[#lines + 1] = line
    fy = fy + lh + 6
  end
  return {
    note_y = note_y,
    lines = lines,
    footer = footer,
    logout = logout,
    retention = retention,
  }
end

function SettingsScreen.draw(gg)
  local L = SettingsScreen.settings_layout()
  for _, l in ipairs(L.lines) do
    gg:text(l.x, l.y, l.text, { font = Text.font('small') })
  end
  local r = L.retention
  gg:rect(r.x, r.y, r.w, r.h, { line_width = C.RULE_LW })
  gg:text(r.x + 12, r.y + math.floor((r.h - Text.line_height('medium')) / 2),
    r.label, { font = Text.font('medium') })
  if L.logout then
    local b = L.logout
    gg:rect(b.x, b.y, b.w, b.h, { line_width = C.RULE_LW })
    local tw = Text.measure('medium', 'Log out')
    gg:text(b.x + math.floor((b.w - tw) / 2),
      b.y + math.floor((b.h - Text.line_height('medium')) / 2), 'Log out',
      { font = Text.font('medium') })
  end
end

function SettingsScreen.tap(x, y)
  local L = SettingsScreen.settings_layout()
  local r = L.retention
  if x >= r.x and x < r.x + r.w and y >= r.y and y < r.y + r.h then
    ctx.input:text({
      title = 'Part retention (1-72 hours)',
      text = tostring(Storage.part_retention_hours(UI.part_retention_hours)),
      max_bytes = 3,
    }, function(c, value)
      if type(value) == 'string' and value:match('^%s*%d+%s*$') then
        local hours = tonumber(value)
        if hours and hours >= 1 and hours <= C.PART_RETENTION_MAX_HOURS then
          UI.part_retention_hours = Storage.part_retention_hours(hours)
          Storage.save_config()
          State.status = nil
        else
          State.status = 'Enter a whole number from 1 to 72.'
        end
      elseif type(value) == 'string' and value ~= '' then
        State.status = 'Enter a whole number from 1 to 72.'
      end
      Input.refresh()
    end)
    return
  end
  local b = L.logout
  if b and x >= b.x and x < b.x + b.w and y >= b.y and y < b.y + b.h then
    State.status = nil
    Authentication.log_out()
    return
  end
end

return SettingsScreen
