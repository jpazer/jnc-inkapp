local State = require("modules.state")
local ApiParser = State.modules.ApiParser
local DateTime = State.modules.DateTime

------------------------------------------------------------------ tolerant field access

function ApiParser.field(t, names)
  if type(t) ~= 'table' then return nil end
  for _, n in ipairs(names) do
    if t[n] ~= nil and t[n] ~= '' then return t[n] end
  end
  return nil
end

function ApiParser.id_of(t)
  local v = ApiParser.field(t, { 'id', 'legacyId', 'slug' })
  if v == nil then return nil end
  return tostring(v)
end

function ApiParser.title_of(t)
  local v = ApiParser.field(t, { 'title', 'name' })
  return v and tostring(v) or '(untitled)'
end

-- description/synopsis text from a series/volume/part object, HTML stripped;
-- nil when the API provides none (then nothing is shown, no placeholder)
function ApiParser.desc_of(t)
  local v = ApiParser.field(t, { 'description', 'synopsis', 'summary', 'about' })
  if type(v) ~= 'string' then return nil end
  local txt = v:gsub('<[bB][rR][^>]*>', '\n')
    :gsub('</[pP]>', '\n\n'):gsub('<[^>]*>', '')
  txt = txt:gsub('&#(%d+);', function(n)
      n = tonumber(n)
      return (n and n >= 32 and n < 127) and string.char(n) or ' '
    end)
    :gsub('&nbsp;', ' '):gsub('&hellip;', '...')
    :gsub('&mdash;', '--'):gsub('&ndash;', '-')
    :gsub('&lsquo;', "'"):gsub('&rsquo;', "'")
    :gsub('&ldquo;', '"'):gsub('&rdquo;', '"')
    :gsub('&lt;', '<'):gsub('&gt;', '>'):gsub('&quot;', '"')
    :gsub('&apos;', "'"):gsub('&amp;', '&')
  txt = txt:gsub('[ \t]+', ' '):gsub(' *\n *', '\n'):gsub('\n\n\n+', '\n\n')
    :gsub('^%s+', ''):gsub('%s+$', '')
  if txt == '' then return nil end
  return txt
end

-- a response may be a bare array or an object wrapping one under some key
function ApiParser.as_list(data, keys)
  if type(data) ~= 'table' then return {} end
  if #data > 0 then return data end
  for _, k in ipairs(keys) do
    if type(data[k]) == 'table' then return data[k] end
  end
  -- last resort: any array-valued field
  for _, v in pairs(data) do
    if type(v) == 'table' and #v > 0 then return v end
  end
  return {}
end

-- series.type is 'NOVEL' or 'MANGA' in the v2 API; anything else typed is not readable here
function ApiParser.is_manga(t)
  local ty = ApiParser.field(t, { 'type', 'seriesType', 'kind' })
  return ty and tostring(ty):upper() ~= 'NOVEL'
end

-- ISO timestamp -> epoch seconds (approx, UTC); nil if unparseable
-- Prepub expiration is not reliably in the part payload (v2: null once expired,
-- otherwise the volume publishing date). The website computes it from the volume's
-- publishing date: the 15th at 10:00 UTC of the publishing month (next month when
-- publishing day >= 9), moved to Monday if that lands on a weekend.
function ApiParser.expiration_epoch(volume)
  local pub = volume and ApiParser.field(volume, { 'publishing', 'publishingDate' })
  local pt = DateTime.parse_time(pub)
  if not pt then return nil end
  local y, mo, d = tostring(pub):match('^(%d+)-(%d+)-(%d+)')
  y, mo, d = tonumber(y), tonumber(mo), tonumber(d)
  if d >= 9 then mo = mo + 1; if mo > 12 then mo = 1; y = y + 1 end end
  local exp = DateTime.parse_time(string.format('%04d-%02d-15T10:00:00Z', y, mo))
  -- weekday of epoch day: 1970-01-01 was Thursday; 0=Sunday
  local wd = (math.floor(exp / 86400) + 4) % 7
  if wd == 0 then exp = exp + 86400        -- Sunday -> Monday 16th
  elseif wd == 6 then exp = exp + 2 * 86400 end  -- Saturday -> Monday 17th
  return exp
end

-- Read/completed state, parsed tolerantly. Evidence says the v2 API does
-- not expose reading progress (PWA client dev: "Progress percentages
-- aren't available"; KOReader JNC plugin lists progress sync as roadmap),
-- so these fields are probably absent -- but if a payload ever carries
-- them, label from them. No percentage is ever shown, only completed.
ApiParser.read_flag = function(t)
  if type(t) ~= 'table' then return false end
  for _, n in ipairs({ 'read', 'completed', 'finished', 'isRead',
      'is_read', 'readComplete', 'userRead', 'hasRead' }) do
    if t[n] == true then return true end
  end
  local prog = t.progress or t.completion or t.percentComplete
  if type(prog) == 'table' then
    if prog.completed == true or prog.finished == true then return true end
    prog = tonumber(prog.percent or prog.percentage)
  end
  if type(prog) == 'number' and prog >= 100 then return true end
  return false
end

-- Normalize one part-ish object into a bare row; ctx_series_id used
-- when part lacks its own. The description is stripped at parse
-- time (memory): it is kept only when keep_desc is set, i.e. the
-- parts of the one volume currently open, and freed on leaving it.
function ApiParser.part_row(p, ctx_series_id, volume, keep_desc)
  if type(p) ~= 'table' then return nil end
  local part = type(p.part) == 'table' and p.part or p
  local series = (type(p.series) == 'table' and p.series)
    or (type(p.serie) == 'table' and p.serie) or nil
  local pid = ApiParser.id_of(part)
  if not pid then return nil end
  local launch = ApiParser.field(part, { 'launch', 'launchDate', 'releaseDate', 'date' })
    or ApiParser.field(p, { 'launch', 'date', 'start' })
  local now = DateTime.now_sec()
  local lt = DateTime.parse_time(launch)
  -- a direct expiry field, when the payload carries one, wins over
  -- the publishing-date computation (field names vary by endpoint)
  local exp_field = ApiParser.field(part, { 'expiration', 'expiry',
    'expirationDate', 'prepubExpiration', 'expiresAt', 'expires' })
    or ApiParser.field(p, { 'expiration', 'expiry', 'expirationDate' })
  local et = DateTime.parse_time(exp_field) or ApiParser.expiration_epoch(volume)
  local expiration = et and DateTime.iso_date(et) or nil
  local owned = volume and ApiParser.field(volume, { 'owned' }) == true
  local preview = ApiParser.field(part, { 'preview' }) == true
  local locked, note = false, nil
  if lt and now > 0 and lt > now + 3600 then
    locked, note = true, 'releases ' .. DateTime.date_label(launch)
  elseif et and now > 0 and et < now and not owned and not preview then
    locked, note = true, 'expired ' .. DateTime.date_label(expiration)
  elseif launch then
    note = DateTime.date_label(launch)
  end
  local sub = {}
  if series then sub[#sub + 1] = ApiParser.title_of(series) end
  if note and note ~= '' then sub[#sub + 1] = note end
  if owned then sub[#sub + 1] = 'owned' end
  local ptitle = ApiParser.title_of(part)
  local subtitle = ApiParser.field(part, { 'subtitle', 'chapterTitle', 'chapter_title' })
  if subtitle then subtitle = tostring(subtitle) end
  if not subtitle or subtitle == ptitle then
    subtitle = ptitle:match('[Pp]art%s*%d+%s*[:%-]%s*(.+)$')
  end
  -- drop the repeated series prefix from the retained title
  local short_title = ptitle:match('([Vv]olume%s*%d+.*)$') or ptitle
  local read = ApiParser.read_flag(part) or ApiParser.read_flag(p)
    or ApiParser.read_flag(volume)
  return {
    kind = 'part',
    title = short_title,
    subtitle = subtitle,
    sub = table.concat(sub, ' · '),
    part_id = pid,
    series_id = (series and ApiParser.id_of(series)) or ctx_series_id
      or (ApiParser.field(part, { 'seriesId' }) and tostring(part.seriesId)),
    locked = locked,
    note = note,
    read = read or nil,
    desc = keep_desc and ApiParser.desc_of(part) or nil,
    desc_tried = keep_desc and true or nil,
  }
end

return ApiParser
