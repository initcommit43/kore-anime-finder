# Kore: Plan

**Owner:** Max
**Date:** 2026-11-08
**Status:** Planned; implementation not started

> **Kore** (これ, "this"): *what anime is this?* Share a screenshot, get the anime, episode and timestamp in seconds, then add it to your AniList.

Repo name: `kore-anime-finder`

---

## 1. Goal and budget

| Decision | Detail |
|---|---|
| Primary goal | **Portfolio project.** A small, finished, well-tested app beats a large unfinished one; scope is cut to fit the timebox. |
| Timebox | **3 weeks**. |
| Budget | **~15 h/week × 3 = ~45 h**. |
| Platform | **Android only** for v1. The share entry point is native Kotlin; the Flutter core is cross-platform. iOS share extension is the first v2 item. |
| Distribution | **Signed APK on GitHub Releases**, not Google Play (see §6). |

### Milestones

- **Milestone 1 (~hour 32): presentable.** Share/gallery input → search → result screen (all states) → crop retry → detail → quota guard → adult blur, plus tests, CI, first README with demo GIF. This is the first releasable version.
- **Milestone 2 (~hours 32–45):** AniList OAuth, "Add to AniList", progress rule, final README, demo video, APK release.

**Guardrails**
- If AniList login isn't working on a real device **within 6 h of starting it**, ship an "Open on AniList" link-out instead and move OAuth to the top of the roadmap.
- If milestone 1 runs late, cut in this order: (1) blur Settings switch (blur stays on), (2) crop retry. **Tests and README are never cut.**

### Estimate

| Item | Hours |
|---|---|
| Core loop, edge states, crop retry | 25–28 |
| OAuth + Add to AniList + progress rule | 6–10 |
| Own share handler (extra over the library) | 2–3 |
| Adult blur + switch | 1–2 |
| Quota guard | 2 |
| Tests + CI | 6–8 |
| README, demo video, APK release | 3–4 |
| **Total** | **45–57** (vs 45 available, hence milestones + guardrails) |

---

## 2. v1 scope

### In
1. **Entry:** Android share sheet (own Kotlin handler) and gallery picker.
2. **Search:** trace.moe, whole image, compressed bytes uploaded, `cutBorders` **off**, `anilistInfo` **off**. One search = exactly 1 quota.
3. **Crop retry:** on "not sure" / "no match", the result screen offers **"Crop and try again"** (native `image_cropper` screen). Crop is never a mandatory first step.
4. **Result screen** (stacked, portrait):
   - Your image on top, matched still below, same width; tap either for full screen.
   - Headline: title (Romaji), "Episode 7 · 12:34", similarity badge.
   - **≥ 90 %** = confident. **< 90 %** = "Not sure, possible matches", never presented as the answer.
   - Row of 2–3 alternative candidates; tap to swap into the main slot.
   - Buttons: **Details**, **Add to AniList**.
   - Still frames only, **no video playback**.
5. **Detail screen:** AniList cover, synopsis, genres, status.
6. **AniList enrichment:** one batched AniList query per search (all result IDs at once) for title, cover, `isAdult`, and the viewer's list entry.
7. **Adult content: blurred, not hidden.**
   - Title, episode, similarity shown normally; still and cover blurred with "Tap to show".
   - Settings switch (next to login/logout) turns blurring off permanently.
   - **Fail closed:** frames stay blurred until `isAdult` is known (e.g. AniList unreachable).
8. **Quota guard:**
   - Home shows "N of 100 searches left today", from `/me`, refreshed on launch and after each search. No pre-check before each search.
   - **402:** "Today's free searches on this network are used up. Resets within 24 hours. Switching between Wi-Fi and mobile data may help."
   - **429 / 503:** "Busy, try again in a minute" + retry button.
   - **No request queue:** the search button is disabled while a search is running.
9. **AniList OAuth** (milestone 2): implicit grant, `kore://` redirect via `flutter_web_auth_2`, token in `flutter_secure_storage`. Login/logout in Settings.
10. **Add to AniList** (milestone 2): never moves progress backwards.
    - Not on list → sheet pre-filled: status *Watching*, progress = matched episode, both editable.
    - On list with lower progress → "Update progress 4 → 7"; status unchanged, except *Planning* → *Watching*.
    - On list with equal/higher progress or *Completed* → "On your list · Completed", opens edit sheet, nothing pre-filled downwards.
    - No episode number (movies, some specials) → status only, no progress field.
11. **Edge states:** no match, low confidence, quota used up, busy, offline (error message only, no queue), AniList unreachable, adult match.

### Out of v1 (moved to v1.1)
History, search in history, paste URL, title-language setting, offline queue, compare slider, all other settings.

---

## 3. Architecture

- **Packages (pin exact versions):** Riverpod, `dio`, `go_router`, `image_cropper`, `flutter_web_auth_2` (stable 5.1.x, not the 6.0 alpha), `flutter_secure_storage`.
- **Removed:** `drift` (no history in v1), `receive_sharing_intent` (replaced by own handler).
- **Share handler:** Kotlin in `MainActivity`, accepts `ACTION_SEND` with `image/*` (single image). Copies the stream into the app cache **under a file name the app generates** (no use of the sender's display name), then passes the path to Flutter through a `MethodChannel`. Handles both cold and warm start.
- **Repositories (2):**
  - `TraceMoeRepository`: search, `/me`.
  - `AniListRepository`: batched media lookup, viewer list entry, save entry.
  - (v1.1 adds `HistoryRepository`.)
- **Screens (4):** Home, Results, Detail, Settings. Crop is the native `image_cropper` screen.
- **Logic stays out of widgets:** confidence classification, the progress rule, quota message mapping and blur decision are plain Dart, unit-testable.
- **No backend.** Each phone calls the APIs directly (trace.moe's docs recommend this for mobile apps).

---

## 4. Testing

Written **together with each feature**, not as a phase at the end (~6–8 h total).

1. **Unit tests, pure logic:** confidence states, progress rule (all cases in §2 item 10), quota message for 402/429/503, blur/show decision. Progress rule and confidence states are written test-first.
2. **Repository tests:** recorded trace.moe and AniList JSON fixtures (confident match, low confidence, empty, 402, adult result) through a mocked `dio`; offline and repeatable.
3. **Widget tests, result screen:** one per state: confident, not sure, no match, adult blurred, AniList unreachable.
4. **Manual checklist (README)** for native parts: share cold start, warm start, from X / Reddit / Discord; login, logout, token expiry.
5. **CI:** GitHub Actions running `flutter analyze` + `flutter test` on every push; badge in README.

Principle: everything that decides what the user sees is tested; the native plumbing has a manual checklist.

---

## 5. README and demo

- **Demo video, 30–45 s**, recorded after milestone 2 (GIF of steps 1–2 until then):
  1. Share an anime screenshot from X/Reddit → confident match with episode + timestamp.
  2. Share a captioned meme → "Not sure" → Crop and try again → confident match.
  3. Details → Add to AniList pre-filled with the episode → saved, shown on AniList. (If OAuth was cut: "Open on AniList".)
  4. Quick look at the Home quota counter.
- **Order below the video:**
  - One-line pitch + これ
  - APK download
  - Three screenshots: result, low confidence, adult blurred
  - "How it works" diagram (share → Kotlin handler → trace.moe → AniList)
  - **Decisions and trade-offs:** no backend, per-network quota, no video, why not Play, Android-only
  - Testing (CI badge + manual checklist)
  - Roadmap

---

## 6. Facts the plan relies on (checked 2026-11-08)

- **trace.moe** ([limits](https://soruly.github.io/trace.moe-api/limits.md), [docs](https://soruly.github.io/trace.moe-api/docs.md), [terms](https://soruly.github.io/trace.moe-api/terms.md))
  - **Free tier: 100 searches per rolling 24 h**, counted **per IP** (IPv6 per /64). Changed from 1000/month on 2026-02-22.
  - Concurrency 1. Failed searches don't count. Quota exceeded or a parallel request → 402.
  - HTTP limit 100 req/min → 429. Free tier is lowest priority → first to get 503.
  - Max image 25 MB.
  - **Preview image/video URLs expire after 300 s.**
  - Docs advise against image URLs, `cutBorders` and `anilistInfo` on concurrency 1. `cutBorders=2` can cost 2.
  - Non-commercial use only without approval.
- **AniList** ([rate limiting](https://docs.anilist.co/guide/rate-limiting), [auth](https://docs.anilist.co/guide/auth/), [terms](https://docs.anilist.co/guide/terms-of-use))
  - 90 req/min normally; **currently degraded to 30/min**.
  - Implicit grant recommended for mobile; custom URI schemes allowed. Tokens last 1 year, no refresh, no scopes.
  - Terms prohibit **competing list/tracker services** and have naming rules.
  - `isAdult` available on `Media`.
- **Google Play** ([IP policy](https://support.google.com/googleplay/android-developer/answer/9888072), [inappropriate content](https://support.google.com/googleplay/android-developer/answer/9878810))
  - Cover art and images from cartoons/TV are listed as IP violations.
  - Sexual illustrations prohibited; a toggle doesn't clearly exempt them.
  - New personal accounts also need a 14-day / 12-tester closed test.
- **`receive_sharing_intent` 1.9.0:**
  - 267 open issues, including cold-start intent loss, a compile error on a recent Flutter version, and two recent path-traversal reports.
  - The alternative `share_handler` hasn't been updated in ~15 months.

---

## 7. Alternatives considered

| # | Initial idea | Decision |
|---|---|---|
| 1 | Quota assumed 100 searches/month | Actually **100/day per IP**; messaging says "on this network" |
| 2 | Full v1 (~80–120 h) | Core loop + crop retry + OAuth, in two milestones within ~45 h |
| 3 | Crop before upload | **Search whole image first**; crop only as a retry |
| 4 | trace.moe border cutting + `anilistInfo` used | Both **off**; titles and `isAdult` from AniList |
| 5 | `receive_sharing_intent` | **Own Kotlin share handler** via `MethodChannel` |
| 6 | Search queue (one request at a time) | **No queue**; search button disabled while running |
| 7 | Offline queue | Offline shows an error; queue moved to v1.1 |
| 8 | Hide adult titles (setting, on by default) | **Blur** adult stills/covers with tap-to-reveal + switch; fail closed |
| 9 | Add to AniList with pre-set progress | Reads existing entry first; **never lowers progress**; handles no-episode media |
| 10 | History, search in history, paste URL, title language, quota meter in Settings | History etc. → v1.1; quota counter moved to **Home**; title fixed to Romaji |
| 11 | `drift` in architecture | Removed for v1 |
| 12 | Three repositories, six screens | **Two repositories, four screens** |
| 13 | App store implied | **APK on GitHub Releases**, "Why not Play" in README |
| 14 | Video avoided for copyright | Still valid, but **stills carry the same Play risk**, reinforcing #13 |
| 15 | Name "Kore" | Kept, with subtitle "Kore: what anime is this?" and repo `kore-anime-finder`; avoid "AniFinder"/AniList-like names |
| 16 | Roadmap with v2/v3 features | Ordered, **unestimated** README roadmap with risk notes |

---

## 8. Roadmap (unestimated, in order)

### v1.1
1. **History**: must store still frames **on the device** (preview URLs expire after 5 min); local grid + search.
2. **Compare slider** on the result screen (biggest demo upgrade).
3. Paste image URL.
4. Title-language setting (Romaji / English / Native).
5. Offline queue.

### v2
1. **iOS share extension** (native Swift target).
2. SauceNAO + source router (anime frame vs. art/manga, or manual choice); art match and manga match screens.
3. Collections/tags as **saved finds** (screenshot + match), not an anime list (AniList terms).
4. MyAnimeList login and sync (reuse matching logic from the AL–MAL sync tool), pending terms check.
5. Backup/export, share result card, onboarding.

### v3
Floating bubble (overlay + MediaProjection via Kotlin), Quick Settings tile, clip/GIF search with frame picker, "last found" home widget.

---

## 9. Open questions

1. **SauceNAO limits and access.** Its site returned a Cloudflare challenge to automated requests, and the free-tier limits couldn't be verified from a primary source (third-party libraries say 4/30 s and 100/day, or 8/30 s and 200/day). **Before any v2 work:** ~1 h test of a real request from the phone and read the terms in a browser.
2. **AniList "competing tracker" rule.** Does it affect collections/tags or MAL sync? Read the terms before v2.
3. **Does `/me` use up search quota?** Docs don't say. Verify early in milestone 1 by calling `/me` twice and comparing `quotaUsed`.
4. **Image compression settings.** Starting point to test: long edge ~1280 px, JPEG quality ~85. Compare match quality and upload time on real shares before fixing values.
5. **90 % confidence threshold.** Taken from the original plan; check against real searches during milestone 1 and adjust if confident matches regularly fall just below it.
