/// An anime as AniList describes it.
class Media {
  const Media({
    required this.id,
    required this.title,
    required this.coverUrl,
    required this.isAdult,
    required this.description,
    required this.genres,
    required this.status,
    required this.episodes,
    required this.format,
  });

  final int id;

  final String title;
  final String? coverUrl;
  final bool isAdult;

  /// May contain HTML such as `<br>`.
  final String? description;
  final List<String> genres;

  /// AniList's `MediaStatus`, e.g. `RELEASING`.
  final String? status;

  /// Null while airing or unknown.
  final int? episodes;

  /// AniList's `MediaFormat`, e.g. `TV`, `MOVIE`.
  final String? format;
}

/// How far Kore got asking AniList for the Media of one id.
enum MediaLookup {
  found,

  /// Being asked for right now.
  loading,

  /// The last request failed: offline, busy or an error.
  failed,

  /// Not asked yet, or AniList doesn't know the id.
  unknown,
}
