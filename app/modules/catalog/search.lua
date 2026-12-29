local State = require("modules.state")
local UI = State.UI
local ApiClient = State.modules.ApiClient
local ApiParser = State.modules.ApiParser
local Browse = State.modules.Browse
local Follows = State.modules.Follows
local Search = State.modules.Search
local Navigation = State.modules.Navigation
local Input = State.modules.Input

------------------------------------------------------------------ search series

-- Server-side search via POST /series SeriesQuery {query,type,sort};
-- fallback pages GET /series (limit/skip, pagination.lastPage) matching
-- titles locally. Capped so a search stays finite.
function Search.do_search(q)
  Browse.free_browse()  -- leaving Browse frees its catalog
  local gen = Navigation.bump_gen()
  UI.search_term = q
  State.search_items, State.search_page, State.screen = {}, 1, 'search'
  Navigation.set_loading('search')
  if State.followed_state ~= 'known' and State.followed_state ~= 'failed' then
    Follows.ensure_follows(function() Search.do_search(q) end)
    return
  end
  local ql = q:lower()
  local rows = {}
  local local_page
  local function finish()
    if not Navigation.gen_current(gen) then return end
    State.search_items, State.search_page, State.screen = rows, 1, 'search'
    Navigation.clear_loading('search')
    State.status = #rows == 0 and 'No novel series matched. Try fewer words.' or nil
    State.gc()
  end
  -- SeriesQuery proto: query / type / sort / only_follows / only_catchups.
  -- Try the server-side search first; fall back to paging GET /series and
  -- matching titles locally if the JSON API rejects it.
  local function server_page(skip, pages_left)
    ApiClient.query_series(100, skip,
      { query = q, type = 'NOVEL', sort = 'AZ' }, 'Searching...',
      function(data, err)
        if not Navigation.gen_current(gen) then return end
        if not data then
          if skip == 0 and #rows == 0 then local_page(0, 12)
          else finish() end
          return
        end
        local list = ApiParser.as_list(data, { 'series', 'items', 'data' })
        for _, sr in ipairs(list) do
          local r = Follows.series_row(sr)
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
    ApiClient.list_series(100, skip, 'Searching...', function(data, err)
      if not Navigation.gen_current(gen) then return end
      if not data then
        if #rows > 0 then finish()
        else
          Navigation.clear_loading('search')
          State.status = 'Search failed: ' .. tostring(err)
        end
        return
      end
      local list = ApiParser.as_list(data, { 'series', 'items', 'data' })
      for _, sr in ipairs(list) do
        local r = Follows.series_row(sr)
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

function Search.ask_search()
  ctx.input:text({ title = 'Search series by title', text = '', max_bytes = 128 },
    function(c, q)
      if type(q) == 'string' and q:match('%S') then
        Search.do_search(q:gsub('^%s+', ''):gsub('%s+$', ''))
      end
      Input.refresh()
    end)
end

return Search
