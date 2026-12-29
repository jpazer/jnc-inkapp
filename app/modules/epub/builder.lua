-- Incremental, single-part EPUB generation. The caller supplies
-- already-authorised XHTML, image bytes, metadata and a byte sink.
-- No network, file paths, entitlement decisions or UI state here.
local State = require("modules.state")
local EpubBuilder = State.modules.EpubBuilder
local Xhtml = State.modules.Xhtml
local EpubZip = State.modules.EpubZip

EpubBuilder.CONTAINER_XML = '<?xml version="1.0" encoding="utf-8"?>\n'
  .. '<container version="1.0"'
  .. ' xmlns="urn:oasis:names:tc:opendocument:xmlns:container">'
  .. '<rootfiles><rootfile full-path="OEBPS/content.opf"'
  .. ' media-type="application/oebps-package+xml"/></rootfiles></container>\n'

function EpubBuilder.build_opf(job)
  local items, spine = {}, {}
  for _, m in ipairs(job.manifest) do
    items[#items + 1] = '<item id="' .. m.id .. '" href="' .. m.href
      .. '" media-type="' .. m.media .. '"'
      .. (m.properties and (' properties="' .. m.properties .. '"') or '')
      .. '/>'
  end
  for _, id in ipairs(job.spine) do
    spine[#spine + 1] = '<itemref idref="' .. id .. '"/>'
  end
  local modified = Xhtml.xml_escape(job.modified)
  local desc = job.description
    and ('<dc:description>' .. Xhtml.xml_escape(job.description)
      .. '</dc:description>') or ''
  return '<?xml version="1.0" encoding="utf-8"?>\n'
    .. '<package xmlns="http://www.idpf.org/2007/opf" version="3.0"'
    .. ' unique-identifier="bookid"'
    .. ' prefix="jncink: https://github.com/Alluneve/jnc-inkapp/vocab#">'
    .. '<metadata xmlns:dc="http://purl.org/dc/elements/1.1/">'
    .. '<dc:identifier id="bookid">' .. Xhtml.xml_escape(job.identifier)
    .. '</dc:identifier>'
    .. '<dc:title>' .. Xhtml.xml_escape(job.book_title) .. '</dc:title>'
    .. '<dc:creator>' .. Xhtml.xml_escape(job.creator) .. '</dc:creator>'
    .. '<dc:language>' .. Xhtml.xml_escape(job.language) .. '</dc:language>' .. desc
    .. '<meta property="dcterms:modified">' .. modified .. '</meta>'
    .. (job.expires_at and ('<meta property="jncink:expires-at">'
      .. Xhtml.xml_escape(job.expires_at) .. '</meta>') or '')
    .. (job.has_cover and '<meta name="cover" content="cover-img"/>' or '')
    .. '</metadata><manifest>' .. table.concat(items)
    .. '</manifest><spine toc="ncx">' .. table.concat(spine)
    .. '</spine></package>\n'
end

function EpubBuilder.build_nav(job)
  local lis = {}
  lis[1] = '<li><a href="part.xhtml">' .. Xhtml.xml_escape(job.part_title) .. '</a></li>'
  return '<?xml version="1.0" encoding="utf-8"?>\n'
    .. '<html xmlns="http://www.w3.org/1999/xhtml"'
    .. ' xmlns:epub="http://www.idpf.org/2007/ops"><head><title>Contents'
    .. '</title></head><body><nav epub:type="toc"><h1>Contents</h1><ol>'
    .. table.concat(lis) .. '</ol></nav></body></html>\n'
end

function EpubBuilder.build_ncx(job)
  local points = {}
  points[1] = '<navPoint id="np1" playOrder="1"><navLabel><text>'
    .. Xhtml.xml_escape(job.part_title)
    .. '</text></navLabel><content src="part.xhtml"/></navPoint>'
  return '<?xml version="1.0" encoding="utf-8"?>\n'
    .. '<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/" version="2005-1">'
    .. '<head><meta name="dtb:uid" content="'
    .. Xhtml.xml_escape(job.identifier) .. '"/></head><docTitle><text>'
    .. Xhtml.xml_escape(job.book_title) .. '</text></docTitle><navMap>'
    .. table.concat(points) .. '</navMap></ncx>\n'
end

-- Metadata is provided by the caller, including a stable part
-- identifier and a UTC modified timestamp. Never infer ownership here.
function EpubBuilder.begin_part(meta, sink)
  if type(meta) ~= 'table' or type(sink) ~= 'function'
      or type(meta.identifier) ~= 'string' or meta.identifier == ''
      or type(meta.title) ~= 'string' or meta.title == ''
      or type(meta.modified) ~= 'string'
      or not meta.modified:match('^%d%d%d%d%-%d%d%-%d%dT%d%d:%d%d:%d%dZ$') then
    return nil, 'Invalid part EPUB metadata or sink'
  end
  local job = {
    sink = sink, offset = 0, entries = {}, spine = {}, img_map = {},
    manifest = {
      { id = 'nav', href = 'nav.xhtml', media = 'application/xhtml+xml',
        properties = 'nav' },
      { id = 'ncx', href = 'toc.ncx', media = 'application/x-dtbncx+xml' },
    },
    identifier = meta.identifier, book_title = meta.title,
    part_title = meta.part_title or meta.title,
    creator = meta.creator or 'Unknown Author', language = meta.language or 'en',
    description = meta.description, modified = meta.modified,
    expires_at = meta.expires_at, img_count = 0,
  }
  local ok, err = EpubZip.zip_entry(job, 'mimetype', 'application/epub+zip')
  if ok then
    ok, err = EpubZip.zip_entry(job, 'META-INF/container.xml', EpubBuilder.CONTAINER_XML)
  end
  if not ok then return nil, err end
  return job
end

-- Identify supplied image bytes, not the filename or URL. No image
-- is retained in RAM after the entry has been written.
function EpubBuilder.image_format(body)
  if type(body) ~= 'string' or #body < 12 then return nil end
  if body:sub(1, 3) == '\255\216\255' then return 'jpg', 'image/jpeg' end
  if body:sub(1, 8) == '\137PNG\r\n\26\10' then return 'png', 'image/png' end
  if body:sub(1, 4) == 'GIF8' then return 'gif', 'image/gif' end
  return nil
end

-- Call once per supplied image. The caller is responsible for ensuring
-- the HTTP body is complete. A failed ZIP write poisons the entire job.
function EpubBuilder.add_part_image(job, url, body, cover)
  if not job or job.finished or job.write_error then return nil, 'Invalid EPUB job' end
  if type(url) ~= 'string' or url == '' then return nil, 'Missing image URL' end
  if cover and job.has_cover then return nil, 'Cover already written' end
  if not cover and job.img_map[url] then return job.img_map[url] end
  local ext, media = EpubBuilder.image_format(body)
  if not ext then return nil, 'Unsupported image' end
  job.img_count = job.img_count + 1
  local id = cover and 'cover-img' or ('img' .. job.img_count)
  local href = cover and ('images/cover.' .. ext)
    or ('images/img_' .. job.img_count .. '.' .. ext)
  local ok, err = EpubZip.zip_entry(job, 'OEBPS/' .. href, body)
  if not ok then return nil, err end
  job.manifest[#job.manifest + 1] = {
    id = id, href = href, media = media,
    properties = cover and 'cover-image' or nil,
  }
  job.img_map[url] = href
  if cover then
    local doc = Xhtml.part_document('Cover', '<div><img src="' .. href .. '" alt="Cover"/></div>')
    ok, err = EpubZip.zip_entry(job, 'OEBPS/cover.xhtml', doc)
    if not ok then return nil, err end
    job.manifest[#job.manifest + 1] =
      { id = 'cover', href = 'cover.xhtml', media = 'application/xhtml+xml' }
    job.spine[#job.spine + 1] = 'cover'
    job.has_cover = true
  end
  return href
end

-- Exactly one XHTML part. Finish the EPUB and return its byte size.
-- The caller must commit the staged file only after success, and
-- discard it on failure. This API has no multi-part append operation.
function EpubBuilder.finish_part(job, html)
  if not job or job.finished or job.write_error then return nil, 'Invalid EPUB job' end
  if type(html) ~= 'string' or #html < 40 then return nil, 'Missing part XHTML' end
  local doc = Xhtml.part_document(job.part_title, Xhtml.clean_part_xhtml(html, job.img_map))
  local ok, err = EpubZip.zip_entry(job, 'OEBPS/part.xhtml', doc)
  if not ok then return nil, err end
  job.manifest[#job.manifest + 1] =
    { id = 'part', href = 'part.xhtml', media = 'application/xhtml+xml' }
  job.spine[#job.spine + 1] = 'part'
  ok, err = EpubZip.zip_entry(job, 'OEBPS/nav.xhtml', EpubBuilder.build_nav(job))
  if ok then ok, err = EpubZip.zip_entry(job, 'OEBPS/toc.ncx', EpubBuilder.build_ncx(job)) end
  if ok then ok, err = EpubZip.zip_entry(job, 'OEBPS/content.opf', EpubBuilder.build_opf(job)) end
  if ok then ok, err = EpubZip.zip_finish(job) end
  if not ok then return nil, err end
  job.finished = true
  return job.offset
end

return EpubBuilder
