# Kore

Kore identifies the anime in a screenshot (title, episode, timestamp) and lets the viewer add it to their AniList.

## Language

**Match**:
One candidate trace.moe returns for an image: an AniList id, episode, timestamp, still and similarity. A search yields a main Match and alternatives.
_Avoid_: result, hit

**Reveal**:
The viewer's tap on a blurred image to show it. It lasts by AniList id until the app closes, on every screen.
_Avoid_: unblur, unhide

**Media**:
What AniList says about one anime: title, cover, adult flag, synopsis, genres, status, episode count. The same for every viewer.
_Avoid_: anime info, show data

**List entry**:
The logged-in viewer's own record of one Media on their AniList: status and progress. Exists only when logged in and the Media is on their list. Until AniList has been asked, it is unknown, which is not the same as "not on the list".
_Avoid_: mediaListEntry (in prose), list status

**Viewer**:
The person logged in to AniList in Kore, with their username and avatar. When there is no Viewer, Kore is logged out.
_Avoid_: user, account

**Media details**:
What the detail page adds to the Media: banner, English and Japanese titles, dates, studios, next episode, characters, staff, related and recommended anime. Asked for one anime at a time, only when its detail page opens.
_Avoid_: extended media, full media

**Title language**:
Which of an anime's titles the detail page leads with: English, romaji or Japanese, picked in Settings (romaji by default). The next one in line shows under it: romaji under English or Japanese, Japanese under romaji.
_Avoid_: locale, display language

**Media store**:
Everything Kore knows this session about each anime by AniList id: its Media and the viewer's List entry. The single source both the result and detail screens show.
_Avoid_: AniList cache, session cache
