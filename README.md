# Kore: what anime is this?

[![CI](https://github.com/initcommit43/kore-anime-finder/actions/workflows/ci.yml/badge.svg)](https://github.com/initcommit43/kore-anime-finder/actions/workflows/ci.yml)

**Kore** (これ, "this"): share a screenshot, get the anime, episode and timestamp in seconds, then add it to your AniList.

Work in progress. See [`docs/PLAN.md`](docs/PLAN.md) for scope and roadmap.

## Build from source

Android only. On Windows, [`scripts/setup-toolchain.sh`](scripts/setup-toolchain.sh) walks you through installing Android Studio, Flutter and a test device (run it in Git Bash).

```
flutter pub get
flutter test
flutter run
```

AniList login needs your own API client. Create one at https://anilist.co/settings/developer with the redirect URL `kore://auth`, put its id in `dart_defines.json` (ignored by git):

```json
{ "ANILIST_CLIENT_ID": "12345" }
```

and run with `flutter run --dart-define-from-file=dart_defines.json`. Without it, everything but login works.
