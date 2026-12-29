local State = require("modules.state")
local EpubZip = State.modules.EpubZip

-- CRC32 kept as two 16-bit halves: firmware integers may be 32-bit, and a
-- signed CRC would break shifts/comparisons. All values here stay < 2^31.
local crc_table = nil
function EpubZip.crc32(data)
  if not crc_table then
    crc_table = {}
    for i = 0, 255 do
      local hi, lo = 0, i
      for _ = 1, 8 do
        local odd = lo % 2 == 1
        lo = (hi % 2) * 32768 + lo // 2
        hi = hi // 2
        if odd then hi = hi ~ 0xEDB8; lo = lo ~ 0x8320 end
      end
      crc_table[i] = { hi, lo }
    end
  end
  local hi, lo = 0xFFFF, 0xFFFF
  for i = 1, #data do
    local t = crc_table[(lo % 256) ~ data:byte(i)]
    local shifted_lo = (hi % 256) * 256 + lo // 256
    hi = t[1] ~ (hi // 256)
    lo = t[2] ~ shifted_lo
  end
  return hi ~ 0xFFFF, lo ~ 0xFFFF
end

function EpubZip.u16le(n) return string.char(n % 256, (n // 256) % 256) end
function EpubZip.u32le(n)
  return string.char(n % 256, (n // 256) % 256, (n // 65536) % 256,
    (n // 16777216) % 256)
end
function EpubZip.crc_bytes(hi, lo)
  return string.char(lo % 256, lo // 256, hi % 256, hi // 256)
end

-- A sink accepts one byte string and its expected offset, returning
-- true only after a complete write. It owns file creation, append,
-- staging and cleanup. ZIP code never opens or deletes files.
function EpubZip.epub_write(job, data)
  if job.write_error then return nil, job.write_error end
  local pos = 1
  while pos <= #data do
    local chunk = data:sub(pos, pos + 199999)
    local ok, res, err = pcall(job.sink, chunk, job.offset)
    if not ok or res ~= true then
      job.write_error = tostring(err or res or 'io_error')
      return nil, job.write_error
    end
    job.offset = job.offset + #chunk
    pos = pos + #chunk
  end
  return true
end

-- one stored ZIP entry; records central-directory info in job.entries
function EpubZip.zip_entry(job, name, data)
  local hi, lo = EpubZip.crc32(data)
  local header = 'PK\3\4' .. EpubZip.u16le(20) .. EpubZip.u16le(0x0800) .. EpubZip.u16le(0)
    .. EpubZip.u16le(0) .. EpubZip.u16le(33)  -- 1980-01-01
    .. EpubZip.crc_bytes(hi, lo) .. EpubZip.u32le(#data) .. EpubZip.u32le(#data)
    .. EpubZip.u16le(#name) .. EpubZip.u16le(0) .. name
  local offset = job.offset
  local ok, err = EpubZip.epub_write(job, header)
  if not ok then return nil, err end
  ok, err = EpubZip.epub_write(job, data)
  if not ok then return nil, err end
  job.entries[#job.entries + 1] =
    { name = name, hi = hi, lo = lo, size = #data, offset = offset }
  return true
end

function EpubZip.zip_finish(job)
  local cd_offset = job.offset
  for _, e in ipairs(job.entries) do
    local rec = 'PK\1\2' .. EpubZip.u16le(20) .. EpubZip.u16le(20) .. EpubZip.u16le(0x0800)
      .. EpubZip.u16le(0) .. EpubZip.u16le(0) .. EpubZip.u16le(33)
      .. EpubZip.crc_bytes(e.hi, e.lo) .. EpubZip.u32le(e.size) .. EpubZip.u32le(e.size)
      .. EpubZip.u16le(#e.name) .. EpubZip.u16le(0) .. EpubZip.u16le(0) .. EpubZip.u16le(0) .. EpubZip.u16le(0)
      .. EpubZip.u32le(0) .. EpubZip.u32le(e.offset) .. e.name
    local ok, err = EpubZip.epub_write(job, rec)
    if not ok then return nil, err end
  end
  local cd_size = job.offset - cd_offset
  local count = #job.entries
  return EpubZip.epub_write(job, 'PK\5\6' .. EpubZip.u16le(0) .. EpubZip.u16le(0)
    .. EpubZip.u16le(count) .. EpubZip.u16le(count) .. EpubZip.u32le(cd_size) .. EpubZip.u32le(cd_offset)
    .. EpubZip.u16le(0))
end

return EpubZip
