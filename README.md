# J-Novel Club Prepub Reader — Xteink InkApp

Unofficial J-Novel Club prepub client for the Xteink X4 Pro running Licorice firmware (developed and tested on the X4 Pro; other Licorice devices untested).

## Features

- **Followed** — your followed series, with latest-update lines
- **Recent** — all prepub releases, one day at a time
- **Browse** — full novel catalog, A–Z letter rail or Newest sort
- **Search** — find series by title
- Follow/unfollow series (star flips instantly)
- Series → volumes → parts, with availability at a glance ("7 of 10 available · ongoing")
- Preview a part's first 5 pages in-app
- Download a volume as an EPUB (cover + illustrations included when available)
- Save to Downloads, Documents, or Public (your choice in Settings)
- Checkmarks on volumes/parts you've already downloaded
- Login with show-password eye toggle; only a token is stored, never your password

## Requirements

- Your own J-Novel Club subscription
- Licorice firmware with API 2.33+
- Wi-Fi
- Light novels only — manga is DRM-protected and not supported

## Install

- Download the `.xtapp` from [Releases](https://github.com/jpazer/jnc-inkapp/releases) and copy it to the SD card
- On the reader: All Files → All filter → tap the `.xtapp` → Install
- Open **J-Novel Club** from the Ink App drawer and log in

## How it works / limitations

- InkApps can't launch the stock reader, so it's download-then-open: exit the app and open the EPUB from your Bookshelf
- The Books folder isn't writable by InkApps — that's why saves go to Downloads/Documents/Public
- Only parts your subscription can read are accessible; expired/unreleased parts are marked
- Partial volumes download what's available and say so (e.g. "parts 1–6 of 8")
- Unofficial, not affiliated with J-Novel Club or Xteink
- No content included or redistributed — personal use with your own account

## Screenshots

![Followed series](screenshots/01-followed.png)
![Browse](screenshots/02-browse.png)
![Series](screenshots/03-series.png)
![Volume](screenshots/04-volume.png)
![Preview](screenshots/05-preview.png)
![Settings](screenshots/06-settings.png)
![EPUB saved](screenshots/07-completion.png)
![Recent releases](screenshots/08-recent.png)

## Changelog

See [CHANGELOG.md](CHANGELOG.md).

## License

MIT — see [LICENSE](LICENSE).

## About

Built in conjunction with Muse (Meta AI) using AI pair-programming; design, testing, and product decisions by jpazer, with on-device testing on the Xteink X4 Pro.
