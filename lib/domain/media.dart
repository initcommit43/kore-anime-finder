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
