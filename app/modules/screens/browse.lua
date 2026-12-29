local State = require("modules.state")
local C = State.modules.config.C
local UI = State.UI
local Browse = State.modules.Browse
local Series = State.modules.Series
local Config = State.modules.config
local BrowseScreen = State.modules.BrowseScreen
local Components = State.modules.Components
local Input = State.modules.Input
local Layout = State.modules.Layout
local Text = State.modules.Text

-- Rail: A-Z mode shows base letters every three (A D G J M P S
-- V Y) plus Z, ONE dot between labeled letters, adjacent
-- letters expanded, current bold (A on load). Newest mode shows
-- + at the top, - at the bottom, and 24 dots between (26 spots,
-- same as A-Z; fraction catalog jumps). Tap only (drag removed
-- v0.4.4); every slot keeps its tap mapping.
BrowseScreen.rail_geometry = function(n)
  local top, bottom = Layout.list_top(), Layout.list_bottom()
  local pad = C.RAIL_PAD
  local slot = math.max(8, (bottom - top - 2 * pad) / (n or 26))
  return top + pad, slot
end
BrowseScreen.rail_letter_at = function(y)
  local top, slot = BrowseScreen.rail_geometry(26)
  local i = math.max(1, math.min(26,
    math.floor((y - top) / slot) + 1))
  return string.char(string.byte('A') + i - 1)
end
BrowseScreen.rail_fraction_at = function(y)
  -- as many spots as the A-Z rail: 26 (+ / 24 dots / -)
  local top, slot = BrowseScreen.rail_geometry(26)
  local i = math.max(1, math.min(26,
    math.floor((y - top) / slot) + 1))
  return (i - 1) / 25
end
BrowseScreen.rail_current = function()
  if UI.rail_target then return UI.rail_target end
  if #State.browse_items > 0 then
    local starts = Layout.page_starts(State.browse_items, 'browse_list')
    local first = State.browse_items[starts[Browse.browse_local_page()] or 1]
    local cur = first and Browse.browse_initial(first.title) or nil
    if cur then return cur end
  end
  return 'A'
end
BrowseScreen.rail_current_frac = function()
  if UI.rail_target_frac ~= nil then return UI.rail_target_frac end
  if UI.browse_total_pages and UI.browse_total_pages > 1 then
    local f = (State.browse_page - 1) / (UI.browse_total_pages - 1)
    return math.floor(f * 25 + 0.5) / 25
  end
  if State.browse_page <= 1 then return 0 end
  if State.browse_done
      and State.browse_page >= Browse.browse_last_loaded_page() then
    return 1
  end
  return nil
end
BrowseScreen.rail_entries = function()
  local entries = {}
  if UI.browse_sort == 'NEWEST' then
    -- 26 spots like A-Z: + at the top, - at the bottom,
    -- 24 dots evenly spaced between
    local top, slot = BrowseScreen.rail_geometry(26)
    local cur = BrowseScreen.rail_current_frac()
    for i = 1, 26 do
      local frac = (i - 1) / 25
      entries[i] = {
        frac = frac,
        label = i == 1 and '+' or i == 26 and '-' or '.',
        cx = State.W - Config.SIDE - 18,
        cy = top + math.floor(slot * (i - 0.5)),
        slot_h = slot, current = cur == frac,
      }
    end
    return entries
  end
  local top, slot = BrowseScreen.rail_geometry(26)
  local cur = BrowseScreen.rail_current()
  local cur_i = string.byte(cur) - string.byte('A') + 1
  for i = 1, 26 do
    local letter = string.char(string.byte('A') + i - 1)
    local labeled = (i - 1) % 3 == 0 or letter == 'Z'
      or math.abs(i - cur_i) <= 1
    entries[i] = {
      letter = letter,
      label = labeled and letter or nil,  -- nil = skipped
      cx = State.W - Config.SIDE - 18,
      cy = top + math.floor(slot * (i - 0.5)),
      slot_h = slot,
      current = letter == cur,
    }
  end
  return entries
end
-- One dot per gap between consecutive labeled letters, centered
-- in the gap (A-Z mode; Newest dots are entries themselves).
BrowseScreen.rail_dots = function(entries)
  entries = entries or BrowseScreen.rail_entries()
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

BrowseScreen.draw_browse_rail = function(gg)
  local entries = BrowseScreen.rail_entries()
  for _, d in ipairs(BrowseScreen.rail_dots(entries)) do
    gg:circle(d.cx, d.cy, 3, { fill = true })
  end
  for _, e in ipairs(entries) do
    if e.label == '.' then
      gg:circle(e.cx, e.cy, e.current and 5 or 3, { fill = true })
    elseif e.label then
      if e.current then
        -- bold: larger font, double-struck (no bold face on device)
        local tw = Text.measure('medium', e.label)
        local x = e.cx - math.floor(tw / 2)
        local y = e.cy - math.floor(Text.line_height('medium') / 2)
        gg:text(x, y, e.label, { font = Text.font('medium') })
        gg:text(x + 1, y, e.label, { font = Text.font('medium') })
      else
        local tw = Text.measure('small', e.label)
        gg:text(e.cx - math.floor(tw / 2),
          e.cy - math.floor(Text.line_height('small') / 2), e.label,
          { font = Text.font('small') })
      end
    end
  end
end

-- Browse sort strip under the header: two fat options, the
-- selected one dotted + double-struck. One layout for draw+tap.
BrowseScreen.browse_strip_layout = function()
  local y = Layout.header_bottom()
  local opts = {
    { sort = 'AZ', label = 'A-Z' },
    { sort = 'NEWEST', label = 'Newest' },
  }
  local w = math.floor((State.W - 2 * Config.SIDE) / 2)
  for i, o in ipairs(opts) do
    o.x = Config.SIDE + (i - 1) * w
    o.y, o.w, o.h = y, w, C.BROWSE_STRIP_H
    o.selected = (UI.browse_sort or 'AZ') == o.sort
  end
  return { y = y, h = C.BROWSE_STRIP_H, options = opts }
end
BrowseScreen.draw_browse_strip = function(gg)
  local L = BrowseScreen.browse_strip_layout()
  for _, o in ipairs(L.options) do
    local tw = Text.measure('medium', o.label)
    local cx = o.x + math.floor(o.w / 2)
    local ty = o.y + math.floor(
      (o.h - Text.line_height('medium')) / 2) - 4
    gg:text(cx - math.floor(tw / 2), ty, o.label,
      { font = Text.font('medium') })
    if o.selected then
      gg:text(cx - math.floor(tw / 2) + 1, ty, o.label,
        { font = Text.font('medium') })
      gg:circle(cx, o.y + o.h - 9, 4, { fill = true })
    end
  end
  gg:line(Config.SIDE, L.y + L.h, State.W - Config.SIDE, L.y + L.h,
    { line_width = C.RULE_LW })
end

function BrowseScreen.draw(gg)
  BrowseScreen.draw_browse_strip(gg)
  Components.draw_rows(gg, State.browse_items, Browse.browse_local_page(),
    'browse_list')
  BrowseScreen.draw_browse_rail(gg)  -- stays up during rail-jump skeleton
end

function BrowseScreen.tap(x, y)
  local r = Input.row_at(State.browse_items, Browse.browse_local_page(), y,
    'browse_list')
  if r then Series.open_series(r.id, r.title, 'browse', r.following, r.slug) end
end

function BrowseScreen.tap_sort(x, y)
  -- sort strip: A-Z / Newest
  for _, o in ipairs(BrowseScreen.browse_strip_layout().options) do
    if x >= o.x and x < o.x + o.w then
      State.status = nil
      Browse.set_browse_sort(o.sort)
      return
    end
  end
end

function BrowseScreen.tap_rail(x, y)
  if UI.browse_sort == 'NEWEST' then
    Input.rail_tap_fraction(BrowseScreen.rail_fraction_at(y))
  else
    Input.rail_tap(BrowseScreen.rail_letter_at(y))  -- dots jump skipped letters
  end
end

return BrowseScreen
