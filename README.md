<p align="center">
  <img src="docs/icon.png" alt="Immich Wall" width="128" height="128">
</p>

<h1 align="center">Immich Wall</h1>

<p align="center">
  Your <a href="https://immich.app">Immich</a> photos as your Mac wallpaper —<br>
  a small menu bar app that also works with Unsplash alone.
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
> or endorsed by Immich or Unsplash.

## Features

- **Pick what you see** — certain people, selected albums, random photos from
  your whole library, or motifs and keywords through Immich's smart search
- **Unsplash** — search collections and keywords in the app and keep the ones
  you like, as a fallback for Immich or entirely on its own
- **Grid** — up to nine photos per display, arranged so little gets cropped
- **Multiple displays** — the same image everywhere, a different one on each,
  or one stretched across all
- **Captions** — album, date and place on the desktop, in five styles or your own
- **Motion** — slow panning and zooming, resting on battery if you like
- **Schedule** — from minutes to days, with an optional countdown in the menu bar
- **Shortcuts** — next, previous, save and pause from anywhere
- **Favorites** — saving a photo also marks it as a favorite in Immich
- **Church year** — motifs that follow the seasons and holidays of the
  Protestant church year, if you want them

<p align="center">
  <img src="docs/settings.png" alt="Settings window" width="100%">
</p>

## Install

Requires macOS 15 or later, on Apple silicon or Intel.

1. Download the DMG from the [latest release](https://github.com/Revisor01/immich-wall/releases/latest)
   and drag **Immich Wall** to your Applications folder.
2. Open it. macOS blocks the first launch because the app is not notarized by
   Apple yet: go to System Settings › Privacy & Security and click **Open Anyway**.
   The settings then appear.
3. Enter your Immich address and an API key, an Unsplash access key, or both.

| Service | What you need |
|---|---|
| Immich | An API key from your account settings with `asset.read`, `asset.view`, `asset.download`, `album.read`, `person.read` and `face.read`, plus `asset.update` for favorites |
| Unsplash | The access key of a free [Unsplash application](https://unsplash.com/oauth/applications), initially limited to 50 requests per hour |

## Privacy

The app talks only to your Immich server and, if you use it, to Unsplash. No
analytics, no accounts, no service in between. Your keys are stored in a file
on your Mac that only your user can read. People detection runs on the Mac.

## Build it yourself

You need Xcode 26 or later.

```bash
scripts/bauen.sh installieren   # build and copy to /Applications
scripts/bauen.sh dmg            # build the disk image
swift test
python3 scripts/texte.py        # are all texts translated?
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
[JP Desvigne](https://unsplash.com/photos/mSMPgg0n5wI),
[Bart Jaillet](https://unsplash.com/photos/JE9_qFVTP0w),
[John Towner](https://unsplash.com/photos/prd5CXMsD68),
[Dave Hoefler](https://unsplash.com/photos/V5-qj1_N8CE),
[Matthew Sichkaruk](https://unsplash.com/photos/l1G2uky9aTA),
[Ivars Utināns](https://unsplash.com/photos/Jx4e1JGdeMo),
[Hanson Lu](https://unsplash.com/photos/ACZWfGgza4E),
[Kieran Osborn](https://unsplash.com/photos/qwk0nh6iFyM),
[Michael Olsen](https://unsplash.com/photos/V41bjQu26dI),
[Aidan Feddersen](https://unsplash.com/photos/krK-DxB9MGo).

## Contact

Simon Luthe · [mail@simonluthe.de](mailto:mail@simonluthe.de) ·
[simonluthe.de](https://simonluthe.de)
