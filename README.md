<p align="center">
  <img src="docs/icon.png" alt="Immich Wall" width="128" height="128">
</p>

<h1 align="center">Immich Wall</h1>

<p align="center">
  Your <a href="https://immich.app">Immich</a> photos as your Mac wallpaper —<br>
  a small app in the menu bar.
</p>

<p align="center">
  <b>English</b> · <a href="README.de.md">Deutsch</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Platform-macOS%2015%2B-blue" alt="Platform">
  <img src="https://img.shields.io/badge/Swift-6-orange?logo=swift" alt="Swift">
  <img src="https://img.shields.io/github/license/Revisor01/immich-wall" alt="License">
</p>

<p align="center">
  <img src="docs/desktop.jpg" alt="Desktop with a grid of five photos and the open menu" width="100%">
</p>

> Unofficial. Immich Wall is an independent project and is not affiliated with
> or endorsed by Immich.

## Features

- **Pick what you see** — certain people, selected albums, random photos from
  your whole library, or motifs and keywords through Immich's smart search
- **On this day** — photos from the same day in earlier years
- **Narrow it down** — by year, season, favorites or brightness, including light
  by day and dark in the evening
- **Focus and Shortcuts** — save a selection and switch to it with a macOS Focus
  or from the Shortcuts app
- **Your own folder** — images from a folder on your Mac and the ones you saved
  can join in
- **Grid** — up to nine photos per display, arranged so little gets cropped
- **Multiple displays** — the same image everywhere, a different one on each,
  or one stretched across all
- **Captions** — album, date and place on the desktop, in five styles or your own
- **Motion** — slow panning and zooming, resting on battery if you like
- **Transitions** — nine ways for a new photo to appear, or a different one
  each time
- **Schedule** — from minutes to days, with an optional countdown in the menu bar
- **Shortcuts** — next, previous, save and pause from anywhere
- **Favorites** — saving a photo also marks it as a favorite in Immich
- **Church year** — motifs that follow the seasons and holidays of the
  Protestant church year, if you want them

<p align="center">
  <img src="docs/settings.png" alt="Settings window" width="100%">
</p>

## Apple TV

A version for Apple TV lives in [`tv/`](tv), with the same photo selection,
transitions and captions.

- **Wall** — fills the screen with changing photos; left and right for previous
  and next, play/pause to hold, click for favorite, details and the album
- **Starts by itself** — after a while without input, or as soon as you open the
  app. Apple TV does not allow other apps as its system screen saver, so this
  works while Immich Wall is open
- **Browse everything** — photos by month, albums, people, places, favorites and
  search, videos included; show any of them as the wall
- **Top Shelf** — photos from this day in earlier years above the home screen
- **Link** — `immichwall://wandbild` opens the wall, for example from Home Assistant

Requires tvOS 18 or later. Sign in with an API key, or with email and password;
the app then creates its own key in Immich and does not keep the password. The
key is stored in the Apple TV keychain.

## Install

Requires macOS 15 or later, on Apple silicon or Intel.

1. Download the DMG from the [latest release](https://github.com/Revisor01/immich-wall/releases/latest)
   and drag **Immich Wall** to your Applications folder.
2. Open it. The settings appear on first launch.
3. Enter your Immich address and an API key.

| Service | What you need |
|---|---|
| Immich | An API key from your account settings with `asset.read`, `asset.view`, `asset.download`, `album.read`, `person.read` and `face.read`, plus `asset.update` for favorites |

## Privacy

The app talks only to your Immich server. No analytics, no accounts, no service
in between. Your key is stored in a file on your Mac that only your user can read. People detection runs on the Mac.

## Build it yourself

You need Xcode 26 or later.

```bash
scripts/bauen.sh installieren   # build and copy to /Applications
scripts/bauen.sh dmg            # build the disk image
swift test
python3 scripts/texte.py        # are all texts translated?
open tv/ImmichWall.xcodeproj    # the Apple TV app
```

German is the source language of the interface; translations live in
`Resources/<language>.lproj/Localizable.strings`.

## Help and contributions

Report bugs and ideas as an [issue](https://github.com/Revisor01/immich-wall/issues),
security issues privately as described in [SECURITY.md](SECURITY.md). For pull
requests, see [CONTRIBUTING.md](CONTRIBUTING.md).

## Support

The app is free and complete. If you like it, you can leave a tip through
[GitHub Sponsors](https://github.com/sponsors/Revisor01).

## License

Immich Wall is licensed under the [GNU Affero General Public License v3.0](LICENSE).

Photos in the screenshots, via Unsplash:
[Pascal Debrunner](https://unsplash.com/photos/-4iFZizAAZ8),
[Joel & Jasmin Førestbird](https://unsplash.com/photos/efuwb5eBDrI),
[Nathan Anderson](https://unsplash.com/photos/L95xDkSSuWw),
[Sarah Mason](https://unsplash.com/photos/cUY7u2Fskk4),
[Elly M](https://unsplash.com/photos/vUAM9eylU0g).

## Contact

Simon Luthe · [mail@simonluthe.de](mailto:mail@simonluthe.de) ·
[simonluthe.de](https://simonluthe.de)
