import 'add_action.dart';
import 'media.dart';
import 'media_labels.dart';
import 'search_outcome.dart';
import 'timestamp.dart';

/// Everything a screen shows for one AniList id. Pure: it decides the words,
/// the images, whether they are blurred and what "Add to AniList" does.
class MatchView {
  const MatchView._({
    required this.match,
    required this.title,
    required this.position,
    required this.similarity,
    required this.stillUrl,
    required this.coverUrl,
    required this.blurred,
    required this.add,
    required this.info,
    required this.genres,
    required this.synopsis,
    required this.lookup,
  });

  /// [match] is null when the Media isn't in the current result (Detail
  /// opened for it anyway). [media] is null while unknown: AniList loading,
  /// unreachable, or it doesn't know the id; [lookup] says which. [revealed]
  /// means the viewer tapped "Tap to show" for this AniList id. [loggedIn] is
  /// null while that isn't settled: the login is being checked at launch, or
  /// AniList's login page is open.
  factory MatchView.of({
    required TraceMatch? match,
    required Media? media,
    MediaLookup lookup = MediaLookup.unknown,
    required bool blurSetting,
    required bool revealed,
    required bool? loggedIn,
    required ListEntryState listEntry,
  }) => MatchView._(
    match: match,
    title: media?.title ?? match?.filename ?? 'Unknown anime',
    position: match == null ? null : _position(match),
    similarity: match == null ? null : _similarity(match.similarity),
    stillUrl: match?.imageUrl,
    // Without AniList, the trace.moe still is the only picture there is.
    coverUrl: media?.coverUrl ?? match?.imageUrl,
    blurred: _blurred(
      isAdult: media?.isAdult,
      blurSetting: blurSetting,
      revealed: revealed,
    ),
    add: _addButton(
      loggedIn: loggedIn,
      listEntry: listEntry,
      episode: match?.episode.number,
      totalEpisodes: media?.episodes,
    ),
    info: media == null ? '' : mediaInfo(media),
    genres: media?.genres ?? const [],
    synopsis: switch (media?.description) {
      final description? => plainDescription(description),
      null => null,
    },
    lookup: media != null ? MediaLookup.found : lookup,
  );

  /// The trace.moe match for this id in the current result.
  final TraceMatch? match;

  /// Romaji title from AniList; the trace.moe filename while it's unknown.
  final String title;

  /// "Episode 7 · 12:34", or just the timestamp. Null without a match.
  final String? position;

  /// "94 %". Null without a match.
  final String? similarity;

  /// The frame trace.moe matched. Null without a match.
  final String? stillUrl;

  /// AniList's cover, or the still while AniList doesn't know the show.
  final String? coverUrl;

  /// Only images are blurred; the words are always shown.
  final bool blurred;

  final AddButton add;

  /// "TV · 12 episodes · Finished"; empty without Media.
  final String info;

  final List<String> genres;

  /// AniList's description as plain text.
  final String? synopsis;

  final MediaLookup lookup;

  /// "Episode 7 · 12:34 · 94 %". Null without a match.
  String? get positionAndSimilarity =>
      position == null ? null : '$position · $similarity';
}

/// The "Add to AniList" button: its label and what a tap does.
sealed class AddButton {
  const AddButton(this.label);

  final String label;
}

/// Logged out: a tap starts login.
class AddLogsIn extends AddButton {
  const AddLogsIn() : super('Add to AniList');
}

class AddDisabled extends AddButton {
  const AddDisabled(super.label);
}

/// A tap opens the edit sheet with [status] and [progress] filled in. Without
/// an episode to go by, [progress] is null and the sheet only sets the status.
class AddOpensSheet extends AddButton {
  const AddOpensSheet(
    super.label, {
    required this.status,
    required this.progress,
    required this.maxProgress,
  });

  final ListStatus status;
  final int? progress;

  /// The show's episode count, when AniList knows it.
  final int? maxProgress;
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

/// An unknown List entry never goes through the progress rule: guessing
/// "not on the list" could offer to add a show that is already there.
AddButton _addButton({
  required bool? loggedIn,
  required ListEntryState listEntry,
  required int? episode,
  required int? totalEpisodes,
}) {
  if (loggedIn == null) return const AddDisabled('Add to AniList');
  if (!loggedIn) return const AddLogsIn();
  final ListEntry? entry;
  switch (listEntry) {
    case ListEntryUnknown():
      return const AddDisabled("Couldn't check your list");
    case NotOnList():
      entry = null;
    case OnList(entry: final onList):
      entry = onList;
  }
  final action = decideAddAction(
    entry: entry,
    episode: episode,
    totalEpisodes: totalEpisodes,
  );
  return switch (action) {
    AddNew(:final status, :final progress) => AddOpensSheet(
      'Add to AniList',
      status: status,
      progress: progress,
      maxProgress: totalEpisodes,
    ),
    UpdateProgress(:final from, :final to, :final status) => AddOpensSheet(
      'Update progress $from → $to',
      status: status,
      progress: to,
      maxProgress: totalEpisodes,
    ),
    AlreadyOnList(:final status) => AddOpensSheet(
      'On your list · ${statusLabel(status)}',
      status: status,
      progress: episode == null ? null : entry!.progress,
      maxProgress: totalEpisodes,
    ),
  };
}
