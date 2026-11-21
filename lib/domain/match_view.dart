import 'media.dart';
import 'search_outcome.dart';
import 'timestamp.dart';

/// What one Match shows on screen. Pure: the screens pick the image, this
/// decides the words and whether images are blurred.
class MatchView {
  const MatchView._({
    required this.title,
    required this.position,
    required this.similarity,
    required this.blurred,
  });

  /// [match] is null when the Media isn't in the current result (Detail
  /// opened for it anyway). [media] is null while unknown: AniList loading,
  /// unreachable, or it doesn't know the id. [revealed] means the viewer
  /// tapped "Tap to show" for this AniList id.
  factory MatchView.of({
    required TraceMatch? match,
    required Media? media,
    required bool blurSetting,
    required bool revealed,
  }) => MatchView._(
    title: media?.title ?? match?.filename ?? 'Unknown anime',
    position: match == null ? null : _position(match),
    similarity: match == null ? null : _similarity(match.similarity),
    blurred: _blurred(
      isAdult: media?.isAdult,
      blurSetting: blurSetting,
      revealed: revealed,
    ),
  );

  /// Romaji title from AniList; the trace.moe filename while it's unknown.
  final String title;

  /// "Episode 7 · 12:34", or just the timestamp. Null without a match.
  final String? position;

  /// "94 %". Null without a match.
  final String? similarity;

  /// Only images are blurred; the words are always shown.
  final bool blurred;

  /// "Episode 7 · 12:34 · 94 %". Null without a match.
  String? get positionAndSimilarity =>
      position == null ? null : '$position · $similarity';
}

String _position(TraceMatch match) =>
    [?match.episode.label, formatTimestamp(match.from)].join(' · ');

/// Rounded down, so a not-sure match never shows "90 %".
String _similarity(double similarity) =>
    // The epsilon keeps 0.29 * 100 = 28.999… from showing as 28.
    '${(similarity * 100 + 1e-9).floor()} %';

/// [isAdult] is null while unknown, and then the image stays blurred: fail
/// closed.
bool _blurred({
  required bool? isAdult,
  required bool blurSetting,
  required bool revealed,
}) => isAdult != false && blurSetting && !revealed;
