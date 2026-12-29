# J-Novel Club for Xteink

Your J-Novel Club library on Xteink. Discover light novels, follow your favourite series, preview prepublications and read available parts offline.

An unofficial, lightweight client for Xteink e-readers running Licorice firmware, designed around the resource constraints of embedded e-ink devices.

Originally forked from [jpazer/jnc-inkapp](https://github.com/jpazer/jnc-inkapp), this project focuses on maintainability, modular architecture, resource efficiency and continued development.

## Features

### Library and discovery

- View followed series and their latest updates.
- Browse recent prepublication releases by date.
- Explore the light novel catalog alphabetically or by newest release.
- Search for series by title.
- Follow and unfollow series directly from the application.
- Navigate between series, volumes and individual parts.
- View release progress and part availability.

### Reading

- Preview the first five pages of a part within the application.
- Temporarily download accessible individual parts as EPUB files.
- Include cover artwork and illustrations when available.
- Read downloaded parts through the native Xteink EPUB reader.
- Identify previously downloaded parts.

### Performance and offline support

- Two-tier caching using memory and application-private storage.
- HTTP ETag support for efficient cache revalidation.
- Offline browsing of previously cached catalog information.
- On-demand Wi-Fi connectivity.
- Background metadata refreshes when connectivity is already available.
- Centralised API communication with an application-specific User-Agent.
- Bounded cache storage and memory-conscious processing.

### Account management

- Authenticate using your existing J-Novel Club account.
- Optionally display your password during login.
- Retain your authentication token without storing your password.
- Log out directly from the application settings.

## Download management

The application distinguishes between temporary prepublication content and permanently owned books.

### JParts

**Status: Available**

Individual prepublication parts are stored in:

    Downloads/JParts/

Downloads are temporary and intended exclusively for offline personal reading.

- Access is verified by J-Novel Club when downloading a part.
- Default retention is 72 hours.
- Retention can be shortened through the application settings.
- The maximum retention period is hard-coded to 72 hours.
- Duplicate downloads are prevented.
- Expired downloads are removed when the application starts.
- Logging out removes registered temporary downloads.

Expiration checks are performed locally and do not require an internet connection.

Automatic cleanup depends on the application being launched and cannot be guaranteed after uninstallation or manual relocation of downloaded files.

### JBooks

**Status: Under development**

JBooks will provide permanent downloads of officially published EPUB files purchased through J-Novel Club.

The planned storage location is:

    Documents/JBooks/

Unlike JParts, JBooks will download the original EPUB supplied by J-Novel Club without reconstructing the publication from individual parts.

Full-volume downloads are currently disabled due to limitations in the Licorice InkApp HTTP file-saving API and the absence of HTTP byte-range support on the J-Novel Club EPUB download endpoint.

## Requirements

- An existing J-Novel Club account.
- Appropriate subscription or purchase access for the content being requested.
- An Xteink device running Licorice firmware with InkApp API 2.41 or later.
- Wi-Fi connectivity for authentication and retrieving new content.

Development and testing are performed on the Xteink X4 Pro. Compatibility with other Licorice devices is not guaranteed.

Only light novels are supported.

## Installation

1. Download the latest `.xtapp` package from the [Releases](https://github.com/Alluneve/jnc-inkapp/releases) page.
2. Copy the package to your device's SD card.
3. Open **All Files** on your Xteink device.
4. Select the **All** file filter.
5. Locate the `.xtapp` package and select **Install**.
6. Launch **J-Novel Club** from the InkApp drawer.
7. Sign in using your J-Novel Club account.

## Usage and limitations

Downloaded EPUB files are opened through the native Xteink Bookshelf or file browser after leaving the application.

Content availability is determined by J-Novel Club and the permissions associated with your account.

Cached catalog information may be available without an internet connection, but downloading new content requires connectivity.

The application communicates directly with J-Novel Club. No companion application, intermediary server or external download relay is required.

The device's native Cloud Sync functionality operates independently of this application.

No publication content is distributed with the application.

## Development

The application is written in Lua and packaged into the Xteink `.xtapp` format.

Development priorities include:

- Modular application architecture.
- Clear separation of responsibilities.
- Predictable memory consumption.
- Minimal unnecessary processing.
- Efficient rendering and navigation.
- Battery-conscious network communication.
- Reliable storage and cache management.
- Automated packaging and release workflows.

### Planned improvements

- Official purchased EPUB downloads through JBooks.
- Dedicated download management.
- Further offline functionality.
- Improved navigation and user experience.
- Continued performance and battery optimisation.

## Contributing

Contributions, bug reports and suggestions are welcome through GitHub Issues and Pull Requests.

When reporting an issue, please include:

- Application version.
- Xteink device model.
- Licorice firmware version.
- Steps required to reproduce the issue.

Do not include account credentials or authentication tokens in bug reports.

Contributions to this fork are accepted under the GNU General Public License, version 3 only (GPL-3.0-only), unless explicitly stated otherwise.

## License

This project is distributed under the GNU General Public License, version 3 only (GPL-3.0-only).

See [LICENSE](LICENSE) for the full license text.

The original upstream project was released under the MIT License. Its original copyright and permission notices are preserved in [LICENSE-MIT](LICENSE-MIT).

Copyrightable modifications and additions introduced by Alluneve are licensed under GPL-3.0-only. The upstream MIT license does not extend to these modifications unless explicitly stated otherwise.

Redistribution of the combined modified application is subject to the terms of GPLv3.

## Credits

- [Alluneve](https://github.com/Alluneve): Project maintenance, architectural rewrite, caching framework, download management, release infrastructure and continued development.
- [jpazer](https://github.com/jpazer): Original application, design, implementation and initial on-device testing.
- [kycube](https://github.com/kycube/x4pro-emu): XTApp packaging tooling and firmware research.

## Disclaimer

This is an independent, unofficial project. It is not affiliated with, endorsed by or supported by J-Novel Club or Xteink.

The application is intended for personal use with legitimately accessible content through your own J-Novel Club account.

It does not bypass J-Novel Club authentication, purchase requirements or content access restrictions.

All publication rights remain with their respective copyright holders.