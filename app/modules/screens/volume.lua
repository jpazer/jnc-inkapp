local State = require("modules.state")
local VolumeScreen = State.modules.VolumeScreen
local Components = State.modules.Components
local Input = State.modules.Input
local Layout = State.modules.Layout

function VolumeScreen.draw(gg)
  Layout.draw_desc_block(gg)
  Components.draw_rows(gg, State.current_vol.parts_rows or {}, State.volume_page, 'parts')
end

function VolumeScreen.tap(x, y)
  local r = Input.row_at(State.current_vol.parts_rows or {}, State.volume_page, y, 'parts')
  if r then Input.part_tap(r, State.current_vol, 'volume', x) end
end

return VolumeScreen
