<div align="center">

<img src="assets/images/3.0x/logo_tile.png" alt="" width="96">

# Kore

**What anime is this?** Share a screenshot, get the anime, the episode and the exact second, then put it on your AniList.

[![CI](https://github.com/initcommit43/kore-anime-finder/actions/workflows/ci.yml/badge.svg)](https://github.com/initcommit43/kore-anime-finder/actions/workflows/ci.yml)
[![Licence: MIT](https://img.shields.io/badge/licence-MIT-F0B44C)](LICENSE)
[![Coverage](https://img.shields.io/endpoint?url=https://raw.githubusercontent.com/initcommit43/kore-anime-finder/badges/coverage.json)](https://github.com/initcommit43/kore-anime-finder/actions/workflows/ci.yml)
[![Last commit](https://img.shields.io/github/last-commit/initcommit43/kore-anime-finder)](https://github.com/initcommit43/kore-anime-finder/commits/main)

[![Flutter](https://img.shields.io/badge/Flutter-3.47-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.13-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![Riverpod](https://img.shields.io/badge/state-Riverpod-00B4AB)](https://riverpod.dev)
![Android](https://img.shields.io/badge/Android-ready-3DDC84?logo=android&logoColor=white)
![iOS](https://img.shields.io/badge/iOS-coming-lightgrey?logo=apple)

[![Scene search: trace.moe](https://img.shields.io/badge/scene%20search-trace.moe-1F2A44)](https://trace.moe)
[![Data: AniList](https://img.shields.io/badge/data-AniList-02A9FF?logo=anilist&logoColor=white)](https://anilist.co)

<table>
<tr>
<td align="center" valign="top"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/share-sheet-dark.png"><img src="docs/screenshots/share-sheet-light.png" alt="Android share sheet with Kore in the first row" width="180"></picture><br><sub><b>1</b> · Share the image to Kore</sub></td>
<td align="center" valign="top"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/result-dark.png"><img src="docs/screenshots/result-light.png" alt="Kore's result: Horimiya, episode 6 at 15:00, 95 % similar" width="180"></picture><br><sub><b>2</b> · Anime, episode, second</sub></td>
<td align="center" valign="top"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/detail-dark.png"><img src="docs/screenshots/detail-light.png" alt="The whole detail page for Horimiya: screenshot and similarity, synopsis, genres and info rows" width="180"></picture><br><sub><b>3</b> · Details and Add to AniList</sub></td>
</tr>
</table>

</div>

Precise instant lookup without extra steps.

## Why I built it

No more "anime name?" without replies in Instagram comments. Opening the browser, opening your preferred image search engine, pasting a screenshot, then looking up the title and adding it to your watchlist are too many steps while you're deep into doomscrolling. That's why I built Kore. Simply share an image or screenshot directly to Kore, get the exact anime, episode and timestamp, and add it to your AniList in three taps.

## Features

- **Share from any app.** Share a screenshot from Instagram, your gallery or anywhere else to Kore, no need to open it first. Or pick one from the gallery.
- **Episode and timestamp.** Not just the show: Kore names the episode and the second, and puts the matched frame next to your screenshot so you can see it's the same scene.
- **Add to AniList.** Log in once, and one tap puts the anime on your list with your progress set to that episode. Progress never moves backwards, and finished shows are left alone.

Also: below 90 % similarity Kore says *Not sure* and offers the other candidates, plus *Crop and try again* for screenshots with UI around the frame. Adult titles are blurred until you tap them (switchable). Light and dark theme, and titles in English, romaji or Japanese.

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/home-dark.png"><img src="docs/screenshots/home-light.png" alt="Kore's start page with the logo and Pick from gallery" width="220"></picture>
  &nbsp;
  <picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/settings-dark.png"><img src="docs/screenshots/settings-light.png" alt="Settings with AniList login, theme, title language and adult blur" width="220"></picture>
</p>

## Download

| Platform | Where |
|---|---|
| Android | [Latest APK on GitHub Releases](https://github.com/initcommit43/kore-anime-finder/releases/latest) · Google Play: coming |
| iOS | Coming to the App Store |

To install the APK, open it on your phone and allow installs from your browser or file manager when Android asks.

## How it works

1. Kore shrinks your screenshot (long edge 1280 px, JPEG) and sends it to [trace.moe](https://trace.moe), which searches its index of anime frames.
2. It looks up the matches on [AniList](https://anilist.co) for titles, covers and details.
3. If you're logged in to AniList, it reads your list entry for that anime and can update it.

Searches count against trace.moe's free quota; Kore shows what's left on the start page.

## Privacy

What leaves your phone, and where it goes:

| Data | Sent to | When |
|---|---|---|
| A shrunk copy of the screenshot | trace.moe | Each search |
| AniList ids of the matches | AniList | Each search and detail page |
| Your AniList login token | AniList | Only when logged in, to read and update your list |

The login token is kept in Android's encrypted storage. Your settings (theme, title language, blur) are stored on the phone. Kore has no account, server or analytics of its own, and its fonts are bundled, so nothing is loaded from Google Fonts.

## Roadmap

- [ ] History of previous searches
- [ ] Google Play release
- [ ] iOS version, with a share extension, on the App Store

## Suggest a feature

Missing something? [Open an issue](https://github.com/initcommit43/kore-anime-finder/issues/new) and describe what you'd like Kore to do. Bug reports are welcome there too; a screenshot that gave a wrong match helps most.

## Build from source

Flutter, Android. On Windows, [`scripts/setup-toolchain.sh`](scripts/setup-toolchain.sh) walks you through installing Android Studio, Flutter and a test device (run it in Git Bash).

```sh
flutter pub get
flutter test
flutter run
```

AniList login needs your own API client. Create one at <https://anilist.co/settings/developer> with the redirect URL `kore://auth`, and put its id in `dart_defines.json` (ignored by git):

```json
{ "ANILIST_CLIENT_ID": "12345" }
```

Then run `flutter run --dart-define-from-file=dart_defines.json`. Without it, everything except login works.

## Credits

- Scene search by [trace.moe](https://trace.moe), which runs on donations: [support it](https://github.com/sponsors/soruly).
- Anime data from [AniList](https://anilist.co).
- Fonts: [Roboto](https://fonts.google.com/specimen/Roboto) and [Lora](https://fonts.google.com/specimen/Lora), under the SIL Open Font License.

Kore is a non-commercial project and not affiliated with trace.moe or AniList.

## Licence

[MIT](LICENSE)
