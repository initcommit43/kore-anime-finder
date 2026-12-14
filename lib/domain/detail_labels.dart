import 'media.dart';
import 'media_details.dart';
import 'media_labels.dart';

/// "ONA · 2026 · テムパル", leaving out what isn't known.
String detailMeta(Media media, MediaDetails? details) => [
  ?formatLabel(media.format),
  ?(details?.seasonYear ?? details?.startDate?.year)?.toString(),
  ?details?.nativeTitle,
].join(' · ');

/// "Ep 12 in 4 days". Rounded down to the largest whole unit; "Ep 12 airs
/// soon" once it is due, until AniList moves on to the next episode.
String airingLabel(NextAiring next, DateTime now) {
  final left = next.airingAt.difference(now);
  final ep = 'Ep ${next.episode}';
  if (left.inMinutes < 1) return '$ep airs soon';
  return '$ep in ${_count(left)}';
}

String _count(Duration left) {
  if (left.inDays >= 1) return _plural(left.inDays, 'day');
  if (left.inHours >= 1) return _plural(left.inHours, 'hour');
  return _plural(left.inMinutes, 'minute');
}

String _plural(int n, String unit) => n == 1 ? '1 $unit' : '$n ${unit}s';

/// "Sep 27, 2026", "Sep 2026" or "2026"; null without a year.
String? dateLabel(FuzzyDate? date) {
  final year = date?.year;
  if (date == null || year == null) return null;
  final month = date.month;
  if (month == null || month < 1 || month > 12) return '$year';
  final name = _months[month - 1];
  return date.day == null ? '$name $year' : '$name ${date.day}, $year';
}

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// "Fall 2026"; null unless both are known.
String? seasonLabel(String? season, int? year) {
  final name = _seasons[season];
  return name == null || year == null ? null : '$name $year';
}

const _seasons = {
  'WINTER': 'Winter',
  'SPRING': 'Spring',
  'SUMMER': 'Summer',
  'FALL': 'Fall',
};

/// AniList's `MediaSource` in words; unknown values are left out.
String? sourceLabel(String? source) => _sources[source];

const _sources = {
  'ORIGINAL': 'Original',
  'MANGA': 'Manga',
  'LIGHT_NOVEL': 'Light novel',
  'VISUAL_NOVEL': 'Visual novel',
  'VIDEO_GAME': 'Video game',
  'GAME': 'Game',
  'NOVEL': 'Novel',
  'WEB_NOVEL': 'Web novel',
  'DOUJINSHI': 'Doujinshi',
  'ANIME': 'Anime',
  'LIVE_ACTION': 'Live action',
  'COMIC': 'Comic',
  'MULTIMEDIA_PROJECT': 'Multimedia project',
  'PICTURE_BOOK': 'Picture book',
  'OTHER': 'Other',
};

/// "Sequel", "Side story"…; AniList's own name in words for anything new.
String relationLabel(String relation) =>
    _relations[relation] ??
    relation.substring(0, 1) +
        relation.substring(1).toLowerCase().replaceAll('_', ' ');

const _relations = {
  'SEQUEL': 'Sequel',
  'PREQUEL': 'Prequel',
  'PARENT': 'Parent story',
  'SIDE_STORY': 'Side story',
  'SPIN_OFF': 'Spin-off',
  'ALTERNATIVE': 'Alternative version',
  'SUMMARY': 'Summary',
  'COMPILATION': 'Compilation',
  'CONTAINS': 'Contains',
  'ADAPTATION': 'Adaptation',
  'SOURCE': 'Source',
  'CHARACTER': 'Shares characters',
  'OTHER': 'Other',
};

/// "Main", "Supporting", "Background"; null when AniList doesn't say.
String? characterRoleLabel(String? role) => switch (role) {
  'MAIN' => 'Main',
  'SUPPORTING' => 'Supporting',
  'BACKGROUND' => 'Background',
  _ => null,
};

/// One line of the Info tab.
typedef InfoRow = ({String label, String value});

/// The Info tab's rows, in the order the page shows them; a row whose value
/// isn't known is left out. Genres aren't rows: they're shown as pills.
List<InfoRow> infoRows(Media media, MediaDetails? details) => [
  if (formatLabel(media.format) case final format?)
    (label: 'Format', value: format),
  if (media.episodes case final episodes?)
    (label: 'Episodes', value: '$episodes'),
  if (details?.duration case final minutes?)
    (label: 'Duration', value: '$minutes min'),
  if (details?.averageScore case final score?)
    (label: 'Average score', value: '$score%'),
  if (statusLabel(media.status) case final status?)
    (label: 'Status', value: status),
  if (dateLabel(details?.startDate) case final start?)
    (label: 'Start date', value: start),
  if (seasonLabel(details?.season, details?.seasonYear) case final season?)
    (label: 'Season', value: season),
  if (details?.studios case final studios? when studios.isNotEmpty)
    (
      label: studios.length == 1 ? 'Studio' : 'Studios',
      value: studios.join(', '),
    ),
  if (sourceLabel(details?.source) case final source?)
    (label: 'Source', value: source),
];
