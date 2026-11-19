import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/add_action.dart';
import '../../domain/media.dart';
import '../providers.dart';

/// Whether requests to AniList carry a token. Stand-in until ticket 15's
/// Viewer replaces it: always logged out.
final loggedInProvider = NotifierProvider<LoggedIn, bool>(LoggedIn.new);

class LoggedIn extends Notifier<bool> {
  @override
  bool build() => false;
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

/// Everything known this session, by AniList id.
@immutable
class MediaStoreState {
  const MediaStoreState._({
    this._media = const {},
    this._listEntries = const {},
  });

  final Map<int, Media> _media;

  /// A key is present once AniList answered for it; null = not on the list.
  final Map<int, ListEntry?> _listEntries;

  /// Null while unknown: the match shows its filename, images stay blurred.
  Media? media(int id) => _media[id];

  ListEntryState listEntry(int id) => !_listEntries.containsKey(id)
      ? const ListEntryUnknown()
      : switch (_listEntries[id]) {
          final entry? => OnList(entry),
          null => const NotOnList(),
        };
}

/// The Media store: what Kore knows this session about each anime, its Media
/// and the viewer's List entry. Media is kept for the session; List entries
/// are dropped when the login changes and fetched again for the new viewer.
/// Results and Detail read from here, never from the repository.
final mediaStoreProvider = NotifierProvider<MediaStore, MediaStoreState>(
  MediaStore.new,
);

class MediaStore extends Notifier<MediaStoreState> {
  @override
  MediaStoreState build() {
    ref.listen(loggedInProvider, (_, loggedIn) {
      // The entries belonged to whoever was logged in before.
      state = MediaStoreState._(media: state._media);
      if (loggedIn) unawaited(lookup(state._media.keys.toList()));
    });
    return const MediaStoreState._();
  }

  /// Asks AniList, in one request, for the ids whose Media is unknown, and
  /// when logged in also those whose List entry is unknown. Ids it couldn't
  /// get stay unknown; a later lookup tries again. Never throws.
  Future<void> lookup(List<int> ids) async {
    final loggedIn = ref.read(loggedInProvider);
    final missing = {
      for (final id in ids)
        if (!state._media.containsKey(id) ||
            (loggedIn && !state._listEntries.containsKey(id)))
          id,
    }.toList();
    if (missing.isEmpty) return;
    final found = await ref
        .read(aniListRepositoryProvider)
        .lookup(missing, withListEntry: loggedIn);
    // Logged out (or in) while asking: these entries aren't the viewer's.
    final entriesValid = loggedIn && ref.read(loggedInProvider);
    state = MediaStoreState._(
      media: {
        ...state._media,
        for (final f in found.values) f.media.id: f.media,
      },
      listEntries: {
        ...state._listEntries,
        if (entriesValid)
          for (final f in found.values) f.media.id: f.listEntry,
      },
    );
  }
}
