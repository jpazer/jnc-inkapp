local State = require("modules.state")
local Series = State.modules.Series
local SearchScreen = State.modules.SearchScreen
local Components = State.modules.Components
local Input = State.modules.Input

function SearchScreen.draw(gg)
  Components.draw_rows(gg, State.search_items, State.search_page, 'series_list')
end

function SearchScreen.tap(x, y)
  local r = Input.row_at(State.search_items, State.search_page, y, 'series_list')
  if r then Series.open_series(r.id, r.title, 'search', r.following, r.slug) end
end

return SearchScreen
