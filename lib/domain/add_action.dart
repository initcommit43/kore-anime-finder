/// Status of an entry on the user's AniList.
enum ListStatus { watching, planning, completed, dropped, paused, rewatching }

/// The user's existing AniList entry for a show.
class ListEntry {
  const ListEntry({required this.status, required this.progress});

  final ListStatus status;
  final int progress;
}

/// What is known about the viewer's List entry for one Media.
sealed class ListEntryState {
  const ListEntryState();
}

/// Not asked yet, the request failed, or logged out. Never the same as
/// [NotOnList]: "Add to AniList" must not guess from it.
class ListEntryUnknown extends ListEntryState {
  const ListEntryUnknown();
}

class NotOnList extends ListEntryState {
  const NotOnList();
}

class OnList extends ListEntryState {
  const OnList(this.entry);

  final ListEntry entry;
}

/// What "Add to AniList" offers. It never moves progress backwards.
sealed class AddAction {
  const AddAction();
}

/// Not on the list yet: sheet pre-filled with these values, both editable.
class AddNew extends AddAction {
  const AddNew({required this.status, required this.progress});

  final ListStatus status;
  final int? progress;
}

/// On the list but behind the match: "Update progress [from] → [to]".
class UpdateProgress extends AddAction {
  const UpdateProgress({
    required this.from,
    required this.to,
    required this.status,
  });

  final int from;
  final int to;

  /// Status after saving.
  final ListStatus status;
}

/// Already on the list and nothing to move forward: "On your list · status".
/// Opens the edit sheet without pre-filling anything.
class AlreadyOnList extends AddAction {
  const AlreadyOnList({required this.status});

  final ListStatus status;
}

/// Decides what "Add to AniList" offers for a match at [episode] (null for
/// movies and some specials). [totalEpisodes] is the show's episode count,
/// null while unknown; a match past it is capped.
AddAction decideAddAction({
  required ListEntry? entry,
  required int? episode,
  int? totalEpisodes,
}) {
  if (episode != null && totalEpisodes != null && episode > totalEpisodes) {
    episode = totalEpisodes;
  }
  if (entry == null) {
    return AddNew(status: ListStatus.watching, progress: episode);
  }
  if (episode == null ||
      entry.status == ListStatus.completed ||
      entry.progress >= episode) {
    return AlreadyOnList(status: entry.status);
  }
  return UpdateProgress(
    from: entry.progress,
    to: episode,
    status: entry.status == ListStatus.planning
        ? ListStatus.watching
        : entry.status,
  );
}

String statusLabel(ListStatus status) => switch (status) {
  ListStatus.watching => 'Watching',
  ListStatus.planning => 'Planning',
  ListStatus.completed => 'Completed',
  ListStatus.dropped => 'Dropped',
  ListStatus.paused => 'Paused',
  ListStatus.rewatching => 'Rewatching',
};
