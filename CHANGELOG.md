# Changelog

## v0.5.0
- Availability line: "7 of 10 available · ongoing" / "1 of 10 available · completed", identical on series row + volume header; ongoing while any part is unreleased
- Swipe up from the bottom strip returns to the tab you came from; swipe up in the rows pages

## v0.4.9
- Availability line rework (wording superseded by v0.5.0)

## v0.4.8
- Newest rail: 26 spots like A-Z (+ / 24 dots / -)
- Browse pagination current/total-known, + while more may exist
- Popup timing: errors 20s, confirmations/notices 5s
- Fixed Followed latest-release sub-lines vanishing after cache refresh

## v0.4.7
- Browse crash fix: one 10-page window at a time, next prefetched on last page, earlier windows refetched paging back
- Browse pagination shows current page only
- Browse sort toggle A-Z / Newest; Newest rail is + / dots / -
- Recent sub-lines include arc/part ("Arc 2 Volume 1 Part 14")
- Settings radio rows tighter still
- Skeleton lines faint grey

## v0.4.6
- Popup padding roomier
- Description space reserved with skeleton lines (rows never shift)
- Volume descriptions prefetch for visible/next pages
- Followed + Recent (today/yesterday) cached on card, instant render, silent refresh
- Logout clears account caches

## v0.4.5
- Notification/error popup centered on screen
- Preview sub-header: series line 1, volume line 2
- Browse loading popup hides once first pages load; returns for unloaded jumps
- Settings radio rows tighter
- Fixed "could not ask: busy" collisions (background counting yields, requests retry)
- Availability: visible page counted first, counts cached a few hours
- Volume page always fresh-checks parts (purchases show up)
- Recent: swipe/side buttons roll to prev/next day at page ends
- Swipe up/down pages like left/right
- Progress ring only for volume downloads, steps per file
- Completion: full series name in body, header just "EPUB saved"

## v0.4.4
- Fixed volume availability counts
- Description header: whole title, smaller font
- Preview header shows series · volume; text fills page
- Tap truncated title bar to expand/collapse
- All status text in popup box
- Settings: radio folder choice, Log out centered, trimmed text
- Browse shows series as they load
- Rail drag removed (tap only)

## v0.4.3
- Folder choice back: Downloads / Documents / Public
- Content fills space above pagination
- Error popup with ×, 20s auto-dismiss
- Completion screen: Exit app button, no Go to series
- Volume rows: full arc titles + availability counts

## v0.4.2
- Back arrow top-left of title
- Pagination screen-centered, wider gaps
- Rail: one dot between letters, adjacent letters expand, A bold on load
- Rail touch-drag (removed in v0.4.4)
- Settings About footer
- Borderless J icon

## v0.4.1
- Memory fix: lightweight lists, details load on open, caches freed
- Failed download can't trap navigation
- « » tight double arrows, equal gaps
- Pressed state: no box, clears after 1s
- Optimistic follow star
- Recent falls back to previous day when today is empty
- Rail skips two letters per dot, Z at end
- Errors stay 15s

## v0.4.0
- Page-back past page 1 goes back
- Thinner pagination arrows, bigger page numbers
- Download/star icons top-right; pagination in bottom gap
- Info icons removed (tap description)
- Browse: full catalog, real page totals, A–Z rail
- Tab switching works mid-load
- Empty search fixed
- New light icon

## v0.3.9
- Thin row dividers, thick header rule
- Followed latest-update matching hardened
- 5-page full-height preview
- Fat-thumb tap targets
- Download progress circle
- Succinct completion screen
- Folder choice removed (always Downloads)
- « » page jumps
- Login eye toggle
- Followed count in header
- Status text auto-clears

## v0.3.8
- Login show-password eye toggle

## v0.3.7
- Dynamic header/row heights, equal padding
- Eye + download icons on part rows; row tap opens preview
- Loading skeletons on tab switch
- Recent one day at a time with date stepper
- Download history checkmarks
- Followed latest-update sub-lines
- Search term shown in header
- Fixed download write-probe bug

## v0.3.6
- Browse paging crash fixed
- Download-folder choice in Settings
- Log out moved above nav

## v0.3.5
- Fixed series list duplication bug
- Volume part counts
- Follow star instead of button
- Two-line header titles

## v0.3.4
- Download icon replaces Download text

## v0.3.3
- "Get EPUB" renamed to "Download"

## v0.3.2
- Unboxed thin-line bottom icons, evenly spaced
- Left/right paging (swipe + side buttons)
- Recent truncation salvage
- More breathing room

## v0.3.1
- Stars on followed series in Recent/Browse/Search

## v0.3.0
- Icon button bars
- Series/volume/part descriptions
- Recent: all releases
- Browse all series
- Follow/unfollow

## v0.2.3
- Part preview (first pages in-app)

## v0.2.2
- In-app reader removed; download-then-open flow
- EPUB image cleanup (webp/failed images omitted)
- Completion screen

## v0.2.1
- Title wrapping / clipping fixes

## v0.2.0
- Volume EPUB download to Downloads
- API 2.33 (installs on current firmware)

## v0.1.0
- First build: login, followed, recent, search, in-app reader
