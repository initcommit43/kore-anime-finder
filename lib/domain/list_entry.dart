/// Status of an entry on the viewer's AniList.
enum ListStatus { watching, planning, completed, dropped, paused, rewatching }

/// The viewer's AniList entry for one Media.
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

String statusLabel(ListStatus status) => switch (status) {
  ListStatus.watching => 'Watching',
  ListStatus.planning => 'Planning',
  ListStatus.completed => 'Completed',
  ListStatus.dropped => 'Dropped',
  ListStatus.paused => 'Paused',
  ListStatus.rewatching => 'Rewatching',
};
