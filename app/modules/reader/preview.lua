local State = require("modules.state")
local C = State.modules.config.C
local UI = State.UI
local ApiClient = State.modules.ApiClient
local ApiParser = State.modules.ApiParser
local Config = State.modules.config
local Downloader = State.modules.Downloader
local Xhtml = State.modules.Xhtml
local Navigation = State.modules.Navigation
local Preview = State.modules.Preview
local Layout = State.modules.Layout
local Text = State.modules.Text

------------------------------------------------------------------ part preview
-- Tapping a part row (or its eye icon) opens the preview directly
-- (first PREVIEW_PAGES pages, in-app); its download icon UI.downloads the
-- whole volume. There is no part menu screen. The preview fetches the same
-- part XHTML the EPUB builder uses and strips it to text; images become
-- [image] markers and are not downloaded. Nothing is cached: each preview
-- fetches fresh, which also means a part truncated by the ~128 KB response
-- limit still previews fine -- only its first pages are shown anyway.

function Preview.part_short_label(r)
  local n = tostring(r.title or ''):match('[Pp]art%s*(%d+)') or r.num
  return n and ('Part ' .. n) or tostring(r.title or 'Part')
end

-- why a locked part cannot be previewed, in plain words
function Preview.locked_reason(r)
  local note = tostring(r.note or '')
  if note:match('^expired') then
    return 'Preview unavailable: this part ' .. note
      .. ' (past its prepub window).'
  elseif note:match('^releases') then
    return 'Preview unavailable: this part ' .. note .. '.'
  end
  return 'Preview unavailable for this part.'
end

-- UI.preview_desc: part description lines, top of preview page 1

-- part XHTML -> list of paragraph strings
function Preview.xhtml_to_paragraphs(html)
  local s = tostring(html or '')
  local body = s:match('<body[^>]*>(.*)</body>')
  if body then s = body end
  s = s:gsub('<head[%s>].-</head>', '')
  s = s:gsub('<script[%s>].-</script>', '')
  s = s:gsub('<style[%s>].-</style>', '')
  s = s:gsub('<img[^>]*>', '\n\n')
  s = s:gsub('<br[^>]*>', '\n')
  s = s:gsub('<hr[^>]*>', '\n\n* * *\n\n')
  s = s:gsub('</[pP]>', '\n\n')
  s = s:gsub('</[hH][1-6]>', '\n\n')
  s = s:gsub('</[lL][iI]>', '\n')
  s = s:gsub('</[dD][iI][vV]>', '\n\n')
  s = s:gsub('</blockquote>', '\n\n')
  s = s:gsub('<[^>]*>', '')
  -- entities: numeric first, then named
  s = s:gsub('&#x([0-9a-fA-F]+);', function(hex)
    local n = tonumber(hex, 16)
    return (n and n > 0 and n < 0x110000) and Xhtml.utf8_char(n) or ''
  end)
  s = s:gsub('&#(%d+);', function(dec)
    local n = tonumber(dec)
    return (n and n > 0 and n < 0x110000) and Xhtml.utf8_char(n) or ''
  end)
  s = s:gsub('&([a-zA-Z][a-zA-Z0-9]*);', function(name)
    if name == 'amp' then return '&' end
    if name == 'lt' then return '<' end
    if name == 'gt' then return '>' end
    if name == 'quot' then return '"' end
    if name == 'apos' then return "'" end
    if name == 'nbsp' then return ' ' end
    local code = Xhtml.ENTITY_CODE[name]
    return code and Xhtml.utf8_char(code) or ('&' .. name .. ';')
  end)
  s = s:gsub('[%z\1-\8\11\12\14-\31]', '')
  local paras = {}
  for para in (s .. '\n\n'):gmatch('(.-)\n\n') do
    local lines = {}
    for raw in (para .. '\n'):gmatch('(.-)\n') do
      local line = raw:gsub('%s+', ' '):gsub('^ ', ''):gsub(' $', '')
      if line ~= '' then lines[#lines + 1] = line end
    end
    if #lines > 0 then paras[#paras + 1] = table.concat(lines, '\n') end
  end
  return paras
end

-- paragraphs -> at most PREVIEW_PAGES pages of wrapped lines.
-- Returns pages, capped (true when text continues past the preview).
-- Text fills everything above the pagination;
-- the part-description block (extra_top) is reserved on page 1
-- ONLY -- reserving it on every page left empty space above
-- the pagination on pages 2-5 -- and only the LAST page
-- reserves room for the end-of-preview card.
function Preview.preview_paginate(paras, extra_top)
  local lh = Text.line_height('medium') + 6
  local top = Layout.header_bottom() + 22
  local function lines_in(height)
    -- last line's text (lh - 6 tall) must end in the height
    return math.max(3, math.floor((height + 6) / lh))
  end
  -- sub-screen content bottom (list_bottom is defined later)
  local content_bottom = State.BTN_Y - C.CONTENT_GAP
  local per = lines_in(content_bottom - top)
  local per_first = lines_in(content_bottom - top - (extra_top or 0))
  local per_last = lines_in(State.BTN_Y - 72 - 8 - top)  -- end card
  local limit = per_first + per * (Config.PREVIEW_PAGES - 2) + per_last
  local lines = {}
  local capped = false
  for _, para in ipairs(paras) do
    if #lines > 0 then lines[#lines + 1] = '' end
    for line in (para .. '\n'):gmatch('(.-)\n') do
      Text.wrap_into(lines, line, 'medium', State.W - 2 * Config.SIDE)
      if #lines > limit then capped = true; break end
    end
    if capped then break end
  end
  if #lines > limit then capped = true end
  local pages, i = {}, 1
  for p = 1, Config.PREVIEW_PAGES do
    local cap = p == 1 and per_first
      or (p < Config.PREVIEW_PAGES and per or per_last)
    local page = {}
    for _ = 1, cap do
      if i > #lines then break end
      page[#page + 1] = lines[i]; i = i + 1
    end
    if #page == 0 then break end
    pages[#pages + 1] = page
  end
  if #pages == 0 then pages = { { '(no text in this part)' } } end
  return pages, capped
end

-- Open a part's preview directly. Locked (expired/unreleased) parts
-- stay on the list with the reason shown; the download icon remains
-- available on the row either way.
function Preview.start_preview(part, vol, back)
  part = part or State.menu_part
  if not part then return end
  State.menu_part = part
  if vol then State.menu_vol = vol end
  if back then State.menu_back = back end
  if part.locked then
    State.status = Preview.locked_reason(part)
    return
  end
  -- release other caches before loading the part text
  State.release_other_caches()
  State.preview_pages, State.preview_page, State.preview_capped = {}, 1, false
  State.screen = 'preview'
  local gen = Navigation.bump_gen()
  Navigation.set_loading('preview')
  local function set_preview_desc()
    UI.preview_desc = {}
    if not part.desc then return end
    local wrapped = {}
    for para in (part.desc .. '\n\n'):gmatch('(.-)\n\n') do
      Text.wrap_into(wrapped, para:gsub('%s+', ' '), 'small', State.W - 2 * Config.SIDE)
    end
    for i = 1, math.min(3, #wrapped) do
      UI.preview_desc[i] = wrapped[i]
    end
    if #wrapped > 3 then
      UI.preview_desc[3] = Text.fit(UI.preview_desc[3] .. ' ...',
        'small', State.W - 2 * Config.SIDE)
    end
  end
  local function fetch_xhtml()
    if not Navigation.gen_current(gen) or State.screen ~= 'preview'
      or UI.dl_pending or Downloader.epub_job then
      if UI.loading == 'preview' then UI.loading = nil end
      return
    end
    set_preview_desc()
    ApiClient.get_part_xhtml(part.part_id, function()
          if UI.loading == 'preview' then UI.loading = nil end
        end,
      'Loading preview...', function(resp, err)
        if not Navigation.gen_current(gen) then return end  -- backed out
        Navigation.clear_loading('preview')
        if not resp or #resp.body < 40 then
          -- any preview error resets the in-progress flags and
          -- returns to the list: navigation always works
          UI.dl_progress, UI.dl_pending, State.busy = nil, nil, nil
          State.preview_pages, State.preview_page = {}, 1
          State.status = not resp
            and ('Preview failed: ' .. tostring(err))
            or ('Preview failed: part came back empty: '
              .. ApiClient.body_snippet(resp.body))
          State.screen = State.menu_back
          State.gc()
          return
        end
        -- a truncated body (resp.bytes > #resp.body) is fine here: the
        -- preview only needs the first pages
        local extra = #UI.preview_desc > 0
          and (#UI.preview_desc * (Text.line_height('small') + 2) + 18) or 0
        State.preview_pages, State.preview_capped =
          Preview.preview_paginate(Preview.xhtml_to_paragraphs(resp.body), extra)
        State.preview_page = 1
        State.status = nil
        State.screen = 'preview'
        State.gc()
      end)
  end
  if part.desc or part.desc_tried then
    fetch_xhtml()
  else
    -- part description loads on this page only, tolerant of
    -- failure (the preview itself is what matters)
    part.desc_tried = true
    ApiClient.get_part(part.part_id, nil,
      function(data)
        if data then
          local pr = type(data.part) == 'table' and data.part or data
          part.desc = ApiParser.desc_of(pr) or part.desc
        end
        fetch_xhtml()
      end, { on_supersede = fetch_xhtml })
  end
end

-- A part request is always explicit; never pass a volume-wide selection
-- to the temporary EPUB generation path.
function Preview.menu_get_epub()
  local part, volume = State.menu_part, State.menu_vol
  if not part or not part.part_id or not volume then
    State.status = 'No part selected.'
    return
  end
  if part.locked then
    State.status = 'This part is not currently readable.'
    return
  end
  Downloader.download_part(part, volume)
end

return Preview
