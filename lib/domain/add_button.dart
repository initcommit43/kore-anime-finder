import 'list_entry.dart';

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

/// What "Add to AniList" offers for a match at [episode] (null for movies,
/// some specials, and Details without a match). [loggedIn] is null while
/// that isn't settled. [totalEpisodes] is null while unknown; a match past it
/// is capped. Progress never moves backwards and a completed show is never
/// changed.
AddButton addButton({
  required bool? loggedIn,
  required ListEntryState listEntry,
  required int? episode,
  required int? totalEpisodes,
}) {
  if (loggedIn == null) return const AddDisabled('Add to AniList');
  if (!loggedIn) return const AddLogsIn();
  if (episode != null && totalEpisodes != null && episode > totalEpisodes) {
    episode = totalEpisodes;
  }
  AddOpensSheet sheet(String label, ListStatus status, int? progress) =>
      AddOpensSheet(
        label,
        status: status,
        progress: progress,
        maxProgress: totalEpisodes,
      );
  switch (listEntry) {
    // Guessing "not on the list" could offer to add a show already there.
    case ListEntryUnknown():
      return const AddDisabled("Couldn't check your list");
    case NotOnList():
      return sheet('Add to AniList', ListStatus.watching, episode);
    case OnList(:final entry)
        when episode == null ||
            entry.status == ListStatus.completed ||
            entry.progress >= episode:
      return sheet(
        'On your list · ${statusLabel(entry.status)}',
        entry.status,
        episode == null ? null : entry.progress,
      );
    case OnList(:final entry):
      return sheet(
        'Update progress ${entry.progress} → $episode',
        entry.status == ListStatus.planning
            ? ListStatus.watching
            : entry.status,
        episode,
      );
  }
}
