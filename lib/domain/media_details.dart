/// What the detail page shows beyond the Media: banner, dates, people and
/// related anime. Fetched per anime, only when its detail page opens.
class MediaDetails {
  const MediaDetails({
    required this.id,
    this.bannerUrl,
    this.nativeTitle,
    this.englishTitle,
    this.season,
    this.seasonYear,
    this.startDate,
    this.duration,
    this.averageScore,
    this.source,
    this.studios = const [],
    this.nextAiring,
    this.characters = const [],
    this.staff = const [],
    this.relations = const [],
    this.recommendations = const [],
  });

  final int id;
  final String? bannerUrl;

  /// Usually Japanese, e.g. "テムパル".
  final String? nativeTitle;

  /// AniList's English title; many anime have none.
  final String? englishTitle;

  /// AniList's `MediaSeason`, e.g. `FALL`.
  final String? season;
  final int? seasonYear;
  final FuzzyDate? startDate;

  /// Minutes per episode.
  final int? duration;

  /// 0 to 100.
  final int? averageScore;

  /// AniList's `MediaSource`, e.g. `WEB_NOVEL`.
  final String? source;

  /// Main studios only.
  final List<String> studios;

  final NextAiring? nextAiring;
  final List<Character> characters;
  final List<StaffMember> staff;

  /// Anime only: AniList also lists manga and novels here.
  final List<RelatedAnime> relations;
  final List<RelatedAnime> recommendations;
}

/// A date AniList may know only in part.
class FuzzyDate {
  const FuzzyDate({this.year, this.month, this.day});

  final int? year;
  final int? month;
  final int? day;
}

class NextAiring {
  const NextAiring({required this.episode, required this.airingAt});

  final int episode;
  final DateTime airingAt;
}

class Person {
  const Person({required this.name, this.imageUrl});

  final String name;
  final String? imageUrl;
}

class Character {
  const Character({required this.person, required this.role, this.voiceActor});

  final Person person;

  /// AniList's `CharacterRole`: `MAIN`, `SUPPORTING` or `BACKGROUND`.
  final String? role;

  /// The Japanese voice actor, when AniList has one.
  final Person? voiceActor;
}

class StaffMember {
  const StaffMember({required this.person, required this.role});

  final Person person;

  /// Free text from AniList, e.g. "Director" or "Original Creator".
  final String? role;
}

class RelatedAnime {
  const RelatedAnime({
    required this.id,
    required this.title,
    required this.isAdult,
    this.coverUrl,
    this.format,
    this.relation,
  });

  final int id;
  final String title;
  final bool isAdult;
  final String? coverUrl;

  /// AniList's `MediaFormat`, e.g. `MOVIE`.
  final String? format;

  /// AniList's `MediaRelation`, e.g. `SEQUEL`. Null for recommendations.
  final String? relation;
}
