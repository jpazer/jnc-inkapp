local State = require("modules.state")
local C = State.modules.config.C
local UI = State.UI
local Config = State.modules.config
local Navigation = State.modules.Navigation
local PreviewScreen = State.modules.PreviewScreen
local Layout = State.modules.Layout
local Text = State.modules.Text

function PreviewScreen.draw(gg)
  local y = Layout.header_bottom() + 22
  if UI.loading == 'preview' then
    for _ = 1, 8 do
      gg:rect(Config.SIDE, y, math.floor((State.W - 2 * Config.SIDE) * 0.85), 14,
        { line_width = 1, color = C.SKELETON_COLOR })
      y = y + 40
    end
  elseif State.preview_page == 1 and #UI.preview_desc > 0 then
    for _, l in ipairs(UI.preview_desc) do
      gg:text(Config.SIDE, y, l, { font = Text.font('small') })
      y = y + Text.line_height('small') + 2
    end
    y = y + 16
  end
  local lh = Text.line_height('medium') + 6
  for _, l in ipairs(State.preview_pages[State.preview_page] or {}) do
    if l ~= '' then
      gg:text(Config.SIDE, y, l, { font = Text.font('medium') })
    end
    y = y + lh
  end
  if #State.preview_pages > 0 and State.preview_page >= #State.preview_pages then
    local card_y = State.BTN_Y - 72
    gg:rect(Config.SIDE, card_y, State.W - 2 * Config.SIDE, 58,
      { line_width = C.RULE_LW })
    local msg = State.preview_capped
      and 'End of preview.'
      or 'End of part.'
    local wrapped = {}
    Text.wrap_into(wrapped, msg, 'medium', State.W - 2 * Config.SIDE - 32)
    local cy = card_y + 12
    for _, l in ipairs(wrapped) do
      gg:text(Config.SIDE + 16, cy, l, { font = Text.font('medium') })
      cy = cy + Text.line_height('medium') + 4
    end
  end
end

function PreviewScreen.tap(x, y)
  -- through page_step so page 1 left-tap goes back like ‹
  Navigation.page_step(x > State.W / 2 and 1 or -1)
end

return PreviewScreen
