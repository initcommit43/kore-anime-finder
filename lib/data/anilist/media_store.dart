import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/add_action.dart';
import '../../domain/anilist_failure.dart';
import '../../domain/media.dart';
import '../providers.dart';
import 'login.dart';
import 'session.dart';

/// Where the Media for one id stands.
enum MediaStatus {
  found,

  /// Being asked for right now.
  loading,

  /// The last request failed: offline, busy or an error.
  failed,

  /// Not asked yet, or AniList doesn't know the id.
  unknown,
}

/// Everything known this session, by AniList id.
@immutable
class MediaStoreState {
  const MediaStoreState._({
    this._media = const {},
    this._listEntries = const {},
    this._loading = const {},
    this._failed = const {},
  });

  final Map<int, Media> _media;

  /// A key is present once AniList answered for it; null = not on the list.
  final Map<int, ListEntry?> _listEntries;

  final Set<int> _loading;
  final Set<int> _failed;

  /// Null while unknown: the match shows its filename, images stay blurred.
  Media? media(int id) => _media[id];

  MediaStatus status(int id) => _media.containsKey(id)
      ? MediaStatus.found
      : _loading.contains(id)
      ? MediaStatus.loading
      : _failed.contains(id)
      ? MediaStatus.failed
      : MediaStatus.unknown;

  ListEntryState listEntry(int id) => !_listEntries.containsKey(id)
      ? const ListEntryUnknown()
      : switch (_listEntries[id]) {
          final entry? => OnList(entry),
          null => const NotOnList(),
        };

  MediaStoreState _copy({
    Map<int, Media>? media,
    Map<int, ListEntry?>? listEntries,
    Set<int>? loading,
    Set<int>? failed,
  }) => MediaStoreState._(
    media: media ?? _media,
    listEntries: listEntries ?? _listEntries,
    loading: loading ?? _loading,
    failed: failed ?? _failed,
  );
}

/// Media and List entries by AniList id, for this session. List entries are
/// dropped and fetched again when the login changes.
final mediaStoreProvider = NotifierProvider<MediaStore, MediaStoreState>(
  MediaStore.new,
);

class MediaStore extends Notifier<MediaStoreState> {
  final _queued = <int>{};
  Future<void>? _batch;
  final _inFlight = <int, Future<void>>{};

  @override
  MediaStoreState build() {
    ref.listen(loginProvider.select((s) => s is LoggedIn), (_, loggedIn) {
      // The entries belonged to whoever was logged in before.
      state = state._copy(listEntries: const {});
      if (loggedIn) unawaited(lookup(state._media.keys));
    });
    return const MediaStoreState._();
  }

  /// Fetches the ids whose Media is unknown, and when logged in also those
  /// whose List entry is unknown. Every lookup asked for before the next
  /// microtask goes out as one request (AniList allows 30 a minute); ids
  /// already on their way aren't asked for twice. Completes once all of
  /// [ids] have an answer or failed. Never throws.
  Future<void> lookup(Iterable<int> ids) {
    final waits = <Future<void>>[];
    for (final id in ids) {
      if (_inFlight[id] case final request?) {
        waits.add(request);
      } else {
        _queued.add(id);
      }
    }
    waits.add(_batch ??= Future.microtask(_sendQueued));
    return Future.wait(waits);
  }

  Future<void> _sendQueued() {
    _batch = null;
    final loggedIn = ref.read(loginProvider) is LoggedIn;
    final missing = [
      for (final id in _queued)
        if (!state._media.containsKey(id) ||
            (loggedIn && !state._listEntries.containsKey(id)))
          id,
    ];
    _queued.clear();
    if (missing.isEmpty) return Future.value();
    final request = _request(missing);
    for (final id in missing) {
      _inFlight[id] = request;
    }
    return request;
  }

  Future<void> _request(List<int> ids) async {
    state = state._copy(
      loading: {...state._loading, ...ids},
      failed: state._failed.difference(ids.toSet()),
    );
    final mark = ref.read(aniListSessionProvider).mark;
    try {
      final result = await ref.read(aniListProvider).lookup(ids);
      // Logged out (or in) while asking: these entries aren't the viewer's.
      final entriesValid =
          result.withListEntries &&
          ref.read(aniListSessionProvider).isCurrent(mark);
      state = state._copy(
        media: {
          ...state._media,
          for (final f in result.found.values) f.media.id: f.media,
        },
        listEntries: {
          ...state._listEntries,
          if (entriesValid)
            for (final f in result.found.values) f.media.id: f.listEntry,
        },
        loading: state._loading.difference(ids.toSet()),
      );
    } on AniListFailure {
      state = state._copy(
        loading: state._loading.difference(ids.toSet()),
        failed: {...state._failed, ...ids},
      );
    } finally {
      ids.forEach(_inFlight.remove);
    }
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
    state = state._copy(listEntries: {...state._listEntries, mediaId: entry});
  }
}
