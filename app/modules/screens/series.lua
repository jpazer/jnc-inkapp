local State = require("modules.state")
local Volume = State.modules.Volume
local SeriesScreen = State.modules.SeriesScreen
local Components = State.modules.Components
local Input = State.modules.Input
local Layout = State.modules.Layout

function SeriesScreen.draw(gg)
  Layout.draw_desc_block(gg)
  Components.draw_rows(gg, State.series_rows, State.series_page, 'series_rows')
end

function SeriesScreen.tap(x, y)
  local r = Input.row_at(State.series_rows, State.series_page, y, 'series_rows')
  if r and r.kind == 'part' then
    Input.part_tap(r, r.vol_row, 'series', x)
  elseif r then
    Volume.open_volume(r)
  end
end

return SeriesScreen
