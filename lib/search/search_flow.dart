import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/anilist/media_store.dart';
import '../data/providers.dart';
import '../data/tracemoe/tracemoe_repository.dart';
import '../domain/search_failure.dart';
import '../domain/search_outcome.dart';

/// What one search found. The Media for its matches is in the Media store.
class SearchResult {
  const SearchResult({
    required this.image,
    required this.uploaded,
    required this.outcome,
  });

  /// The picked or shared file, for crop retry.
  final File image;

  /// The compressed bytes that were sent; shown as "your image".
  final Uint8List uploaded;

  final SearchOutcome outcome;

  SearchResult withOutcome(SearchOutcome outcome) =>
      SearchResult(image: image, uploaded: uploaded, outcome: outcome);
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

/// Whether [SearchFlow.startSearch] took the image.
enum SearchStart {
  /// Searched; the future completed when the search finished.
  started,

  /// Another search was running, so nothing was sent. Answered at once.
  busy,
}

/// Runs one search end to end: compress, trace.moe, AniList, classify. One at
/// a time, no queue.
class SearchFlow extends Notifier<SearchState> {
  File? _image;
  Uint8List? _prepared;

  @override
  SearchState build() => const SearchIdle();

  /// While a search is running it sends nothing and answers [SearchStart.busy].
  Future<SearchStart> startSearch(File image) async {
    if (state is SearchRunning) return SearchStart.busy;
    _image = image;
    _prepared = null;
    await _run();
    return SearchStart.started;
  }

  /// Shows [alternative] in the main slot of the current result; the main
  /// Match takes its place among the alternatives.
  void swap(TraceMatch alternative) {
    if (state case SearchDone(:final result)) {
      if (result.outcome case final Matched matched) {
        state = SearchDone(result.withOutcome(matched.swap(alternative)));
      }
    }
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
      // Waited for, so Results never shows Media that is still loading.
      await ref.read(mediaStoreProvider.notifier).lookup([
        for (final m in response.matches) m.anilistId,
      ]);
      state = SearchDone(
        SearchResult(
          image: image,
          uploaded: bytes,
          outcome: classify(response.matches),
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
