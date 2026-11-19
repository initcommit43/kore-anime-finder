import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kore/data/anilist/anilist_repository.dart';
import 'package:kore/data/anilist/media_store.dart';
import 'package:kore/data/providers.dart';
import 'package:kore/data/share_receiver.dart';
import 'package:kore/data/tracemoe/tracemoe_repository.dart';
import 'package:kore/domain/add_action.dart';
import 'package:kore/domain/episode.dart';
import 'package:kore/domain/media.dart';
import 'package:kore/domain/search_failure.dart';
import 'package:kore/domain/search_outcome.dart';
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

class FakeAniList implements AniListRepository {
  /// Media it knows; other ids are unknown.
  final known = <int, Media>{};

  /// The viewer's list; a known id missing here is not on the list.
  final entries = <int, ListEntry>{};

  /// When set, every lookup fails (empty result), like the real one offline.
  bool failing = false;

  final lookedUp = <({List<int> ids, bool withListEntry})>[];

  @override
  Future<Map<int, Lookup>> lookup(
    List<int> ids, {
    bool withListEntry = false,
  }) async {
    lookedUp.add((ids: ids, withListEntry: withListEntry));
    if (failing) return const {};
    return {
      for (final id in ids)
        if (known[id] case final media?)
          id: (media: media, listEntry: withListEntry ? entries[id] : null),
    };
  }
}

/// The login stand-in, switchable from tests.
class FakeLoggedIn extends LoggedIn {
  FakeLoggedIn({this.initial = false});

  final bool initial;

  @override
  bool build() => initial;

  void set(bool loggedIn) => state = loggedIn;
}

/// Overrides that keep tests off the network.
List<Override> fakeRepositories(FakeTraceMoe traceMoe, FakeAniList aniList) => [
  traceMoeRepositoryProvider.overrideWithValue(traceMoe),
  aniListRepositoryProvider.overrideWithValue(aniList),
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

/// Share sheet stand-in: [share] delivers an image like `MainActivity` would.
class FakeShareReceiver implements ShareReceiver {
  void Function(File image)? _onShare;

  @override
  Future<void> start(void Function(File image) onShare) async =>
      _onShare = onShare;

  void share(File image) => _onShare!(image);
}
