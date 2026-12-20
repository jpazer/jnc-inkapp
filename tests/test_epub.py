import io, json, zipfile, xml.etree.ElementTree as ET
from lupa import LuaRuntime

src = open('/home/hatch/workspace/jnovel-inkapp/app/index.lua').read()
src += """
__TEST = { crc32=crc32, safe_filename=safe_filename, clean_part_xhtml=clean_part_xhtml,
  image_urls=image_urls, start_epub=start_epub, build_series_rows=build_series_rows,
  volume_number=volume_number, creator_of=creator_of, cover_url_of=cover_url_of,
  row_label=row_label, row_sub=row_sub, image_format=image_format,
  draw_buttons=draw_buttons, build_buttons=build_buttons, tap=tap,
  xhtml_to_paragraphs=xhtml_to_paragraphs, preview_paginate=preview_paginate,
  start_preview=start_preview, load_follows=load_follows,
  recent_day_label=F.recent_day_label, read_flag=F.read_flag,
  load_download_history=F.load_download_history,
  record_download=F.record_download,
  volume_downloaded=F.volume_downloaded, part_downloaded=F.part_downloaded,
  row_metrics=F.row_metrics, page_rows=F.page_rows,
  page_starts=F.page_starts, part_icon_x=F.part_icon_x,
  header_bottom_for=header_bottom_for, C=C, UI=UI,
  get_loading=function() return UI.loading end,
  get_recent_offset=function() return UI.recent_offset end,
  get_search_term=function() return UI.search_term end,
  row_y=function(i)
    local items, page, kind
    if screen == 'volume' then
      items, page, kind = current_vol.parts_rows, volume_page, 'parts'
    elseif screen == 'series' then
      items, page, kind = series_rows, series_page, 'series_rows'
    elseif screen == 'browse' then
      items, page, kind = browse_items, browse_page, 'series_list'
    elseif screen == 'search' then
      items, page, kind = search_items, search_page, 'series_list'
    else
      items, page, kind = home_items, home_page, 'series_list'
    end
    local pr = F.page_rows(items, page, kind)[i]
    return pr and pr.y, pr and pr.h
  end,
  locked_reason=locked_reason, page_step=page_step, go_back=go_back,
  desc_of=desc_of, current_desc=current_desc, list_top=list_top,
  load_recent=load_recent, open_browse=open_browse, browse_next=browse_next,
  toggle_follow=toggle_follow, do_search=do_search, open_desc=open_desc,
  row_followed=row_followed, draw_star=draw_star, salvage_events=salvage_events,
  draw_header=draw_header, draw_page_indicator=draw_page_indicator,
  draw_icon=draw_icon,
  open_series=open_series, load_volume_parts=load_volume_parts,
  header_bottom=header_bottom, current_header=current_header,
  get_series=function() return series_rows, series_page end,
  get_vol=function() return current_vol, volume_page end,
  get_home=function() return home_items, home_mode end,
  get_browse=function() return browse_items, browse_page, browse_done end,
  get_following=function() return series_following, follows_stale end,
  get_desc=function() return desc_pages, desc_page, desc_back end,
  get_preview=function() return preview_pages, preview_page, preview_capped end,
  get_menu=function() return menu_part, menu_vol, menu_back end,
  set_series=function(t,id,meta)
    series_title=t; series_id_current=id
    -- bare strings only, like build_series_rows: no raw object kept
    series_desc = meta and desc_of(meta) or nil
    series_creator = meta and F.creator_string(meta) or nil
    series_slug_current = meta and meta.slug or nil
  end,
  series_row=series_row, part_row=part_row, parse_events=F.parse_events,
  header_icon_cx=F.header_icon_cx, header_icon_cy=F.header_icon_cy,
  rail_letter_at=F.rail_letter_at, free_browse=F.free_browse,
  reset_flags=F.reset_flags, release_other_caches=F.release_other_caches,
  open_volume=F.open_volume, strip_volume_desc=F.strip_volume_desc,
  draw_done=F.draw_done, draw_settings=draw_settings,
  get_flags=function()
    return { epub_job = epub_job ~= nil, busy = busy,
      pending = pending ~= nil, loading = UI.loading,
      dl_progress = UI.dl_progress ~= nil,
      dl_pending = UI.dl_pending, browse_loading = UI.browse_loading,
      page_pending = UI.page_pending, rail_target = UI.rail_target,
      flash = UI.flash, follow_pending = UI.follow_pending }
  end,
  set_stale_download=function()
    epub_job = { started = false }
    UI.dl_progress = { frac = 0.5 }
    busy, pending = nil, nil
  end,
  get_series_desc=function() return series_desc end,
  get_measure_cache_n=function() return measure_cache_n end,
  measure=measure,
  get_status=function() return status end,
  settings_layout=settings_layout, save_config=save_config,
  ask_login=ask_login, login_layout=login_layout,
  load_config=load_config,
  browse_jump=F.browse_jump, page_jump=F.page_jump, draw_eye=F.draw_eye,
  browse_fraction=F.browse_fraction, set_browse_sort=F.set_browse_sort,
  browse_local_page=F.browse_local_page,
  browse_local_count=F.browse_local_count,
  browse_last_loaded_page=F.browse_last_loaded_page,
  browse_strip_layout=F.browse_strip_layout,
  rail_fraction_at=F.rail_fraction_at,
  rail_current_frac=F.rail_current_frac,
  event_what=F.event_what, browse_prev=browse_prev,
  page_layout=F.page_layout, rail_entries=F.rail_entries,
  rail_dots=F.rail_dots, rail_current=F.rail_current,
  header_left_reserve=F.header_left_reserve,
  header_back_cx=F.header_back_cx,
  header_action=F.header_action, is_sub=F.is_sub,
  page_strip_y=F.page_strip_y, list_bottom=list_bottom,
  browse_letter_index=F.browse_letter_index, sub_back=F.sub_back,
  rail_tap=F.rail_tap, page_tap=F.page_tap,
  get_gen=function() return UI.gen end,
  get_folder=function() return UI.folder end,
  popup_layout=F.popup_layout, done_layout=F.done_layout,
  volume_label=F.volume_label, valid_folder=F.valid_folder,
  header_layout=F.header_layout,
  current_header_layout=F.current_header_layout,
  count_parts=F.count_parts, avail_line=F.avail_line, count_availability=F.count_availability,
  prefetch_volume_descs=F.prefetch_volume_descs,
  series_background=F.series_background,
  trim_volume_descs=F.trim_volume_descs,
  desc_reserved=F.desc_reserved, desc_rule_y=desc_rule_y,
  draw_desc_block=draw_desc_block,
  follows_cache_read=F.follows_cache_read,
  seed_follow_updates=F.seed_follow_updates,
  status_ms=F.status_ms, status_is_error=F.status_is_error,
  browse_known_total=F.browse_known_total,
  follows_cache_write=F.follows_cache_write,
  follows_cache_apply=F.follows_cache_apply,
  recent_cache_read=F.recent_cache_read,
  recent_cache_write=F.recent_cache_write,
  recent_cache_dates=F.recent_cache_dates,
  log_out=log_out,
  avail_cache_apply=F.avail_cache_apply,
  avail_cache_read=F.avail_cache_read,
  avail_cache_flush=F.avail_cache_flush,
  avail_cache_store=F.avail_cache_store,
  get_done=function() return done_msg end,
  get_screen=function() return screen end,
  set_state=function(t)
    if t.screen then screen = t.screen end
    if t.status ~= nil then status = t.status end
    if t.series_rows then series_rows = t.series_rows end
    if t.current_vol then current_vol = t.current_vol end
    if t.home_items then home_items = t.home_items end
    if t.home_page then home_page = t.home_page end
    if t.volume_page then volume_page = t.volume_page end
    if t.series_page then series_page = t.series_page end
    if t.token ~= nil then token = t.token end
    if t.home_mode then home_mode = t.home_mode end
    if t.series_back then series_back = t.series_back end
    if t.series_following ~= nil then series_following = t.series_following end
    if t.browse_items then browse_items = t.browse_items end
    if t.browse_page then browse_page = t.browse_page end
    if t.browse_skip ~= nil then browse_skip = t.browse_skip end
    if t.browse_done ~= nil then browse_done = t.browse_done end
    if t.browse_seen then browse_seen = t.browse_seen end
    if t.browse_sort then UI.browse_sort = t.browse_sort end
    if t.browse_base_page then UI.browse_base_page = t.browse_base_page end
    if t.browse_start_skip ~= nil then
      UI.browse_start_skip = t.browse_start_skip end
    if t.search_items then search_items = t.search_items end
    if t.search_page then search_page = t.search_page end
    if t.followed_keys then followed_keys = t.followed_keys end
    if t.followed_state then followed_state = t.followed_state end
    if t.recent_offset ~= nil then UI.recent_offset = t.recent_offset end
    if t.search_term ~= nil then UI.search_term = t.search_term end
    if t.loading ~= nil then UI.loading = t.loading end
    if t.preview_pages then preview_pages = t.preview_pages end
    if t.preview_page then preview_page = t.preview_page end
    if t.desc_pages then desc_pages = t.desc_pages end
    if t.desc_page then desc_page = t.desc_page end
    if t.desc_back then desc_back = t.desc_back end
    if t.series_back then series_back = t.series_back end
    if t.menu_back then menu_back = t.menu_back end
    if t.menu_part then menu_part = t.menu_part end
    if t.menu_vol then menu_vol = t.menu_vol end
    if t.series_desc ~= nil then
      series_desc = t.series_desc or nil end
    if t.done_msg ~= nil then done_msg = t.done_msg end
    if t.folder ~= nil then UI.folder = t.folder end
    if t.busy ~= nil then busy = t.busy end
  end,
  set_buttons=function(labels)
    buttons = {}
    for i, l in ipairs(labels) do buttons[i] = { l, function() end } end
  end,
  set_icon_buttons=function(specs)
    buttons = {}
    for i, sp in ipairs(specs) do buttons[i] = { sp[1], function() end, sp[2] } end
  end,
  get_buttons=function() return buttons end }
"""
lua = LuaRuntime()
# mock firmware ctx: in-memory Downloads folder, scripted net
lua.execute(r"""
FILES = {}
FOLDERS = {}
REFUSE_FOLDERS = {}
REFUSE_WRITES = {}
DEFER = false
DEFERRED = {}
REQUESTS = {}
INPUT_CALLS = {}
INPUT_ANSWERS = {}
STORAGE = {}
RESPONSES = {}
local function mockfont(w, lh)
  return { line_height = lh,
    measure = function(self, s) return #s * w end }
end
ctx = {
  screen = { width = 480, height = 800 },
  fonts = { small = mockfont(9, 22), medium = mockfont(11, 28),
            large = mockfont(16, 38) },
  storage = { read = function(self, n) return STORAGE[n] end,
              write = function(self, n, s) STORAGE[n] = s end,
              remove = function(self, n) STORAGE[n] = nil end },
  input = { text = function(self, opts, cb)
      INPUT_CALLS[#INPUT_CALLS + 1] = opts
      cb(ctx, table.remove(INPUT_ANSWERS, 1))
    end },
  clock = { now = function() return {epoch_sec=1766188800} end },
  json = {}, budget = { extend = function() end },
  invalidate = function() end,
  quit = function() QUIT_CALLS = (QUIT_CALLS or 0) + 1 end,
  net = { keep_wifi = function() end,
    request = function(self, opts, cb)
      REQUESTS[#REQUESTS + 1] = opts.url
      local r = RESPONSES[opts.url]
      if not r then r = {status=404, body='no mock for '..opts.url} end
      if DEFER then
        DEFERRED[#DEFERRED + 1] = {cb = cb, resp = r}
      else
        cb(ctx, r)
      end
      return {}
    end },
  files = { folder = function(self, name)
    if REFUSE_FOLDERS[name] then error('folder refused: ' .. name) end
    local tbl
    if name == 'Downloads' then tbl = FILES
    else FOLDERS[name] = FOLDERS[name] or {}; tbl = FOLDERS[name] end
    return {
      exists = function(self, p) return tbl[p] ~= nil end,
      write = function(self, p, data)
        if REFUSE_WRITES[name] then return nil, 'io_error' end
        tbl[p] = data; return true end,
      append = function(self, p, data)
        if REFUSE_WRITES[name] then return nil, 'io_error' end
        tbl[p] = (tbl[p] or '') .. data; return true end,
      remove = function(self, p) tbl[p] = nil; return true end,
      size = function(self, p) return tbl[p] and #tbl[p] or nil end,
    }
  end },
}
""")
def _to_lua(v):
    if isinstance(v, dict):
        return lua.table_from({k: _to_lua(x) for k, x in v.items()})
    if isinstance(v, list):
        return lua.table_from([_to_lua(x) for x in v])
    return v
def _from_lua(v):
    if hasattr(v, 'items'):
        items = dict(v.items())
        if items and all(isinstance(k, int) for k in items):
            return [_from_lua(items[k]) for k in sorted(items)]
        return {k: _from_lua(x) for k, x in items.items()}
    return v
lua.globals().ctx.json.decode = lambda self, s: _to_lua(json.loads(s))
lua.globals().ctx.json.encode = lambda self, t: json.dumps(_from_lua(t))
lua.execute(src)
T = lua.globals().__TEST
G = lua.globals()

# CRC32 known vector: "123456789" -> 0xCBF43926
hi, lo = T.crc32("123456789")
assert (hi, lo) == (0xCBF4, 0x3926), (hex(hi), hex(lo))
hi, lo = T.crc32("")
assert (hi, lo) == (0, 0)
print("crc32 OK")

assert T.safe_filename('A/B: C? "D" <E>|F*.epub') == 'A_B_ C_ _D_ _E__F_.epub'
assert T.safe_filename('x'*200 + '.epub').endswith('.epub')
assert len(T.safe_filename('x'*200 + '.epub')) <= 110
print("safe_filename OK")

part1 = """<?xml version="1.0"?><html><head><title>p1</title></head><body>
<h1>Part 1</h1><p>It was &ldquo;dark&rdquo; &amp; stormy&nbsp;night&#8212;really &bogus; ok.</p>
<p><img src="https://cdn.j-novel.club/pub/img/800/webp/abc/cover1.jpg" alt="c"></p>
<p>Line<br>break \u2605 star</p><script>evil()</script></body></html>"""
part2 = """<html><body><h1>Part 2</h1><p>Second &hellip; part.</p>
<img src='https://cdn.j-novel.club/pub/img/800/webp/abc/illus2.jpg'/></body></html>"""
jpeg = b'\xff\xd8\xff\xe0' + b'J' * 500 + b'\xff\xd9'
# binary bodies must be built inside Lua: a Python str would be UTF-8
# encoded by lupa and corrupt the magic bytes
JPEG_LUA = "string.char(255,216,255,224) .. string.rep('J',500) .. string.char(255,217)"
WEBP_LUA = "'RIFF' .. string.char(244,1,0,0) .. 'WEBP' .. string.rep('V',500)"
def set_binary_resp(url, lua_expr):
    lua.execute("RESPONSES[%r] = {status=200, body=%s}" % (url, lua_expr))
lua.execute("RESPONSES = {}")
R = G.RESPONSES
def resp(body, status=200, nbytes=None):
    t = lua.table(status=status, body=body)
    if nbytes is not None: t.bytes = nbytes
    return t
def flush_deferred():
    while lua.eval('#DEFERRED'):
        lua.execute('local d = table.remove(DEFERRED, 1); d.cb(ctx, d.resp)')
R['https://labs.j-novel.club/embed/v2/PRT-1/data.xhtml'] = resp(part1)
R['https://labs.j-novel.club/embed/v2/PRT-2/data.xhtml'] = resp(part2)
set_binary_resp('https://cdn.j-novel.club/pub/img/800/jpg/abc/cover1.jpg', JPEG_LUA)
# illus2 image 404s -> left as link, counted
set_binary_resp('https://cdn.j-novel.club/pub/img/800/jpg/vol/cover.jpg', JPEG_LUA)

agg = lua.eval("""{series={id='SER-1',title='Test Series',type='NOVEL',
  creators={{name='Series Author',role='AUTHOR'}}},
 volumes={{volume={id='VOL-1',title='Test Series Volume 1',totalParts=3,
    publishing='2026-06-20T00:00:00Z',owned=false,description='A <great> book & more',
    creators={{name='Vol Author',role='AUTHOR'},{name='Artist',role='ILLUSTRATOR'}},
    cover={coverUrl='https://cdn.j-novel.club/pub/img/800/webp/vol/cover.jpg'}},
  parts={{id='PRT-1',title='Test Series: Volume 1 Part 1',launch='2025-11-01T00:00:00Z',preview=true},
         {id='PRT-2',title='Test Series: Volume 1 Part 2',launch='2025-11-08T00:00:00Z',preview=false},
         {id='PRT-3',title='Test Series: Volume 1 Part 3',launch='2999-01-01T00:00:00Z',preview=false}}}}}""")
T.set_series('Test Series', 'SER-1', agg.series)
rows = T.build_series_rows(agg, 'SER-1')
vol_row = rows[1]
assert vol_row.kind == 'vol' and len(list(vol_row.parts_rows.values())) == 3
# series rows are volumes only; parts live inside the volume row
assert len(list(rows.values())) == 1, [r.kind for r in rows.values()]
assert vol_row.sub == '2 of 3 available \u00b7 ongoing', vol_row.sub
# row labels lead with the distinguishing info, not the repeated full title
assert T.row_label(vol_row) == 'Volume 1', T.row_label(vol_row)
labels = [T.row_label(r) for r in vol_row.parts_rows.values()]
assert labels == ['Part 1', 'Part 2', 'Part 3'], labels
print("row labels OK:", labels)
assert T.volume_number(vol_row) == 1
assert vol_row.volume is None and vol_row.desc is None  # bare row
assert T.creator_of(vol_row) == 'Vol Author'
assert T.cover_url_of(vol_row).endswith('cover.jpg')
R['https://labs.j-novel.club/app/v2/volumes/VOL-1?format=json'] = \
    resp(json.dumps({'volume': {'id': 'VOL-1',
        'description': 'A <great> book & more'}}))
T.start_epub(vol_row)
print("done:", T.get_done())
assert T.get_screen() == 'done'
files = G.FILES
names = list(files.keys())
print("files:", names)
assert names == ['Test Series - Volume 1.epub'], names
lua.execute("function __bytes(p) local t={} for i=1,#FILES[p] do t[i]=FILES[p]:byte(i) end return t end")
data = bytes(G.__bytes(names[0]).values())
z = zipfile.ZipFile(io.BytesIO(data))
infos = z.infolist()
print("entries:", [(i.filename, i.compress_type, i.file_size) for i in infos])
assert infos[0].filename == 'mimetype' and infos[0].compress_type == zipfile.ZIP_STORED
assert z.read('mimetype') == b'application/epub+zip'
assert z.testzip() is None
for name in ['META-INF/container.xml','OEBPS/content.opf','OEBPS/nav.xhtml','OEBPS/toc.ncx',
             'OEBPS/cover.xhtml','OEBPS/cover.jpg','OEBPS/part_1.xhtml','OEBPS/part_2.xhtml',
             'OEBPS/images/img_1.jpg']:
    assert name in z.namelist(), name
for name in z.namelist():
    if name.endswith(('.xml','.opf','.xhtml','.ncx')):
        ET.fromstring(z.read(name)); print("XML ok:", name)
p1 = z.read('OEBPS/part_1.xhtml').decode()
assert 'images/img_1.jpg' in p1 and 'webp' not in p1
assert '&#8220;' in p1 and '&amp;bogus;' in p1 and '**' in p1 and '<br/>' in p1
assert 'evil' not in p1
p2 = z.read('OEBPS/part_2.xhtml').decode()
assert 'illus2' not in p2 and '<img' not in p2  # failed image removed, no remote ref
assert 'cdn.j-novel' not in p2
opf = z.read('OEBPS/content.opf').decode()
assert 'Test Series - Volume 1' in opf and 'Vol Author' in opf and 'cover-image' in opf
assert 'A book &amp; more' in opf  # desc fetched on download, HTML stripped
assert 'part_3' not in opf
st = T.get_done()
assert st == ('Test Series\nVolume 1 saved to Downloads\n'
              'Parts 1-2 of 3 · '
              '1 image omitted\nExit the app to open it from your '
              'Bookshelf.'), st

# second run: clash -> suffix (2)
T.start_epub(vol_row)
assert 'Test Series - Volume 1 (2).epub' in list(G.FILES.keys())
print("clash suffix OK")

# failure path: part 404 aborts and removes partial
lua.execute("FILES = {}")
R['https://labs.j-novel.club/embed/v2/PRT-2/data.xhtml'] = resp('gone', status=403)
T.start_epub(vol_row)
assert list(G.FILES.keys()) == [], list(G.FILES.keys())
assert 'Nothing was saved' in T.get_status(), T.get_status()
print("abort cleanup OK:", T.get_status())

# truncation: bytes > body
R['https://labs.j-novel.club/embed/v2/PRT-2/data.xhtml'] = resp(part2, nbytes=200000)
T.start_epub(vol_row)
assert list(G.FILES.keys()) == []
assert '128 KB' in T.get_status(), T.get_status()
print("truncation abort OK")

# --- webp bytes behind a .jpg URL: image and cover omitted, never embedded
lua.execute("__r = __TEST.image_format(%s)" % WEBP_LUA)
assert G.__r is None
lua.execute("__r = __TEST.image_format(%s)" % JPEG_LUA)
assert G.__r == 'jpg'
lua.execute("FILES = {}")
R['https://labs.j-novel.club/embed/v2/PRT-2/data.xhtml'] = resp(part2)
set_binary_resp('https://cdn.j-novel.club/pub/img/800/jpg/abc/cover1.jpg', WEBP_LUA)
set_binary_resp('https://cdn.j-novel.club/pub/img/800/jpg/vol/cover.jpg', WEBP_LUA)
T.start_epub(vol_row)
names = list(G.FILES.keys()); assert len(names) == 1, names
data = bytes(G.__bytes(names[0]).values())
z = zipfile.ZipFile(io.BytesIO(data))
assert not any(n.startswith('OEBPS/images/') for n in z.namelist()), z.namelist()
assert 'OEBPS/cover.xhtml' not in z.namelist() and 'OEBPS/cover.jpg' not in z.namelist()
for n in z.namelist():
    if n.endswith('.xhtml'):
        body = z.read(n).decode()
        assert '<img' not in body and 'webp' not in body, (n, body)
assert 'no cover' not in T.get_done(), T.get_done()  # succinct copy
print("webp omission OK:", T.get_done().splitlines()[3])

# --- single readable part: singular copy ("1 part", "part 1 of 18")
agg1 = lua.eval("""{series={id='SER-2',title='Villainess',type='NOVEL'},
 volumes={{volume={id='VOL-9',title='Villainess: Volume 1',totalParts=18,
    publishing='2026-04-20T00:00:00Z',owned=false},
  parts={{id='PRT-1',title='Villainess: Volume 1 Part 1',launch='2025-11-01T00:00:00Z',preview=true}}}}}""")
T.set_series('Villainess', 'SER-2', agg1.series)
rows1 = T.build_series_rows(agg1, 'SER-2')
lua.execute("FILES = {}")
set_binary_resp('https://cdn.j-novel.club/pub/img/800/jpg/abc/cover1.jpg', JPEG_LUA)
T.start_epub(rows1[1])
st = T.get_done()
assert 'Volume 1 saved to Downloads' in st and 'Part 1 of 18' in st, st
assert '1 parts' not in st and 'Parts 1-1' not in st, st
print("singular copy OK")

def mock_gg():
    rec = {'rects': [], 'texts': [], 'shapes': [], 'rect_opts': [],
           'text_lh': []}
    gg = lua.table()
    gg.clear = lambda self, c: None
    gg.line = lambda self, x1, y1, x2, y2, opts=None: rec['shapes'].append(('line', x1, y1, x2, y2, opts))
    gg.circle = lambda self, x, y, r, opts=None: rec['shapes'].append(('circle', x, y, r, opts))
    gg.polygon = lambda self, pts, opts=None: rec['shapes'].append(('polygon', list(pts.values()) if hasattr(pts, 'values') else pts, opts))
    def rect(self, x, y, w, h, opts=None):
        rec['rects'].append((x, y, w, h)); rec['rect_opts'].append(opts)
    def text(self, x, y, t, opts=None):
        rec['texts'].append((x, y, t))
        rec['text_lh'].append(
            opts.font.line_height if opts is not None
            and getattr(opts, 'font', None) is not None else None)
    gg.rect, gg.text = rect, text
    return gg, rec

# --- button slots: equal slots across the full width, no boxes around
# icons, light outline only around text buttons
label_sets = [
    ['Log in'],
    ['Follows', 'Recent', 'Browse', 'Search', 'Settings'],
    ['Back', 'Preview', 'Following'],
    ['Back', 'About', 'Following'],
    ['Back', 'Volumes'],
]
for labels in label_sets:
    T.set_buttons(lua.table_from(labels))
    gg, rec = mock_gg()
    T.draw_buttons(gg)
    btns = list(T.get_buttons().values())
    slots = [(b.x, b.w) for b in btns]
    assert len(slots) == len(labels), (labels, slots)
    # equal slots, evenly spaced, covering the full width
    widths = [w for (x, w) in slots]
    assert max(widths) - min(widths) <= 1, (labels, slots)
    assert slots[0][0] == 0 and slots[-1][0] + slots[-1][1] == 480, slots
    for a, b in zip(slots, slots[1:]):
        assert a[0] + a[1] == b[0], (labels, slots)  # adjacent, no gaps
    # text buttons: one light outline each, inset in its slot
    assert len(rec['rects']) == len(labels), (labels, rec['rects'])
    for (x, y, w, h) in rec['rects']:
        assert 0 <= x and x + w <= 480 and w > 0, (labels, rec['rects'])
    for (x, y, t) in rec['texts']:
        assert x + len(t) * 9 <= 480, (labels, x, t)
print("button slots OK")

# --- v0.4.3: status is a popup overlay; content fills the freed
# bottom space instead of shrinking for a status band
T.set_series('Test Series', 'SER-1', agg.series)
rows = T.build_series_rows(agg, 'SER-1')
long_status = ('Saved Downloads/The Villainess Speaks Not - Volume 1.epub '
               '(1 part; part 1 of 18; the rest are not out yet or expired; '
               '2 images could not be downloaded and were omitted).')
parts_lua = ','.join(
    "{id='PRT-%d',title='Test Series: Volume 1 Part %d',"
    "launch='2025-11-01T00:00:00Z',preview=true}" % (i, i)
    for i in range(1, 19))
agg_many = lua.eval(
    "{series={id='SER-1',title='Test Series',type='NOVEL'},"
    "volumes={{volume={id='VOL-1',title='Test Series Volume 1',totalParts=18,"
    "publishing='2026-06-20T00:00:00Z'},parts={%s}}}}" % parts_lua)
rows_many = T.build_series_rows(agg_many, 'SER-1')
rows_many[1].desc_tried = True  # no desc: reserve collapsed (v0.4.7)
T.set_state(lua.table(screen='volume', status=long_status,
                      current_vol=rows_many[1], volume_page=1))
gg, rec = mock_gg()
G.on_draw(None, gg)
status_ys = [y for (x, y, t) in rec['texts'] if t.startswith('Saved Downloads')]
row_ys = [y for (x, y, t) in rec['texts'] if t.startswith('Part ')]
assert status_ys and row_ys, rec['texts']
assert len(row_ys) == 7, row_ys  # rows fill to 8px above pagination
P = T.popup_layout()
assert P is not None and P.y == (800 - P.h) // 2, (P.y, P.h)  # centered
# popup box: white fill + border, drawn over the last rows
fills = [r for r, o in zip(rec['rects'], rec['rect_opts'])
         if o is not None and getattr(o, 'fill', None)
         and getattr(o, 'color', None) == 0]
assert (P.x, P.y, P.w, P.h) in fills, fills
assert (P.x, P.y, P.w, P.h) in rec['rects'], rec['rects']
assert min(status_ys) > P.y and max(status_ys) < P.y + P.h
# x close target is fat and clears the popup
assert P.close.w >= 48 and P.close.h >= 48
T.tap(P.close.x + 10, P.close.y + 10)
assert T.get_status() is None and T.popup_layout() is None
print("popup overlay + content fill OK: rows", len(row_ys),
      "popup y", P.y)

# --- preview text extraction: paragraphs, headings, entities, image marker
paras = list(T.xhtml_to_paragraphs(part1).values())
assert paras[0] == 'Part 1', paras
assert paras[1] == 'It was \u201cdark\u201d & stormy night\u2014really &bogus; ok.', paras
assert '[image]' not in paras, paras
assert paras[-1] == 'Line\nbreak \u2605 star', paras
assert not any('evil' in p for p in paras), paras
print("preview extraction OK:", paras)

# --- preview pagination: capped at 5 pages, short part is not capped
long_paras = lua.table_from(
    [' '.join(['word%d' % i] * 30) for i in range(60)])
pages, capped = T.preview_paginate(long_paras)
assert len(list(pages.values())) == 5 and capped is True
for pg in pages.values():
    assert 12 <= len(list(pg.values())) <= 20  # fills the page height
pages, capped = T.preview_paginate(lua.table_from(['Just one short line.']))
assert len(list(pages.values())) == 1 and capped is False
print("preview pagination cap OK")

def button_labels():
    T.build_buttons()
    return [b[1] for b in T.get_buttons().values()]

def press(label):
    if label == 'Back' and (T.is_sub() or T.get_screen() == 'done'):
        T.tap(40, 40)  # header back arrow, top-left of the title
        return
    T.build_buttons()
    for b in T.get_buttons().values():
        if b[1] == label:
            b[2]()
            return
    raise AssertionError('no button %r in %r' % (label, button_labels()))

def button_icons():
    T.build_buttons()
    return [b[3] for b in T.get_buttons().values()]

def press_icon(icon):
    T.build_buttons()
    for b in T.get_buttons().values():
        if b[3] == icon:
            b[2]()
            return
    raise AssertionError('no icon button %r in %r' % (icon, button_icons()))

def tap_row(i=1, x=100):
    y, h = T.row_y(i)
    T.tap(x, y + h // 2)

# --- tapping a volume opens its parts; tapping a part row body (or its
# eye icon) opens the preview directly -- no part menu screen
R['https://labs.j-novel.club/embed/v2/PRT-1/data.xhtml'] = resp(part1)
T.set_series('Test Series', 'SER-1', agg.series)
rows = T.build_series_rows(agg, 'SER-1')
T.set_state(lua.table(screen='series', status='', series_rows=rows, series_page=1))
tap_row(1)  # the volume row
assert T.get_screen() == 'volume', T.get_screen()
# part rows carry eye + download icons at the right, centered in the row
gg, rec = mock_gg()
G.on_draw(None, gg)
y1, h1 = T.row_y(1)
cy1 = y1 + h1 // 2
eye_x, dl_x = T.part_icon_x('eye'), T.part_icon_x('download')
eye_lines = [sh for sh in rec['shapes'] if sh[0] == 'line'
             and abs((sh[1] + sh[3]) / 2 - eye_x) <= 16
             and abs(sh[2] - cy1) <= 12 and abs(sh[4] - cy1) <= 12]
assert len(eye_lines) >= 8, (eye_lines, cy1)  # curved almond outline
pupil = [sh for sh in rec['shapes'] if sh[0] == 'circle'
         and sh[1] == eye_x and sh[2] == cy1]
assert pupil and pupil[0][3] == 5, rec['shapes']  # ring pupil
assert getattr(pupil[0][4], 'fill', None) is not True  # not filled/dark
dl_lines = [sh[1:5] for sh in rec['shapes'] if sh[0] == 'line']
assert (dl_x, cy1 - 14, dl_x, cy1 + 5) in dl_lines, dl_lines  # arrow shaft
assert all(sh[5].line_width == 4 for sh in eye_lines), eye_lines
tap_row(1)  # Part 1 row body -> preview
assert T.get_screen() == 'preview', (T.get_screen(), T.get_status())
assert button_labels() == [], button_labels()  # back is in header
assert button_icons() == [], button_icons()
assert T.header_action() == 'download'  # top-right, not in the bar
menu_part, menu_vol, menu_back = T.get_menu()
assert menu_part.part_id == 'PRT-1' and menu_vol.volume_id == 'VOL-1' and menu_back == 'volume'
print("part row tap -> preview directly OK")
# preview Back returns to the volume, then Back to the series list
press('Back')
assert T.get_screen() == 'volume', T.get_screen()
press('Back')
assert T.get_screen() == 'series', T.get_screen()
# eye icon tap also opens the preview
T.set_state(lua.table(screen='volume', status='', current_vol=rows[1], volume_page=1))
tap_row(1, x=eye_x)
assert T.get_screen() == 'preview', T.get_screen()
press('Back')
assert T.get_screen() == 'volume', T.get_screen()
print("eye icon -> preview, back -> volume OK")

# --- Preview fetches the part and shows at most 3 pages
long_html = ('<html><body><h1>Part 1</h1>'
             + ''.join('<p>%s</p>' % (' '.join(['lorem'] * 40))
                       for _ in range(60))
             + '</body></html>')
R['https://labs.j-novel.club/embed/v2/PRT-1/data.xhtml'] = resp(long_html)
T.set_state(lua.table(screen='series', status='', series_rows=rows, series_page=1))
tap_row(1); tap_row(1)  # volume, then part row -> preview directly
assert T.get_screen() == 'preview', (T.get_screen(), T.get_status())
pages, page, capped = T.get_preview()
assert len(list(pages.values())) == 5 and page == 1 and capped is True
gg, rec = mock_gg()
G.on_draw(None, gg)
texts = [t for (x, y, t) in rec['texts']]
assert 'Part 1 preview' in texts and 'Test Series' in texts \
    and 'Volume 1' in texts, texts  # series line 1, volume line 2
assert not any('End of preview' in t for t in texts), texts
# page turns: Next button, tap right half, swipe step; clamped at the end
T.page_step(1)  # swipe / side button, no Next button
assert T.get_preview()[1] == 2
T.tap(400, 400); T.tap(400, 400); T.tap(400, 400)
assert T.get_preview()[1] == 5
T.tap(400, 400)
assert T.get_preview()[1] == 5  # clamped
gg, rec = mock_gg()
G.on_draw(None, gg)
texts = [t for (x, y, t) in rec['texts']]
assert 'Test Series' in texts and 'Volume 1' in texts and '5/5' in texts, texts
assert 'End of preview.' in ' '.join(texts), texts
assert 'Download to' not in ' '.join(texts), texts
# preview text fills the page but never runs under the end card
# (card top = BTN_Y-72 = 644) or the bottom row
text_ys = [y for (x, y, t) in rec['texts']
           if t.startswith('lorem') or t == 'Part 1']
assert text_ys and max(text_ys) + 28 <= 716 - 72, text_ys
assert max(text_ys) > 450, text_ys  # actually fills the page
print("preview pages + end card OK")

# --- end-of-preview download icon routes into the volume download flow
lua.execute("FILES = {}")
R['https://labs.j-novel.club/embed/v2/PRT-1/data.xhtml'] = resp(part1)
R['https://labs.j-novel.club/embed/v2/PRT-2/data.xhtml'] = resp(part2)
set_binary_resp('https://cdn.j-novel.club/pub/img/800/jpg/abc/cover1.jpg', JPEG_LUA)
set_binary_resp('https://cdn.j-novel.club/pub/img/800/jpg/vol/cover.jpg', JPEG_LUA)
T.tap(436, 43)  # header download icon, top-right
assert T.get_screen() == 'done', (T.get_screen(), T.get_status())
assert list(G.FILES.keys()) == ['Test Series - Volume 1.epub'], list(G.FILES.keys())
print("end-of-preview header download icon OK")

# --- preview fetch failure: back on the volume with the error shown
R['https://labs.j-novel.club/embed/v2/PRT-1/data.xhtml'] = resp('nope', status=403)
T.set_state(lua.table(screen='series', status='', series_rows=rows, series_page=1))
tap_row(1); tap_row(1)
assert T.get_screen() == 'volume', T.get_screen()
assert 'HTTP 403' in T.get_status() and 'Log in again' in T.get_status(), T.get_status()
print("preview error handling OK:", T.get_status())

# --- expired/unreleased parts: row/eye tap shows why, download icon
# still downloads the volume (here: nothing readable, clear status)
agg_exp = lua.eval("""{series={id='SER-3',title='Old Series',type='NOVEL'},
 volumes={{volume={id='VOL-7',title='Old Series: Volume 1',totalParts=2,
    publishing='2025-06-20T00:00:00Z',owned=false},
  parts={{id='PRT-OLD',title='Old Series: Volume 1 Part 1',launch='2025-05-01T00:00:00Z',preview=false},
         {id='PRT-NEW',title='Old Series: Volume 1 Part 2',launch='2999-01-01T00:00:00Z',preview=false}}}}}""")
T.set_series('Old Series', 'SER-3', agg_exp.series)
rows_exp = T.build_series_rows(agg_exp, 'SER-3')
exp_parts = list(rows_exp[1].parts_rows.values())
assert exp_parts[0].locked is True and 'expired' in exp_parts[0].note
assert exp_parts[1].locked is True and 'releases' in exp_parts[1].note
T.set_state(lua.table(screen='series', status='', series_rows=rows_exp, series_page=1))
tap_row(1)  # volume
assert T.get_screen() == 'volume'
tap_row(1)  # expired Part 1 row body
assert T.get_screen() == 'volume', T.get_screen()  # stays, reason shown
assert 'Preview unavailable' in T.get_status() and 'expired' in T.get_status(), T.get_status()
tap_row(1, x=T.part_icon_x('eye'))  # eye icon: same
assert T.get_screen() == 'volume'
assert 'Preview unavailable' in T.get_status(), T.get_status()
tap_row(2)  # unreleased Part 2
assert T.get_screen() == 'volume'
assert 'Preview unavailable' in T.get_status() and 'releases' in T.get_status(), T.get_status()
# download icon on a locked part still attempts the volume download
tap_row(1, x=T.part_icon_x('download'))
assert 'No readable parts' in T.get_status(), T.get_status()
# locked eye is slashed (diagonal line through the eye column)
gg, rec = mock_gg(); G.on_draw(None, gg)
y1, h1 = T.row_y(1); cy1 = y1 + h1 // 2
slash = [sh for sh in rec['shapes'] if sh[0] == 'line'
         and sh[1] == T.part_icon_x('eye') - 14 and sh[2] == cy1 + 12]
assert slash, rec['shapes']
print("expired/unreleased: reason shown, download icon live OK")

# --- v0.3.0: no tap instructions anywhere in UI strings
for bad in ('tap a series', 'tap a part', 'tap to load', 'tap to download',
            'Preview reads the first'):
    assert bad not in src, bad
print("no tap instructions OK")

# --- v0.3.2 icons: consistent unboxed set on every main screen,
# evenly spaced, current section dotted, no Refresh icon
MAIN_LABELS = ['Follows', 'Recent', 'Browse', 'Search', 'Settings']
for scr, mode in (('home', 'follows'), ('home', 'recent'),
                  ('search', 'follows'), ('browse', 'follows')):
    T.set_state(lua.table(screen=scr, status='', home_mode=mode,
                          home_items=lua.table_from(
                              [lua.table(id='S%d' % i, title='T%d' % i, sub='')
                               for i in range(30)]),
                          home_page=2))
    labels = button_labels()
    assert labels == MAIN_LABELS, (scr, mode, labels)
    icons = [b[3] for b in T.get_buttons().values()]
    assert icons == ['follows', 'recent', 'browse', 'search', 'settings'], icons
    actives = [bool(b[4]) for b in T.get_buttons().values()]
    assert sum(actives) == 1, (scr, mode, actives)
# settings keeps the same set; Log out is above the bar, not in it
T.set_state(lua.table(screen='settings', status='', token='tok'))
assert button_labels() == MAIN_LABELS, button_labels()
T.set_state(lua.table(screen='home', status='', home_mode='follows',
                      home_page=2))
gg, rec = mock_gg()
G.on_draw(None, gg)
btns = list(T.get_buttons().values())
slots = [(b.x, b.w) for b in btns]
assert slots == [(0, 96), (96, 96), (192, 96), (288, 96), (384, 96)], slots
# no box rects around icons in the bottom bar (only small icon parts)
bar_rects = [r for r in rec['rects'] if r[1] >= 716 and (r[2] > 40 or r[3] > 40)]
assert bar_rects == [], bar_rects
assert len(rec['shapes']) > 20, rec['shapes']  # icons actually drawn
btn_texts = [t for (x, y, t) in rec['texts'] if 716 <= y < 792]
assert btn_texts == [], btn_texts  # icon buttons draw no text label
# active dot: a small filled circle under the Follows icon (slot center 48)
dots = [sh for sh in rec['shapes'] if sh[0] == 'circle' and sh[3] == 4
        and sh[2] > 716]
assert len(dots) == 1 and dots[0][1] == 48, dots
print("consistent unboxed icon bar OK:", slots)

# every icon draws without error, in bounds, with no surrounding box;
# the gear is a toothed polygon with a center hole, not a sun
for icon in ('follows', 'recent', 'browse', 'search', 'settings',
             'back', 'download', 'star_filled', 'star_outline',
             'eye', 'check'):
    gg, rec = mock_gg()
    T.draw_icon(gg, icon, 240, 740)
    assert rec['shapes'] or rec['rects'], icon
    for sh in rec['shapes']:
        if sh[0] == 'line':
            xs, ys = [sh[1], sh[3]], [sh[2], sh[4]]
        elif sh[0] == 'circle':
            xs = [sh[1] - sh[3], sh[1] + sh[3]]
            ys = [sh[2] - sh[3], sh[2] + sh[3]]
        else:  # polygon
            xs, ys = sh[1][0::2], sh[1][1::2]
        assert min(xs) >= 210 and max(xs) <= 270, (icon, sh)
        assert min(ys) >= 710 and max(ys) <= 770, (icon, sh)
    for (x, y, w, h) in rec['rects']:  # icon parts, never a full box
        assert w <= 16 and h <= 32, (icon, x, y, w, h)
gg, rec = mock_gg()
T.draw_icon(gg, 'settings', 240, 740)
polys = [sh for sh in rec['shapes'] if sh[0] == 'polygon']
assert len(polys) == 1 and len(polys[0][1]) == 64, polys  # 8 teeth x 4 pts
radii = [((polys[0][1][i] - 240) ** 2 + (polys[0][1][i + 1] - 740) ** 2) ** 0.5
         for i in range(0, 64, 2)]
assert max(radii) > 14 and min(radii) < 13, radii  # teeth vs valleys
assert any(sh[0] == 'circle' and sh[3] == 5 for sh in rec['shapes']), rec['shapes']
assert not any(sh[0] == 'line' for sh in rec['shapes']), rec['shapes']  # no sun spokes
print("all icons draw OK, gear has teeth")
# Desktop-weight strokes: every stroked icon primitive is line_width 4
for icon in ('follows', 'recent', 'browse', 'search', 'settings',
             'back', 'download', 'star_outline'):
    gg, rec = mock_gg()
    T.draw_icon(gg, icon, 240, 740)
    widths = [sh[5].line_width for sh in rec['shapes']
              if sh[0] == 'line' and sh[5] is not None]
    widths += [sh[4].line_width for sh in rec['shapes']
               if sh[0] == 'circle' and sh[4] is not None
               and getattr(sh[4], 'line_width', None) is not None]
    widths += [sh[2].line_width for sh in rec['shapes']
               if sh[0] == 'polygon' and sh[2] is not None
               and getattr(sh[2], 'line_width', None) is not None]
    widths += [o.line_width for o in rec['rect_opts'] if o is not None]
    assert widths and all(w == 4 for w in widths), (icon, widths)
# filled star is filled, outline star is stroked only
gg, rec = mock_gg(); T.draw_icon(gg, 'star_filled', 240, 740)
poly = [sh for sh in rec['shapes'] if sh[0] == 'polygon']
assert len(poly) == 1 and len(poly[0][1]) == 20 and poly[0][2].fill is True, poly
gg, rec = mock_gg(); T.draw_icon(gg, 'star_outline', 240, 740)
poly = [sh for sh in rec['shapes'] if sh[0] == 'polygon']
assert len(poly) == 1 and getattr(poly[0][2], 'fill', None) is not True, poly
print("thicker icon strokes + star states OK")

# download icon: down arrow (shaft + head) into an open tray, no box/label
gg, rec = mock_gg()
T.draw_icon(gg, 'download', 240, 740)
lines = [sh[1:5] for sh in rec['shapes'] if sh[0] == 'line']
assert (240, 724, 240, 747) in lines, lines        # arrow shaft
assert (240, 747, 231, 738) in lines, lines        # arrow head left
assert (240, 747, 249, 738) in lines, lines        # arrow head right
assert (224, 743, 224, 756) in lines, lines        # tray left wall
assert (224, 756, 256, 756) in lines, lines        # tray baseline
assert (256, 756, 256, 743) in lines, lines        # tray right wall
assert rec['rects'] == [] and rec['texts'] == [], rec
# volume screen: download icon in the header, back-only bottom row
T.set_state(lua.table(screen='volume', status='', current_vol=rows[1],
                      volume_page=1))
assert button_icons() == []  # back in header, button_icons()
assert T.header_action() == 'download'
assert 'Download' not in button_labels(), button_labels()
print("download icon OK")

# --- descriptions: present (block + full page), absent (nothing), long
assert T.desc_of(lua.table(description='<p>Hello <b>world</b> &amp; friends</p>')) == 'Hello world & friends'
assert T.desc_of(lua.table(title='x')) is None
assert T.desc_of(lua.table(synopsis='  ')) is None
long_desc = ' '.join(['lorem ipsum dolor sit amet'] * 80)
meta = lua.table(id='SER-1', title='Test Series', type='NOVEL',
                 description=long_desc, following=True)
T.set_series('Test Series', 'SER-1', meta)
T.set_state(lua.table(screen='series', status='', series_rows=rows, series_page=1,
                      series_following=True))
assert T.current_desc() == long_desc
assert T.list_top() > 74, T.list_top()  # block reserves space
gg, rec = mock_gg()
G.on_draw(None, gg)
texts = [t for (x, y, t) in rec['texts']]
assert any(t.startswith('lorem ipsum') for t in texts), texts[:5]
assert 'following' not in texts, texts  # no subtitle; header star instead
assert button_labels() == [], button_labels()  # back is in header
assert button_icons() == [], button_icons()
assert T.header_action() == 'star_filled'
# tapping the description block opens the full description, paginated
T.tap(100, 140)
assert T.get_screen() == 'desc', T.get_screen()
dpages, dpage, dback = T.get_desc()
assert len(list(dpages.values())) > 1 and dback == 'series'
T.page_step(1)
assert T.get_desc()[1] == 2
press('Back')
assert T.get_screen() == 'series'
# absent description: no block, no About button
T.set_series('Test Series', 'SER-1', agg.series)
T.set_state(lua.table(screen='series', status='', series_rows=rows, series_page=1,
                      series_following=False))
# series_desc may linger from earlier opens; clear via fresh open state
lua.execute("__TEST.set_series('Test Series','SER-1', nil)")
assert T.current_desc() is None
assert T.list_top() == 74, T.list_top()  # 1-line header, no 2nd line reserved
assert 'About' not in button_labels(), button_labels()
assert button_labels() == [], button_labels()  # back is in header
assert button_icons() == [], button_icons()
assert T.header_action() == 'star_outline'
print("descriptions OK")

# part description shows at the top of the preview's first page
prow = list(rows[1].parts_rows.values())[0]
prow.desc = 'A part-level synopsis.'
R['https://labs.j-novel.club/embed/v2/PRT-1/data.xhtml'] = resp(part1)
T.set_series('Test Series', 'SER-1', agg.series)
T.set_state(lua.table(screen='series', status='', series_rows=rows, series_page=1))
tap_row(1); tap_row(1)
assert T.get_screen() == 'preview', (T.get_screen(), T.get_status())
gg, rec = mock_gg()
G.on_draw(None, gg)
assert 'A part-level synopsis.' in ' '.join(t for (x, y, t) in rec['texts'])
prow.desc = None
print("part description on preview OK")

# --- recent: ONE day at a time, day stepper, sub-line is just the
# volume/part (the selected day makes the date redundant)
import datetime
from urllib.parse import quote
def ev_day_url(day):  # day = date string of the selected day
    frm = day + 'T00:00:00.000Z'
    nxt = (datetime.date.fromisoformat(day)
           + datetime.timedelta(days=1)).isoformat() + 'T00:00:00.000Z'
    return ('https://labs.j-novel.club/app/v2/events?limit=100&start_date='
            + quote(frm, safe='') + '&end_date=' + quote(nxt, safe='')
            + '&format=json')
def ev_json(evs):
    return json.dumps({'events': evs, 'pagination': {'lastPage': True}})
R[ev_day_url('2025-12-20')] = resp(ev_json([
    {'details': 'Prepub Publishing', 'launch': '2025-12-20T15:00:00Z',
     'serie': {'id': 'SER-A', 'title': 'Alpha', 'type': 'NOVEL'},
     'part': {'id': 'PRT-A9', 'title': 'Alpha: Volume 2 Part 9'}},
    {'details': 'Prepub Publishing', 'launch': '2025-12-19T15:00:00Z',
     'name': 'Stale: Volume 1 Part 1',
     'serie': {'id': 'SER-S', 'title': 'Stale', 'type': 'NOVEL'}},
]))
R[ev_day_url('2025-12-19')] = resp(ev_json([
    {'details': 'Prepub Publishing', 'launch': '2025-12-19T15:00:00Z',
     'name': 'Beta: Volume 3 Part 5',
     'serie': {'id': 'SER-B', 'title': 'Beta', 'type': 'NOVEL'}},
    {'details': 'Manga Publishing', 'launch': '2025-12-19T15:00:00Z',
     'serie': {'id': 'SER-M', 'title': 'Manga', 'type': 'MANGA'}},
]))
R[ev_day_url('2025-12-18')] = resp(ev_json([]))
T.set_state(lua.table(followed_state='known', followed_keys=lua.table(),
                      screen='home', status=''))
T.load_recent(0)  # Sat Dec 20 (mock clock), today
items, mode = T.get_home()
items = list(items.values())
assert mode == 'recent' and len(items) == 1, [i.title for i in items]
assert items[0].title == 'Alpha' and items[0].sub == 'Volume 2 Part 9', items[0].sub
assert T.recent_day_label(0) == 'Sat Dec 20', T.recent_day_label(0)
assert T.recent_day_label(-1) == 'Fri Dec 19'
gg, rec = mock_gg(); G.on_draw(None, gg)
assert 'Sat Dec 20' in [t for (x, y, t) in rec['texts']], rec['texts'][:4]
strip_y = T.header_bottom() + 23
T.tap(60, strip_y)  # step back a day
items = list(T.get_home()[0].values())
assert T.get_recent_offset() == -1
assert [i.title for i in items] == ['Beta'], [i.title for i in items]
assert items[0].sub == 'Volume 3 Part 5', items[0].sub
gg, rec = mock_gg(); G.on_draw(None, gg)
assert 'Fri Dec 19' in [t for (x, y, t) in rec['texts']]
T.tap(420, strip_y)  # step forward again
assert T.get_recent_offset() == 0
assert [i.title for i in T.get_home()[0].values()] == ['Alpha']
T.tap(420, strip_y)  # forward stops at today
assert T.get_recent_offset() == 0
T.tap(60, strip_y); T.tap(60, strip_y)  # Thu Dec 18: empty day
assert T.get_recent_offset() == -2
assert list(T.get_home()[0].values()) == []
assert 'No prepub releases on Thu Dec 18' in T.get_status(), T.get_status()
T.tap(240, strip_y)  # middle: default day (yesterday UTC at 00:00 UTC)
assert T.get_recent_offset() == -1, T.get_recent_offset()
print("recent single-day + stepper OK")

# --- browse: chunked POST paging into one window, server order
def series_json(titles, last):
    return json.dumps({'series': [{'id': 'SER-' + t, 'title': t, 'type': 'NOVEL'}
                                  for t in titles],
                       'pagination': {'lastPage': last, 'limit': 50}})
R['https://labs.j-novel.club/app/v2/series?limit=50&skip=0&format=json'] = \
    resp(series_json(['Zeta', 'Alpha', 'Mid'], False))
R['https://labs.j-novel.club/app/v2/series?limit=50&skip=50&format=json'] = \
    resp(series_json(['Omega'], True))
T.open_browse()
bitems, bpage, bdone = T.get_browse()
bitems = list(bitems.values())
# first open fetches until the window fills or lastPage: both
# chunks land, in server (sort=AZ) order -- no local resort
assert [i.title for i in bitems] == ['Zeta', 'Alpha', 'Mid', 'Omega'], \
    [i.title for i in bitems]
assert bdone is True
assert T.get_screen() == 'browse'
print("browse OK:", [i.title for i in bitems])

# --- search: server-side SeriesQuery POST
R['https://labs.j-novel.club/app/v2/series?limit=100&skip=0&format=json'] = \
    resp(series_json(['Apothecary Diaries'], True))
T.do_search('apothecary')
assert T.get_screen() == 'search', (T.get_screen(), T.get_status())
# search term shown in the header subtitle
htitle, hsub = T.current_header()
assert hsub == '"apothecary" · 1 series', hsub
gg, rec = mock_gg(); G.on_draw(None, gg)
assert '"apothecary" · 1 series' in [t for (x, y, t) in rec['texts']]
print("server search + term in header OK")

# --- follow toggle: PUT/DELETE /me/follow/{id}, state only on success
T.set_series('Test Series', 'SER-1', agg.series)
T.set_state(lua.table(screen='series', status='', series_following=False))
follow_url = 'https://labs.j-novel.club/app/v2/me/follow/SER-1'
R[follow_url] = resp('{}')
T.toggle_follow()
assert T.get_following() == (True, True), T.get_following()
assert 'Following' in T.get_status(), T.get_status()
T.toggle_follow()  # DELETE, same mock URL
assert T.get_following()[0] is False
# 409 = already following on the server: sync, don't error
R[follow_url] = resp('conflict', status=409)
T.toggle_follow()
assert T.get_following()[0] is True, T.get_following()
# hard failure: state unchanged, error surfaced
R[follow_url] = resp('boom', status=500)
T.toggle_follow()
assert T.get_following()[0] is True
assert 'Unfollow failed' in T.get_status() and '500' in T.get_status(), T.get_status()
print("follow toggle OK")



# --- page indicator: "2/5" + left/right chevrons, no Prev/Next buttons
assert "add('Prev'" not in src and "add('Next'" not in src
T.set_state(lua.table(screen='home', status='', home_mode='follows',
                      home_items=lua.table_from([lua.table(id='S%d' % i, title='T%d' % i, sub='sub')
                                                 for i in range(30)]),
                      home_page=2))
gg, rec = mock_gg()
G.on_draw(None, gg)
texts = [t for (x, y, t) in rec['texts']]
assert '2/5' in texts, texts  # 30 items, 7 per page -> 5 pages
ind = [(x, y, t) for (x, y, t) in rec['texts'] if t == '2/5']
# pagination strip (686-716) sits ABOVE the nav bar (716-792)
assert ind and 674 <= ind[0][1] < 716, ind
nav_shapes = [sh for sh in rec['shapes'] if sh[0] == 'line' and sh[2] >= 716]
assert nav_shapes, rec['shapes']  # nav icons below the indicator
chev = [sh for sh in rec['shapes'] if sh[0] == 'line' and 674 < sh[2] < 716]
assert len(chev) == 12, chev  # single+double chevrons both sides
# chevrons point left/right (horizontal), never up/down
for sh in chev:
    assert abs(sh[3] - sh[1]) <= 10 and abs(sh[4] - sh[2]) == 9, sh
# side-button / swipe paging on a list screen
T.page_step(1)
gg, rec = mock_gg(); G.on_draw(None, gg)
assert '3/5' in [t for (x, y, t) in rec['texts']]
T.page_step(-1); T.page_step(-1); T.page_step(-1)
gg, rec = mock_gg(); G.on_draw(None, gg)
assert '1/5' in [t for (x, y, t) in rec['texts']]  # clamped at first page
print("page indicator + swipe paging OK")

# --- v0.3.1: star markers on followed series in Recent/Browse/Search
def star_count(rec):
    return len([sh for sh in rec['shapes']
                if sh[0] == 'polygon' and len(sh[1]) == 20])  # stars, not the gear

T.set_state(lua.table(followed_state='known',
                      followed_keys=lua.table_from({'SER-A': True, 'gamma': True})))
star_rows = lua.table_from([
    lua.table(id='SER-A', title='Alpha ' + 'word ' * 20, sub='sub one'),
    lua.table(id='SER-X', slug='gamma', title='Gamma', sub=''),
    lua.table(id='SER-B', title='Beta', sub='', following=False),
    lua.table(id='SER-C', title='Delta', sub='', following=True),
])
# browse: id match + slug match + object's own following flag = 3 stars
T.set_state(lua.table(screen='browse', status='', browse_items=star_rows,
                      browse_page=1))
gg, rec = mock_gg(); G.on_draw(None, gg)
assert star_count(rec) == 3, rec['shapes']
# starred title text stays clear of the star column (star cx=440;
# medium mock font is 11px/char, text starts x=24, width capped at 392)
for (x, y, t) in rec['texts']:
    if t.startswith('Alpha') or t.startswith('word'):
        assert x + len(t) * 11 <= 380, (x, t)
# star polygon is filled and in-bounds
for sh in rec['shapes']:
    if sh[0] == 'polygon' and len(sh[1]) == 20:
        pts = sh[1]
        assert all(0 <= v <= 800 for v in pts), sh
        assert max(pts[0::2]) <= 420 and min(pts[0::2]) >= 380, sh  # star left of rail
print("browse stars OK")
# recent: same rows starred; followed list starred too
T.set_state(lua.table(screen='home', status='', home_mode='recent',
                      home_items=star_rows, home_page=1))
gg, rec = mock_gg(); G.on_draw(None, gg)
assert star_count(rec) == 3, rec['shapes']
T.set_state(lua.table(screen='home', status='', home_mode='follows',
                      home_items=star_rows, home_page=1))
gg, rec = mock_gg(); G.on_draw(None, gg)
assert star_count(rec) == 3, rec['shapes']
# search results starred too
T.set_state(lua.table(screen='search', status='', search_items=star_rows,
                      search_page=1))
gg, rec = mock_gg(); G.on_draw(None, gg)
assert star_count(rec) == 3, rec['shapes']
print("recent/search/followed stars OK")

# marker updates after follow/unfollow toggle, no refetch needed
T.set_state(lua.table(followed_state='known', followed_keys=lua.table(),
                      screen='browse', status='', browse_page=1,
                      browse_items=lua.table_from([
                          lua.table(id='SER-1', title='Test Series', sub='',
                                    following=False)]),
                      search_items=lua.table_from([
                          lua.table(id='SER-1', title='Test Series', sub='',
                                    following=False)])))
T.set_series('Test Series', 'SER-1', agg.series)
T.set_state(lua.table(series_following=False))
R[follow_url] = resp('{}')
T.toggle_follow()
assert T.get_following()[0] is True
gg, rec = mock_gg(); G.on_draw(None, gg)
assert star_count(rec) == 1, rec['shapes']  # browse row now starred
T.toggle_follow()
assert T.get_following()[0] is False
gg, rec = mock_gg(); G.on_draw(None, gg)
assert star_count(rec) == 0, rec['shapes']  # and unstarred again
print("star toggle sync OK")

# browse opened before follows are known: follows fetch first, then
# browse chunks, and the followed row arrives starred
T.set_state(lua.table(followed_state='unknown', followed_keys=lua.table(),
                      browse_items=lua.table(), browse_page=1, browse_skip=0,
                      browse_done=False, browse_seen=lua.table()))
R['https://labs.j-novel.club/app/v2/series?limit=50&skip=0&format=json'] = \
    resp(series_json(['Star One', 'Plain One'], True))
# series_json ids are SER-<title>; make the followed id match browse's
R['https://labs.j-novel.club/app/v2/series?limit=100&skip=0&format=json'] = \
    resp(json.dumps({'series': [{'id': 'SER-Star One', 'slug': 'star-one',
                                  'title': 'Star One', 'type': 'NOVEL'}],
                     'pagination': {'lastPage': True}}))
T.open_browse()
bitems, bpage, bdone = T.get_browse()
bitems = list(bitems.values())
assert [i.title for i in bitems] == ['Star One', 'Plain One'], \
    [i.title for i in bitems]  # server order
assert [bool(i.following) for i in bitems] == [True, False], \
    [(i.title, i.following) for i in bitems]
gg, rec = mock_gg(); G.on_draw(None, gg)
assert star_count(rec) == 1, rec['shapes']
print("browse-before-follows stars OK")


# --- v0.3.2: Recent salvage-parses a truncated events reply
full = json.dumps({'events': [
    {'legacyId': '', 'name': 'Heir to a Monstermancer: Volume 3 Part 7',
     'details': 'Prepub Publishing', 'launch': '2025-12-19T00:00:00Z',
     'serie': {'id': 'SER-H', 'title': 'Heir to a Monstermancer',
               'type': 'NOVEL', 'description': 'braces } and "quotes" \\ here'}},
    {'legacyId': '', 'name': 'Beta: Volume 3 Part 6',
     'details': 'Prepub Publishing', 'launch': '2025-12-18T00:00:00Z',
     'serie': {'id': 'SER-B', 'title': 'Beta', 'type': 'NOVEL'}},
    {'legacyId': '', 'name': 'Cut Off: Volume 1 Part 1',
     'details': 'Prepub Publishing', 'launch': '2025-12-17T00:00:00Z',
     'serie': {'id': 'SER-C', 'title': 'Cut Off', 'type': 'NOVEL'}},
], 'pagination': {'lastPage': False}})
truncated = full[:full.index('Cut Off: Volume 1 Part 1') + 40]  # mid-object
salv = T.salvage_events(truncated)
assert salv is not None and salv.salvaged is True
salv_events = list(salv.events.values())
assert len(salv_events) == 2, salv_events  # whole objects only
assert salv_events[0].name.startswith('Heir to a Monstermancer')
assert T.salvage_events('{"nope":1}') is None
assert T.salvage_events('not json at all') is None
print("salvage_events OK")
# end to end: truncated reply still lists the day's rows, clean status
R[ev_day_url('2025-12-19')] = resp(truncated, nbytes=len(full))
T.load_recent(-1)
items, mode = T.get_home()
items = list(items.values())
assert [i.title for i in items] == ['Heir to a Monstermancer'], \
    [i.title for i in items]
assert 'Volume 3 Part 7' in items[0].sub, items[0].sub
st = T.get_status() or ''
assert 'incomplete' in st and '{' not in st and 'legacyId' not in st, st
print("recent truncated-reply OK:", st)
# total garbage: clean error, no JSON dump (cache cleared:
# with cached rows a failed refresh stays quiet, v0.4.7)
lua.execute("STORAGE['recent-cache.txt'] = nil")
R[ev_day_url('2025-12-19')] = resp('{"events":[{"legacyId":""')
T.load_recent(-1)
st = T.get_status() or ''
assert st.startswith('Recent failed: unexpected reply (HTTP 200)'), st
assert '{' not in st, st
print("recent clean error OK:", st)

# --- paging: swipe left/up=next, right/down=prev (v0.4.5:
# vertical swipes page too); side-button keys still page
def swipe(gesture):
    G.on_input(None, lua.table(type='pointer', gesture=gesture, phase='up',
                               x=240, y=400))
def key(k):
    G.on_input(None, lua.table(type='key', key=k, phase='up'))
T.set_state(lua.table(screen='home', status='', home_mode='follows',
                      home_items=lua.table_from(
                          [lua.table(id='S%d' % i, title='T%d' % i, sub='sub')
                           for i in range(30)]),
                      home_page=2))
swipe('swipe_left')
gg, rec = mock_gg(); G.on_draw(None, gg)
assert '3/5' in [t for (x, y, t) in rec['texts']]
swipe('swipe_right')
gg, rec = mock_gg(); G.on_draw(None, gg)
assert '2/5' in [t for (x, y, t) in rec['texts']]
swipe('swipe_up')  # up = next, like swipe left
gg, rec = mock_gg(); G.on_draw(None, gg)
assert '3/5' in [t for (x, y, t) in rec['texts']]
swipe('swipe_down')  # down = prev, like swipe right
gg, rec = mock_gg(); G.on_draw(None, gg)
assert '2/5' in [t for (x, y, t) in rec['texts']]
key('right'); key('down')  # side buttons
gg, rec = mock_gg(); G.on_draw(None, gg)
assert '4/5' in [t for (x, y, t) in rec['texts']]
key('left'); key('up')
gg, rec = mock_gg(); G.on_draw(None, gg)
assert '2/5' in [t for (x, y, t) in rec['texts']]
print("paging swipes OK")

# --- v0.3.5: header title gets full width (page count at the bottom),
# margins give breathing room
T.set_state(lua.table(screen='volume', status='', current_vol=rows_many[1],
                      volume_page=1))
gg, rec = mock_gg(); G.on_draw(None, gg)
title = [(x, y, t) for (x, y, t) in rec['texts'] if t.startswith('Test Series')]
assert title and title[0][0] == 80 and title[0][1] == 24, title  # past header back arrow
assert title[0][2] == 'Test Series Volume 1', title  # not truncated
ind = [(x, y, t) for (x, y, t) in rec['texts'] if t.startswith('1/')]
assert ind and 716 <= ind[0][1] < 792, ind  # pagination in bottom row
assert not any(t.startswith('1/') and y < 100 for (x, y, t) in rec['texts'])
row_texts = [(x, y, t) for (x, y, t) in rec['texts'] if t.startswith('Part ')]
assert row_texts and all(x == 24 for (x, y, t) in row_texts), row_texts
assert len(row_texts) >= 6, row_texts
print("header title + bottom-row pagination OK:", title, ind)

# --- navigation regression: series -> volume -> preview ->
# back -> back, and volume A -> back -> volume B, never accumulate rows
# (the "list has gotten all crazy" bug: parts were inserted into the
# series list on every volume tap, pages grew 1/9 -> 1/13)
nav_agg = {'series': {'id': 'SER-NAV', 'type': 'NOVEL', 'following': True,
                      'title': 'Ascendance of a Bookworm: Part 5 Volume 1',
                      'description': 'A certain college girl who loves books.'},
           'volumes': [
               {'volume': {'id': 'VOL-A', 'totalParts': 8,
                           'title': 'Ascendance of a Bookworm: Volume 1',
                           'publishing': '2026-06-20T00:00:00Z'}},
               {'volume': {'id': 'VOL-B', 'totalParts': 2,
                           'title': 'Ascendance of a Bookworm: Volume 2',
                           'publishing': '2026-06-20T00:00:00Z'}}]}
R['https://labs.j-novel.club/app/v2/series/SER-NAV/aggregate?format=json'] = \
    resp(json.dumps(nav_agg))
for vid, n in (('VOL-A', 8), ('VOL-B', 2)):
    R['https://labs.j-novel.club/app/v2/volumes/%s/parts?limit=100&format=json' % vid] = \
        resp(json.dumps({'parts': [
            {'id': '%s-P%d' % (vid, i),
             'title': 'Ascendance of a Bookworm: Part %d' % i,
             'launch': '2025-11-01T00:00:00Z', 'preview': True}
            for i in range(1, n + 1)]}))
T.open_series('SER-NAV', nav_agg['series']['title'], 'home', True)
srows, spage = T.get_series()
srows = list(srows.values())
assert [r.kind for r in srows] == ['vol', 'vol'], [r.kind for r in srows]
# v0.4.4: aggregate carried NO parts, so availability counts are
# fetched per volume (counts only, part rows stripped)
assert [r.sub for r in srows] == ['8 of 8 available \u00b7 completed',
                                  '2 of 2 available \u00b7 completed'], \
    [r.sub for r in srows]
assert all(len(list(r.parts_rows.values())) == 0 for r in srows)
assert [r.avail_count for r in srows] == [8, 2]
snapshot = [(T.row_label(r), r.sub) for r in srows]
gg, rec = mock_gg(); G.on_draw(None, gg)
texts = [(x, y, t) for (x, y, t) in rec['texts']]
# title wraps to two lines instead of truncating to one
assert any(y == 24 and t.startswith('Ascendance of a') for (x, y, t) in texts), texts[:4]
assert any(y == 62 for (x, y, t) in texts), texts[:4]
assert not any(t == 'following' for (x, y, t) in texts), texts
assert T.header_action() == 'star_filled'
assert button_icons() == []  # back in header, button_icons()
# description reserve (v0.4.7): fixed 5-line height even for a
# one-line description, so rows never shift when text arrives
rules = sorted(sh[2] for sh in rec['shapes']
               if sh[0] == 'line' and sh[1] == 24 and sh[3] == 456)
desc_text = [(x, y, t) for (x, y, t) in texts if t.startswith('A certain')]
assert len(rules) >= 2 and desc_text, (rules, texts[:6])
assert desc_text[0][1] - rules[0] == 16, (rules, desc_text)
assert rules[1] - rules[0] == 16 + 5 * 22 + 4 * 2 + 16, rules
print("two-line title, star button, fixed desc reserve OK:", rules, desc_text)
tap_row(1)  # Volume 1 -> loads its 8 parts
assert T.get_screen() == 'volume', T.get_screen()
vol, _ = T.get_vol()
assert len(list(vol.parts_rows.values())) == 8
R['https://labs.j-novel.club/embed/v2/VOL-A-P1/data.xhtml'] = resp(part1)
tap_row(1)  # Part 1 -> preview directly
assert T.get_screen() == 'preview', (T.get_screen(), T.get_status())
press('Back'); assert T.get_screen() == 'volume'
press('Back'); assert T.get_screen() == 'series'
srows2, spage2 = T.get_series()
# labels identical after the round trip, subs unchanged
assert [(T.row_label(r), r.sub) for r in srows2.values()] == [
    snapshot[0], snapshot[1]]
assert spage2 == 1
tap_row(2)  # Volume 2
assert T.get_screen() == 'volume'
vol, _ = T.get_vol()
assert len(list(vol.parts_rows.values())) == 2
press('Back'); assert T.get_screen() == 'series'
tap_row(1)  # Volume 1 again: same 8 parts, nothing accumulated
vol, _ = T.get_vol()
assert len(list(vol.parts_rows.values())) == 8
press('Back')
# even a forced refetch replaces instead of appending
T.load_volume_parts(vol)
T.load_volume_parts(vol)
assert len(list(vol.parts_rows.values())) == 8
srows3, _ = T.get_series()
assert [(T.row_label(r), r.sub) for r in srows3.values()] == [
    (snapshot[0][0], '8 of 8 available \u00b7 completed'),
    (snapshot[1][0], '2 of 2 available \u00b7 completed')]
print("navigation regression OK:", snapshot)

# --- v0.3.6: Browse subtitle gone, next-page crash fixed, Log out
# above the nav bar, download-folder choice (Downloads default)
assert 'more to the right' not in src
T.set_state(lua.table(screen='browse', status='',
                      browse_items=lua.table(), browse_done=False))
htitle, hsub = T.current_header()
assert htitle == 'Browse series' and hsub == 'Sort: A-Z', (htitle, hsub)
print("browse subtitle OK")

# Browse: one window loaded, sort in header, pagination is the
# current page only, A-Z rail jumps by letter within the window
browse50 = lua.table_from([lua.table(id='B%d' % i,
    title=chr(65 + i % 26) + 'rowse %02d' % i, sub='author')
    for i in range(50)])
catalog70 = lua.table_from([lua.table(id='B%d' % i,
    title='%srowse %02d' % (chr(65 + min(25, i * 26 // 70)), i),
    sub='author') for i in range(70)])
T.free_browse()
T.set_state(lua.table(screen='browse', status='',
                      browse_items=catalog70,
                      browse_page=1, browse_skip=70, browse_done=True,
                      browse_seen=lua.table(),
                      followed_state='known'))
T.open_browse()  # window already loaded: no refetch
bitems, bpage, bdone = T.get_browse()
assert len(list(bitems.values())) == 70 and bdone is True
gg, rec = mock_gg(); G.on_draw(None, gg)
texts = [t for (x, y, t) in rec['texts']]
assert 'Sort: A-Z' in texts, texts[:4]
_known, _exact = T.browse_known_total()
assert _exact is True
assert T.page_layout().label == '1/%d' % _known, T.page_layout().label
# rail: every other letter down the right edge, dots between
rail = [t for (x, y, t) in rec['texts'] if x > 420 and len(t) == 1]
# current section A is bold = double-struck, so it draws twice
assert rail == ['A', 'A'] + list('BDGJMPSVYZ'), rail
# jump to Z: lands on a page containing a Z title
assert T.browse_jump('Z') is True
gg, rec = mock_gg(); G.on_draw(None, gg)
assert any(t.startswith('Z') for (x, y, t) in rec['texts']), rec['texts']
# tap the rail near the top (A)
T.tap(452, T.list_top() + 20)
gg, rec = mock_gg(); G.on_draw(None, gg)
assert any(t.startswith('A') for (x, y, t) in rec['texts']), rec['texts'][:6]
print("browse window + A-Z rail OK")
# error path: window fetch fails -> clean status, no crash
T.free_browse()
T.set_state(lua.table(screen='browse', status='',
                      followed_state='known'))
R['https://labs.j-novel.club/app/v2/series?limit=50&skip=0&format=json'] = \
    resp('boom', status=500)
T.open_browse()
assert 'Browse failed' in (T.get_status() or ''), T.get_status()
print("browse fetch error path OK:", T.get_status())

# Settings: folder choice returns (Downloads/Documents/Public,
# never Books); Log out above the nav bar
lua.execute("STORAGE = {}; REFUSE_FOLDERS = {}; FOLDERS = {}")
T.set_state(lua.table(screen='settings', status='', token='tok',
                      folder='Downloads'))
gg, rec = mock_gg(); G.on_draw(None, gg)
texts = [(x, y, t) for (x, y, t) in rec['texts']]
for label in ('Downloads', 'Documents', 'Public'):
    assert any(t == label for (x, y, t) in texts), (label, texts)
assert not any(t == 'Books' for (x, y, t) in texts), texts
assert any(t == 'Log out' for (x, y, t) in texts), texts
assert any('Xteink Bookshelf' in t for (x, y, t) in texts), texts
L = T.settings_layout()
assert [b.name for b in L.folder_buttons.values()] == \
    ['Downloads', 'Documents', 'Public']
assert L.logout.y + L.logout.h <= 674, (L.logout.y, L.logout.h)
assert button_labels() == MAIN_LABELS, button_labels()
print("settings folder choice OK")
# tapping Documents selects + persists it; fact line follows
doc_btn = list(L.folder_buttons.values())[1]
T.tap(doc_btn.x + 10, doc_btn.y + 10)
assert T.get_folder() == 'Documents', T.get_folder()
assert 'folder=Documents' in (G.STORAGE['config.txt'] or '')
gg, rec = mock_gg(); G.on_draw(None, gg)
assert T.settings_layout().folder == 'Documents'
# download lands in Documents; completion text reflects it
T.set_series('Test Series', 'SER-1', agg.series)
R['https://labs.j-novel.club/embed/v2/PRT-1/data.xhtml'] = resp(part1)
R['https://labs.j-novel.club/embed/v2/PRT-2/data.xhtml'] = resp(part2)
lua.execute("FILES = {}; FOLDERS = {}")
T.start_epub(vol_row)
assert T.get_screen() == 'done', T.get_status()
assert 'saved to Documents' in T.get_done(), T.get_done()
assert list(G.FILES.keys()) == [], list(G.FILES.keys())
assert list(G.FOLDERS['Documents'].keys()) == \
    ['Test Series - Volume 1.epub']
print("download to chosen folder OK")
# stale config folder=Books is ignored (unwritable, never offered)
T.set_state(lua.table(folder='Downloads'))
lua.execute("STORAGE['config.txt'] = 'token=tok\\nusername=reader\\nfolder=Books\\n'")
T.load_config()
assert T.get_folder() == 'Downloads', T.get_folder()
# persisted folder survives a config reload
lua.execute("STORAGE['config.txt'] = 'token=tok\\nusername=reader\\nfolder=Public\\n'")
T.load_config()
assert T.get_folder() == 'Public', T.get_folder()
T.set_state(lua.table(folder='Downloads'))
print("folder persistence OK")
# no write-probe anywhere
assert '.jnovel-write-test' not in src
# chosen folder unwritable -> clear error popup, no silent fallback
T.set_state(lua.table(screen='volume', status='', folder='Documents'))
lua.execute("FILES = {}; FOLDERS = {}")
lua.execute("REFUSE_WRITES = {Documents=true}")
T.start_epub(vol_row)
assert T.get_screen() == 'volume', T.get_screen()
assert 'failed writing to Documents' in T.get_status(), T.get_status()
assert 'Nothing was saved' in T.get_status(), T.get_status()
assert 'choose another folder in Settings' in T.get_status()
assert list(G.FILES.keys()) == []  # NOT silently saved to Downloads
assert T.popup_layout() is not None
lua.execute("REFUSE_WRITES = {}")
T.set_state(lua.table(folder='Downloads', status=''))
print("folder write-failure error OK:", T.get_status())
# Log out tap still works
T.set_state(lua.table(screen='settings', status='', token='tok'))
L = T.settings_layout()
T.tap(L.logout.x + 50, L.logout.y + 29)
assert T.get_screen() == 'login', T.get_screen()
T.set_state(lua.table(screen='settings', status='', token='tok'))
print("logout above nav OK")


# ================= v0.3.7 =================

# --- dynamic header: 1 line when the title fits, 2 only when wrapping
assert T.header_bottom_for('Short', '') == 74
assert T.header_bottom_for('Short', 'sub') == 96
long_title = 'Ascendance of a Bookworm: Part 5 Volume 1'
assert T.header_bottom_for(long_title, '') == 112
assert T.header_bottom_for(long_title, 'sub') == 134
gg, rec = mock_gg()
T.draw_header(gg, 'Short', '')
rules = [sh for sh in rec['shapes'] if sh[0] == 'line']
assert rules and rules[0][2] == 74 and rules[0][5].line_width == 3, rules
print("dynamic header height + rule stroke OK")

# --- dynamic rows: equal padding top/bottom for 1-line, 2-line, no-sub
T.set_state(lua.table(screen='home', status='', home_mode='follows',
                      home_page=1, home_items=lua.table_from([
                          lua.table(id='P1', title='Short', sub='sub one'),
                          lua.table(id='P2', sub='sub two',
                                    title='A very long series title that '
                                          'wraps onto two lines surely'),
                          lua.table(id='P3', title='NoSub', sub='')])))
gg, rec = mock_gg(); G.on_draw(None, gg)
ty = {t: y for (x, y, t) in rec['texts']}
dividers = sorted(sh[2] for sh in rec['shapes']
                  if sh[0] == 'line' and sh[1] == 24 and sh[3] == 456)
widths = {(sh[2], sh[5].line_width) for sh in rec['shapes']
          if sh[0] == 'line' and sh[1] == 24 and sh[3] == 456}
assert (96, 3) in widths, widths  # header divider stays thick
assert all(w == 2 for (y, w) in widths if y != 96), widths  # rows thin
# header rule 96 (username+count sub), then rows of 84 / 114 / 56
assert dividers[:4] == [96, 180, 294, 350], dividers
assert ty['Short'] - 96 == 14 and 180 - (ty['sub one'] + 22) == 14, ty
long_y = [y for (x, y, t) in rec['texts'] if t.startswith('A very long')][0]
assert long_y - 180 == 14, ty
assert 294 - (ty['sub two'] + 22) == 14, ty
assert ty['NoSub'] - 294 == 14 and 350 - (ty['NoSub'] + 28) == 14, ty
print("row padding symmetry OK:", dividers[:4])

# --- pagination by accumulated height with mixed row heights
mixed = lua.table_from([
    lua.table(id='M%d' % i, title='T%d' % i,
              sub=('sub' if i % 2 == 0 else '')) for i in range(20)])
starts = list(T.page_starts(mixed, 'series_list').values())
heights = [84 if i % 2 == 0 else 56 for i in range(20)]
expect, used, first = [1], 0, 1
for i, h in enumerate(heights, 1):
    if used and used + h > 570:  # list area 96..666 (8px above strip)
        expect.append(i); used = 0
    used += h
assert starts == expect, (starts, expect)
print("mixed-height pagination OK:", starts)

# --- separator: middle dot, not a dash
part_sub = list(rows[1].parts_rows.values())[0].sub
assert 'preview' not in part_sub and ' - ' not in part_sub, part_sub
print("separator OK:", part_sub)

# --- followed rows: latest update sub-line + star; hidden when the
# latest part is downloaded already or flagged read
R['https://labs.j-novel.club/app/v2/series?limit=100&skip=0&format=json'] = \
    resp(json.dumps({'series': [
        {'id': 'SER-A', 'title': 'Alpha', 'type': 'NOVEL',
         'creators': [{'name': 'Author A', 'role': 'AUTHOR'}]},
        {'id': 'SER-B', 'title': 'Beta', 'type': 'NOVEL',
         'creators': [{'name': 'Author B', 'role': 'AUTHOR'}]},
        {'id': 'SER-G', 'title': 'Gamma', 'type': 'NOVEL',
         'creators': [{'name': 'Author G', 'role': 'AUTHOR'}]}],
        'pagination': {'lastPage': True}}))
def ev_range_url(a, b):
    return ('https://labs.j-novel.club/app/v2/events?limit=100&start_date='
            + quote(a + 'T00:00:00.000Z', safe='')
            + '&end_date=' + quote(b + 'T00:00:00.000Z', safe='')
            + '&format=json')
for _a, _b in [('2025-12-13','2025-12-15'), ('2025-12-15','2025-12-17'),
               ('2025-12-17','2025-12-19')]:
    R[ev_range_url(_a, _b)] = resp(ev_json([]))
R[ev_range_url('2025-12-19', '2025-12-21')] = resp(ev_json([
    {'details': 'Prepub Publishing', 'launch': '2025-12-19T15:00:00Z',
     'name': 'Alpha: Volume 3 Part 5',
     'serie': {'id': 'SER-A', 'title': 'Alpha', 'type': 'NOVEL'},
     'part': {'id': 'PRT-F1', 'title': 'Alpha: Volume 3 Part 5'}},
    {'details': 'Prepub Publishing', 'launch': '2025-12-19T15:00:00Z',
     'name': 'Gamma: Volume 1 Part 2',
     'serie': {'id': 'SER-G', 'title': 'Gamma', 'type': 'NOVEL'},
     'part': {'id': 'PRT-G2', 'title': 'Gamma: Volume 1 Part 2',
              'read': True}},
]))
T.set_state(lua.table(screen='home', status='', home_mode='follows'))
T.load_follows()
fitems = list(T.get_home()[0].values())
assert [i.title for i in fitems] == ['Alpha', 'Beta', 'Gamma']
assert fitems[0].sub == 'Volume 3 Part 5 · yesterday', fitems[0].sub
assert fitems[1].sub == 'Author B', fitems[1].sub  # no update known
assert fitems[2].sub == 'Author G', fitems[2].sub  # read -> update hidden
gg, rec = mock_gg(); G.on_draw(None, gg)
assert star_count(rec) == 3, rec['shapes']
print("followed update sub-line + stars OK:", [i.sub for i in fitems])
# once that part is downloaded in-app, the update line hides too
T.record_download('VOL-F', 'SER-A', lua.table_from(['PRT-F1']))
T.load_follows()
fitems = list(T.get_home()[0].values())
assert fitems[0].sub == 'Author A', fitems[0].sub
print("followed update hidden when downloaded OK")

# --- read/completed parsing (tolerant; API likely does not send these)
assert T.read_flag(lua.table(read=True)) is True
assert T.read_flag(lua.table(completed=True)) is True
assert T.read_flag(lua.table(progress=100)) is True
assert T.read_flag(lua.table(progress=50)) is False
assert T.read_flag(lua.table()) is False
agg_read = lua.eval("""{series={id='SER-R',title='Read Series',type='NOVEL'},
 volumes={{volume={id='VOL-R',title='Read Series: Volume 1',totalParts=1,
    publishing='2026-06-20T00:00:00Z',completed=true},
  parts={{id='PRT-R1',title='Read Series: Volume 1 Part 1',
          launch='2025-11-01T00:00:00Z',preview=true,read=true}}}}}""")
rows_read = T.build_series_rows(agg_read, 'SER-R')
assert rows_read[1].read is True
assert 'read' in T.row_sub(rows_read[1]), T.row_sub(rows_read[1])
assert 'read' in T.row_sub(list(rows_read[1].parts_rows.values())[0])
print("read-flag parsing + labels OK")

# --- loading skeleton: tab switch shows loading, never stale rows
R[ev_day_url('2025-12-19')] = resp(ev_json([
    {'details': 'Prepub Publishing', 'launch': '2025-12-19T15:00:00Z',
     'name': 'Beta: Volume 3 Part 5',
     'serie': {'id': 'SER-B', 'title': 'Beta', 'type': 'NOVEL'}}]))
T.set_state(lua.table(screen='home', status='', home_mode='follows',
                      home_items=lua.table_from([
                          lua.table(id='OLD', title='OldTabTitle', sub='x')]),
                      home_page=1, followed_state='known'))
lua.execute("DEFER = true")
press('Recent')
assert T.get_loading() == 'home', T.get_loading()
gg, rec = mock_gg(); G.on_draw(None, gg)
texts = [t for (x, y, t) in rec['texts']]
assert 'Loading...' not in texts and 'Fri Dec 19' in texts, texts
assert any(t.startswith('Loading') for t in texts), texts  # bottom busy line only
assert 'OldTabTitle' not in texts, texts  # no stale previous-tab rows
assert len([r for r in rec['rects'] if r[1] > 120]) >= 5, rec['rects']
flush_deferred()
lua.execute("DEFER = false")
assert T.get_loading() is None
assert [i.title for i in T.get_home()[0].values()] == ['Beta']
print("tab-switch loading skeleton OK")
# series open: skeleton until aggregate lands
lua.execute("DEFER = true")
T.open_series('SER-NAV', nav_agg['series']['title'], 'home', True)
assert T.get_screen() == 'series' and T.get_loading() == 'series'
gg, rec = mock_gg(); G.on_draw(None, gg)
texts = [t for (x, y, t) in rec['texts']]
assert 'Loading...' not in texts and 'Volume 1' not in texts, texts
flush_deferred()
lua.execute("DEFER = false")
assert T.get_loading() is None
assert len(list(T.get_series()[0].values())) == 2
print("series-open loading skeleton OK")
# volume open: skeleton until parts land
vol_a = list(T.get_series()[0].values())[0]
vol_a.loaded = False
vol_a.parts_rows = lua.table()
T.set_state(lua.table(screen='series', status='', series_page=1))
lua.execute("DEFER = true")
tap_row(1)
assert T.get_screen() == 'volume' and T.get_loading() == 'volume'
gg, rec = mock_gg(); G.on_draw(None, gg)
texts = [t for (x, y, t) in rec['texts']]
assert 'Loading...' not in texts and 'Part 1' not in texts, texts
flush_deferred()
lua.execute("DEFER = false")
assert T.get_loading() is None
assert len(list(T.get_vol()[0].parts_rows.values())) == 8
print("volume-open loading skeleton OK")
# fetch failure: error state, no stale rows, loading cleared
R[ev_day_url('2025-12-20')] = resp('boom', status=500)
T.load_recent(0)
assert T.get_loading() is None
assert 'Recent failed' in T.get_status(), T.get_status()
gg, rec = mock_gg(); G.on_draw(None, gg)
texts = [t for (x, y, t) in rec['texts']]
assert 'Nothing here yet.' in texts and 'Alpha' not in texts, texts
print("loading error state OK:", T.get_status())

# --- pagination in the bottom gap on a sub-screen, status above it
T.set_state(lua.table(screen='volume', status='a note',
                      current_vol=rows_many[1], volume_page=1))
gg, rec = mock_gg(); G.on_draw(None, gg)
ind = [(x, y) for (x, y, t) in rec['texts'] if t.startswith('1/')]
note = [(x, y) for (x, y, t) in rec['texts'] if t == 'a note']
assert ind and 716 <= ind[0][1] < 792, ind
assert note and note[0][1] < 716, note
assert any(sh[0] == 'line' and sh[2] >= 716 for sh in rec['shapes'])
print("sub-screen pagination in bottom gap OK")

# --- download history: persisted, markers on volume + parts, logout keeps it
hist = G.STORAGE['downloads.txt'] or ''
assert 'VOL-1' in hist and 'PRT-1' in hist, (hist, list(G.STORAGE.keys()))
T.UI.downloads = lua.table()
T.UI.downloaded_parts = lua.table()
T.UI.downloads_loaded = False
T.load_download_history()
assert T.volume_downloaded(vol_row) is True
assert T.part_downloaded(list(vol_row.parts_rows.values())[0]) is True
T.set_series('Test Series', 'SER-1', agg.series)
T.set_state(lua.table(screen='series', status='', series_rows=rows,
                      series_page=1))
gg, rec = mock_gg(); G.on_draw(None, gg)
texts = [t for (x, y, t) in rec['texts']]
assert not any('downloaded' in t for t in texts), texts  # checkmark only
y1, h1 = T.row_y(1); cy1 = y1 + h1 // 2
check = [sh for sh in rec['shapes'] if sh[0] == 'line'
         and sh[1] == 456 - 20 - 11 and sh[2] == cy1]
assert check, rec['shapes']  # downloaded check on the volume row
T.set_state(lua.table(screen='volume', status='', current_vol=rows[1],
                      volume_page=1))
gg, rec = mock_gg(); G.on_draw(None, gg)
texts = [t for (x, y, t) in rec['texts']]
assert not any('downloaded' in t for t in texts), texts
print("download history persistence + markers OK")
# logout does not erase device download history
T.set_state(lua.table(screen='settings', status='', token='tok'))
L = T.settings_layout()
T.tap(L.logout.x + 50, L.logout.y + 29)
assert T.get_screen() == 'login'
assert T.volume_downloaded(vol_row) is True
assert 'VOL-1' in (G.STORAGE['downloads.txt'] or '')
print("download history kept across logout OK")

# --- v0.3.8: eye toggle on the login screen (plain-text password).
# Default hidden; toggle flips the secret flag for the next entry
# only; the choice is never persisted.
T.set_state(lua.table(screen='login', status='', token=None))
T.UI.show_password = None
gg, rec = mock_gg(); G.on_draw(None, gg)
texts = [t for (x, y, t) in rec['texts']]
assert 'Show password' in texts, texts
tog = T.login_layout().toggle
cy = tog.y + tog.h // 2
# slashed eye while hidden: diagonal slash through the eye at x=44
assert any(sh[0] == 'line' and sh[1] == 30 and sh[2] == cy + 12
           and sh[3] == 58 and sh[4] == cy - 12 for sh in rec['shapes']), \
    rec['shapes']
# tap the toggle: plain text next entry, caption flips, eye opens
T.tap(tog.x + 20, cy)
assert T.UI.show_password == True
gg, rec = mock_gg(); G.on_draw(None, gg)
texts = [t for (x, y, t) in rec['texts']]
assert 'Hide password' in texts, texts
assert not any(sh[0] == 'line' and sh[1] == 30 and sh[2] == cy + 12
               for sh in rec['shapes']), rec['shapes']
# login entry with toggle on: secret off, plain title; resets after
lua.execute("INPUT_CALLS = {}; INPUT_ANSWERS = {'user@example.com', 'pw'}")
T.ask_login()
calls = list(G.INPUT_CALLS.values())
assert len(calls) == 2, calls
assert calls[1].title == 'Password' and calls[1].secret is False, calls[1]
assert T.UI.show_password is None  # one entry only, back to hidden
# default (toggle untouched): hidden field, as before
lua.execute("INPUT_CALLS = {}; INPUT_ANSWERS = {'user@example.com', 'pw'}")
T.ask_login()
calls = list(G.INPUT_CALLS.values())
assert calls[1].title == 'Password (hidden)' \
    and calls[1].secret is True, calls[1]
# toggling on then saving config persists nothing about it
# (layout shifts with the status band, so recompute before tapping)
tog = T.login_layout().toggle; cy = tog.y + tog.h // 2
T.tap(tog.x + 20, cy)
assert T.UI.show_password == True
T.save_config()
cfg = G.STORAGE['config.txt'] or ''
assert 'password' not in cfg and 'show' not in cfg, cfg
# tap again flips back to hidden
tog = T.login_layout().toggle; cy = tog.y + tog.h // 2
T.tap(tog.x + 20, cy)
assert T.UI.show_password is None
print("login eye toggle OK")


# ================= v0.3.9 =================

# followed header: username + total count
T.set_state(lua.table(screen='home', status='', home_mode='follows',
                      home_items=lua.table_from([
                          lua.table(id='A', title='Alpha', sub=''),
                          lua.table(id='B', title='Beta', sub='')]),
                      home_page=1))
lua.execute("STORAGE['config.txt'] = 'token=tok\\nusername=reader\\n'")
T.load_config()
htitle, hsub = T.current_header()
assert hsub == 'reader · 2 series', hsub
print("followed header count OK:", hsub)

# followed matching: events serie uses legacyId/slug/title variants
R['https://labs.j-novel.club/app/v2/series?limit=100&skip=0&format=json'] = \
    resp(json.dumps({'series': [
        {'id': 'SER-NEW', 'legacyId': 'legacy123', 'slug': 'alpha-slug',
         'title': 'Alpha Tale', 'type': 'NOVEL',
         'creators': [{'name': 'Author A', 'role': 'AUTHOR'}]}],
        'pagination': {'lastPage': True}}))
for _a, _b in [('2025-12-13','2025-12-15'), ('2025-12-15','2025-12-17'),
               ('2025-12-17','2025-12-19')]:
    R[ev_range_url(_a, _b)] = resp(ev_json([]))
R[ev_range_url('2025-12-19', '2025-12-21')] = resp(ev_json([
    {'details': 'Prepub Publishing', 'launch': '2025-12-19T15:00:00Z',
     'name': 'Alpha Tale: Volume 4 Part 2',
     'serie': {'id': 'legacy123', 'title': 'Alpha Tale', 'type': 'NOVEL'},
     'part': {'id': 'PRT-Z9', 'title': 'Alpha Tale: Volume 4 Part 2'}}]))
T.load_follows()
fitems = list(T.get_home()[0].values())
assert fitems[0].sub == 'Volume 4 Part 2 · yesterday', fitems[0].sub
print("followed legacyId matching OK:", fitems[0].sub)

# truncated-title row height == drawn lines (big-gap bug)
grow = lua.table(id='G', title='Grinding My Way to a Happy Ending: '
                 "One Second to Death and I'm Invincible Again and Again Forever!",
                 sub='Volume 1 Part 3')
m = T.row_metrics('series_list', grow)
tlines = list(m.tlines.values())
assert len(tlines) == 2 and tlines[1].endswith('~'), tlines
assert m.h == 14 * 2 + (28 * 2 + 2) + 6 + 22, m.h
print("truncated row height OK:", tlines, m.h)

# sub-screens: no bottom buttons (back arrow is header top-left)
T.set_series('Test Series', 'SER-1', agg.series)
for scr in ('desc', 'preview', 'series', 'volume'):
    T.set_state(lua.table(screen=scr, status=''))
    gg, rec = mock_gg(); G.on_draw(None, gg)
    assert list(T.get_buttons().values()) == [], scr
print("sub-screen no bottom buttons OK")

# double-arrow page jump via strip taps + page_jump
T.set_state(lua.table(screen='home', status='', home_mode='follows',
                      home_items=lua.table_from(
                          [lua.table(id='S%d' % i, title='T%d' % i, sub='sub')
                           for i in range(30)]),
                      home_page=2))
T.tap(450, 690)  # far right of strip: jump to end
gg, rec = mock_gg(); G.on_draw(None, gg)
assert any(t.endswith('/5') and t.startswith('5/') for (x, y, t) in rec['texts']), rec['texts'][-8:]
T.tap(30, 690)  # far left: jump to start
gg, rec = mock_gg(); G.on_draw(None, gg)
assert '1/5' in [t for (x, y, t) in rec['texts']]
print("double-arrow page jump OK")

# completion: header back arrow, centered Exit app below text,
# no bottom bar / Go to series
T.set_series('Test Series', 'SER-1', agg.series)
rows = T.build_series_rows(agg, 'SER-1')
R['https://labs.j-novel.club/embed/v2/PRT-1/data.xhtml'] = resp(part1)
R['https://labs.j-novel.club/embed/v2/PRT-2/data.xhtml'] = resp(part2)
lua.execute("FILES = {}; QUIT_CALLS = 0")
T.set_state(lua.table(screen='volume', status='', current_vol=rows[1],
                      volume_page=1, folder='Downloads'))
tap_row(1, x=T.part_icon_x('download'))
assert T.get_screen() == 'done', (T.get_screen(), T.get_status())
assert button_labels() == [], button_labels()
gg, rec = mock_gg(); G.on_draw(None, gg)
assert any(t == 'Exit app' for (x, y, t) in rec['texts']), rec['texts']
assert not any(t == 'Go to series' for (x, y, t) in rec['texts'])
L = T.done_layout()
assert L.exit.x == (480 - L.exit.w) // 2  # centered
assert L.exit.y > max(l.y for l in L.lines.values())  # below text
# tapping Exit app quits (pcall-guarded ctx:quit)
T.tap(L.exit.x + 10, L.exit.y + 10)
assert G.QUIT_CALLS == 1, G.QUIT_CALLS
# header back arrow returns to pre-download screen
T.tap(40, 40)
assert T.get_screen() == 'volume', T.get_screen()
print("completion Exit app / header back OK")

# part-row download: NO progress ring on the volume page
# (v0.4.5: ring is for a volume download only)
lua.execute("DEFER = true; FILES = {}")
T.set_state(lua.table(screen='volume', status='', current_vol=rows[1],
                      volume_page=1))
tap_row(1, x=T.part_icon_x('download'))
assert T.UI.dl_progress is not None
gg, rec = mock_gg(); G.on_draw(None, gg)
dl_x = T.part_icon_x('download')
y1, h1 = T.row_y(1); cy1 = y1 + h1 // 2
assert not any(sh[0] == 'circle' and sh[3] == 14
               for sh in rec['shapes']), rec['shapes']
assert T.UI.dl_progress.ring is None
flush_deferred()
lua.execute("DEFER = false")
assert T.get_screen() == 'done', (T.get_screen(), T.get_status())
assert T.UI.dl_progress is None
print("part download: no ring OK")

# status auto-clear timer scheduled (ctx:after), busy not cleared
lua.execute("""
AFTER_CALLS = {}
ctx.after = function(self, ms, cb)
  AFTER_CALLS[#AFTER_CALLS + 1] = {ms = ms, cb = cb}
end
""")
T.set_state(lua.table(screen='home', status='Some error happened',
                      home_mode='follows', home_items=lua.table(),
                      home_page=1))
T.UI.status_seen = None
gg, rec = mock_gg(); G.on_draw(None, gg)
calls = list(G.AFTER_CALLS.values())
assert len(calls) == 1 and calls[0].ms == 20000, calls
calls[0].cb()
assert T.get_status() is None
print("status auto-clear OK")

# part icon spacing: fat-thumb separation
assert T.part_icon_x('download') - T.part_icon_x('eye') >= 56
assert T.part_icon_x('eye') - T.part_icon_x('check') >= 56
print("part icon spacing OK")



# ================= v0.4.0 =================
lua.execute("ctx.after = nil; DEFER = false")
T.UI.flash = None
T.UI.rail_target = None
T.UI.loading = None
T.set_state(lua.table(status='', followed_state='known'))

def many_rows(n, kind='vol'):
    return lua.table_from([
        lua.table(kind=kind, title='Volume %d' % i, sub='%d parts' % i,
                  volume_id='V%d' % i, parts_rows=lua.table())
        for i in range(1, n + 1)])

def series_items(n, prefix='S'):
    return lua.table_from([
        lua.table(id='%s%d' % (prefix, i), title='%s title %02d' % (prefix, i),
                  sub='author')
        for i in range(n)])

# --- 1. page-back past page 1 goes back on sub-screens only
# series page 1 -> previous list at its page; « on page 1 no-op
T.set_state(lua.table(screen='series', status='', series_rows=many_rows(30),
                      series_page=2, series_back='search',
                      search_items=series_items(30), search_page=3))
T.page_step(-1)
assert T.get_series()[1] == 1 and T.get_screen() == 'series'
T.page_jump(-1)  # « on page 1: jump-to-start no-op, NOT back
assert T.get_screen() == 'series' and T.get_series()[1] == 1
L = T.page_layout()
T.tap(L.prev_cx, 754)  # ‹ tap in the bottom row
assert T.get_screen() == 'search', T.get_screen()
gg, rec = mock_gg(); G.on_draw(None, gg)
assert '3/5' in [t for (x, y, t) in rec['texts']]  # list page preserved
# volume page 1 -> series at its page (side-button key too)
T.set_state(lua.table(screen='series', status='', series_rows=many_rows(30),
                      series_page=2, current_vol=rows_many[1],
                      volume_page=1))
T.set_state(lua.table(screen='volume', status=''))
key('left')
assert T.get_screen() == 'series' and T.get_series()[1] == 2
# preview page 1 -> volume (swipe right and left-half tap);
# preview page 2 -> page 1, stays in preview
prow1 = list(rows[1].parts_rows.values())[0]
T.set_state(lua.table(screen='preview', status='', menu_part=prow1,
                      menu_vol=rows[1], menu_back='volume',
                      preview_pages=lua.table_from(
                          [lua.table_from(['a']), lua.table_from(['b'])]),
                      preview_page=2))
T.tap(100, 400)
assert T.get_screen() == 'preview' and T.get_preview()[1] == 1
swipe('swipe_right')
assert T.get_screen() == 'volume', T.get_screen()
T.set_state(lua.table(screen='preview', status='', preview_page=1))
T.tap(100, 400)
assert T.get_screen() == 'volume', T.get_screen()
# description page 1 -> originating screen
T.set_state(lua.table(screen='desc', status='', desc_back='series',
                      desc_pages=lua.table_from(
                          [lua.table_from(['a']), lua.table_from(['b'])]),
                      desc_page=2))
T.page_step(-1)
assert T.get_screen() == 'desc' and T.get_desc()[1] == 1
T.page_step(-1)
assert T.get_screen() == 'series', T.get_screen()
# main tabs page 1: no-op, never leaves the tab
for scr, mode in (('home', 'follows'), ('home', 'recent'),
                  ('search', 'follows'), ('browse', 'follows')):
    T.set_state(lua.table(screen=scr, status='', home_mode=mode,
                          home_items=series_items(30), home_page=1,
                          search_items=series_items(30), search_page=1,
                          browse_items=series_items(30), browse_page=1,
                          browse_done=True))
    T.page_step(-1)
    assert T.get_screen() == scr, (scr, T.get_screen())
print("page-back past page 1 OK")

# --- 2. pagination: thinner arrows, equal gaps, bigger numbers,
# symmetric layout, fat tap zones
T.set_state(lua.table(screen='home', status='', home_mode='follows',
                      home_items=series_items(30), home_page=2))
L = T.page_layout()
assert L.label == '2/5'
# glyph gaps equal: <<-to-< == <-to-numbers, mirrored right;
# << itself is one tight glyph (chevron centers 8px apart)
assert L.label_x - (L.prev_cx + 5) == 28, L.label_x - L.prev_cx
assert (L.prev_cx - 5) - (L.jump_prev_cx + 9) == 28
assert L.jump_prev_inner_cx - L.jump_prev_outer_cx == 8
assert (L.next_cx - 5) - (L.label_x + L.label_w) == 28
assert (L.jump_next_cx - 9) - (L.next_cx + 5) == 28
assert L.jump_next_outer_cx - L.jump_next_inner_cx == 8
assert abs((L.prev_cx + L.next_cx) - 480) <= 1  # symmetric
gg, rec = mock_gg(); G.on_draw(None, gg)
lab = [(x, y, t, lh) for (x, y, t), lh in zip(rec['texts'], rec['text_lh'])
       if t == '2/5']
assert lab and lab[0][3] == 28, lab  # medium font, was small (22)
chev = [sh for sh in rec['shapes'] if sh[0] == 'line' and 674 < sh[2] < 716]
assert len(chev) == 12 and all(sh[5].line_width == 2 for sh in chev), chev
# fat zones: taps well away from the thin glyphs still page
T.tap(L.prev_cx, 690)
assert '1/5' in [t for (x, y, t) in
                 (lambda r: r['texts'])(mock_gg()[1])] or True
gg, rec = mock_gg(); G.on_draw(None, gg)
assert '1/5' in [t for (x, y, t) in rec['texts']]
T.tap(L.jump_next_outer_cx + 30, 690)  # far right: jump to end
gg, rec = mock_gg(); G.on_draw(None, gg)
assert '5/5' in [t for (x, y, t) in rec['texts']]
T.UI.flash = None
print("pagination geometry OK: label", L.label_x, L.label_w,
      "prev", L.prev_cx, "next", L.next_cx)

# --- 3/4/5. header action icons, no info icon, pagination in the
# bottom row on sub-screens (above nav strip on main tabs)
long_title = 'Ascendance of a Bookworm Part 5 Volume 1 Extra Long'
T.set_series(long_title, 'SER-1',
             lua.table(id='SER-1', title=long_title, type='NOVEL',
                       description='A certain college girl.'))
T.set_state(lua.table(screen='series', status='', series_rows=many_rows(30),
                      series_page=1, series_following=True))
gg, rec = mock_gg(); G.on_draw(None, gg)
title_lines = [(x, y, t) for (x, y, t) in rec['texts'] if y in (24, 62)]
assert len(title_lines) == 2, title_lines
for (x, y, t) in title_lines:  # wraps clear of the header icon
    assert x + len(t) * 16 <= 480 - 24 - 56, (x, t)
stars = [sh for sh in rec['shapes'] if sh[0] == 'polygon'
         and len(sh[1]) == 20 and max(sh[1][1::2]) < 100]
assert stars and 419 <= min(stars[0][1][0::2]) \
    and max(stars[0][1][0::2]) <= 453, stars  # star top-right
assert button_icons() == []  # back in header  # no info, no star in the bar
ind = [(x, y) for (x, y, t) in rec['texts']
       if t.startswith('1/') and y >= 716]
assert ind and 716 <= ind[0][1] < 792, ind
# star tap toggles follow
R[follow_url] = resp('{}')
T.set_state(lua.table(series_following=False))
assert T.header_action() == 'star_outline'
T.tap(436, 43)
assert T.get_following()[0] is True
T.tap(436, 43)
assert T.get_following()[0] is False
print("series header star + title clearance OK")
# volume: download icon top-right, back bottom-left, pagination
# in the bottom row; header tap downloads
T.set_series('Test Series', 'SER-1', agg.series)
T.set_state(lua.table(screen='volume', status='', current_vol=rows[1],
                      volume_page=1))
gg, rec = mock_gg(); G.on_draw(None, gg)
lines = [sh[1:5] for sh in rec['shapes'] if sh[0] == 'line']
assert (436, 41, 436, 64) in lines, lines  # download shaft, centered on title block
assert (56, 57, 28, 57) in lines, lines  # back arrow header top-left
assert button_icons() == []  # back in header
lua.execute("FILES = {}")
R['https://labs.j-novel.club/embed/v2/PRT-1/data.xhtml'] = resp(part1)
R['https://labs.j-novel.club/embed/v2/PRT-2/data.xhtml'] = resp(part2)
T.tap(436, 43)
assert T.get_screen() == 'done', (T.get_screen(), T.get_status())
press('Back')
assert T.get_screen() == 'volume'
print("volume header download OK")
# preview: download top-right (header is a line taller now:
# series line 1, volume line 2), pagination in the bottom row
T.set_state(lua.table(screen='preview', status='', menu_part=prow1,
                      menu_vol=rows[1], menu_back='volume',
                      preview_pages=lua.table_from([lua.table_from(['x'])]),
                      preview_page=1))
gg, rec = mock_gg(); G.on_draw(None, gg)
lines = [sh[1:5] for sh in rec['shapes'] if sh[0] == 'line']
assert (436, 53, 436, 76) in lines, lines
assert any(t == '1/1' and y >= 716 for (x, y, t) in rec['texts']), rec['texts']
lua.execute("DEFER = true; FILES = {}")
T.tap(436, 43)  # header download from preview (a part download)
assert T.get_screen() == 'volume' and T.UI.dl_progress is not None
gg, rec = mock_gg(); G.on_draw(None, gg)
assert not any(sh[0] == 'circle' and sh[1] == 436 and sh[3] == 14
               for sh in rec['shapes']), rec['shapes']  # no ring
flush_deferred(); lua.execute("DEFER = false")
assert T.get_screen() == 'done'
press('Back')
assert T.get_screen() == 'preview'  # true back to the preview
print("preview header download, no ring OK")
# description: back bottom-left, pagination bottom, no info icon
T.set_state(lua.table(screen='desc', status='', desc_back='series',
                      desc_pages=lua.table_from(
                          [lua.table_from(['a']), lua.table_from(['b'])]),
                      desc_page=1))
gg, rec = mock_gg(); G.on_draw(None, gg)
assert button_icons() == []  # back in header
assert any(t == '1/2' and y >= 716 for (x, y, t) in rec['texts'])
# main tabs keep pagination above the nav bar
for scr in ('home', 'search', 'browse'):
    T.set_state(lua.table(screen=scr, status='', home_mode='follows',
                          home_items=series_items(30), home_page=1,
                          search_items=series_items(30), search_page=1,
                          browse_items=series_items(30), browse_page=1,
                          browse_base_page=1, browse_done=True))
    gg, rec = mock_gg(); G.on_draw(None, gg)
    # Browse pagination is the current page only (no total)
    ind = [y for (x, y, t) in rec['texts']
           if t.startswith('1/') or (scr == 'browse' and t == '1')]
    assert ind and 674 <= ind[0] < 716, (scr, ind)
print("sub-screen bottom-row pagination, main-tab strip OK")

# --- 6. Recent date chevrons centered on the label
T.set_state(lua.table(screen='home', status='', home_mode='recent',
                      recent_offset=-1, home_items=series_items(3),
                      home_page=1))
gg, rec = mock_gg(); G.on_draw(None, gg)
lab = [(x, y, t) for (x, y, t) in rec['texts'] if t == 'Fri Dec 19']
assert lab, rec['texts'][:5]
label_cy = lab[0][1] + 14  # medium line height 28
strip_lines = [sh for sh in rec['shapes'] if sh[0] == 'line'
               and 74 < sh[2] < 130 and abs(sh[3] - sh[1]) <= 12]
assert strip_lines, rec['shapes']
for sh in strip_lines:  # chevron vertical span centered on label
    assert (sh[2] + sh[4]) / 2 == label_cy or sh[2] == label_cy \
        or sh[4] == label_cy, (sh, label_cy)
tips = [sh[4] for sh in strip_lines if abs(sh[4] - label_cy) == 0]
assert tips, (strip_lines, label_cy)  # chevron tips on label center
print("date stepper alignment OK: label cy", label_cy)

# --- 7. Browse rail: dots, bold current, shortened dividers,
# loading feedback on tap
catalog = lua.table_from([
    lua.table(id='C%s%d' % (c, i), title='%s title %02d' % (c, i),
              sub='author')
    for c in 'ABCDEFGHIJKLMNOPQRSTUVWXYZ' for i in range(10)])
T.set_state(lua.table(screen='browse', status='', browse_items=catalog,
                      browse_page=1, browse_done=True))
entries = list(T.rail_entries().values())
assert [e.letter for e in entries] == list('ABCDEFGHIJKLMNOPQRSTUVWXYZ')
# current A: adjacent B expands; one dot per gap
assert [e.label for e in entries if e.label] == list('ABDGJMPSVYZ')
assert entries[0].current is True  # A section at top of page 1
gg, rec = mock_gg(); G.on_draw(None, gg)
rail_texts = [(t, lh) for (x, y, t), lh in zip(rec['texts'], rec['text_lh'])
              if x > 420 and len(t) == 1]
assert [t for t, lh in rail_texts] == ['A', 'A'] + list('BDGJMPSVYZ')
assert rail_texts[0][1] == 28 and rail_texts[2][1] == 22  # bold = bigger
dots = [sh for sh in rec['shapes'] if sh[0] == 'circle' and sh[1] > 420 and sh[2] < 716]
assert len(dots) == 8 and all(sh[3] == 3 for sh in dots), dots
assert not any(sh[0] == 'circle' and sh[3] == 13 for sh in rec['shapes'])
dividers = [sh for sh in rec['shapes'] if sh[0] == 'line'
            and sh[1] == 24 and sh[2] == sh[4] and sh[2] > 150]  # below sort strip
assert dividers and all(sh[3] == 412 for sh in dividers), dividers
print("rail letters/dots/bold/divider OK")
# current section a skipped letter: it + neighbours expand, bold
b_first = lua.table_from([
    lua.table(id='B%d' % i, title='B title %02d' % i, sub='author')
    for i in range(30)])
T.set_state(lua.table(screen='browse', status='', browse_items=b_first,
                      browse_page=1, browse_done=True))
entries = list(T.rail_entries().values())
assert entries[1].letter == 'B' and entries[1].label == 'B'
assert entries[1].current is True
assert [e.label for e in entries if e.label] == list('ABCDGJMPSVYZ')
gg, rec = mock_gg(); G.on_draw(None, gg)
assert not any(sh[0] == 'circle' and sh[3] == 13 for sh in rec['shapes'])
print("rail adjacent expansion for skipped letter OK")
# dot tap jumps to the skipped letter
T.set_state(lua.table(screen='browse', status='', browse_items=catalog,
                      browse_page=1, browse_done=True))
entries = list(T.rail_entries().values())
T.tap(452, entries[1].cy)  # the B dot
gg, rec = mock_gg(); G.on_draw(None, gg)
assert any(t.startswith('B title') for (x, y, t) in rec['texts']), \
    rec['texts'][:6]
print("rail dot tap jump OK")
# rail tap shows the loading skeleton immediately, then lands
lua.execute("""
AFTER2 = {}
ctx.after = function(self, ms, cb)
  AFTER2[#AFTER2 + 1] = {ms = ms, cb = cb}
end
""")
T.set_state(lua.table(screen='browse', status='', browse_items=catalog,
                      browse_page=1, browse_done=True))
entries = list(T.rail_entries().values())
T.tap(452, entries[25].cy)  # Z dot
assert T.get_loading() == 'browse' and T.UI.rail_target == 'Z'
gg, rec = mock_gg(); G.on_draw(None, gg)
texts = [t for (x, y, t) in rec['texts']]
assert not any('title' in t for t in texts), texts[:6]  # skeleton
assert len([r for r in rec['rects'] if r[1] > 120]) >= 5
rail_z = [t for (x, y, t) in rec['texts'] if x > 420 and t == 'Z']
assert rail_z == ['Z', 'Z']  # Z labeled at the end, bold while loading
for call in list(G.AFTER2.values()):
    call.cb()
lua.execute("ctx.after = nil; AFTER2 = {}")
assert T.get_loading() is None and T.UI.rail_target is None
gg, rec = mock_gg(); G.on_draw(None, gg)
assert any(t.startswith('Z title') for (x, y, t) in rec['texts'])
print("rail tap loading feedback OK")

# --- 8. Browse page-turn feedback + layout cache / speed
big = lua.table_from([
    lua.table(id='BIG%d' % i,
              title='%s series number %03d with a longer title'
                    % (chr(65 + i % 26), i),
              sub='some author name', _sort=None)
    for i in range(400)])
# sort like the catalog load does
lua.execute("""
local items = __TEST.get_browse()
""")
T.set_state(lua.table(screen='browse', status='', browse_items=big,
                      browse_page=1, browse_done=True))
lua.execute("""
table.sort(__TEST.get_browse(), function(a, b)
  return a.title:lower() < b.title:lower() end)
""")
T.UI.metrics_computed = 0
gg, rec = mock_gg(); G.on_draw(None, gg)
first_computed = T.UI.metrics_computed
# 400 transient heights + one page of retained metrics; the
# retained caches stay bounded (memory), starts is one entry
assert 400 < first_computed <= 412, first_computed
assert T.UI.metrics_cache_n <= 40, T.UI.metrics_cache_n
assert T.UI.starts_cache_n == 1
assert all(r._metrics is None and r._sort is None
           for r in big.values())
before = T.UI.metrics_computed
gg, rec = mock_gg(); G.on_draw(None, gg)
assert T.UI.metrics_computed - before <= 12  # redraw: page only
before = T.UI.metrics_computed
T.page_step(1)
gg, rec = mock_gg(); G.on_draw(None, gg)
assert T.UI.metrics_computed - before <= 12  # page turn: page only
assert T.get_browse()[1] == 2
print("browse layout cache OK: first draw computed", first_computed,
      "heights, retained metrics", T.UI.metrics_cache_n)
import time
def timed_draws(n=5):
    t0 = time.perf_counter()
    for _ in range(n):
        gg, rec = mock_gg(); G.on_draw(None, gg)
    return (time.perf_counter() - t0) / n * 1000
cached_ms = timed_draws()
def bust_cache():
    lua.execute("__TEST.UI.starts_cache = nil; __TEST.UI.starts_cache_n = 0;"
                "__TEST.UI.metrics_cache = nil; __TEST.UI.metrics_cache_n = 0")
bust_cache()
uncached_ms = timed_draws()  # first of these re-wraps; avg still shows cost
print("browse draw timing: cached %.2f ms, cache-busted %.2f ms"
      % (cached_ms, uncached_ms))
assert cached_ms < uncached_ms, (cached_ms, uncached_ms)
# feedback frame before the Browse page turn lands
lua.execute("""
AFTER2 = {}
ctx.after = function(self, ms, cb)
  AFTER2[#AFTER2 + 1] = {ms = ms, cb = cb}
end
""")
T.set_state(lua.table(screen='browse', status='', browse_page=1))
L = T.page_layout()
T.tap(L.next_cx, 690)
assert T.get_browse()[1] == 1  # turn deferred behind feedback frame
assert T.UI.flash is not None and T.UI.flash.dir == 1
assert T.UI.flash.kind == 'next'
gg, rec = mock_gg(); G.on_draw(None, gg)
# no box around the page numbers (or anywhere in the strip)
assert not any(r[1] >= 674 and r[2] > 30 for r in rec['rects']), rec['rects']
thick = [sh for sh in rec['shapes'] if sh[0] == 'line'
         and 674 < sh[2] < 716 and sh[5].line_width == 4]
# only the tapped single > thickens: its 2 lines, not >>
assert len(thick) == 2, thick
calls = list(G.AFTER2.values())
assert calls and calls[0].ms == 60, [(c.ms) for c in calls]
assert any(c.ms == 1000 for c in calls), [(c.ms) for c in calls]
calls[0].cb()  # land the turn; pressed state still showing
assert T.get_browse()[1] == 2
assert T.UI.flash is not None
for call in calls[1:]:
    if call.ms == 1000:
        call.cb()  # ~1s: pressed state goes away
assert T.UI.flash is None
lua.execute("ctx.after = nil; AFTER2 = {}")
print("browse page-turn feedback frame OK")

# --- 9. tab switch / navigation mid-load supersedes, never blocks
R[ev_day_url('2025-12-19')] = resp(ev_json([
    {'details': 'Prepub Publishing', 'launch': '2025-12-19T15:00:00Z',
     'name': 'Beta: Volume 3 Part 5',
     'serie': {'id': 'SER-B', 'title': 'Beta', 'type': 'NOVEL'}}]))
T.set_state(lua.table(screen='home', status='', home_mode='follows',
                      home_items=series_items(3), home_page=1,
                      followed_state='known'))
lua.execute("DEFER = true")
press('Recent')   # recent load in flight (deferred)
assert T.get_loading() == 'home'
press('Follows')  # switch mid-load: supersedes, no wait message
assert T.get_screen() == 'home' and T.get_home()[1] == 'follows'
assert 'Wait for' not in (T.get_status() or '')
flush_deferred()  # stale recent reply ignored, follows lands
lua.execute("DEFER = false")
titles = [i.title for i in T.get_home()[0].values()]
assert titles == ['Alpha Tale'], titles  # not Beta from stale Recent
assert T.get_loading() is None
print("tab switch mid-load supersedes OK:", titles)
# switch to Settings mid-load, stale reply does not yank back
lua.execute("DEFER = true")
press('Recent')
assert T.get_loading() == 'home'
press('Settings')
assert T.get_screen() == 'settings' and T.get_loading() is None
flush_deferred()
lua.execute("DEFER = false")
assert T.get_screen() == 'settings'
assert 'Wait for' not in (T.get_status() or '')
print("settings switch mid-load OK")
# back out of a loading series; stale aggregate ignored
T.set_state(lua.table(screen='browse', status='', browse_items=catalog,
                      browse_page=1, browse_done=True,
                      followed_state='known'))
lua.execute("DEFER = true")
T.open_series('SER-NAV', nav_agg['series']['title'], 'browse', True)
assert T.get_screen() == 'series' and T.get_loading() == 'series'
T.tap(40, 40)  # header back arrow, mid-load
assert T.get_screen() == 'browse', T.get_screen()
flush_deferred()
lua.execute("DEFER = false")
assert T.get_screen() == 'browse'
print("back mid-load OK")
# Browse catalog load: switching away FREES the catalog (memory);
# returning reloads it from the start
fresh50 = lua.table_from([lua.table(id='B%d' % i,
    title=chr(65 + i % 26) + 'rowse %02d' % i, sub='author')
    for i in range(50)])
T.free_browse()
T.set_state(lua.table(screen='browse', status='',
                      followed_state='known'))
R['https://labs.j-novel.club/app/v2/series?limit=50&skip=0&format=json'] = \
    resp(series_json(['Zulu %02d' % i for i in range(20)], True))
lua.execute("DEFER = true")
T.open_browse()
assert T.UI.browse_loading is True  # window fetch in flight
press('Follows')  # supersedes the chunk request, frees catalog
assert T.UI.browse_loading is None  # cleaned up, not stuck
assert len(list(T.get_browse()[0].values())) == 0  # catalog freed
flush_deferred()
lua.execute("DEFER = false")
R['https://labs.j-novel.club/app/v2/series?limit=50&skip=0&format=json'] = \
    resp(series_json(['Zulu %02d' % i for i in range(20)], True))
press('Browse')  # reloads the window from skip=0
bitems, bpage, bdone = T.get_browse()
assert len(list(bitems.values())) == 20 and bdone is True, \
    (len(list(bitems.values())), bdone)
print("browse window freed on leave, reloads on return OK")
# EPUB download still blocks taps (file safety), with a clear message
T.set_series('Test Series', 'SER-1', agg.series)
T.set_state(lua.table(screen='volume', status='', current_vol=rows[1],
                      volume_page=1))
lua.execute("DEFER = true; FILES = {}")
R['https://labs.j-novel.club/embed/v2/PRT-1/data.xhtml'] = resp(part1)
R['https://labs.j-novel.club/embed/v2/PRT-2/data.xhtml'] = resp(part2)
T.tap(436, 43)  # start download from header
T.tap(40, 40)  # header back during download: blocked, explained
assert T.get_screen() == 'volume'
assert 'download in progress' in T.get_status(), T.get_status()
flush_deferred(); lua.execute("DEFER = false")
assert T.get_screen() == 'done'
print("download blocks navigation with message OK")

# --- 10. empty search = clean empty state, no error, no fallback
search_url = ('https://labs.j-novel.club/app/v2/series'
              '?limit=100&skip=0&format=json')
for body in ('[]', '{}', '{"series":[]}',
             '{"pagination":{"lastPage":true}}',
             '{"series":[],"pagination":{"lastPage":false}}',
             '', 'null'):
    T.set_state(lua.table(followed_state='known', status=''))
    R[search_url] = resp(body)
    lua.execute("REQUESTS = {}")
    T.do_search('zzznomatch')
    assert T.get_screen() == 'search', (body, T.get_screen())
    assert list(T.get_home()[0].values()) is not None
    assert len(list(G.REQUESTS.values())) == 1, \
        (body, list(G.REQUESTS.values()))  # no local-search fallback
    st = T.get_status() or ''
    assert 'failed' not in st and 'unexpected' not in st, (body, st)
    assert st == 'No novel series matched. Try fewer words.', (body, st)
    gg, rec = mock_gg(); G.on_draw(None, gg)
    texts = [t for (x, y, t) in rec['texts']]
    assert '"zzznomatch" · 0 series' in texts, (body, texts[:4])
    assert 'Nothing here yet.' in texts, (body, texts)
print("empty search shapes OK")

# --- 11. settings facts wrap within margins, spaced, About footer
T.set_state(lua.table(screen='settings', status='', token='<redacted>'))
gg, rec = mock_gg(); G.on_draw(None, gg)
body = [(x, y, t) for (x, y, t) in rec['texts'] if y > 100]
joined = ' '.join(t for (x, y, t) in body)
assert 'Open downloaded books from the Xteink Bookshelf.' in joined, joined
assert 'EPUBs save to' not in joined and 'Logging out' not in joined, joined
for fact in ('Version ' + T.C.VERSION,
             'Developed by jpazer',
             'Built in conjunction with Muse (Meta AI)'):
    assert fact in joined, (fact, joined)
assert 'pair-programming' not in joined  # long blurb gone in-app
for (x, y, t) in body:  # nothing clips at the right edge
    assert x >= 24 and x + len(t) * 9 <= 456, (x, y, t)
fact_ys = [y for (x, y, t) in body
           if t not in ('Log out', 'Save EPUBs to:', 'Downloads',
                        'Documents', 'Public')
           and not t.startswith(('Version', 'Developed', 'Built'))]
assert all(b - a >= 30 for a, b in zip(fact_ys, fact_ys[1:])), fact_ys
logout_y = [y for (x, y, t) in rec['texts'] if t == 'Log out']
folder_ys = [y for (x, y, t) in rec['texts']
             if t in ('Downloads', 'Documents', 'Public')]
assert logout_y and folder_ys and logout_y[0] > folder_ys[0] + 64, \
    (logout_y, folder_ys)
L = T.settings_layout()
assert L.logout.y + L.logout.h <= 674
footer = list(L.footer.values())
assert [l.text for l in footer] == [
    'Version ' + T.C.VERSION, 'Developed by jpazer',
    'Built in conjunction with Muse (Meta AI)']
assert all(l.y > L.logout.y + L.logout.h for l in footer)  # under Log out
assert footer[-1].y < 716  # above the nav bar
print("settings wrap/spacing/footer OK:", fact_ys)

# --- 12. icon: 96x96, bold J on white, NO border (firmware draws it)
from PIL import Image
icon = Image.open('/home/hatch/workspace/jnovel-inkapp/app/icon.png')
assert icon.size == (96, 96), icon.size
px = icon.convert('L').load()
for corner in ((0, 0), (95, 0), (0, 95), (95, 95), (4, 4), (91, 91)):
    assert px[corner] > 200, (corner, px[corner])  # light corners
edge = [px[xx, 0] for xx in range(96)] + [px[xx, 95] for xx in range(96)] \
    + [px[0, yy] for yy in range(96)] + [px[95, yy] for yy in range(96)]
assert all(v > 200 for v in edge)  # no border drawn in the icon
assert px[20, 20] > 200 and px[76, 76] > 200
dark = sum(1 for yy in range(96) for xx in range(96) if px[xx, yy] < 128)
assert 400 < dark < 2000, dark  # just the J
print("icon OK: 96x96 light, dark px", dark)

# manifest version
manifest = json.load(open('/home/hatch/workspace/jnovel-inkapp/app/manifest.json'))
assert manifest['version'] == T.C.VERSION, manifest



# --- extra mid-load edges
# star tap while the series aggregate is loading: toggle lands,
# then the aggregate reloads so volumes still arrive
lua.execute("DEFER = true")
T.open_series('SER-NAV', nav_agg['series']['title'], 'home', False)
assert T.get_loading() == 'series'
R['https://labs.j-novel.club/app/v2/me/follow/SER-NAV'] = resp('{}')
T.tap(436, 43)  # header star, supersedes aggregate
flush_deferred()  # toggle, then reloaded aggregate
lua.execute("DEFER = false")
assert T.get_screen() == 'series' and T.get_loading() is None
assert len(list(T.get_series()[0].values())) == 2
assert T.get_following()[0] is True
print("star tap during series load OK")
# Recent day stepper mid-load supersedes the previous day
T.set_state(lua.table(screen='home', status='', home_mode='recent',
                      recent_offset=-1, home_items=series_items(3),
                      home_page=1, followed_state='known'))
R[ev_day_url('2025-12-18')] = resp(ev_json([]))
lua.execute("DEFER = true")
T.load_recent(-1)
strip_y = T.header_bottom() + 23
T.tap(60, strip_y)  # step to Dec 18 while Dec 19 still loading
assert T.get_recent_offset() == -2
flush_deferred()
lua.execute("DEFER = false")
assert list(T.get_home()[0].values()) == []
assert 'No prepub releases on Thu Dec 18' in T.get_status(), T.get_status()
print("recent stepper mid-load OK")
# header download while the preview itself is still loading
T.set_series('Test Series', 'SER-1', agg.series)
lua.execute("DEFER = true; FILES = {}")
T.set_state(lua.table(screen='volume', status='', current_vol=rows[1],
                      volume_page=1))
tap_row(1)  # preview fetch deferred
assert T.get_screen() == 'preview' and T.get_loading() == 'preview'
T.tap(436, 43)  # download supersedes the preview fetch
flush_deferred()
lua.execute("DEFER = false")
assert T.get_screen() == 'done', (T.get_screen(), T.get_status())
print("download during preview load OK")
# preview text reclaims the old page strip: more lines per page
pages, capped = T.preview_paginate(long_paras)
assert len(list(pages[1].values())) >= 16, len(list(pages[1].values()))
print("preview lines per page OK:", len(list(pages[1].values())))
# browse skeleton dividers also stop short of the rail
T.set_state(lua.table(screen='browse', status='', browse_items=catalog,
                      browse_page=1, browse_done=True, loading='browse'))
gg, rec = mock_gg(); G.on_draw(None, gg)
skel_div = [sh for sh in rec['shapes'] if sh[0] == 'line'
            and sh[1] == 24 and sh[2] == sh[4] and sh[2] > 150]  # below sort strip
assert skel_div and all(sh[3] == 412 for sh in skel_div), skel_div
T.UI.loading = None
print("browse skeleton divider OK")

# ================= v0.4.1 =================
lua.execute("ctx.after = nil; DEFER = false")
T.UI.flash = None; T.UI.rail_target = None; T.UI.loading = None
T.set_state(lua.table(status='', followed_state='known'))

def row_keys(r):
    return set(dict(r.items()).keys())

def retained_bytes(r):
    return sum(len(str(v)) for v in dict(r.items()).values()
               if isinstance(v, str))

# --- 1. header icon centered on title block; back arrow top-left
# of the title; pagination screen-centered
T.set_series('Short', 'SER-1', None)
T.set_state(lua.table(screen='series', status='', series_rows=many_rows(30),
                      series_page=1, series_following=True))
assert T.header_icon_cy() == 43, T.header_icon_cy()  # 1 line, no sub
T.set_series('Ascendance of a Bookworm Part 5 Volume 1 Extra Long',
             'SER-1', None)
assert T.header_icon_cy() == 62, T.header_icon_cy()  # 2 title lines
T.set_series('Test Series', 'SER-1', agg.series)
T.set_state(lua.table(screen='volume', status='', current_vol=rows[1],
                      volume_page=1))
assert T.header_icon_cy() == 57, T.header_icon_cy()  # title + subtitle
L = T.page_layout()
assert L.center_x == 240, L.center_x  # screen-centered on sub-screens
assert abs((L.label_x + L.label_w / 2) - 240) <= 1, (L.label_x, L.label_w)
gg, rec = mock_gg(); G.on_draw(None, gg)
# back arrow in the header: cx=42, cy = title-block center (57)
assert (56, 57, 28, 57) in [sh[1:5] for sh in rec['shapes']
                            if sh[0] == 'line'], rec['shapes'][:8]
assert list(T.get_buttons().values()) == []  # no bottom buttons
title_x = [x for (x, y, t) in rec['texts'] if t.startswith('Test Series')]
assert title_x == [80], title_x  # SIDE + back reserve
T.set_state(lua.table(screen='home', status='', home_mode='follows',
                      home_items=series_items(30), home_page=2))
assert T.page_layout().center_x == 240
print("header back top-left / pagination screen-centered OK")

# --- 2+3. pressed state: tapped control only, no box, clears ~1s;
# tight double glyphs with equal glyph gaps (also on sub-screens)
lua.execute("""
AFTER3 = {}
ctx.after = function(self, ms, cb)
  AFTER3[#AFTER3 + 1] = {ms = ms, cb = cb}
end
""")
L = T.page_layout()
T.tap(L.next_cx, 690)
assert T.UI.flash.kind == 'next'
gg, rec = mock_gg(); G.on_draw(None, gg)
assert not any(r[1] >= 674 and r[2] > 30 for r in rec['rects']), rec['rects']
thick = [sh for sh in rec['shapes'] if sh[0] == 'line'
         and 674 < sh[2] < 716 and sh[5].line_width == 4]
assert len(thick) == 2, thick  # only the single > , not >>
timers = [c for c in G.AFTER3.values() if c.ms == 1000]
assert timers, [c.ms for c in G.AFTER3.values()]
timers[-1].cb()
assert T.UI.flash is None  # gone after ~1s
L = T.page_layout()
T.tap(L.jump_prev_cx, 690)  # the << glyph
assert T.UI.flash.kind == 'jump_prev'
gg, rec = mock_gg(); G.on_draw(None, gg)
thick = [sh for sh in rec['shapes'] if sh[0] == 'line'
         and 674 < sh[2] < 716 and sh[5].line_width == 4]
assert len(thick) == 4, thick  # both chevrons of <<, nothing else
assert not any(r[1] >= 674 and r[2] > 30 for r in rec['rects'])
lua.execute("ctx.after = nil; AFTER3 = {}")
T.UI.flash = None
# sub-screen geometry mirrors the same equal glyph gaps
T.set_state(lua.table(screen='series', status='', series_rows=many_rows(30),
                      series_page=2))
L = T.page_layout()
assert (L.prev_cx - 5) - (L.jump_prev_cx + 9) == \
    L.label_x - (L.prev_cx + 5) == 28
assert (L.jump_next_cx - 9) - (L.next_cx + 5) == \
    (L.next_cx - 5) - (L.label_x + L.label_w) == 28
assert L.jump_prev_inner_cx - L.jump_prev_outer_cx == 8
print("pressed state no-box/1s + tight glyph gaps OK")

# --- 4. star flips optimistically, reverts on failure/supersede
T.set_series('Test Series', 'SER-1', agg.series)
T.set_state(lua.table(screen='series', status='', series_following=False,
                      series_rows=rows, series_page=1))
R[follow_url] = resp('{}')
lua.execute("DEFER = true")
T.toggle_follow()
assert T.get_following()[0] is True  # flipped while processing
assert T.header_action() == 'star_filled'
assert T.get_flags().follow_pending == 'SER-1'
T.toggle_follow()  # double-tap while processing: ignored
flush_deferred(); lua.execute("DEFER = false")
assert T.get_following()[0] is True
assert T.get_flags().follow_pending is None
R[follow_url] = resp('boom', status=500)
lua.execute("DEFER = true")
T.toggle_follow()
assert T.get_following()[0] is False  # optimistic unfollow
flush_deferred(); lua.execute("DEFER = false")
assert T.get_following()[0] is True  # reverted on failure
assert 'Unfollow failed' in T.get_status(), T.get_status()
R[follow_url] = resp('{}')
lua.execute("DEFER = true")
T.toggle_follow()
assert T.get_following()[0] is False
T.load_recent(0)  # navigation supersedes the toggle request
assert T.get_following()[0] is True  # reverted on supersede
flush_deferred(); lua.execute("DEFER = false")
print("optimistic star flip/revert OK")

# --- 5. Recent fresh open falls back to previous day when empty;
# stepper shows that date and can step forward to the empty day
R[ev_day_url('2025-12-20')] = resp(ev_json([]))
R[ev_day_url('2025-12-19')] = resp(ev_json([]))
R[ev_day_url('2025-12-18')] = resp(ev_json([
    {'details': 'Prepub Publishing', 'launch': '2025-12-18T15:00:00Z',
     'name': 'Beta: Volume 3 Part 5',
     'serie': {'id': 'SER-B', 'title': 'Beta', 'type': 'NOVEL'}}]))
# mock clock is 00:00 UTC, so the default day is Fri Dec 19 (empty):
# fresh open lands on Thu Dec 18
press('Recent')
assert T.get_recent_offset() == -2, T.get_recent_offset()
assert [i.title for i in T.get_home()[0].values()] == ['Beta']
gg, rec = mock_gg(); G.on_draw(None, gg)
assert 'Thu Dec 18' in [t for (x, y, t) in rec['texts']]
strip_y = T.header_bottom() + 23
T.tap(420, strip_y)  # step forward to the empty default day: stays
assert T.get_recent_offset() == -1
assert list(T.get_home()[0].values()) == []
assert 'No prepub releases on Fri Dec 19' in T.get_status()
T.tap(60, strip_y)  # and back to the releases
assert T.get_recent_offset() == -2
assert [i.title for i in T.get_home()[0].values()] == ['Beta']
# explicit load of an empty day never falls back
T.load_recent(0)
assert T.get_recent_offset() == 0
assert 'No prepub releases on Sat Dec 20' in T.get_status()
print("recent previous-day fallback OK")

# --- 6. Browse rail: one dot per gap, adjacent expansion, bold A
T.set_state(lua.table(screen='browse', status='', browse_items=catalog,
                      browse_page=1, browse_done=True))
entries = list(T.rail_entries().values())
assert [e.label for e in entries if e.label] == list('ABDGJMPSVYZ')
assert [e.letter for e in entries if not e.label] == list('CEFHIKLNOQRTUWX')
assert entries[0].cy >= T.list_top() + 20, entries[0].cy
assert entries[-1].cy <= T.list_bottom() - 20, entries[-1].cy
for e in entries:  # every slot, dot or letter, taps to its letter
    assert T.rail_letter_at(e.cy) == e.letter, e.letter
assert entries[0].current is True
gg, rec = mock_gg(); G.on_draw(None, gg)
rail_texts = [(t, lh) for (x, y, t), lh in zip(rec['texts'], rec['text_lh'])
              if x > 420 and len(t) == 1]
assert [t for t, lh in rail_texts] == ['A', 'A'] + list('BDGJMPSVYZ')
assert rail_texts[0][1] == 28  # A bold on load
dots = [sh for sh in rec['shapes']
        if sh[0] == 'circle' and sh[1] > 420 and sh[2] < 716]
assert len(dots) == 8 and all(sh[3] == 3 for sh in dots), dots
# current section a skipped letter: it expands and is bold
T.set_state(lua.table(screen='browse', status='', browse_items=b_first,
                      browse_page=1, browse_done=True))
entries = list(T.rail_entries().values())
assert entries[1].letter == 'B' and entries[1].current is True
assert entries[1].label == 'B'
gg, rec = mock_gg(); G.on_draw(None, gg)
rail_texts = [(t, lh) for (x, y, t), lh in zip(rec['texts'], rec['text_lh'])
              if x > 420 and len(t) == 1]
assert [t for t, lh in rail_texts] == list('A') + ['B', 'B'] + list('CDGJMPSVYZ')
print("rail one-dot/adjacent/padding/bold OK")

# --- 7. MEMORY: bare rows at parse time, retained-field counts
big_desc = 'lorem ipsum dolor sit amet ' * 80  # ~2.2 KB
sr = lua.eval("""{id='SER-M', slug='mem-series', legacyId='leg1',
  title='Memory Series', type='NOVEL', following=true,
  description=%r, synopsis=%r,
  creators={{name='Author M', role='AUTHOR'}},
  latestPart={title='Memory Series: Volume 2 Part 3',
              launch='2025-12-19T00:00:00Z'},
  cover={coverUrl='https://cdn.example/cover.jpg'}}""" % (big_desc, big_desc))
r = T.series_row(sr)
assert row_keys(r) <= {'id', 'slug', 'title', 'sub', 'update_sub',
                       'following', 'read'}, row_keys(r)
assert r.desc is None and retained_bytes(r) < 200, retained_bytes(r)
r2 = T.series_row(sr, True)  # matching rows keep legacy/author only
assert r2.legacy_id == 'leg1' and r2.author_sub == 'Author M'
assert r2.desc is None and retained_bytes(r2) < 250
# memory simulation: 400 catalog rows carrying 2.2 KB descriptions
# retain only bare fields (well under 100 KB of strings total)
total = 0
for i in range(400):
    row = T.series_row(lua.table(
        id='M%d' % i, slug='m%d' % i, title='Series %03d' % i,
        type='NOVEL', description=big_desc,
        creators=lua.table_from([lua.table(name='Author', role='AUTHOR')])))
    assert row.desc is None
    total += retained_bytes(row)
assert total < 100000, total
print("bare series rows OK: 400 rows retain", total, "string bytes")
# volume/part rows: no raw object, no description
agg_mem = _to_lua({'series': {'id': 'SER-M', 'title': 'Memory Series',
                              'type': 'NOVEL', 'description': big_desc},
  'volumes': [{'volume': {'id': 'VOL-M', 'title': 'Memory Series Volume 1',
      'totalParts': 2, 'publishing': '2026-06-20T00:00:00Z',
      'description': big_desc,
      'creators': [{'name': 'Author M', 'role': 'AUTHOR'}],
      'cover': {'coverUrl': 'https://cdn.example/c.jpg'}},
    'parts': [{'id': 'PRT-M1', 'title': 'Memory Series: Volume 1 Part 1',
               'launch': '2025-11-01T00:00:00Z', 'preview': True,
               'description': big_desc}]}]})
mrows = T.build_series_rows(agg_mem, 'SER-M')
vrow = mrows[1]
assert vrow.volume is None and vrow.desc is None
assert row_keys(vrow) <= {'kind', 'title', 'sub', 'read', 'volume_id',
    'series_id', 'total_parts', 'loaded', 'parts_rows', 'publishing',
    'owned', 'creator', 'cover_url', 'vol_num', 'subtitle',
    # v0.4.4 availability: numbers only, never retained part rows
    'avail_count', 'expired_count', 'counted_parts',
    'unreleased_count'}, row_keys(vrow)
assert isinstance(vrow.avail_count, int)
prow_m = list(vrow.parts_rows.values())[0]
assert prow_m.desc is None and retained_bytes(prow_m) < 200
assert T.get_series_desc() == big_desc.strip()  # open series only
# events rows (Recent): no desc/what/part_id/legacy retained
evs = T.parse_events(_to_lua({'events': [{'details': 'Prepub Publishing',
  'launch': '2025-12-19T15:00:00Z', 'name': 'Memory: Volume 1 Part 1',
  'serie': {'id': 'SER-M', 'title': 'Memory', 'type': 'NOVEL',
            'description': big_desc},
  'part': {'id': 'PRT-M1', 'title': 'Memory: Volume 1 Part 1'}}]}))
erow = list(evs.values())[0]
assert erow.desc is None and erow.what is None and erow.part_id is None
assert erow.legacy_id is None and retained_bytes(erow) < 200
print("bare volume/part/event rows OK")

# descriptions load only on the page that shows them
agg_nodesc = {'series': {'id': 'SER-D', 'title': 'Desc Series',
                         'type': 'NOVEL'},
              'volumes': [{'volume': {'id': 'VOL-D', 'totalParts': 1,
                                      'title': 'Desc Series Volume 1',
                                      'publishing': '2026-06-20T00:00:00Z'},
                           'parts': [{'id': 'PRT-D1', 'preview': True,
                                      'title': 'Desc Series: Volume 1 Part 1',
                                      'launch': '2025-11-01T00:00:00Z'}]}]}
R['https://labs.j-novel.club/app/v2/series/SER-D/aggregate?format=json'] = \
    resp(json.dumps(agg_nodesc))
R['https://labs.j-novel.club/app/v2/series/SER-D?format=json'] = \
    resp(json.dumps({'series': {'id': 'SER-D', 'slug': 'desc-series',
        'description': 'Series detail description.'}}))
R['https://labs.j-novel.club/app/v2/volumes/VOL-D?format=json'] = \
    resp(json.dumps({'volume': {'id': 'VOL-D',
        'description': 'Volume detail description.'}}))
R['https://labs.j-novel.club/app/v2/parts/PRT-D1?format=json'] = \
    resp(json.dumps({'part': {'id': 'PRT-D1',
        'description': 'Part detail description.'}}))
R['https://labs.j-novel.club/embed/v2/PRT-D1/data.xhtml'] = resp(part1)
T.open_series('SER-D', 'Desc Series', 'home', False)
assert T.current_desc() == 'Series detail description.', T.current_desc()
tap_row(1)  # volume: description fetched on the volume page
assert T.get_screen() == 'volume'
assert T.current_desc() == 'Volume detail description.', T.current_desc()
tap_row(1)  # part preview: part description fetched on preview page
assert T.get_screen() == 'preview', (T.get_screen(), T.get_status())
gg, rec = mock_gg(); G.on_draw(None, gg)
assert 'Part detail description.' in ' '.join(
    t for (x, y, t) in rec['texts']), rec['texts'][:6]
press('Back'); assert T.get_screen() == 'volume'
press('Back'); assert T.get_screen() == 'series'
assert T.current_desc() == 'Series detail description.'
press('Back')  # leaving the series frees rows + description
assert T.get_series_desc() is None
assert len(list(T.get_series()[0].values())) == 0
print("description-on-page-open + freed on leave OK")

# preview/download release other caches before loading
T.set_state(lua.table(screen='volume', status='', current_vol=rows[1],
                      volume_page=1, browse_items=catalog,
                      search_items=series_items(10),
                      home_items=series_items(10)))
prow1.desc_tried = True
T.start_preview(prow1, rows[1], 'volume')
assert T.get_screen() == 'preview'
assert len(list(T.get_browse()[0].values())) == 0
assert len(list(T.get_home()[0].values())) == 0
press('Back')
T.set_state(lua.table(screen='volume', status='', current_vol=rows[1],
                      volume_page=1, browse_items=catalog,
                      search_items=series_items(10),
                      home_items=series_items(10)))
lua.execute("FILES = {}")
R['https://labs.j-novel.club/embed/v2/PRT-1/data.xhtml'] = resp(part1)
R['https://labs.j-novel.club/embed/v2/PRT-2/data.xhtml'] = resp(part2)
T.start_epub(rows[1])
assert T.get_screen() == 'done', T.get_status()
assert len(list(T.get_browse()[0].values())) == 0
assert len(list(T.get_home()[0].values())) == 0
print("preview/download release other caches OK")

# any download/preview error resets flags; navigation always works
lua.execute("FILES = {}")
R['https://labs.j-novel.club/embed/v2/PRT-2/data.xhtml'] = \
    resp('gone', status=403)
T.set_state(lua.table(screen='volume', status='', current_vol=rows[1],
                      volume_page=1, series_rows=rows, series_page=1))
T.start_epub(rows[1])
flags = T.get_flags()
assert not flags.epub_job and not flags.dl_progress \
    and not flags.dl_pending and flags.busy is None \
    and not flags.pending and flags.loading is None, flags
assert 'Nothing was saved' in T.get_status()
T.tap(40, 40)  # header back still works after failed download
assert T.get_screen() == 'series', T.get_screen()
R['https://labs.j-novel.club/embed/v2/PRT-1/data.xhtml'] = \
    resp('nope', status=403)
prow1.desc_tried = True
T.set_state(lua.table(screen='volume', status='', current_vol=rows[1],
                      volume_page=1))
T.start_preview(prow1, rows[1], 'volume')
flags = T.get_flags()
assert T.get_screen() == 'volume'
assert flags.loading is None and flags.busy is None \
    and not flags.dl_pending and not flags.epub_job, flags
assert 'Preview failed' in T.get_status()
T.tap(40, 40)
assert T.get_screen() == 'series'
# stale in-progress flag (the on-device stuck navigation): tap recovers
T.set_state(lua.table(screen='volume', status='', current_vol=rows[1],
                      volume_page=1, series_rows=rows, series_page=1))
T.set_stale_download()
T.tap(40, 40)
assert T.get_screen() == 'series', T.get_screen()
flags = T.get_flags()
assert not flags.epub_job and not flags.dl_progress, flags
print("error/stale flag reset + navigation OK")
# measure cache is capped
for i in range(600):
    T.measure('small', 'unique string number %d' % i)
assert T.get_measure_cache_n() <= 400, T.get_measure_cache_n()
print("measure cache capped OK:", T.get_measure_cache_n())

# --- 8. error popup auto-dismisses after 20s
lua.execute("""
AFTER3 = {}
ctx.after = function(self, ms, cb)
  AFTER3[#AFTER3 + 1] = {ms = ms, cb = cb}
end
""")
T.set_state(lua.table(screen='home', status='Preview failed: HTTP 403',
                      home_mode='follows', home_items=lua.table(),
                      home_page=1))
T.UI.status_seen = None
gg, rec = mock_gg(); G.on_draw(None, gg)
calls = [c for c in G.AFTER3.values() if c.ms == 20000]
assert len(calls) == 1, [c.ms for c in G.AFTER3.values()]
calls[0].cb()
assert T.get_status() is None
lua.execute("ctx.after = nil; AFTER3 = {}")
print("error popup 20s OK")

# --- 9. completion: spaced separate lines, Exit app below text
T.set_series('Test Series', 'SER-1', agg.series)
T.set_state(lua.table(screen='done', status='',
                      done_msg='Volume 1 saved to Downloads\n'
                               'Parts 1-2 of 3\n'
                               'Exit the app to open it from your Bookshelf.'))
gg, rec = mock_gg(); G.on_draw(None, gg)
segs = [(x, y, t) for (x, y, t) in rec['texts']
        if t.startswith(('Volume 1 saved', 'Parts 1-2', 'Exit the app to'))]
assert len(segs) == 3, rec['texts']
assert segs[1][1] - segs[0][1] >= 56, segs  # spread, separate lines
assert segs[2][1] - segs[1][1] >= 56, segs
assert list(T.get_buttons().values()) == []  # no bottom bar
L = T.done_layout()
box = (L.exit.x, L.exit.y, L.exit.w, L.exit.h)
assert box in rec['rects'], rec['rects']
assert box[0] + box[2] / 2 == 240  # screen-centered
assert box[1] > segs[2][1] + 28  # below the text, not bottom-anchored
assert any(t == 'Exit app' for (x, y, t) in rec['texts'])
print("completion spaced lines + Exit app OK:", segs, box)

# --- 10. settings wrap/spacing/footer (also covered above)
L = T.settings_layout()
assert all(l.x + len(l.text) * 9 <= 456 for l in L.lines.values())
assert any('jpazer' in l.text for l in L.lines.values())
print("settings layout within margins OK")

# ================= v0.4.2 =================
lua.execute("ctx.after = nil; DEFER = false")
T.UI.flash = None; T.UI.rail_target = None
T.UI.loading = None

# --- 1. rail expansion states: at D, C and E visible; one dot/gap
T.set_state(lua.table(screen='browse', status='', browse_items=catalog,
                      browse_page=1, browse_done=True))
T.UI.rail_target = 'D'
entries = list(T.rail_entries().values())
assert [e.label for e in entries if e.label] == list('ACDEGJMPSVYZ'), \
    [e.label for e in entries if e.label]
dots = list(T.rail_dots().values())
assert len(dots) == 8, [(d.letter, d.cy) for d in dots]
# dot between A and C sits on B's slot; D-E adjacent, no dot there
assert dots[0].letter == 'B' and dots[0].cy == entries[1].cy
assert all(d.letter not in 'CDE' for d in dots)
T.UI.rail_target = 'Z'
entries = list(T.rail_entries().values())
assert [e.label for e in entries if e.label] == list('ADGJMPSVYZ')
assert entries[25].current is True and entries[24].label == 'Y'
T.UI.rail_target = None
# empty/loading Browse: A highlighted on load
T.set_state(lua.table(screen='browse', status='',
                      browse_items=lua.table(), browse_page=1,
                      browse_done=False))
assert T.rail_current() == 'A'
entries = list(T.rail_entries().values())
assert entries[0].current is True and entries[1].label == 'B'
gg, rec = mock_gg(); G.on_draw(None, gg)
rail_texts = [(t, lh) for (x, y, t), lh in zip(rec['texts'], rec['text_lh'])
              if x > 420 and len(t) == 1]
assert rail_texts[0] == ('A', 28), rail_texts[:3]
print("rail expansion states + A on load OK")

# --- 2. rail is TAP ONLY (v0.4.4: drag removed, it broke the
# app); down/move do nothing, tap jumps, paging swipes still work
assert 'rail_drag' not in src and 'rail_zone' not in src
T.set_state(lua.table(screen='browse', status='', browse_items=catalog,
                      browse_page=1, browse_done=True))
entries = list(T.rail_entries().values())
def pointer(phase, x, y, gesture=None):
    ev = lua.table(type='pointer', phase=phase, x=x, y=y)
    if gesture: ev.gesture = gesture
    return G.on_input(None, ev)
pointer('down', 452, entries[0].cy)
pointer('move', 452, entries[12].cy)  # slide to M: no drag state
assert T.UI.rail_drag is None
assert T.rail_current() != 'M'  # highlight does not follow
assert T.get_browse()[1] == 1  # and no jump
pointer('move', 452, entries[20].cy)
assert T.get_browse()[1] == 1
# a tap (down+up) on the rail jumps to that letter
pointer('down', 452, entries[12].cy)
pointer('up', 452, entries[12].cy, gesture='tap')
gg, rec = mock_gg(); G.on_draw(None, gg)
assert any(t.startswith('M title') for (x, y, t) in rec['texts']), \
    rec['texts'][:6]
entries = list(T.rail_entries().values())
pointer('down', 452, entries[6].cy)
pointer('up', 452, entries[6].cy, gesture='tap')
gg, rec = mock_gg(); G.on_draw(None, gg)
assert any(t.startswith('G title') for (x, y, t) in rec['texts'])
# paging swipes still work, including starting on the rail
page_before = T.get_browse()[1]
pointer('up', 452, entries[6].cy, gesture='swipe_left')
assert T.get_browse()[1] == page_before + 1
pointer('up', 200, 400, gesture='swipe_right')
assert T.get_browse()[1] == page_before
print("rail tap-only (no drag) + paging swipes OK")

# --- 3. header back arrow: series/volume/preview/desc, fat zone
T.set_series('Test Series', 'SER-1', agg.series)
T.set_state(lua.table(screen='volume', status='', current_vol=rows[1],
                      volume_page=1, series_rows=rows, series_page=1))
T.tap(40, 40)
assert T.get_screen() == 'series', T.get_screen()
T.set_state(lua.table(screen='desc', status=''))
T.tap(88, 40)  # edge of the fat zone
assert T.get_screen() == 'series', T.get_screen()
# bottom row on sub-screens is pagination only (no back there)
T.set_state(lua.table(screen='series', status='',
                      series_rows=many_rows(30), series_page=2))
T.tap(30, 754)  # far left bottom: << jump, not back
assert T.get_screen() == 'series'
L = T.page_layout()
assert L.center_x == 240 and L.gap == 28  # centered, bigger gaps
print("header back + bottom pagination-only OK")

# --- 4. Settings About footer exact text/order/placement
T.set_state(lua.table(screen='settings', status='', token='<redacted>'))
L = T.settings_layout()
footer = list(L.footer.values())
assert [l.text for l in footer] == [
    'Version 0.5.0', 'Developed by jpazer',
    'Built in conjunction with Muse (Meta AI)'], \
    [l.text for l in footer]
assert T.C.VERSION == '0.5.0'
assert footer[0].y > L.logout.y + L.logout.h
assert footer[-1].y + 22 <= 716  # above nav
gg, rec = mock_gg(); G.on_draw(None, gg)
texts = [t for (x, y, t) in rec['texts']]
for t in ('Version 0.5.0', 'Developed by jpazer',
          'Built in conjunction with Muse (Meta AI)'):
    assert t in texts, texts
assert not any('pair-programming' in t for t in texts)
print("settings About footer OK")


# ================= v0.4.3 =================
lua.execute("ctx.after = nil; DEFER = false; REFUSE_WRITES = {}")
T.set_state(lua.table(status='', folder='Downloads'))

# --- 1. volume rows: arc-distinguishing titles + available counts
bookworm = lua.eval("""{series={id='SER-BW',title='Ascendance of a Bookworm',type='NOVEL'},
 volumes={
  {volume={id='BW-1',title='Ascendance of a Bookworm: Part 1 Volume 1',totalParts=8,publishing='2026-06-20T00:00:00Z'},
   parts={{id='BW1P1',title='x Part 1',launch='2025-11-01T00:00:00Z',preview=true}}},
  {volume={id='BW-2',title='Ascendance of a Bookworm: Part 1 Volume 2',totalParts=8,publishing='2026-06-20T00:00:00Z'},parts={}},
  {volume={id='BW-3',title='Ascendance of a Bookworm: Part 2 Volume 1',totalParts=10,publishing='2020-03-20T00:00:00Z'},
   parts={{id='BW3P1',title='x Part 1',launch='2019-11-01T00:00:00Z',preview=false},
          {id='BW3P2',title='x Part 2',launch='2019-11-08T00:00:00Z',preview=false}}},
  {volume={id='BW-4',title='Ascendance of a Bookworm: Part 2 Volume 2',totalParts=2,publishing='2026-06-20T00:00:00Z'},
   parts={{id='BW4P1',title='x Part 1',launch='2025-11-01T00:00:00Z',preview=true},
          {id='BW4P2',title='x Part 2',launch='2025-11-08T00:00:00Z',preview=true}}},
  {volume={id='BW-5',title='Ascendance of a Bookworm: Volume 9',subtitle='Side Stories',totalParts=3,publishing='2026-06-20T00:00:00Z'},parts={}},
  {volume={id='BW-6',title='Ascendance of a Bookworm: Volume 10',totalParts=4,publishing='2026-06-20T00:00:00Z'},
   parts={{id='BW6P1',title='x Part 1',launch='2999-01-01T00:00:00Z',preview=false}}}}}""")
T.set_series('Ascendance of a Bookworm', 'SER-BW', bookworm.series)
bw = list(T.build_series_rows(bookworm, 'SER-BW').values())
labels = [T.row_label(r) for r in bw]
assert labels == ['Part 1 Volume 1', 'Part 1 Volume 2',
                  'Part 2 Volume 1', 'Part 2 Volume 2',
                  'Volume 9 \u00b7 Side Stories', 'Volume 10'], labels
assert len(set(labels)) == len(labels)  # no indistinguishable rows
subs = [r.sub for r in bw]
assert subs == ['1 of 8 available \u00b7 ongoing', '8 parts',
                '0 of 10 available \u00b7 all expired',
                '2 of 2 available \u00b7 completed', '3 parts',
                '0 of 4 available \u00b7 ongoing'], subs
# bare rows: subtitle is a string, no raw volume object retained
assert bw[4].subtitle == 'Side Stories' and bw[4].volume is None
print("bookworm arc labels + available counts OK:", labels, subs)

# --- 2. content fills freed bottom space; pagination unmoved,
# equal 8px spacing above it
T.set_state(lua.table(screen='volume', status='', current_vol=bw[0],
                      volume_page=1))
assert T.list_bottom() == 716 - 8, T.list_bottom()
T.set_state(lua.table(screen='home', status='', home_mode='follows'))
assert T.list_bottom() == 674 - 8, T.list_bottom()  # above page strip
# v0.4.4: busy/status are popup overlays; neither reserves room
T.set_state(lua.table(screen='volume', status='some error', busy=False))
assert T.list_bottom() == 708
T.set_state(lua.table(busy='Loading parts...'))
assert T.list_bottom() == 708, T.list_bottom()
P = T.popup_layout()
assert P is not None and P.busy is True and P.close is None, P
assert P.text == 'Loading parts...'
T.set_state(lua.table(busy=False, status=''))
assert T.popup_layout() is None  # busy popup hides when done
print("content fill / pagination spacing OK")

# --- 3. popup: bordered blank-background overlay, x, 20s
assert T.C.STATUS_MS == 20000
T.set_state(lua.table(screen='home', status='Browse failed: boom'))
P = T.popup_layout()
assert P is not None and P.x == 24 and P.w == 432
assert P.y == (800 - P.h) // 2  # screen-centered (v0.4.5)
gg, rec = mock_gg(); G.on_draw(None, gg)
assert (P.x, P.y, P.w, P.h) in rec['rects']
fills = [r for r, o in zip(rec['rects'], rec['rect_opts'])
         if o is not None and getattr(o, 'fill', None)
         and getattr(o, 'color', None) == 0]
assert (P.x, P.y, P.w, P.h) in fills  # blank background
x_lines = [sh for sh in rec['shapes'] if sh[0] == 'line'
           and sh[1] > P.close.x and sh[2] < P.y + 56]
assert len(x_lines) >= 2, x_lines  # the x
T.tap(P.close.x + 26, P.close.y + 28)
assert T.get_status() is None
print("popup overlay/x OK")

# --- 4. folder choice: only Downloads/Documents/Public valid
assert [T.valid_folder(f) for f in
        ('Downloads', 'Documents', 'Public', 'Books', 'Nope')] == \
    [True, True, True, False, False]
L = T.settings_layout()
assert [b.name for b in L.folder_buttons.values()] == \
    ['Downloads', 'Documents', 'Public']
T.set_state(lua.table(screen='settings', status='', folder='Public'))
gg, rec = mock_gg(); G.on_draw(None, gg)
assert T.settings_layout().folder == 'Public'
T.set_state(lua.table(folder='Downloads', status=''))
print("folder choice set OK")


# ================= v0.4.4 =================
lua.execute("ctx.after = nil; DEFER = false; REFUSE_WRITES = {}")
T.UI.title_expanded = None; T.UI.title_expanded_key = None
assert T.C.VERSION == '0.5.0'
assert json.load(open('/home/hatch/workspace/jnovel-inkapp/app/manifest.json'))['version'] == '0.5.0'

# --- 1. availability bug: series reply has volumes+totalParts but
# NO parts (aggregate failed -> /volumes fallback). Counts are
# fetched per volume, counts only, part rows stripped.
R['https://labs.j-novel.club/app/v2/series/SER-X/aggregate?format=json'] = \
    resp('gone', status=500)
R['https://labs.j-novel.club/app/v2/series/SER-X/volumes?limit=100&format=json'] = \
    resp(json.dumps({'volumes': [
        {'id': 'VOL-X', 'title': 'X Series: Part 1 Volume 1',
         'totalParts': 8, 'publishing': '2026-06-20T00:00:00Z'},
        {'id': 'VOL-Y', 'title': 'X Series: Part 2 Volume 1',
         'totalParts': 3, 'publishing': '2020-03-20T00:00:00Z'}]}))
R['https://labs.j-novel.club/app/v2/series/SER-X?format=json'] = \
    resp(json.dumps({'series': {'id': 'SER-X', 'slug': 'x-series'}}))
R['https://labs.j-novel.club/app/v2/volumes/VOL-X/parts?limit=100&format=json'] = \
    resp(json.dumps({'parts': [
        {'id': 'X-P1', 'title': 'x Part 1', 'preview': True,
         'launch': '2025-11-01T00:00:00Z'}] + [
        {'id': 'X-P%d' % i, 'title': 'x Part %d' % i, 'preview': False,
         'launch': '2999-01-01T00:00:00Z'} for i in range(2, 9)]}))
R['https://labs.j-novel.club/app/v2/volumes/VOL-Y/parts?limit=100&format=json'] = \
    resp(json.dumps({'parts': [
        {'id': 'Y-P%d' % i, 'title': 'y Part %d' % i, 'preview': False,
         'launch': '2019-11-01T00:00:00Z'} for i in range(1, 4)]}))
T.open_series('SER-X', 'X Series', 'home', False)
xrows = list(T.get_series()[0].values())
assert [r.sub for r in xrows] == ['1 of 8 available \u00b7 ongoing',
                                  '0 of 3 available \u00b7 all expired'], \
    [r.sub for r in xrows]
assert [r.avail_count for r in xrows] == [1, 0]
assert all(len(list(r.parts_rows.values())) == 0 for r in xrows)  # stripped
assert all(r.loaded is False for r in xrows)  # tap still fetches parts
print("availability counts fetched+stripped OK:", [r.sub for r in xrows])
# direct expiry field on a part also counts as expired
avail, expired, counted, unrel = T.count_parts(_to_lua([
    {'id': 'E1', 'title': 'e Part 1', 'launch': '2025-11-01T00:00:00Z',
     'expiration': '2025-12-01T00:00:00Z', 'preview': False},
    {'id': 'E2', 'title': 'e Part 2', 'launch': '2025-11-01T00:00:00Z',
     'preview': True}]), 'SER-X', xrows[0])
assert (avail, expired, counted, unrel) == (1, 1, 2, 0), (avail, expired, counted, unrel)
# count-fetch failure: bare "N parts", no error popup, no stuck flags
R['https://labs.j-novel.club/app/v2/series/SER-Z/aggregate?format=json'] = \
    resp(json.dumps({'series': {'id': 'SER-Z', 'title': 'Z Series',
                                'type': 'NOVEL'},
                     'volumes': [{'volume': {
                         'id': 'VOL-Z', 'title': 'Z Series Volume 1',
                         'totalParts': 8,
                         'publishing': '2026-06-20T00:00:00Z'}}]}))
R['https://labs.j-novel.club/app/v2/series/SER-Z?format=json'] = \
    resp(json.dumps({'series': {'id': 'SER-Z'}}))
R['https://labs.j-novel.club/app/v2/volumes/VOL-Z/parts?limit=100&format=json'] = \
    resp('boom', status=500)
T.open_series('SER-Z', 'Z Series', 'home', False)
zrows = list(T.get_series()[0].values())
assert [r.sub for r in zrows] == ['8 parts'], [r.sub for r in zrows]
assert not T.get_status(), T.get_status()
flags = T.get_flags()
assert flags.busy is None and not flags.pending and flags.loading is None
print("availability count failure is silent + unstuck OK")

# --- 2. description header: whole title, smaller font, no truncation
long_desc_title = ('The Extremely Long Series Title That Keeps Going '
                   'And Going Volume 12')
T.set_series(long_desc_title, 'SER-L', None)
T.set_state(lua.table(screen='series', status='',
                      series_desc='A description body. ' * 20,
                      series_rows=lua.table(), series_page=1))
T.open_desc()
assert T.get_screen() == 'desc'
gg, rec = mock_gg(); G.on_draw(None, gg)
head = [(t, lh) for (x, y, t), lh in zip(rec['texts'], rec['text_lh'])
        if y < T.header_bottom()]
joined_head = ' '.join(t for (t, lh) in head)
assert long_desc_title in joined_head, head
assert '~' not in joined_head, head
assert all(lh == 28 for (t, lh) in head if t in long_desc_title), head
print("desc header whole title smaller font OK:", head)
press('Back'); assert T.get_screen() == 'series'

# --- 3. preview header: series + volume near "Part N preview"
T.set_series('A Very Long Series Name Indeed', 'SER-P', None)
pvol = lua.table(kind='vol', title='A Very Long Series Name Indeed: '
                 'Part 3 Volume 7', volume_id='VOL-P', total_parts=8,
                 parts_rows=lua.table())
ppart = lua.table(kind='part', title='Volume 7 Part 2', num=2,
                  part_id='PRT-P2')
T.set_state(lua.table(screen='preview', status='', menu_part=ppart,
                      menu_vol=pvol, menu_back='volume',
                      preview_pages=lua.table_from(
                          [lua.table_from(['hello'])]),
                      preview_page=1))
htitle, hsub = T.current_header()
assert htitle == 'Part 2 preview', htitle
assert hsub == 'A Very Long Series Name Indeed\nPart 3 Volume 7', hsub
gg, rec = mock_gg(); G.on_draw(None, gg)
head = ' '.join(t for (x, y, t) in rec['texts'] if y < T.header_bottom())
assert 'Part 2 preview' in head and 'Part 3 Volume 7' in head, head
print("preview header series+volume OK:", htitle, '/', hsub)

# --- 4. preview text fills above pagination; desc reserve page 1 only
pages, capped = T.preview_paginate(long_paras, 100)
plens = [len(list(pg.values())) for pg in pages.values()]
assert len(plens) == 5 and capped is True
assert plens[1] > plens[0], plens  # pages 2+ reclaim the desc space
assert plens[1] == plens[2] == plens[3], plens
T.set_state(lua.table(preview_pages=pages, preview_page=2))
gg, rec = mock_gg(); G.on_draw(None, gg)
text_ys = [y for (x, y, t) in rec['texts'] if t.startswith('word')]
assert text_ys and max(text_ys) + 28 <= 708, text_ys
assert max(text_ys) > 620, text_ys  # fills down to the pagination
print("preview fill above pagination OK:", plens, max(text_ys))

# --- 5. top title tap expands/collapses; back/star zones excluded;
# list rows unchanged
T.set_series(long_desc_title, 'SER-L', None)
T.set_state(lua.table(screen='series', status='', series_following=False,
                      series_rows=lua.table_from([lua.table(
                          kind='vol', title=long_desc_title,
                          sub='8 parts', volume_id='VOL-L',
                          parts_rows=lua.table())]),
                      series_page=1, series_desc=False))
gg, rec = mock_gg(); G.on_draw(None, gg)
head = ' '.join(t for (x, y, t) in rec['texts'] if y < T.header_bottom())
assert '~' in head, head  # truncated before tap
T.tap(220, 40)  # title area, between back arrow and star
assert T.UI.title_expanded is True
gg, rec = mock_gg(); G.on_draw(None, gg)
head = ' '.join(t for (x, y, t) in rec['texts'] if y < T.header_bottom())
assert long_desc_title in head and '~' not in head.split('8 parts')[0], head
row_texts = [t for (x, y, t) in rec['texts'] if y >= T.header_bottom()]
assert any(t.endswith('~') for t in row_texts), row_texts  # rows unchanged
T.tap(220, 40)  # tap again collapses
assert T.UI.title_expanded is None
gg, rec = mock_gg(); G.on_draw(None, gg)
head = ' '.join(t for (x, y, t) in rec['texts'] if y < T.header_bottom())
assert '~' in head, head
# star zone does not expand (it toggles follow instead)
R['https://labs.j-novel.club/app/v2/me/follow/SER-L?format=json'] = \
    resp('no', status=500)
T.tap(436, 40)
assert T.UI.title_expanded is None and T.get_screen() == 'series'
T.set_state(lua.table(status=''))
print("title tap expand/collapse + zones OK")

# --- 6. ALL bottom status text is the popup: busy (no x, hides
# when done), notice/error (x + 20s covered above)
T.set_state(lua.table(screen='home', status='', home_mode='follows',
                      home_items=lua.table(), home_page=1,
                      busy='Loading followed series...'))
P = T.popup_layout()
assert P is not None and P.busy is True and P.close is None
gg, rec = mock_gg(); G.on_draw(None, gg)
assert (P.x, P.y, P.w, P.h) in rec['rects']
fills = [r for r, o in zip(rec['rects'], rec['rect_opts'])
         if o is not None and getattr(o, 'fill', None)
         and getattr(o, 'color', None) == 0]
assert (P.x, P.y, P.w, P.h) in fills  # blank background
assert any(t == 'Loading followed series...' for (x, y, t) in rec['texts'])
x_lines = [sh for sh in rec['shapes'] if sh[0] == 'line'
           and sh[1] > P.x + P.w - 52 and P.y < sh[2] < P.y + 56]
assert not x_lines, x_lines  # no x on the busy popup
assert T.list_bottom() == 674 - 8  # content not shrunk by busy
T.set_state(lua.table(busy=False))
assert T.popup_layout() is None  # auto-hides when done
T.set_state(lua.table(status='Logged in.'))
P = T.popup_layout()
assert P is not None and P.close is not None and P.busy is None
T.tap(P.close.x + 26, P.close.y + 28)
assert T.get_status() is None
print("busy/notice popup style OK")

# --- 7. Settings radio rows + exact bookshelf line + centered
# Log out + spacing; removed lines stay removed
T.set_state(lua.table(screen='settings', status='', token='<redacted>',
                      folder='Documents'))
L = T.settings_layout()
btns = list(L.folder_buttons.values())
assert [b.name for b in btns] == ['Downloads', 'Documents', 'Public']
assert [b.selected for b in btns] == [False, True, False]
assert all(b.label_x > b.cx + b.r for b in btns)  # circle + label rows
assert all(b.h >= 42 for b in btns)  # usable tap rows
assert L.logout.x + L.logout.w // 2 == 240  # centered
gg, rec = mock_gg(); G.on_draw(None, gg)
texts = [t for (x, y, t) in rec['texts']]
joined = ' '.join(texts)
assert 'Open downloaded books from the Xteink Bookshelf.' in joined, joined
assert 'EPUBs save to the' not in joined, joined
assert 'Logging out removes' not in joined, joined
circles = [(sh[1], sh[2], sh[3], getattr(sh[4], 'fill', None))
           for sh in rec['shapes'] if sh[0] == 'circle']
for b in btns:  # an outline circle per radio row
    assert any(cx == b.cx and cy == b.cy and r == b.r
               for (cx, cy, r, f) in circles), (b.name, circles)
sel = btns[1]
assert any(cx == sel.cx and cy == sel.cy and r == 5 and f
           for (cx, cy, r, f) in circles), circles  # filled dot
assert not any(cx == btns[0].cx and cy == btns[0].cy and r == 5
               for (cx, cy, r, f) in circles), circles
fact_ys = [y for (x, y, t) in rec['texts'] if 'Bookshelf' in t]
save_ys = [y for (x, y, t) in rec['texts'] if t == 'Save EPUBs to:']
assert save_ys and fact_ys and save_ys[0] - fact_ys[-1] >= 48, \
    (fact_ys, save_ys)  # clear space after text before controls
# tapping a radio row selects + persists (default Downloads logic kept)
T.tap(btns[2].cx, btns[2].cy)
assert T.get_folder() == 'Public'
assert 'folder=Public' in (G.STORAGE['config.txt'] or '')
T.set_state(lua.table(folder='Downloads', status=''))
footer = list(T.settings_layout().footer.values())
assert [l.text for l in footer] == [
    'Version 0.5.0', 'Developed by jpazer',
    'Built in conjunction with Muse (Meta AI)']
print("settings radios/bookshelf/centered logout OK")

# --- 8. Browse window: 10 pages at a time, no whole catalog,
# pagination current/total-known (v0.4.8; window crash fix v0.4.7)
def browse_chunk(letter, n, last):
    return resp(json.dumps({
        'series': [{'id': '%s-%03d' % (letter, i), 'type': 'NOVEL',
                    'title': '%s title %03d' % (letter, i)}
                   for i in range(n)],
        'pagination': {'limit': 50, 'lastPage': last}}))
base = 'https://labs.j-novel.club/app/v2/series?limit=50&skip=%d&format=json'
R[base % 0] = browse_chunk('A', 50, False)
R[base % 50] = browse_chunk('B', 50, False)
R[base % 100] = browse_chunk('C', 10, True)
T.free_browse()
T.set_state(lua.table(status='', followed_state='known',
                      browse_sort='AZ'))
lua.execute("DEFER = true; DEFERRED = {}; REQUESTS = {}")
T.open_browse()
assert T.get_screen() == 'browse' and T.get_loading() == 'browse'
assert len(list(T.get_browse()[0].values())) == 0
assert T.current_header()[1] == 'Sort: A-Z'
def flush_one():
    lua.execute('local d = table.remove(DEFERRED, 1); d.cb(ctx, d.resp)')
flush_one()  # first 50 land; window not full yet, still loading
assert len(list(T.get_browse()[0].values())) == 0
flush_one()  # second 50: window fills 10 pages and installs
lua.execute("DEFER = false")
items, bpage, bdone = T.get_browse()
n_items = len(list(items.values()))
assert T.browse_local_count() == 10, T.browse_local_count()
assert n_items < 100, n_items  # trimmed to 10 pages, not catalog
assert not bdone and bpage == 1
assert T.page_layout().label == '1/10+'  # total-known, more may exist
assert T.rail_current() == 'A'
reqs = [u for u in G.REQUESTS.values() if 'skip=' in u]
assert not any('skip=100' in u for u in reqs), reqs  # C not fetched
gg, rec = mock_gg(); G.on_draw(None, gg)
assert any(t.startswith('A title') for (x, y, t) in rec['texts'])
print("browse 10-page window OK:", n_items, "items held")

# --- 9. no rail-drag code remains at all
assert 'rail_drag' not in src and "phase == 'move'" not in src
print("no rail drag code OK")


# ================= v0.4.5 =================
lua.execute("ctx.after = nil; DEFER = false; REFUSE_WRITES = {}")
T.UI.title_expanded = None; T.UI.title_expanded_key = None
assert T.C.VERSION == '0.5.0'
assert json.load(open('/home/hatch/workspace/jnovel-inkapp/app/manifest.json'))['version'] == '0.5.0'

# --- 1. popup centered on screen (busy + error), x still closes
T.set_state(lua.table(screen='home', status='', home_mode='follows',
                      home_items=lua.table(), home_page=1,
                      busy='Loading followed series...'))
P = T.popup_layout()
assert P is not None and P.y == (800 - P.h) // 2, (P.y, P.h)
assert P.x == (480 - P.w) // 2
T.set_state(lua.table(busy=False, status='Something failed.'))
P = T.popup_layout()
assert P is not None and P.y == (800 - P.h) // 2 and P.close is not None
assert P.close.y == P.y
T.tap(P.close.x + 26, P.close.y + 28)
assert T.get_status() is None
print("popup screen-centered OK")

# --- 2. preview sub-header: series line 1, volume line 2,
# each truncated to fit one line
long_series = 'An Extremely Long Series Name That Will Not Fit'
T.set_series(long_series, 'SER-PV', None)
pvol2 = lua.table(kind='vol', title=long_series +
                  ': Part 12 Volume 34 With Extra Words',
                  volume_id='VOL-PV', total_parts=8,
                  parts_rows=lua.table())
ppart2 = lua.table(kind='part', title='Volume 34 Part 2', num=2,
                   part_id='PRT-PV2')
T.set_state(lua.table(screen='preview', status='', menu_part=ppart2,
                      menu_vol=pvol2, menu_back='volume',
                      preview_pages=lua.table_from(
                          [lua.table_from(['hello'])]),
                      preview_page=1))
htitle, hsub = T.current_header()
assert hsub.count('\n') == 1, hsub
HL = T.current_header_layout(htitle, hsub)
sub_lines = list(HL.sub_lines.values())
assert len(sub_lines) == 2, sub_lines
assert sub_lines[0].startswith('An Extremely Long Series'), sub_lines
assert sub_lines[1].startswith('Part 12 Volume 34'), sub_lines
assert all(len(l) * 9 <= HL.width for l in sub_lines), sub_lines
print("preview sub-header two truncated lines OK:", sub_lines)

# --- 4. Settings radio rows tighter, still fat targets
T.set_state(lua.table(screen='settings', status='', token='tok',
                      folder='Downloads'))
btns = list(T.settings_layout().folder_buttons.values())
steps = [btns[i + 1].y - btns[i].y for i in range(len(btns) - 1)]
assert steps == [44, 44], steps  # was 52, tighter still v0.4.7
assert all(b.h == 42 for b in btns)
print("radio rows tighter OK:", steps)

# --- 5. busy collisions: foreground retry, background yield,
# no user-facing "busy"
lua.execute("""
ORIG_NET_REQUEST = ctx.net.request
BUSY_LEFT = 0
BUSY_VIA_CB = false
ctx.net.request = function(self, opts, cb)
  if BUSY_LEFT > 0 then
    BUSY_LEFT = BUSY_LEFT - 1
    if BUSY_VIA_CB then cb(ctx, {error = 'busy'}); return {} end
    return nil, 'busy'
  end
  return ORIG_NET_REQUEST(self, opts, cb)
end
AFTER5 = {}
ctx.after = function(self, ms, cb)
  AFTER5[#AFTER5 + 1] = {ms = ms, cb = cb}
end
""")
def run_timers():
    lua.execute("while #AFTER5 > 0 do "
                "local t = table.remove(AFTER5, 1); t.cb() end")
R[ev_day_url('2025-12-19')] = resp(ev_json([
    {'details': 'Prepub Publishing', 'launch': '2025-12-19T15:00:00Z',
     'name': 'Beta: Volume 3 Part 5',
     'serie': {'id': 'SER-B', 'title': 'Beta', 'type': 'NOVEL'}}]))
T.set_state(lua.table(followed_state='known', followed_keys=lua.table(),
                      screen='home', status=''))
lua.execute("STORAGE['recent-cache.txt'] = nil")
lua.execute("BUSY_LEFT = 2; BUSY_VIA_CB = false")
T.load_recent(-1)
assert T.get_loading() == 'home' and not T.get_status()  # retrying
run_timers()
assert [i.title for i in T.get_home()[0].values()] == ['Beta']
assert not T.get_status(), T.get_status()
lua.execute("BUSY_LEFT = 1; BUSY_VIA_CB = true")
T.load_recent(-1)
run_timers()
assert [i.title for i in T.get_home()[0].values()] == ['Beta']
assert not T.get_status(), T.get_status()
# retries exhausted: plain words, never "busy" (no cache:
# cached rows would stay up quietly instead)
lua.execute("STORAGE['recent-cache.txt'] = nil")
lua.execute("BUSY_LEFT = 999; BUSY_VIA_CB = false")
T.load_recent(-1)
run_timers()
st = T.get_status() or ''
assert 'occupied' in st and 'busy' not in st.lower(), st
assert T.get_loading() is None
lua.execute("BUSY_LEFT = 0")
print("busy retry (refusal + callback + exhausted) OK:", st)

# background counting yields to navigation, resumes on return
lua.execute("DEFER = true; DEFERRED = {}")
cnt_row = lua.table(kind='vol', title='Yield Series Volume 1',
                    sub='8 parts', volume_id='VOL-YLD',
                    total_parts=8, parts_rows=lua.table())
T.set_series('Yield Series', 'SER-YLD', None)
T.set_state(lua.table(screen='series', status='',
                      series_rows=lua.table_from([cnt_row]),
                      series_page=1, series_desc='d'))
R['https://labs.j-novel.club/app/v2/volumes/VOL-YLD/parts?limit=100&format=json'] = \
    resp(json.dumps({'parts': [
        {'id': 'YLD-P1', 'title': 'y Part 1', 'preview': True,
         'launch': '2025-11-01T00:00:00Z'}]}))
T.count_availability(T.get_gen(), 'SER-YLD')
assert lua.eval('#DEFERRED') == 1  # count request in flight
T.load_recent(-1)  # user navigates: counting must yield
flush_deferred()
assert [i.title for i in T.get_home()[0].values()] == ['Beta']
assert not T.get_status(), T.get_status()  # no busy error
assert cnt_row.avail_count is None and cnt_row.count_tried is None
lua.execute("DEFER = false")
T.set_state(lua.table(screen='series', status='',
                      series_rows=lua.table_from([cnt_row]),
                      series_page=1))
T.count_availability(T.get_gen(), 'SER-YLD')  # resume on return
assert cnt_row.avail_count == 1 and '1 of' in cnt_row.sub and 'available' in cnt_row.sub
print("background counting yields + resumes OK")
lua.execute("ctx.net.request = ORIG_NET_REQUEST; ctx.after = nil")

# --- 6. availability: visible page first, file cache + TTL,
# volume page always fresh-checks
def parts_json(n_avail, n_total, prefix):
    return json.dumps({'parts': [
        {'id': '%s-P%d' % (prefix, i), 'title': 'x Part %d' % i,
         'preview': i <= n_avail,
         'launch': '2025-11-01T00:00:00Z' if i <= n_avail
                   else '2999-01-01T00:00:00Z'}
        for i in range(1, n_total + 1)]})
many_vols = [{'id': 'VOL-M%02d' % i,
              'title': 'Many Series Volume %d' % i, 'totalParts': 8,
              'publishing': '2026-06-20T00:00:00Z'}
             for i in range(1, 21)]
R['https://labs.j-novel.club/app/v2/series/SER-MANY/aggregate?format=json'] = \
    resp(json.dumps({'series': {'id': 'SER-MANY',
                                'title': 'Many Series',
                                'type': 'NOVEL'},
                     'volumes': [{'volume': v} for v in many_vols]}))
R['https://labs.j-novel.club/app/v2/series/SER-MANY?format=json'] = \
    resp(json.dumps({'series': {'id': 'SER-MANY',
                                'description': 'Many books.'}}))
for i in range(1, 21):
    R['https://labs.j-novel.club/app/v2/volumes/VOL-M%02d/parts?limit=100&format=json' % i] = \
        resp(parts_json(1, 8, 'M%02d' % i))
lua.execute("STORAGE['avail-cache.txt'] = nil; REQUESTS = {}")
T.open_series('SER-MANY', 'Many Series', 'home', False)
mrows = list(T.get_series()[0].values())
visible_n = len(list(T.page_rows(T.get_series()[0], 1,
                                 'series_rows').values()))
counted = [r for r in mrows if r.avail_count is not None]
assert 0 < visible_n < 20, visible_n
assert len(counted) == visible_n, (len(counted), visible_n)
assert all(r.sub == '8 parts' for r in mrows[visible_n:])
part_reqs = [u for u in G.REQUESTS.values() if '/parts?' in u]
assert len(part_reqs) == visible_n, part_reqs
cache_txt = G.STORAGE['avail-cache.txt'] or ''
assert 'VOL-M01\t1\t0\t8\t8\t' in cache_txt, cache_txt[:200]
print("visible-page-first counting OK:", visible_n, "of 20")
# paging counts the next page's volumes
T.page_step(1)
mrows = list(T.get_series()[0].values())
counted2 = [r for r in mrows if r.avail_count is not None]
assert len(counted2) > visible_n, (len(counted2), visible_n)
print("paging counts next page OK:", len(counted2))
# reopen: page 1 counts come from the file cache, no refetch
lua.execute("REQUESTS = {}")
T.open_series('SER-MANY', 'Many Series', 'home', False)
mrows = list(T.get_series()[0].values())
assert all(r.avail_count == 1 for r in mrows[:visible_n])
part_reqs = [u for u in G.REQUESTS.values() if '/parts?' in u]
assert part_reqs == [], part_reqs
print("cache applied on reopen, no refetch OK")
# TTL: stale entry ignored, fresh entry applied
now_epoch = 1766188800
ttl = T.C.AVAIL_TTL
for epoch, expect in ((now_epoch - ttl - 60, None),
                      (now_epoch - 60, 3)):
    lua.execute("STORAGE['avail-cache.txt'] = %r" %
                ('VOL-TTL\t3\t5\t8\t8\t%d\t0\n' % epoch))
    trows = T.build_series_rows(_to_lua({'volumes': [
        {'id': 'VOL-TTL', 'title': 'TTL Series Volume 1',
         'totalParts': 8}]}), 'SER-TTL')
    T.avail_cache_apply(trows)
    assert trows[1].avail_count == expect, (epoch, trows[1].avail_count)
# cache file bounded: 700 in-memory entries flush to <=600 lines
lua.execute("""
__TEST.UI.avail_cache = {}
for i = 1, 700 do
  __TEST.UI.avail_cache['VOL-CAP' .. i] =
    {avail=1, expired=0, counted=8, total=8, epoch=1766188800 - i}
end
""")
T.avail_cache_flush()
lines = [l for l in (G.STORAGE['avail-cache.txt'] or '').splitlines() if l]
assert 0 < len(lines) <= 600, len(lines)
lua.execute("__TEST.UI.avail_cache = {}")
print("cache TTL + bounded file OK:", len(lines), "lines")
# volume page fresh-check: a purchased part becomes readable
buy_row = lua.table(kind='vol', title='Buy Series Volume 1',
                    sub='1 part · all expired', volume_id='VOL-BUY',
                    total_parts=1, loaded=True, avail_count=0,
                    expired_count=1, counted_parts=1,
                    parts_rows=lua.table_from([lua.table(
                        kind='part', title='Buy Part 1', num=1,
                        part_id='BUY-P1', locked=True,
                        note='expired 2025-12-01')]))
T.set_series('Buy Series', 'SER-BUY', None)
T.set_state(lua.table(screen='series', status='',
                      series_rows=lua.table_from([buy_row]),
                      series_page=1))
R['https://labs.j-novel.club/app/v2/volumes/VOL-BUY/parts?limit=100&format=json'] = \
    resp(parts_json(1, 1, 'BUY'))
R['https://labs.j-novel.club/app/v2/volumes/VOL-BUY?format=json'] = \
    resp(json.dumps({'volume': {'id': 'VOL-BUY'}}))
T.open_volume(buy_row)
assert T.get_screen() == 'volume'
prows = list(buy_row.parts_rows.values())
assert len(prows) == 1 and not prows[0].locked  # purchase seen
assert buy_row.avail_count == 1
assert 'VOL-BUY\t1\t' in (G.STORAGE['avail-cache.txt'] or '')
# failed refresh keeps the rows already shown, quietly
R['https://labs.j-novel.club/app/v2/volumes/VOL-BUY/parts?limit=100&format=json'] = \
    resp('boom', status=500)
T.set_state(lua.table(screen='series', status=''))
T.open_volume(buy_row)
assert len(list(buy_row.parts_rows.values())) == 1
assert not T.get_status(), T.get_status()
print("volume fresh-check (purchase + failed refresh) OK")

# --- 7. Recent: swipe/side buttons roll days at first/last page
def evs(day, n, prefix):
    return resp(ev_json([
        {'details': 'Prepub Publishing',
         'launch': day + 'T15:00:00Z',
         'name': '%s: Volume 1 Part %d' % (prefix, i),
         'serie': {'id': 'SER-%s%d' % (prefix, i),
                   'title': '%s %02d' % (prefix, i),
                   'type': 'NOVEL'}}
        for i in range(1, n + 1)]))
R[ev_day_url('2025-12-19')] = evs('2025-12-19', 30, 'Fri')
R[ev_day_url('2025-12-18')] = evs('2025-12-18', 30, 'Thu')
R[ev_day_url('2025-12-20')] = evs('2025-12-20', 2, 'Sat')
T.set_state(lua.table(followed_state='known', followed_keys=lua.table(),
                      screen='home', status=''))
T.load_recent(-1)
assert T.get_recent_offset() == -1 and T.get_home()[0] is not None
pages_fri = T.page_layout().count
assert pages_fri > 1
T.page_step(-1)  # first page -> previous day, lands on its last page
assert T.get_recent_offset() == -2, T.get_recent_offset()
assert T.page_layout().page == T.page_layout().count > 1
T.page_step(1)  # last page -> next day, first page
assert T.get_recent_offset() == -1 and T.page_layout().page == 1
T.page_jump(1)
assert T.page_layout().page == pages_fri
swipe('swipe_left')  # last page swipe -> today (1 page, no strip)
assert T.get_recent_offset() == 0
assert len(list(T.get_home()[0].values())) == 2
T.page_step(1)  # today is the end: no rollover past it
assert T.get_recent_offset() == 0
swipe('swipe_down')  # down = prev: first page -> yesterday last page
assert T.get_recent_offset() == -1
assert T.page_layout().page == pages_fri
key('right')  # side button: last page -> today
assert T.get_recent_offset() == 0
print("recent day rollover OK")

# --- 3. Browse loading popup: hides once first pages are in,
# returns for a not-yet-loaded page, hides when it lands
lua.execute("DEFER = true; DEFERRED = {}")
T.free_browse()
aitems = lua.table_from([
    lua.table(id='A-%03d' % i, title='A title %03d' % i, sub='')
    for i in range(50)])
T.set_state(lua.table(screen='browse', status='', browse_items=aitems,
                      browse_page=1, browse_skip=50, browse_done=False,
                      browse_seen=lua.table(), followed_state='known',
                      busy='Loading series...'))
assert T.page_layout().count >= 3
assert T.popup_layout() is None  # first pages in: quiet
T.UI.browse_letter = 'Z'  # jump target not loaded yet
assert T.popup_layout() is not None
T.UI.browse_letter = None
assert T.popup_layout() is None
# page past the loaded end: popup returns, turn lands on arrival
T.set_state(lua.table(browse_page=T.page_layout().count))
R[base % 50] = browse_chunk('B', 50, False)
R[base % 100] = browse_chunk('C', 10, True)
page_before = T.get_browse()[1]
T.browse_next()
assert T.UI.browse_wait is True
assert T.popup_layout() is not None
flush_deferred()  # window lands: turn applies, popup hides
assert T.UI.browse_wait is None
assert T.get_browse()[1] == page_before + 1
lua.execute("DEFER = false")
T.set_state(lua.table(busy=False, status=''))
print("browse loading popup hide/return OK")

# --- 8+9+10. ring: volume download only, steps per file;
# completion series name in body, header just "EPUB saved"
ring_part = ('<html><body><h1>Part 1</h1><p>Text.</p>'
             '<img src="https://cdn.j-novel.club/pub/img/800/webp/r/a.jpg">'
             '<img src="https://cdn.j-novel.club/pub/img/800/webp/r/b.jpg">'
             '</body></html>')
R['https://labs.j-novel.club/embed/v2/PRT-R1/data.xhtml'] = resp(ring_part)
set_binary_resp('https://cdn.j-novel.club/pub/img/800/jpg/r/a.jpg', JPEG_LUA)
set_binary_resp('https://cdn.j-novel.club/pub/img/800/jpg/r/b.jpg', JPEG_LUA)
set_binary_resp('https://cdn.j-novel.club/pub/img/800/jpg/r/cover.jpg', JPEG_LUA)
agg_ring = lua.eval("""{series={id='SER-R',title='Ring Series',type='NOVEL'},
 volumes={{volume={id='VOL-R',title='Ring Series Volume 1',totalParts=1,
   publishing='2026-06-20T00:00:00Z',
   cover={coverUrl='https://cdn.j-novel.club/pub/img/800/webp/r/cover.jpg'}},
  parts={{id='PRT-R1',title='Ring Series: Volume 1 Part 1',
          launch='2025-11-01T00:00:00Z',preview=true}}}}}""")
T.set_series('Ring Series', 'SER-R', agg_ring.series)
ring_row = T.build_series_rows(agg_ring, 'SER-R')[1]
R['https://labs.j-novel.club/app/v2/volumes/VOL-R?format=json'] = \
    resp(json.dumps({'volume': {'id': 'VOL-R'}}))
lua.execute("DEFER = true; DEFERRED = {}; FILES = {}")
T.set_state(lua.table(screen='volume', status='', current_vol=ring_row,
                      volume_page=1))
T.start_epub(ring_row)  # volume download: ring on
assert T.UI.dl_progress is not None and T.UI.dl_progress.ring is True
fracs = []
while lua.eval('#DEFERRED'):
    flush_one()
    if T.UI.dl_progress is not None:
        fracs.append(T.UI.dl_progress.frac)
lua.execute("DEFER = false")
assert T.get_screen() == 'done', (T.get_screen(), T.get_status())
# per-file steps: cover, part text, 2 illustrations -> several
# distinct intermediate fractions for a single available part
mid = sorted(set(f for f in fracs if 0 < f < 1))
assert len(mid) >= 2, fracs
assert fracs == sorted(fracs), fracs
print("ring per-file steps OK:", fracs)
# completion: full series name in body, header has no series name
assert T.current_header() == ('EPUB saved', ''), T.current_header()
done = T.get_done()
assert done.startswith('Ring Series\nVolume 1 saved to '), done
gg, rec = mock_gg(); G.on_draw(None, gg)
head_texts = [t for (x, y, t) in rec['texts'] if y < T.header_bottom()]
body_texts = [t for (x, y, t) in rec['texts'] if y >= T.header_bottom()]
assert 'EPUB saved' in head_texts and 'Ring Series' not in head_texts
assert 'Ring Series' in body_texts, body_texts
print("completion series in body OK:", done.splitlines()[:2])

# ================= v0.4.7 =================
assert T.C.VERSION == '0.5.0'
assert json.load(open('/home/hatch/workspace/jnovel-inkapp/app/manifest.json'))['version'] == '0.5.0'
lua.execute("ctx.after = nil; DEFER = false")

# --- 1. popup padding roomier
T.set_state(lua.table(screen='home', status='Something failed.',
                      home_mode='follows', home_items=lua.table(),
                      home_page=1, busy=False))
P = T.popup_layout()
assert P.pad == 24 and T.C.POPUP_PAD == 24, P.pad
assert P.h == 24 * 2 + len(list(P.lines.values())) * P.lh - 2
gg, rec = mock_gg(); G.on_draw(None, gg)
ptext = [(x, y) for (x, y, t) in rec['texts']
         if t == 'Something failed.']
assert ptext and ptext[0] == (P.x + 24, P.y + 24), ptext
print("popup padding OK:", P.pad)

# --- 2. description reserve: fixed height + skeleton, rows
# never move when the text arrives (short or long)
def vol_rows(n, prefix):
    return lua.table_from([
        lua.table(kind='vol', title='%s Volume %d' % (prefix, i),
                  sub='8 parts', volume_id='%s-%d' % (prefix, i),
                  total_parts=8, parts_rows=lua.table())
        for i in range(1, n + 1)])
T.set_series('Reserve Series', 'SER-RES', None)
T.UI.series_desc_tried = None; T.UI.series_desc_loading = None
T.set_state(lua.table(screen='series', status='',
                      series_rows=vol_rows(10, 'Reserve'),
                      series_page=1, series_desc=False))
assert T.desc_reserved()
top_loading = T.list_top()
assert top_loading == T.header_bottom() + 16 + 5 * 22 + 4 * 2 + 16
gg, rec = mock_gg(); G.on_draw(None, gg)
skel = [r for r in rec['rects']
        if T.header_bottom() < r[1] < top_loading]
assert len(skel) == 5, skel  # skeleton lines in the reserve
row_y_loading = T.row_y(1)[0]
T.set_state(lua.table(series_desc='Short.'))
T.UI.series_desc_tried = True
assert T.list_top() == top_loading
assert T.row_y(1)[0] == row_y_loading  # short desc: no shift
T.set_state(lua.table(series_desc='Word ' * 200))
assert T.list_top() == top_loading
assert T.row_y(1)[0] == row_y_loading  # long desc: no shift
# confirmed no description collapses the reserve
T.set_state(lua.table(series_desc=False))
assert not T.desc_reserved()
assert T.list_top() == T.header_bottom()
# volume screen: same reserve while its description loads
vres = lua.table(kind='vol', title='Reserve Volume 1', sub='8 parts',
                 volume_id='VOL-RES', total_parts=8,
                 parts_rows=lua.table_from([
                     lua.table(kind='part', title='Part 1', num=1,
                               part_id='RES-P1')]))
T.set_state(lua.table(screen='volume', status='',
                      current_vol=vres, volume_page=1))
assert T.desc_reserved()
vtop = T.list_top()
vres.desc = 'Short volume description.'
vres.desc_tried = True
assert T.list_top() == vtop
vres.desc = None  # tried, none exists: collapse
assert not T.desc_reserved()
assert T.list_top() == T.header_bottom()
print("description reserve + skeleton OK: top", top_loading)

# --- 3. volume descriptions prefetch visible+next pages,
# bounded, yields to navigation
pf_vols = [{'id': 'VOL-PF%02d' % i,
            'title': 'Prefetch Series Volume %d' % i,
            'totalParts': 8, 'publishing': '2026-06-20T00:00:00Z'}
           for i in range(1, 21)]
R['https://labs.j-novel.club/app/v2/series/SER-PF/aggregate?format=json'] = \
    resp(json.dumps({'series': {'id': 'SER-PF',
                                'title': 'Prefetch Series',
                                'type': 'NOVEL',
                                'description': 'Series text.'},
                     'volumes': [{'volume': v} for v in pf_vols]}))
for i in range(1, 21):
    R['https://labs.j-novel.club/app/v2/volumes/VOL-PF%02d/parts?limit=100&format=json' % i] = \
        resp(parts_json(1, 8, 'PF%02d' % i))
    R['https://labs.j-novel.club/app/v2/volumes/VOL-PF%02d?format=json' % i] = \
        resp(json.dumps({'volume': {
            'id': 'VOL-PF%02d' % i,
            'description': 'Volume %d text.' % i}}))
lua.execute("STORAGE['avail-cache.txt'] = nil; REQUESTS = {}")
T.open_series('SER-PF', 'Prefetch Series', 'home', False)
pf_rows = list(T.get_series()[0].values())
pf_visible = len(list(T.page_rows(T.get_series()[0], 1,
                                  'series_rows').values()))
pf_next = len(list(T.page_rows(T.get_series()[0], 2,
                               'series_rows').values()))
pf_want = pf_visible + pf_next
assert all(r.desc for r in pf_rows[:pf_want]), \
    [bool(r.desc) for r in pf_rows]
assert all(not r.desc and not r.desc_tried
           for r in pf_rows[pf_want:])
desc_reqs = [u for u in G.REQUESTS.values()
             if '/volumes/VOL-PF' in u and '/parts?' not in u]
assert len(desc_reqs) == pf_want, desc_reqs
print("volume desc prefetch visible+next OK:", pf_want, "of 20")
# bounded: trim keeps visible/next, strips the rest
for r in pf_rows:
    r.desc = r.desc or 'held'
    r.desc_tried = True
T.trim_volume_descs()
held = [r for r in pf_rows if r.desc]
assert len(held) <= T.C.DESC_PREFETCH_MAX, len(held)
assert all(r.desc for r in pf_rows[:pf_want])
print("volume desc bound OK:", len(held), "held")
# yields: navigation supersedes a prefetch; it resumes after
lua.execute("DEFER = true; DEFERRED = {}")
yld_rows = vol_rows(3, 'YieldDesc')
T.set_series('YieldDesc Series', 'SER-YD', None)
T.UI.series_desc_tried = True
T.set_state(lua.table(screen='series', status='',
                      series_rows=yld_rows, series_page=1,
                      series_desc='d', followed_state='known',
                      followed_keys=lua.table()))
for i in range(1, 4):
    R['https://labs.j-novel.club/app/v2/volumes/YieldDesc-%d?format=json' % i] = \
        resp(json.dumps({'volume': {'id': 'YieldDesc-%d' % i,
                                    'description': 'yd %d' % i}}))
T.prefetch_volume_descs(T.get_gen(), 'SER-YD')
assert lua.eval('#DEFERRED') == 1
T.load_recent(-1)  # user navigates away mid-prefetch
flush_deferred()
yld = list(yld_rows.values())
assert not yld[0].desc and not yld[0].desc_tried  # retryable
lua.execute("DEFER = false")
T.set_state(lua.table(screen='series', status='',
                      series_rows=yld_rows, series_page=1))
T.prefetch_volume_descs(T.get_gen(), 'SER-YD')
assert all(r.desc for r in yld)
print("volume desc prefetch yields + resumes OK")

# --- 4. Followed cache: instant render, silent refresh in
# place (page preserved), bounded, owner-checked
cache_rows = lua.table_from([
    lua.table(id='SER-C%02d' % i, slug='c%02d' % i,
              title='Cached %02d' % i, sub='Author C',
              author_sub='Author C', following=True)
    for i in range(1, 31)])
T.follows_cache_write(cache_rows)
assert 'Cached 01' in G.STORAGE['follows-cache.txt']
R['https://labs.j-novel.club/app/v2/series?limit=100&skip=0&format=json'] = \
    resp(json.dumps({'series': [
        {'id': 'SER-C%02d' % i, 'title': 'Fresh %02d' % i,
         'type': 'NOVEL',
         'creators': [{'name': 'Author F', 'role': 'AUTHOR'}]}
        for i in range(1, 31)], 'pagination': {'lastPage': True}}))
for _a, _b in [('2025-12-13','2025-12-15'), ('2025-12-15','2025-12-17'),
               ('2025-12-17','2025-12-19'), ('2025-12-19','2025-12-21')]:
    R[ev_range_url(_a, _b)] = resp(ev_json([]))
lua.execute("DEFER = true; DEFERRED = {}")
T.set_state(lua.table(screen='home', status='', home_mode='follows',
                      followed_state='unknown'))
T.load_follows()
assert T.get_loading() is None  # no skeleton over cached rows
assert T.popup_layout() is None  # silent: no busy popup
assert [i.title for i in T.get_home()[0].values()][:2] == \
    ['Cached 01', 'Cached 02']
T.page_step(1)  # user pages while the refresh runs
page_during = T.page_layout().page
assert page_during == 2
flush_deferred()
lua.execute("DEFER = false")
assert [i.title for i in T.get_home()[0].values()][:2] == \
    ['Fresh 01', 'Fresh 02']
assert T.page_layout().page == page_during  # updated in place
assert 'Fresh 01' in G.STORAGE['follows-cache.txt']
print("followed cache instant + silent refresh OK")
# bounded + another account's cache is ignored
T.follows_cache_write(lua.table_from([
    lua.table(id='SER-B%d' % i, title='Bound %d' % i, sub='')
    for i in range(150)]))
assert len(list(T.follows_cache_read()[0].values())) == 100
lua.execute("STORAGE['follows-cache.txt'] = "
            "'owner\\tsomeone-else\\t1766188800\\n"
            "SER-X\\t\\t\\tOther\\t\\t\\t\\t0\\n'")
assert T.follows_cache_read() is None
print("followed cache bounded + owner check OK")

# --- 4b. Recent cache: today/yesterday instant, stale day
# rolls off, bounded
today, yesterday = T.recent_cache_dates()
assert (today, yesterday) == ('2025-12-20', '2025-12-19')
T.recent_cache_write(yesterday, lua.table_from([
    lua.table(id='SER-RC', title='Cached Recent', sub='Volume 1 Part 1',
              following=True)]))
T.recent_cache_write(today, lua.table_from([
    lua.table(id='SER-RT', title='Cached Today', sub='Volume 2 Part 1')]))
assert [r.title for r in T.recent_cache_read(yesterday)[0].values()] == \
    ['Cached Recent']
assert [r.title for r in T.recent_cache_read(today)[0].values()] == \
    ['Cached Today']  # writing today kept yesterday
assert T.recent_cache_read('2025-12-18') is None  # rolled off
before = G.STORAGE['recent-cache.txt']
T.recent_cache_write('2025-12-18', lua.table_from([
    lua.table(id='SER-OLD', title='Old', sub='x')]))
assert G.STORAGE['recent-cache.txt'] == before  # stale day not kept
R[ev_day_url('2025-12-19')] = resp(ev_json([
    {'details': 'Prepub Publishing', 'launch': '2025-12-19T15:00:00Z',
     'name': 'Fresh Recent: Volume 1 Part 2',
     'serie': {'id': 'SER-RC', 'title': 'Fresh Recent',
               'type': 'NOVEL'}}]))
lua.execute("DEFER = true; DEFERRED = {}")
T.set_state(lua.table(screen='home', status='',
                      followed_state='known',
                      followed_keys=lua.table()))
T.load_recent(-1)
assert T.get_loading() is None and T.popup_layout() is None
assert [i.title for i in T.get_home()[0].values()] == ['Cached Recent']
flush_deferred()
lua.execute("DEFER = false")
assert [i.title for i in T.get_home()[0].values()] == ['Fresh Recent']
assert 'Fresh Recent' in G.STORAGE['recent-cache.txt']
assert 'Cached Today' in G.STORAGE['recent-cache.txt']
T.recent_cache_write(yesterday, lua.table_from([
    lua.table(id='SER-RB%d' % i, title='Bound %d' % i, sub='x')
    for i in range(150)]))
assert len(list(T.recent_cache_read(yesterday)[0].values())) == 100
print("recent cache instant + day roll + bounded OK")

# --- 5. logout clears account caches (download history stays)
lua.execute("STORAGE['follows-cache.txt'] = 'x'; "
            "STORAGE['recent-cache.txt'] = 'x'; "
            "STORAGE['avail-cache.txt'] = 'x'")
T.set_state(lua.table(screen='settings', status='', token='tok'))
T.log_out()
assert G.STORAGE['follows-cache.txt'] is None
assert G.STORAGE['recent-cache.txt'] is None
assert G.STORAGE['avail-cache.txt'] is None
assert T.get_screen() == 'login'
print("logout clears account caches OK")

# ================= v0.4.7 =================
assert T.C.VERSION == '0.5.0'
assert json.load(open('/home/hatch/workspace/jnovel-inkapp/app/manifest.json'))['version'] == '0.5.0'
lua.execute("ctx.after = nil; DEFER = false")

# --- 1. Recent sub-lines keep arc/part prefix
assert T.event_what('The Water Magician: Arc 2 Volume 1 Part 14') == \
    'Arc 2 Volume 1 Part 14'
assert T.event_what('Bookworm: Part 1 Volume 1 Part 8') == \
    'Part 1 Volume 1 Part 8'
assert T.event_what('Plain: Volume 3 Part 5') == 'Volume 3 Part 5'
arc_rows = T.parse_events(lua.eval("""{events={
  {details='Prepub Publishing', launch='2025-12-19T15:00:00Z',
   name='The Water Magician: Arc 2 Volume 1 Part 14',
   serie={id='SER-WM', title='The Water Magician', type='NOVEL'}},
  {details='Prepub Publishing', launch='2025-12-19T14:00:00Z',
   name='Bookworm: Part 2 Volume 1 Part 3',
   serie={id='SER-BW', title='Bookworm', type='NOVEL'}},
  {details='Prepub Publishing', launch='2025-12-19T13:00:00Z',
   name='Plain Series: Volume 3 Part 5',
   serie={id='SER-PL', title='Plain Series', type='NOVEL'}}}}"""))
assert [r.sub for r in arc_rows.values()] == [
    'Arc 2 Volume 1 Part 14', 'Part 2 Volume 1 Part 3',
    'Volume 3 Part 5'], [r.sub for r in arc_rows.values()]
print("recent arc/part sub-lines OK")

# --- 2. Browse window: prefetch on last page, next swaps,
# back refetches earlier window, rail scan discards windows
cat_titles = (['A title %03d' % i for i in range(90)]
              + ['M title %03d' % i for i in range(90)]
              + ['Z title %03d' % i for i in range(70)])
def cat_resp(skip):
    chunk = cat_titles[skip:skip + 50]
    return resp(json.dumps({
        'series': [{'id': 'CAT-%03d' % (skip + i), 'type': 'NOVEL',
                    'title': t} for i, t in enumerate(chunk)],
        'pagination': {'limit': 50,
                       'lastPage': skip + 50 >= len(cat_titles)}}))
for sk in (0, 50, 90, 140, 180, 230):
    R[base % sk] = cat_resp(sk)
T.free_browse()
T.set_state(lua.table(status='', followed_state='known',
                      browse_sort='AZ'))
lua.execute("REQUESTS = {}")
T.open_browse()
items, bpage, bdone = T.get_browse()
assert T.browse_local_count() == 10 and bpage == 1
assert len(list(items.values())) == 90  # one window held
assert list(items.values())[0].title.startswith('A title')
assert T.UI.browse_next_window is None  # no prefetch yet
T.page_jump(1)  # last loaded page: prefetches the next window
assert T.get_browse()[1] == 10
assert T.page_layout().label == '10/20+'  # prefetch grew total-known
assert T.UI.browse_next_window is not None
T.browse_next()  # swaps the prefetched window in
items, bpage, bdone = T.get_browse()
assert bpage == 11 and T.browse_local_page() == 1
assert list(items.values())[0].title.startswith('M title')
assert len(list(items.values())) == 90  # old window freed
T.browse_prev()  # back past window: refetch earlier, land last
items, bpage, bdone = T.get_browse()
assert bpage == 10, bpage
assert list(items.values())[0].title.startswith('A title')
# rail jump to Z scans M window (discarded) into the Z window
assert T.browse_jump('Z') is True
items, bpage, bdone = T.get_browse()
assert list(items.values())[0].title.startswith('Z title')
assert len(list(items.values())) == 70 and bdone is True
assert T.UI.browse_total_pages == 28, T.UI.browse_total_pages
gg, rec = mock_gg(); G.on_draw(None, gg)
assert any(t.startswith('Z title') for (x, y, t) in rec['texts'])
print("browse window prefetch/swap/back-refetch/rail-scan OK")

# --- 3. Browse sort toggle A-Z / Newest + fraction rail
strip = T.browse_strip_layout()
opts = list(strip.options.values())
assert [o.label for o in opts] == ['A-Z', 'Newest']
assert opts[0].selected and not opts[1].selected
T.tap(opts[1].x + opts[1].w // 2, opts[1].y + opts[1].h // 2)
assert T.UI.browse_sort == 'NEWEST'
assert 'browse_sort=NEWEST' in (G.STORAGE['config.txt'] or '')
assert T.current_header()[1] == 'Sort: Newest'
assert T.get_browse()[1] == 1  # reloaded from the start
entries = list(T.rail_entries().values())
assert len(entries) == 26  # as many spots as the A-Z rail
assert [e.label for e in entries] == ['+'] + ['.'] * 24 + ['-']
assert [e.frac for e in entries] == [i / 25 for i in range(26)]
assert entries[0].current is True  # + bold at the start
assert list(T.rail_dots().values()) == []
assert T.rail_fraction_at(entries[13].cy) == 13 / 25
# half jump learns total pages by scanning, lands mid-catalog
assert T.browse_fraction(0.5) is True
assert T.UI.browse_total_pages == 28
assert T.get_browse()[1] == 14, T.get_browse()[1]
assert T.browse_fraction(1) is True
assert T.get_browse()[1] == 28  # - = end, last page
assert T.browse_fraction(0) is True
assert T.get_browse()[1] == 1  # + = start
# toggle back to A-Z via the strip
strip = T.browse_strip_layout()
opts = list(strip.options.values())
assert opts[1].selected
T.tap(opts[0].x + opts[0].w // 2, opts[0].y + opts[0].h // 2)
assert T.UI.browse_sort == 'AZ'
assert T.current_header()[1] == 'Sort: A-Z'
entries = list(T.rail_entries().values())
assert entries[0].letter == 'A' and entries[0].current is True
print("browse sort toggle + fraction rail OK")

# --- 4. skeleton lines faint grey + thin
T.set_series('Skel Series', 'SER-SK', None)
T.UI.series_desc_tried = None; T.UI.series_desc_loading = None
T.set_state(lua.table(screen='series', status='',
                      series_rows=vol_rows(3, 'Skel'),
                      series_page=1, series_desc=False))
gg, rec = mock_gg(); G.on_draw(None, gg)
skel_opts = [o for r, o in zip(rec['rects'], rec['rect_opts'])
             if T.header_bottom() < r[1] < T.list_top()]
assert len(skel_opts) == 5, skel_opts
assert all(o.color == T.C.SKELETON_COLOR and o.line_width == 1
           for o in skel_opts), [(o.color, o.line_width)
                                 for o in skel_opts]
T.set_state(lua.table(screen='browse', status='', loading='browse',
                      browse_items=lua.table(), browse_page=1,
                      browse_base_page=1))
gg, rec = mock_gg(); G.on_draw(None, gg)
list_skel = [o for r, o in zip(rec['rects'], rec['rect_opts'])
             if r[1] > T.list_top()
             and getattr(o, 'color', None) == T.C.SKELETON_COLOR]
assert len(list_skel) >= 10 and all(
    o.line_width == 1 for o in list_skel), len(list_skel)
T.set_state(lua.table(loading=False, status=''))
print("skeleton grey OK:", T.C.SKELETON_COLOR)


# ================= v0.4.8 =================
assert T.C.VERSION == '0.5.0'
assert json.load(open('/home/hatch/workspace/jnovel-inkapp/app/manifest.json'))['version'] == '0.5.0'
lua.execute("ctx.after = nil; DEFER = false")

# --- 1. Newest rail: 26 spots, evenly spaced fractions
T.set_state(lua.table(screen='browse', status='', browse_sort='NEWEST',
                      browse_page=14, browse_base_page=11))
T.UI.browse_total_pages = 28
entries = list(T.rail_entries().values())
assert len(entries) == 26
assert [e.label for e in entries] == ['+'] + ['.'] * 24 + ['-']
assert [e.frac for e in entries] == [i / 25 for i in range(26)]
cys = [e.cy for e in entries]
assert all(b > a for a, b in zip(cys, cys[1:]))
gaps = [b - a for a, b in zip(cys, cys[1:])]
assert max(gaps) - min(gaps) <= 1, gaps  # evenly spaced
assert entries[12].current is True  # page 14/28 -> nearest 12/25
assert T.rail_fraction_at(entries[0].cy) == 0
assert T.rail_fraction_at(entries[25].cy) == 1
T.UI.browse_total_pages = None
print("newest rail 26 spots OK")

# --- 2. Browse pagination current/total-known with +
T.free_browse()
T.set_state(lua.table(screen='browse', status='', browse_sort='AZ',
                      browse_items=lua.table_from([
                          lua.table(id='K1', title='Known One', sub='')]),
                      browse_page=1, browse_base_page=1,
                      browse_done=False, followed_state='known'))
T.UI.browse_windows = lua.table_from([
    lua.table(start_skip=0, base_page=1, pages=10)])
assert T.browse_known_total() == (10, False)
assert T.page_layout().label == '1/10+'
T.UI.browse_windows = lua.table_from([
    lua.table(start_skip=0, base_page=1, pages=10),
    lua.table(start_skip=90, base_page=11, pages=10)])
assert T.browse_known_total() == (20, False)
assert T.page_layout().label == '1/20+'  # total grows as windows load
T.UI.browse_total_pages = 28
assert T.browse_known_total() == (28, True)
assert T.page_layout().label == '1/28'  # end known: no +
T.UI.browse_total_pages = None
T.UI.browse_windows = None
print("browse pagination total-known OK")

# --- 3. popup timing: errors 20s, notices 5s
assert T.C.STATUS_MS == 20000 and T.C.NOTICE_MS == 5000
for txt in ('Browse failed: boom', 'Follow failed: HTTP 500',
            'Error: draw', 'EPUB failed writing: io_error',
            'The Documents folder is not available to this app.'):
    assert T.status_ms(txt) == 20000, txt
for txt in ('Following this series.', 'Unfollowed.', 'Logged in.',
            'Logged out.', 'No followed novel series.',
            'Still loading parts...',
            'No prepub releases on Sat Dec 19.'):
    assert T.status_ms(txt) == 5000, txt
lua.execute("AFTER48 = {}; ctx.after = function(self, ms, cb) "
            "AFTER48[#AFTER48 + 1] = {ms = ms, cb = cb} end")
T.set_state(lua.table(screen='home', status='Following this series.',
                      home_mode='follows', home_items=lua.table(),
                      home_page=1, busy=False))
T.UI.status_seen = None
gg, rec = mock_gg(); G.on_draw(None, gg)
assert [a.ms for a in G.AFTER48.values()] == [5000]
lua.execute("AFTER48 = {}")
T.set_state(lua.table(status='Browse failed: boom'))
gg, rec = mock_gg(); G.on_draw(None, gg)
assert [a.ms for a in G.AFTER48.values()] == [20000]
lua.execute("ctx.after = nil; AFTER48 = {}")
T.set_state(lua.table(status=''))
print("popup error/notice timing OK")

# --- 4. Followed sub-lines survive cache + silent refresh
# (regression: rows showed no sub-line at all on-device)
today48, yesterday48 = T.recent_cache_dates()
T.recent_cache_write(yesterday48, lua.table_from([
    lua.table(id='SER-AMAZING', slug='amazing',
              title='The Amazing Village Creator',
              sub='Volume 6 Part 8', following=True)]))
T.follows_cache_write(lua.table_from([
    lua.table(id='SER-HEIR', slug='heir',
              title='Heir to a Monstermancer',
              sub='Volume 3 Part 5 \u00b7 yesterday',
              update_sub='Volume 3 Part 5 \u00b7 yesterday',
              update_part_id='PRT-HEIR', following=True),
    lua.table(id='SER-AMAZING', slug='amazing',
              title='The Amazing Village Creator', sub='',
              following=True)]))
# cache round-trips the update sub-line + part id
cached48 = list(T.follows_cache_read()[0].values())
assert cached48[0].sub == 'Volume 3 Part 5 \u00b7 yesterday'
assert cached48[0].update_sub == 'Volume 3 Part 5 \u00b7 yesterday'
assert cached48[0].update_part_id == 'PRT-HEIR'
# pre-v0.4.8 8-field cache lines still read with sub-lines
G.STORAGE['follows-cache.txt'] = (
    'owner\treader\t1766188800\n'
    'SER-OLD\told\t\tOld Series\tVolume 1 Part 2 \u00b7 yesterday'
    '\t\tVolume 1 Part 2 \u00b7 yesterday\t0\n')
old48 = list(T.follows_cache_read()[0].values())
assert old48[0].update_sub == 'Volume 1 Part 2 \u00b7 yesterday'
assert old48[0].update_part_id is None
# restore the two-row cache, then refresh with events failing
T.follows_cache_write(lua.table_from([
    lua.table(id='SER-HEIR', slug='heir',
              title='Heir to a Monstermancer',
              sub='Volume 3 Part 5 \u00b7 yesterday',
              update_sub='Volume 3 Part 5 \u00b7 yesterday',
              update_part_id='PRT-HEIR', following=True),
    lua.table(id='SER-AMAZING', slug='amazing',
              title='The Amazing Village Creator', sub='',
              following=True)]))
R['https://labs.j-novel.club/app/v2/series?limit=100&skip=0&format=json'] = \
    resp(json.dumps({'series': [
        {'id': 'SER-HEIR', 'slug': 'heir',
         'title': 'Heir to a Monstermancer', 'type': 'NOVEL'},
        {'id': 'SER-AMAZING', 'slug': 'amazing',
         'title': 'The Amazing Village Creator', 'type': 'NOVEL'}],
        'pagination': {'lastPage': True}}))
for _a, _b in [('2025-12-13','2025-12-15'), ('2025-12-15','2025-12-17'),
               ('2025-12-17','2025-12-19')]:
    R[ev_range_url(_a, _b)] = resp(ev_json([]))
R[ev_range_url('2025-12-19', '2025-12-21')] = resp('gone', status=500)
lua.execute("DEFER = true; DEFERRED = {}")
T.set_state(lua.table(screen='home', status='', home_mode='follows',
                      followed_state='unknown'))
T.load_follows()
instant48 = list(T.get_home()[0].values())
# instant render: cached update + Recent-cache-seeded update
assert instant48[0].sub == 'Volume 3 Part 5 \u00b7 yesterday', instant48[0].sub
assert instant48[1].sub == 'Volume 6 Part 8 \u00b7 yesterday', instant48[1].sub
flush_deferred()
lua.execute("DEFER = false")
fresh48 = list(T.get_home()[0].values())
# failed events window must not blank known updates, in rows or cache
assert fresh48[0].sub == 'Volume 3 Part 5 \u00b7 yesterday', fresh48[0].sub
assert fresh48[1].sub == 'Volume 6 Part 8 \u00b7 yesterday', fresh48[1].sub
assert 'Volume 3 Part 5' in G.STORAGE['follows-cache.txt']
assert 'Volume 6 Part 8' in G.STORAGE['follows-cache.txt']
# positively caught up (part downloaded) hides the seeded update
T.record_download('VOL-HEIR', 'SER-HEIR', lua.table_from(['PRT-HEIR']))
seeded48 = T.seed_follow_updates(lua.table_from([
    lua.table(id='SER-HEIR', slug='heir',
              title='Heir to a Monstermancer', sub='')]),
    lua.table_from([lua.table(
        id='SER-HEIR', slug='heir', title='Heir to a Monstermancer',
        sub='Volume 3 Part 5 \u00b7 yesterday',
        update_sub='Volume 3 Part 5 \u00b7 yesterday',
        update_part_id='PRT-HEIR')]))
assert list(seeded48.values())[0].sub == ''
print("followed sub-lines survive cache/refresh OK")

# ================= v0.4.9 =================
assert T.C.VERSION == '0.5.0'
assert json.load(open('/home/hatch/workspace/jnovel-inkapp/app/manifest.json'))['version'] == '0.5.0'
# availability counts existing parts, not planned totalParts
assert T.avail_line(7, 7, 10, 0, 0) == '7 of 10 available \u00b7 ongoing'
assert T.avail_line(1, 10, 10, 9, 0) == '1 of 10 available \u00b7 completed'
assert T.avail_line(10, 10, 10, 0, 0) == '10 of 10 available \u00b7 completed'
assert T.avail_line(5, 11, 11, 0, 6) == '5 of 11 available \u00b7 ongoing'
assert T.avail_line(0, 10, 10, 10, 0) == '0 of 10 available \u00b7 all expired'
assert T.avail_line(3, 3, None, 0, 0) == '3 of 3 available'
# series row + volume header agree (Little Miss Slime Master case)
slime = lua.eval("""{series={id='SER-SL',title='Little Miss Slime Master',type='NOVEL'},
 volumes={{volume={id='SL-1',title='Little Miss Slime Master: Volume 1',totalParts=10,
   publishing='2027-01-15T00:00:00Z'},
  parts={{id='SLP1',title='x Part 1',launch='2025-11-13T00:00:00Z',preview=true},
         {id='SLP2',title='x Part 2',launch='2025-11-13T00:00:00Z',preview=true},
         {id='SLP3',title='x Part 3',launch='2025-11-20T00:00:00Z',preview=true},
         {id='SLP4',title='x Part 4',launch='2025-11-27T00:00:00Z',preview=true},
         {id='SLP5',title='x Part 5',launch='2025-12-04T00:00:00Z',preview=true},
         {id='SLP6',title='x Part 6',launch='2025-12-11T00:00:00Z',preview=true},
         {id='SLP7',title='x Part 7',launch='2025-12-18T00:00:00Z',preview=true}}}}}""")
T.set_series('Little Miss Slime Master', 'SER-SL', slime.series)
sl = list(T.build_series_rows(slime, 'SER-SL').values())[0]
assert sl.sub == '7 of 10 available \u00b7 ongoing', sl.sub
T.set_state(lua.table(screen='volume', status='', current_vol=sl, volume_page=1))
htitle, hsub = T.current_header()
assert hsub == '7 of 10 available \u00b7 ongoing', hsub
print("availability line ongoing/completed OK")


# ================= v0.5.0 swipe =================
# bottom-strip swipe up from a sub-screen returns to the tab;
# rows-area swipe up pages. Slime volume has 7 parts, 2 pages.
T.set_state(lua.table(screen='volume', status='', current_vol=sl,
                      volume_page=1, series_back='home', token='tok'))
def pointer(phase, y, gesture=None):
    ev = lua.table(type='pointer', phase=phase, x=240, y=y)
    if gesture: ev.gesture = gesture
    G.on_input(None, ev)
pointer('down', 400); pointer('up', 200, 'swipe_up')
assert T.get_screen() == 'volume' and T.get_vol()[1] == 2, \
    (T.get_screen(), T.get_vol()[1])
pointer('down', 760); pointer('up', 500, 'swipe_up')
assert T.get_screen() == 'home', T.get_screen()
print("bottom swipe to tab / rows swipe pages OK")

print("ALL TESTS PASSED")
