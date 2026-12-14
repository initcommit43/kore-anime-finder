The media and 429/GraphQL error files are hand-written from the AniList API docs
(https://docs.anilist.co). Titles other than ONE PIECE (id 21) and all cover URLs and synopses
are made up. "Missing id" reuses media_batch.json and asks for an id it doesn't contain:
AniList's `id_in` leaves unknown ids out. "Network error" is a thrown connection error in the
test, so it has no file.

`error_invalid_token.json` and `error_unauthorized.json` are real AniList responses: the first
for a bad token (HTTP 400), the second for a `Viewer` query without one (HTTP 401).
`viewer.json`, `save_entry.json` and `media_details.json` are hand-written; in the last, every name and
image URL is made up.
