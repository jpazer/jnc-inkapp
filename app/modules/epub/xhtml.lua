local State = require("modules.state")
local Xhtml = State.modules.Xhtml

------------------------------------------------------------------ XHTML helpers

function Xhtml.utf8_char(n)
  if n < 128 then return string.char(n) end
  if n < 2048 then
    return string.char(192 + math.floor(n / 64), 128 + n % 64)
  end
  if n < 65536 then
    return string.char(224 + math.floor(n / 4096),
      128 + math.floor(n / 64) % 64, 128 + n % 64)
  end
  return string.char(240 + math.floor(n / 262144),
    128 + math.floor(n / 4096) % 64, 128 + math.floor(n / 64) % 64, 128 + n % 64)
end

function Xhtml.xml_escape(s)
  return (tostring(s or ''):gsub('[&<>"]', {
    ['&'] = '&amp;', ['<'] = '&lt;', ['>'] = '&gt;', ['"'] = '&quot;' }))
end

-- named entities XML does not define -> numeric references
Xhtml.ENTITY_CODE = {
  nbsp = 160, mdash = 8212, ndash = 8211, hellip = 8230, lsquo = 8216,
  rsquo = 8217, ldquo = 8220, rdquo = 8221, laquo = 171, raquo = 187,
  copy = 169, reg = 174, trade = 8482, deg = 176, middot = 183,
  bull = 8226, eacute = 233, agrave = 224, ccedil = 231, ouml = 246,
  uuml = 252, auml = 228, szlig = 223, yen = 165, pound = 163, euro = 8364,
  hearts = 9829, star = 9733, check = 10003, cross = 10007,
}

-- decorative glyphs some reader fonts lack -> ** (as desktop tools replace)
Xhtml.DECORATIVE = { 0x2671, 0x25C6, 0x1F3F6, 0x25C7, 0x2605, 0x25BC,
  0x25B3, 0x25EF, 0x273D, 0x2725 }

-- part XHTML -> well-formed body content: extract <body>, drop scripts,
-- fix entities and void tags, localize image URLs via img_map (url->file)
function Xhtml.clean_part_xhtml(html, img_map)
  local s = tostring(html or '')
  local body = s:match('<body[^>]*>(.*)</body>')
  if body then s = body end
  s = s:gsub('<script[%s>].-</script>', '')
  s = s:gsub('<style[%s>].-</style>', '')
  s = s:gsub('<%?xml[^>]*%?>', '')
  s = s:gsub('<!DOCTYPE[^>]*>', '')
  -- Only images actually downloaded into the EPUB (img_map url -> local
  -- file) may stay. Anything else -- failed download, unsupported format
  -- (webp), remote link -- is removed outright: left in, the stock reader
  -- renders a big "Unsupported format" box for it.
  s = s:gsub('<img[^>]*>', function(tag)
    local src = tag:match('src%s*=%s*"([^"]+)"')
      or tag:match("src%s*=%s*'([^']+)'")
    local file = src and (img_map or {})[src]
    if not file then return '' end
    local pat = src:gsub('([%^%$%(%)%%%.%[%]%*%+%-%?])', '%%%1')
    return (tag:gsub(pat, file))
  end)
  s = s:gsub('<link[^>]*>', '')
  s = s:gsub('<source[^>]*>', '')
  s = s:gsub('<video[%s>].-</video>', '')
  s = s:gsub('<audio[%s>].-</audio>', '')
  s = s:gsub('<iframe[%s>].-</iframe>', '')
  s = s:gsub('<object[%s>].-</object>', '')
  s = s:gsub('<embed[^>]*>', '')
  for _, cp in ipairs(Xhtml.DECORATIVE) do
    local ch = Xhtml.utf8_char(cp)
    local pat = ch:gsub('([%^%$%(%)%%%.%[%]%*%+%-%?])', '%%%1')
    s = s:gsub(pat, '**')
  end
  s = s:gsub('&([a-zA-Z][a-zA-Z0-9]*);', function(name)
    if name == 'amp' or name == 'lt' or name == 'gt' or name == 'quot'
      or name == 'apos' then
      return '&' .. name .. ';'
    end
    local code = Xhtml.ENTITY_CODE[name]
    if code then return '&#' .. code .. ';' end
    return '&amp;' .. name .. ';'
  end)
  for _, tag in ipairs({ 'br', 'hr', 'img', 'meta', 'link', 'input', 'col' }) do
    s = s:gsub('<' .. tag .. '([^>]*)>', function(attrs)
      if attrs:sub(-1) == '/' then return '<' .. tag .. attrs .. '>' end
      return '<' .. tag .. attrs .. '/>'
    end)
  end
  s = s:gsub('[%z\1-\8\11\12\14-\31]', '')
  return s
end

function Xhtml.part_document(title, body_inner)
  return '<?xml version="1.0" encoding="utf-8"?>\n'
    .. '<html xmlns="http://www.w3.org/1999/xhtml"><head><title>'
    .. Xhtml.xml_escape(title) .. '</title></head><body>\n'
    .. body_inner .. '\n</body></html>\n'
end

function Xhtml.image_urls(html)
  local urls, seen = {}, {}
  for url in tostring(html or ''):gmatch('<img[^>]-src%s*=%s*"([^"]+)"') do
    if not seen[url] then seen[url] = true; urls[#urls + 1] = url end
  end
  for url in tostring(html or ''):gmatch("<img[^>]-src%s*=%s*'([^']+)'") do
    if not seen[url] then seen[url] = true; urls[#urls + 1] = url end
  end
  return urls
end

return Xhtml
