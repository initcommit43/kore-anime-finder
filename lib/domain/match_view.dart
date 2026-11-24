import 'add_action.dart';
import 'media.dart';
import 'search_outcome.dart';
import 'timestamp.dart';

/// What one Match shows on screen. Pure: the screens pick the image, this
/// decides the words, whether images are blurred and what "Add to AniList"
/// does.
class MatchView {
  const MatchView._({
    required this.title,
    required this.position,
    required this.similarity,
    required this.blurred,
    required this.add,
  });

  /// [match] is null when the Media isn't in the current result (Detail
  /// opened for it anyway). [media] is null while unknown: AniList loading,
  /// unreachable, or it doesn't know the id. [revealed] means the viewer
  /// tapped "Tap to show" for this AniList id. [loggedIn] is null while the
  /// login is still being checked at launch.
  factory MatchView.of({
    required TraceMatch? match,
    required Media? media,
    required bool blurSetting,
    required bool revealed,
    required bool? loggedIn,
    required ListEntryState listEntry,
  }) => MatchView._(
    title: media?.title ?? match?.filename ?? 'Unknown anime',
    position: match == null ? null : _position(match),
    similarity: match == null ? null : _similarity(match.similarity),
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
  );

  /// Romaji title from AniList; the trace.moe filename while it's unknown.
  final String title;

  /// "Episode 7 · 12:34", or just the timestamp. Null without a match.
  final String? position;

  /// "94 %". Null without a match.
  final String? similarity;

  /// Only images are blurred; the words are always shown.
  final bool blurred;

  final AddButton add;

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
