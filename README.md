# J-Novel Club prepub reader — Xteink Licorice InkApp (v0.4.4)

Unofficial InkApp for the Xteink X4 Pro / X4 Classic on stock XTOS Licorice
firmware. It logs into **your own** J-Novel Club account and downloads
the light-novel prepub volumes your subscription covers as EPUBs, to
read in the regular stock reader. Manga is not supported (publisher DRM).

InkApps cannot launch the stock reader — the firmware's `ctx.reader` API
exposes reading statistics only, with no open-book capability — so the
flow is download-then-open: the app saves the EPUB to the folder you
choose in Settings — Downloads (default), Documents, or Public; Books
was confirmed unwritable by InkApps on-device — and you exit the app
and open it from your Bookshelf.

Browse your followed series, recent releases by day, the full catalog
(A-Z jump rail), or search; preview a part's first five pages in-app;
follow/unfollow series; and download whole volumes as EPUBs for
personal reading. It requires your own J-Novel Club subscription and
only accesses what your account can already read — no content is
included or redistributed. Unofficial and not affiliated with
J-Novel Club.

**About how this was made:** built in conjunction with Muse
(Meta AI) using AI pair-programming; design, testing, and product
decisions by jpazer, with on-device testing on the Xteink X4 Pro.

## What it does

- v0.4.4: **feedback round.** Volume availability is fixed:
  on-device the series reply carried volumes with part counts
  but no parts (the aggregate reply truncates at the response
  cap, or the volumes fallback answers), so rows showed a bare
  "8 parts" with no available/expired suffix. The app now
  fetches each such volume's parts silently in the background,
  counts readable/expired, and keeps only the counts — the
  part rows are stripped, so memory stays flat. The
  description page header shows the whole title in a smaller
  font instead of truncating it, and tapping any truncated
  top title expands it the same way (tap again to collapse;
  back/star/download zones and list rows are unaffected). The
  preview header names the series and volume under "Part N
  preview", and preview text fills the space above the
  pagination on every page (the part-description reserve now
  applies to page 1 only; still five pages max). All bottom
  status text — loading, busy, errors, notices — is the popup
  box over the content: busy/loading has no x and hides when
  done, errors keep the x and 20-second auto-dismiss.
  Settings' folder choice is radio rows (circle + label,
  filled dot on the selected folder), Log out is centered,
  and the text is trimmed to "Open downloaded books from the
  Xteink Bookshelf." Browse renders loaded-so-far series as
  each chunk arrives instead of waiting for the whole catalog,
  with "+" totals while loading. The A-Z rail is tap-only
  again — touch-drag is removed entirely (it broke the app
  and was too slow); paging swipes are unchanged.
- v0.4.3: **feedback round.** The download-folder choice is back
  in Settings — Downloads / Documents / Public (never Books,
  confirmed unwritable), persisted, with the Settings fact line
  and completion message naming the chosen folder; a write
  failure is a clear error with no silent fallback. Content now
  fills the bottom space freed by moving the navigation into the
  header: pagination stays at its height with the same spacing
  above it as below, and rows/preview/description text fill
  everything above (more rows per page). Errors are a little
  popup — bordered box, blank background, drawn over the content,
  an x to close, auto-dismissing after 20 seconds; busy/loading
  text stays inline. The completion screen gets the header
  top-left back arrow and a centered Exit app button below the
  text (Go to series removed). Volume rows keep the full
  distinguishing title — arc/part included, since numbering
  restarts per arc (Ascendance of a Bookworm showed Volume 1, 2, 3
  then Volume 1, 2 again) — and show availability: "8 parts ·
  1 available", "all available", or "all expired".
- v0.4.2: **feedback round.** The back arrow moves to the
  top-left of the title on series/volume/preview/description
  screens (title shifts right, download/star stays top-right),
  so pagination screen-centers again in the bottom row, with
  bigger gaps between controls for fat fingers («/» stay single
  tight glyphs with equal glyph gaps). The Browse A-Z rail
  shows one dot between labeled letters instead of one per
  skipped letter, expands the letters adjacent to the current
  one into view (at D, C and E show), bolds A on load, and
  supports touch-drag: slide a finger along the rail and the
  highlighted letter follows it, jumping on lift (a plain tap
  still works). Settings gains an About footer under Log out —
  Version / Developed by jpazer / Built in conjunction with
  Muse (Meta AI) — replacing the longer blurb. The app icon
  is just a bold J on white now; the firmware draws its own
  rounded border, so the icon no longer doubles it.
- v0.4.1: **feedback round + memory fix.** The header download/
  star icon is vertically centered with the title block, the
  back arrow moved further left, and pagination centers in the
  space that's left. Pressed pagination highlights only the
  tapped control (no box around the page numbers) and clears
  after ~1 second. « / » are single tight double-chevron glyphs:
  the «-to-‹ gap equals the ‹-to-numbers gap, mirrored on the
  right. The follow star flips immediately while the request
  processes and flips back if it fails. Recent opens on the
  previous day when the current day has no releases yet (the
  stepper shows that date; step forward for today). The Browse
  rail skips two letters per dot with Z at the end
  (A · · D · · G · · J · · M · · P · · S · · V · · Y Z), space at
  both ends, dots tappable for the skipped letters, current
  letter/dot bold. **Memory:** list tabs now hold only the bare
  minimum per series (id/slug/title/following/latest update) —
  descriptions load only on the series/volume/preview page that
  shows them and are freed on leaving it, the Browse catalog and
  layout/measure caches are freed when leaving Browse, and
  preview/download release other caches before loading. Any
  download/preview error resets the in-progress flags, so
  navigation always works again (a failed download could
  previously leave it stuck). Error/status text stays ~15
  seconds. The completion screen spreads its text over spaced
  lines with a properly padded Go to series button. Settings
  facts wrap within the margins with more spacing, plus a maker
  blurb. Note: returning to Browse now reloads the catalog
  instead of resuming it from memory.
- v0.4.0: **feedback round.** Paging back past page 1 (‹ tap,
  swipe right, side button) goes back on series/volume/preview/
  description screens, exactly like the back arrow (main tabs:
  no-op; « stays jump-to-start and never goes back). Pagination
  arrows are thinner, symmetrically spaced with equal gaps, and
  the page numbers are bigger. On series/volume/preview the
  pagination moved down into the bottom row beside the back
  arrow, the download icon (volume/preview, progress circle
  included) and follow star (series) moved to the header
  top-right, and the info icon is gone — tap the description for
  the full text; the reclaimed height goes to rows/preview text.
  Recent date chevrons are centered on the date label. The Browse
  A-Z rail shows every other letter with tappable dots for the
  skipped letters, bolds the current section (bold dot for a
  skipped letter, no circle), row dividers stop short of the
  rail, and rail/page taps show immediate loading/pressed
  feedback. Browse layout is cached (row metrics, page starts,
  letter index), so page turns no longer re-measure the whole
  catalog. Tabs and navigation work while content is loading:
  switching supersedes the in-flight request (generation counter
  + cancel) and stale replies are ignored; Browse's background
  catalog load resumes when you return. An EPUB download still
  blocks taps until it finishes, so the file can't be corrupted.
  A search with no results is a clean empty state (empty replies
  are no longer "unexpected reply" errors). Settings facts are
  one per line. New light icon with a single rounded border.
- v0.3.9: **feedback round.** Row dividers thin again (header rule
  stays thick, end divider kept), more space above pagination,
  followed-update matching hardened (identity variants + smaller
  events windows), skeleton rows get dividers and no duplicate
  "Loading...", truncated-title row-height fix, rounder ring-pupil
  eye, 5-page full-height preview without [image], fat-thumb tap
  targets everywhere, download icon becomes a progress circle,
  succinct completion screen ("Volume N saved to Downloads") with
  Go to series / true back, folder choice removed (always
  Downloads), fixed sub-screen button slots, Browse loads the full
  catalog with real page totals and an A-Z jump rail, double-arrow
  page jumps, followed count in the header ("Kinri · 42 series"),
  and transient status/error text auto-clears after ~5 seconds.
- v0.3.8: **show-password eye toggle.** The login screen has an eye
  toggle (slashed = hidden, the default; open = plain text) for the
  next password entry, for long passwords that are hard to type
  blind on the reader keyboard. The choice is session-only, resets
  after each entry, and is never saved.
- v0.3.7: **feedback round.** Icon and divider strokes thickened to
  Licorice Desktop weight. Header height is dynamic (one title line
  when it fits, two only when wrapping needs it) and list rows are
  dynamic too, with equal padding above the title and below the
  sub-line; lists paginate by accumulated row height. Part rows carry
  preview (eye) and download icons, and tapping the row opens the
  preview directly — the part menu screen is gone (expired/unreleased
  parts say why; download still works). Pagination sits above the
  navigation bar, which is always the lowest thing on screen.
  Switching tabs (or opening a series/volume) immediately shows a
  skeleton loading screen instead of the previous list. Date/part
  separators are "·" instead of dashes. **Download fix:** the v0.3.6
  write-probe that failed for every folder and blocked all downloads
  is removed — the real EPUB write is attempted in the chosen folder,
  falling back to Downloads only on an actual write failure, with a
  clear error if Downloads itself fails. Search shows the term in its
  header. Followed rows show each series' most recent update
  ("Volume 3 Part 5 · yesterday") and a star. **Recent** loads one
  day at a time with a ‹ weekday date › stepper. Downloaded volumes
  and parts get a check marker (local history, kept across logout).
  Read/completed state: the v2 API appears not to expose reading
  progress (the PWA client dev said percentages aren't available; the
  KOReader plugin lists progress sync as roadmap), so read flags are
  parsed tolerantly if they ever appear, and the followed update line
  hides when the latest part was already downloaded in the app.

- v0.3.6: **Browse paging crash fixed + download-folder choice.**
  Swiping to the next Browse page past the loaded chunk crashed with
  "attempt to call a nil value (global 'page_count')" — `page_count`'s
  local declaration sat below `browse_next`, so the caller read a nil
  global; it's now forward-declared at the top. A failed chunk fetch
  also no longer turns the page (the error status band shrinks
  rows-per-page, which used to shift the page math). The Browse
  "50 loaded - more to the right" subtitle is gone. **Settings** now
  has a **Download folder** choice — Books, Downloads (default),
  Documents, Public — persisted across restarts and logouts; the
  completion screen names the folder actually used. If the chosen
  folder isn't writable by the app (whether Books is, only the
  firmware knows), the EPUB falls back to Downloads and the
  completion screen says so. Log out moved out of the navigation bar
  (where it was squeezed to "Log ~") to a full button above it.
- v0.3.5: **series-list bugfix + polish.** The series screen now lists
  volumes only, each with its part count ("8 parts", or "5 of 8 parts
  available"); parts live on the volume screen. Before, parts were
  interleaved into the series list and re-inserted on every volume tap,
  so the list accumulated duplicate part rows and pages ("all crazy",
  1/9 → 1/13). Back now returns to the exact list you left. Header
  titles wrap to two lines instead of truncating to one, the page count
  moved to the bottom (centered under the icon bar, tap a side to turn
  the page), the "following" subtitle and boxed Following button are
  gone — follow/unfollow is a star icon in the bottom bar, filled when
  following, outline when not. Description block padding is even top
  and bottom, and icon strokes are a little thicker.
- v0.3.4: the **Download** text button is now a download icon
  (down arrow into an open tray, same unboxed thin-line style) on the
  volume screen, part menu, and preview. (v0.3.3 had renamed
  "Get EPUB" to "Download".)
- v0.3.2: UI polish in the Licorice home-screen style. The bottom bar
  is now thin line icons with no boxes, evenly spaced across the full
  width, and the same set on every main screen — Follows (books),
  Recent (clock), Browse (grid), Search (magnifier), Settings (a proper
  toothed gear, no longer sun-like) — with a dot under the current
  section. The old Refresh icon is gone (it read as overlapping with
  Recent); tapping the current section's icon again refreshes it.
  Paging is left/right like turning pages: swipe left for the next
  page, right for the previous (vertical swipes do nothing), side
  buttons still page, and the "2/5" indicator is flanked by left/right
  chevrons. More breathing room throughout: title lower from the top
  edge, wider side margins, taller rows (6 per page). Header titles no
  longer run under the page indicator. **Recent bugfix:** the 14-day
  events reply overflowed the firmware's ~128 KB response cap and
  arrived truncated ("Recent failed: not JSON..."); Recent now asks
  for 7 days / 100 events, salvage-parses complete events out of a
  truncated reply if it still happens (noting the list may be
  incomplete), uses the event `name` for the volume/part sub-line,
  and errors no longer dump raw JSON on screen.
- v0.3.1: followed series get a small filled star in **Recent**,
  **Browse**, and **Search** results (matched by series id or slug
  against your followed list; the Followed list itself stays
  unstarred). Stars update immediately after Follow/Unfollow.
- v0.3.0: icon button bars (drawn magnifier/clock/grid/refresh/gear/back/
  info icons instead of cramped text); no Prev/Next buttons — swipe or
  side buttons change pages, with a small "2/5" indicator and edge
  chevrons showing there's more. Series/volume descriptions show at the
  top of their screens (tap the text or the info icon for the full
  description); part descriptions show on the part menu. Tap
  instructions removed. **Recent** now lists all prepub releases from
  the last week (not just followed series), newest first. New
  **Browse** lists all novel series (A-Z via the API's SeriesQuery sort,
  chunked paging). **Follow/Following** toggle on the series screen
  (PUT/DELETE `/me/follow/{id}`, confirmed in jncep's client; state
  updates only on success, 409 syncs to "following"). Search now tries
  the server-side SeriesQuery `query` first, falling back to local
  title matching.

- v0.2.3: part preview. Tapping a part (on the series or volume screen)
  now opens a choice: **Preview** reads the part's first 5 pages in the
  app (page turns by button, tap, or swipe; images show as `[image]`),
  ending with an "End of preview" card, or **Download** downloads the
  whole volume as before. Expired/unreleased parts say why preview is
  unavailable and still offer Download. Preview fetches the part fresh
  each time (no cache), so it works even for parts too long for the
  EPUB response limit.
- v0.2.2: download-only flow (in-app reader removed — see above).
  Part rows now lead with "Part N" instead of the repeated full
  series+volume title; the status line gets its own reserved band and
  can no longer render over list rows; the volume button is "Download"
  so the button row can't collide; images that fail to download or come
  back in an unsupported format (webp — checked by magic bytes, not the
  URL) are omitted from the EPUB instead of left as links that showed
  as "Unsupported format" boxes in the stock reader; completion now
  lands on its own screen saying where the book saved. Singular/plural
  copy fixed ("1 part", "part 1 of 18").
- v0.2.1: UI clipping fix — long series/part titles wrap to two lines
  (pixel-measured, "~" when cut) instead of running off the right edge,
  and bottom button labels shrink to fit their boxes ("Settings" was
  clipped in a 5-button row). Layout reads the real screen size.

- **Followed series** home screen (novels only, latest update under
  each name), plus **Recent** (all prepub releases, one day at a time
  with a day stepper), **Browse** (all series A-Z), and **Search** by
  title.
- Series screen lists volumes with part counts; tapping a volume opens
  its parts (not yet released / expired ones marked; preview and owned
  parts always included), where each part row has a preview (eye) icon
  and a download icon (down arrow into a tray, downloads the volume),
  and tapping the row opens the preview (first 5 pages in-app)
  directly. Downloaded volumes/parts carry a check marker. The star icon at the
  top right of the series screen follows/unfollows the series
  (filled = following).
- Only a login token is stored on the card (in the app's storage), never
  your password. Settings has Log out.
- **EPUB download**: tap a volume, then the download icon.
  The volume's readable parts (released, not expired, or preview/owned)
  are fetched one at a time — with their illustrations and the volume
  cover when available — and assembled into
  `Downloads/<Series> - Volume N.epub` on the card, readable in the stock
  reader. If some parts aren't out yet or have expired, the EPUB contains
  what's available and the app says so (e.g. "parts 1-6 of 8"). A name
  clash gets a " (2)" suffix rather than overwriting. If a part download
  fails partway, nothing is saved (no half-written EPUB). Images that
  fail to download, or arrive in a format the stock reader can't render
  (webp), are omitted from the book and counted on the completion
  screen, which also tells you exactly where the EPUB saved.

## Install

1. Copy `jnovel-0.4.4.xtapp` to the reader's SD card (root is fine), via USB.
2. On the reader open **All Files**, choose the **All** filter (Books /
   Images / Other hide app packages), tap `jnovel-0.4.4.xtapp`, then **Install**.
3. Open **J-Novel Club** from the Ink App drawer. Make sure Wi-Fi is on.
4. First run: tap **Log in**, enter your J-Novel Club email/username, then
   your password (hidden entry; tap the eye toggle on the login screen
   first if you want to see it as you type). Your followed series
   should load.

## If something fails — please report the exact on-screen message

This app was built without live access to the J-Novel Club API (the build
machine is blocked by Cloudflare), so the first on-device run is the real
test. API shapes were cross-checked against the community client
[gvellut/jncep](https://github.com/gvellut/jncep) (GPL-3.0 — endpoint/field
facts only, no code copied) and the InkApp patterns against
[omer-faruq-xteink/touch-licorice-apps](https://github.com/omer-faruq-xteink/touch-licorice-apps)
(MIT). Every failure shows the HTTP status and a snippet of the server's
reply on screen — copy that text back exactly; it pinpoints the fix.

Most likely first-run failure points, in order:

1. **Login** — if the token reply shape differs, you'll see
   "Login: no token in reply: …" with the snippet.
2. **Followed series empty / error** — the follows call is
   `POST /series {"only_follows":true}`; if it errors, try **Recent** and
   **Search**, which use different endpoints, and report which worked.
3. **A part won't download** — part text comes from
   `/embed/v2/{partId}/data.xhtml`; an HTTP error there (especially 403)
   means the part is expired/not covered, or the embed path changed.
   Also possible: very long parts may hit the firmware's ~128 KB response
   limit, which aborts the whole EPUB.
4. **EPUB download** — needs firmware API 2.33+ for writing to folders
   (the manifest now requires it; update the reader if install refuses).
   The EPUB writer was validated offline against a simulated firmware,
   (v0.2.0 confirmed on-device: login, follows, EPUB download, and
   opening the result in the stock reader all work.)
   A part over the ~128 KB response limit aborts the whole EPUB.

Known unknowns to verify on device: exact `/me` fields, whether search
paging over `/series` stays under response-size limits, and whether
Cloudflare lets the reader's requests through on your network (a 503
mentioning Cloudflare means it didn't — try again, or another network).

## Source

- `app/index.lua` — the whole app (single file, ~5,000 lines)
- `app/manifest.json`, `app/icon.png`
- Rebuild: `python3 xtpack.py app -o jnovel-0.4.4.xtapp` using `xtpack.py`
  from the touch-licorice-apps repo (needs the `cryptography` pip package).

Not affiliated with J-Novel Club or Xteink. For personal use with your own
subscription.
