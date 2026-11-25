import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/add_action.dart';
import '../../domain/anilist_failure.dart';
import '../../domain/media.dart';
import '../providers.dart';
import 'anilist.dart';
import 'login.dart';
import 'session.dart';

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

/// Media and List entries by AniList id, for this session. List entries are
/// dropped and fetched again when the login changes.
final mediaStoreProvider = NotifierProvider<MediaStore, MediaStoreState>(
  MediaStore.new,
);

class MediaStore extends Notifier<MediaStoreState> {
  @override
  MediaStoreState build() {
    ref.listen(loginProvider.select((s) => s is LoggedIn), (_, loggedIn) {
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
    final loggedIn = ref.read(loginProvider) is LoggedIn;
    final missing = {
      for (final id in ids)
        if (!state._media.containsKey(id) ||
            (loggedIn && !state._listEntries.containsKey(id)))
          id,
    }.toList();
    if (missing.isEmpty) return;
    final mark = ref.read(aniListSessionProvider).mark;
    final LookupResult result;
    try {
      result = await ref.read(aniListProvider).lookup(missing);
    } on AniListFailure {
      return;
    }
    // Logged out (or in) while asking: these entries aren't the viewer's.
    final entriesValid =
        result.withListEntries &&
        ref.read(aniListSessionProvider).isCurrent(mark);
    state = MediaStoreState._(
      media: {
        ...state._media,
        for (final f in result.found.values) f.media.id: f.media,
      },
      listEntries: {
        ...state._listEntries,
        if (entriesValid)
          for (final f in result.found.values) f.media.id: f.listEntry,
      },
    );
  }

  /// Saves to the viewer's list; the entry changes here only once AniList
  /// has saved it. Throws an [AniListFailure] when the save fails.
  Future<void> save(
    int mediaId, {
    required ListStatus status,
    int? progress,
  }) async {
    final session = ref.read(aniListSessionProvider);
    final mark = session.mark;
    final entry = await ref
        .read(aniListProvider)
        .save(mediaId, status: status, progress: progress);
    // Logged out (or in as someone else) while saving.
    if (!session.isCurrent(mark)) return;
    state = MediaStoreState._(
      media: state._media,
      listEntries: {...state._listEntries, mediaId: entry},
    );
  }
}
