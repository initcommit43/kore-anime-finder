import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../data/tracemoe/tracemoe_repository.dart';
import '../../domain/media.dart';
import '../../domain/search_failure.dart';
import '../../domain/search_outcome.dart';

/// Everything the result screen needs from one search.
class SearchResult {
  const SearchResult({
    required this.image,
    required this.uploaded,
    required this.outcome,
    required this.media,
  });

  /// The picked or shared file, for crop retry.
  final File image;

  /// The compressed bytes that were sent; shown as "your image".
  final Uint8List uploaded;

  final SearchOutcome outcome;

  /// AniList media by id. A missing id is unknown: filename as title, blurred.
  final Map<int, Media> media;
}

sealed class SearchState {
  const SearchState();
}

class SearchIdle extends SearchState {
  const SearchIdle();
}

class SearchRunning extends SearchState {
  const SearchRunning();
}

class SearchFailed extends SearchState {
  const SearchFailed(this.failure);

  final SearchFailure failure;

  FailureMessage get message => messageFor(failure);
}

class SearchDone extends SearchState {
  const SearchDone(this.result);

  final SearchResult result;
}

/// Searches left today, from trace.moe `/me`. Loaded on launch; the search
/// flow refreshes it after each search. Not retried on failure: the counter
/// just stays hidden.
final quotaProvider = FutureProvider<Quota>(
  (ref) => ref.watch(traceMoeRepositoryProvider).me(),
  retry: (_, _) => null,
);

final searchFlowProvider = NotifierProvider<SearchFlow, SearchState>(
  SearchFlow.new,
);

/// Runs one search end to end: compress, trace.moe, AniList, classify. One at
/// a time, no queue.
class SearchFlow extends Notifier<SearchState> {
  File? _image;
  Uint8List? _prepared;

  @override
  SearchState build() => const SearchIdle();

  /// The single entry point for gallery, share and crop retry. Ignored while
  /// a search is running.
  Future<void> startSearch(File image) async {
    if (state is SearchRunning) return;
    _image = image;
    _prepared = null;
    await _run();
  }

  /// Searches again after a failure, re-sending the same compressed bytes.
  Future<void> retry() async {
    final current = state;
    if (current is! SearchFailed || !current.message.canRetry) return;
    await _run();
  }

  Future<void> _run() async {
    state = const SearchRunning();
    final image = _image!;
    final traceMoe = ref.read(traceMoeRepositoryProvider);
    try {
      final bytes = _prepared ??= await traceMoe.prepare(
        await image.readAsBytes(),
      );
      final SearchResponse response;
      try {
        response = await traceMoe.search(bytes);
      } finally {
        ref.invalidate(quotaProvider);
      }
      final media = await ref.read(aniListRepositoryProvider).lookup([
        for (final m in response.matches) m.anilistId,
      ]);
      state = SearchDone(
        SearchResult(
          image: image,
          uploaded: bytes,
          outcome: classify(response.matches),
          media: media,
        ),
      );
    } on SearchFailure catch (failure) {
      state = SearchFailed(failure);
    } catch (_) {
      // E.g. the file can't be read: don't leave the button stuck.
      state = const SearchIdle();
      rethrow;
    }
  }
}
