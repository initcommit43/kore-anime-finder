import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:kore/data/anilist/anilist_repository.dart';
import 'package:kore/data/providers.dart';
import 'package:kore/data/share_receiver.dart';
import 'package:kore/data/tracemoe/tracemoe_repository.dart';
import 'package:kore/domain/episode.dart';
import 'package:kore/domain/media.dart';
import 'package:kore/domain/search_failure.dart';
import 'package:kore/domain/search_outcome.dart';
import 'package:kore/ui/search/search_flow.dart';

/// What [FakeTraceMoe.prepare] returns for any image.
final preparedBytes = Uint8List.fromList([9, 9]);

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
  final lookedUp = <List<int>>[];

  @override
  bool get withListEntry => false;

  @override
  Future<Map<int, Media>> lookup(List<int> ids) async {
    lookedUp.add(ids);
    return {for (final id in ids) id: ?known[id]};
  }

  @override
  Media? cached(int id) => known[id];
}

/// Overrides that keep tests off the network.
List<Override> fakeRepositories(FakeTraceMoe traceMoe, FakeAniList aniList) => [
  traceMoeRepositoryProvider.overrideWithValue(traceMoe),
  aniListRepositoryProvider.overrideWithValue(aniList),
];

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

/// A search flow the test drives directly.
class ScriptedFlow extends SearchFlow {
  ScriptedFlow(this.initial);

  final SearchState initial;
  final started = <File>[];
  int retries = 0;

  @override
  SearchState build() => initial;

  void emit(SearchState next) => state = next;

  @override
  Future<void> startSearch(File image) async => started.add(image);

  @override
  Future<void> retry() async => retries++;
}

/// Share sheet stand-in: [share] delivers an image like `MainActivity` would.
class FakeShareReceiver implements ShareReceiver {
  void Function(File image)? _onShare;

  @override
  Future<void> start(void Function(File image) onShare) async =>
      _onShare = onShare;

  void share(File image) => _onShare!(image);
}
