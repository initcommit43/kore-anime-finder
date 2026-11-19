/// An anime as AniList describes it; the same for every viewer. The viewer's
/// own List entry is kept apart, in the Media store. A match whose media is missing (AniList
/// unreachable, or it doesn't know the id) shows the trace.moe filename as
/// its title and keeps its images blurred.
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

  /// Romaji (PLAN §7 row 10).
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
