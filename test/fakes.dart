import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kore/data/anilist/anilist.dart';
import 'package:kore/data/anilist/login.dart';
import 'package:kore/data/anilist/session.dart';

import 'package:kore/data/providers.dart';
import 'package:kore/data/share_receiver.dart';
import 'package:kore/data/tracemoe/tracemoe_repository.dart';
import 'package:kore/domain/list_entry.dart';
import 'package:kore/domain/anilist_failure.dart';
import 'package:kore/domain/episode.dart';
import 'package:kore/domain/media.dart';
import 'package:kore/domain/media_details.dart';
import 'package:kore/domain/search_failure.dart';
import 'package:kore/domain/search_outcome.dart';
import 'package:kore/domain/viewer.dart';
import 'package:kore/search/search_flow.dart';
import 'package:kore/ui/app.dart';

/// What [FakeTraceMoe.prepare] returns for any image: a valid one-pixel PNG,
/// since Results shows it as "your image".
final preparedBytes = img.encodePng(img.Image(width: 1, height: 1));

/// An image file that reads instantly, without disk I/O (which doesn't
/// complete inside `testWidgets`). Its bytes are its path, so tests can tell
/// which image a search uploaded: see [FakeTraceMoe.preparedPaths].
class FakeImage extends Fake implements File {
  FakeImage(this.path);

  @override
  final String path;

  @override
  Future<Uint8List> readAsBytes() async => utf8.encode(path);
}

class FakeTraceMoe implements TraceMoeRepository {
  /// Answers for the next searches, in order: a [SearchResponse] or a
  /// [SearchFailure] to throw.
  final replies = <Object>[];

  /// When set, every search waits for it before answering.
  Completer<void>? gate;

  /// Thrown by [prepare] when set.
  SearchFailure? prepareFailure;

  Quota quota = const Quota(quota: 100, quotaUsed: 4);

  final prepared = <Uint8List>[];
  final searched = <Uint8List>[];
  int meCalls = 0;

  /// Paths of the [FakeImage]s that were uploaded, in order.
  List<String> get preparedPaths => [for (final b in prepared) utf8.decode(b)];

  @override
  Future<Uint8List> prepare(Uint8List image) async {
    prepared.add(image);
    if (prepareFailure case final failure?) throw failure;
    return preparedBytes;
  }

  @override
  Future<SearchResponse> search(Uint8List bytes) async {
    searched.add(bytes);
    await gate?.future;
    return switch (replies.removeAt(0)) {
      final SearchResponse response => response,
      final SearchFailure failure => throw failure,
      final other => throw ArgumentError(other),
    };
  }

  @override
  Future<Quota> me() async {
    meCalls++;
    return quota;
  }
}

/// Like the real repository, it sends the current login token and asks for
/// List entries only when there is one.
class FakeAniList implements AniList {
  /// Media it knows; other ids are unknown.
  final known = <int, Media>{};

  /// The viewer's list; a known id missing here is not on the list.
  final entries = <int, ListEntry>{};

  /// When set, lookups throw [AniListFailed], as when offline.
  bool failing = false;

  /// When set, fetching the viewer throws [AniListFailed].
  bool viewerFailing = false;

  /// Tokens AniList treats as revoked: a call with one logs out.
  final revoked = <String>{};

  Viewer viewerProfile = const Viewer(name: 'Kana', avatarUrl: null);

  final lookedUp = <({List<int> ids, bool withListEntries})>[];
  int viewerCalls = 0;

  late AniListSession _session;

  void _check(bool failing) {
    if (_session.token case final token? when revoked.contains(token)) {
      _session.reject(token);
      throw const AniListLoggedOut();
    }
    if (failing) throw const AniListFailed();
  }

  @override
  Future<LookupResult> lookup(List<int> ids) async {
    final withListEntries = _session.token != null;
    lookedUp.add((ids: ids, withListEntries: withListEntries));
    _check(failing);
    return (
      found: {
        for (final id in ids)
          if (known[id] case final media?)
            id: (media: media, listEntry: withListEntries ? entries[id] : null),
      },
      withListEntries: withListEntries,
    );
  }

  /// Detail extras by id; an id missing here gets bare details.
  final extras = <int, MediaDetails>{};

  /// When set, details requests throw [AniListFailed].
  bool detailsFailing = false;

  final detailsAsked = <int>[];

  @override
  Future<MediaDetails> details(int id) async {
    detailsAsked.add(id);
    _check(detailsFailing);
    return extras[id] ?? MediaDetails(id: id);
  }

  @override
  Future<Viewer> viewer() async {
    viewerCalls++;
    _check(viewerFailing);
    return viewerProfile;
  }

  /// Thrown by [save] when set.
  AniListFailure? saveFailure;

  final saved = <({int mediaId, ListStatus status, int? progress})>[];

  @override
  Future<ListEntry> save(
    int mediaId, {
    required ListStatus status,
    int? progress,
  }) async {
    saved.add((mediaId: mediaId, status: status, progress: progress));
    _check(false);
    if (saveFailure case final failure?) throw failure;
    return entries[mediaId] = ListEntry(
      status: status,
      progress: progress ?? entries[mediaId]?.progress ?? 0,
    );
  }
}

class MemoryTokenStore implements TokenStore {
  MemoryTokenStore([this.token]);

  String? token;

  @override
  Future<String?> read() async => token;

  @override
  Future<void> write(String token) async => this.token = token;

  @override
  Future<void> clear() async => token = null;
}

/// AniList's login page. By default the viewer approves and AniList
/// redirects with [token]; null [token] means they closed the page.
class FakeBrowser {
  String? token = 'new-token';
  final opened = <Uri>[];

  /// When set, the page stays open until it completes.
  Completer<void>? gate;

  Future<String?> call(Uri url) async {
    opened.add(url);
    await gate?.future;
    final token = this.token;
    return token == null
        ? null
        : 'kore://auth#access_token=$token&token_type=Bearer&expires_in=31536000';
  }
}

/// Overrides that keep tests off the network and the device's storage.
/// Logged out unless [tokens] holds a saved token.
List<Override> fakeRepositories(
  FakeTraceMoe traceMoe,
  FakeAniList aniList, {
  MemoryTokenStore? tokens,
  FakeBrowser? browser,
  String clientId = '1234',
}) => [
  traceMoeRepositoryProvider.overrideWithValue(traceMoe),
  aniListProvider.overrideWith(
    (ref) => aniList.._session = ref.watch(aniListSessionProvider),
  ),
  tokenStoreProvider.overrideWithValue(tokens ?? MemoryTokenStore()),
  browserLoginProvider.overrideWithValue((browser ?? FakeBrowser()).call),
  aniListClientIdProvider.overrideWithValue(clientId),
];

/// The container behind a pumped [KoreApp].
ProviderContainer appContainer(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(KoreApp)));

/// Runs a real search of [path] through the search flow, with trace.moe
/// answering [reply] (a [SearchResponse] or a [SearchFailure]).
Future<void> search(
  ProviderContainer container,
  FakeTraceMoe traceMoe,
  Object reply, {
  String path = 'shot.png',
}) {
  traceMoe.replies.add(reply);
  return container
      .read(searchFlowProvider.notifier)
      .startSearch(FakeImage(path));
}

TraceMatch match(int anilistId, double similarity) => TraceMatch(
  anilistId: anilistId,
  filename: 'show-$anilistId.mkv',
  episode: Episode.parse(7),
  from: 754,
  similarity: similarity,
  imageUrl: 'https://media.trace.moe/image/$anilistId.jpg?size=l',
);

SearchResponse response(List<TraceMatch> matches) =>
    SearchResponse(matches: matches, quota: 100, quotaUsed: 5);

Media media(int id, {bool isAdult = false}) => Media(
  id: id,
  title: 'Show $id',
  coverUrl: null,
  isAdult: isAdult,
  description: null,
  genres: const [],
  status: 'FINISHED',
  episodes: 12,
  format: 'TV',
);

/// [share] delivers an image as if another app shared it.
class FakeShareReceiver implements ShareReceiver {
  void Function(File image)? _onShare;

  @override
  Future<void> start(void Function(File image) onShare) async =>
      _onShare = onShare;

  void share(File image) => _onShare!(image);
}
