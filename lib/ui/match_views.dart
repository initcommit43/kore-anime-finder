import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/anilist/login.dart';
import '../data/anilist/media_store.dart';
import '../domain/match_view.dart';
import '../domain/search_outcome.dart';
import '../search/search_flow.dart';
import 'settings/blur_setting.dart';

/// AniList ids the viewer revealed. Lasts until the app closes, on every
/// screen; never saved.
final revealedProvider = NotifierProvider<Revealed, Set<int>>(Revealed.new);

class Revealed extends Notifier<Set<int>> {
  @override
  Set<int> build() => const {};

  void reveal(int anilistId) => state = {...state, anilistId};
}

/// What Results and Details show for one AniList id: its Match in the current
/// result (if any), the Media store's Media and List entry, the blur setting,
/// Reveal and the login.
final matchViewProvider = Provider.family<MatchView, int>((ref, anilistId) {
  final store = ref.watch(mediaStoreProvider);
  return MatchView.of(
    match: ref.watch(
      searchFlowProvider.select((search) => _matchFor(search, anilistId)),
    ),
    media: store.media(anilistId),
    lookup: store.status(anilistId),
    blurSetting: ref.watch(blurAdultProvider),
    revealed: ref.watch(
      revealedProvider.select((revealed) => revealed.contains(anilistId)),
    ),
    loggedIn: ref.watch(
      loginProvider.select(
        (login) => switch (login) {
          LoginLoading() || LoggedOut(loggingIn: true) => null,
          LoggedOut() => false,
          LoggedIn() => true,
        },
      ),
    ),
    listEntry: store.listEntry(anilistId),
  );
});

TraceMatch? _matchFor(SearchState search, int anilistId) {
  if (search case SearchDone(
    result: SearchResult(outcome: final Matched matched),
  )) {
    for (final m in [matched.main, ...matched.alternatives]) {
      if (m.anilistId == anilistId) return m;
    }
  }
  return null;
}
