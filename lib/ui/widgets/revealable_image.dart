import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/anilist/login.dart';
import '../../data/anilist/media_store.dart';
import '../../domain/match_view.dart';
import '../../domain/search_outcome.dart';
import '../settings/blur_setting.dart';
import 'images.dart';

/// AniList ids the viewer revealed. Lasts until the app closes, on every
/// screen; never saved.
final revealedProvider = NotifierProvider<Revealed, Set<int>>(Revealed.new);

class Revealed extends Notifier<Set<int>> {
  @override
  Set<int> build() => const {};

  void reveal(int anilistId) => state = {...state, anilistId};
}

/// Builds [MatchView]s from what the screen watches, once per build, so lazy
/// list builders can use it without watching anything themselves.
class MatchViews {
  MatchViews.watch(WidgetRef ref)
    : _store = ref.watch(mediaStoreProvider),
      _blurSetting = ref.watch(blurAdultProvider),
      _revealed = ref.watch(revealedProvider),
      _loggedIn = switch (ref.watch(loginProvider)) {
        LoginLoading() || LoggedOut(loggingIn: true) => null,
        LoggedOut() => false,
        LoggedIn() => true,
      };

  final MediaStoreState _store;
  final bool _blurSetting;
  final Set<int> _revealed;
  final bool? _loggedIn;

  MatchView of(TraceMatch match) => forId(match.anilistId, match);

  /// [match] is null when [anilistId] isn't in the current result.
  MatchView forId(int anilistId, TraceMatch? match) => MatchView.of(
    match: match,
    media: _store.media(anilistId),
    blurSetting: _blurSetting,
    revealed: _revealed.contains(anilistId),
    loggedIn: _loggedIn,
    listEntry: _store.listEntry(anilistId),
  );
}

/// Blurred: a tap reveals
/// [anilistId]. Clear: a tap opens it full screen. No [url]: a placeholder.
class RevealableImage extends ConsumerWidget {
  const RevealableImage({
    super.key,
    required this.anilistId,
    required this.url,
    required this.blurred,
    this.compact = false,
  });

  final int anilistId;
  final String? url;
  final bool blurred;

  /// Thumbnail size: placeholder without text.
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = this.url;
    if (url == null) return ImagePlaceholder(compact: compact);
    return GestureDetector(
      onTap: blurred
          ? () => ref.read(revealedProvider.notifier).reveal(anilistId)
          : () => openFullScreen(context, StillImage(url)),
      child: Blur(
        blurred: blurred,
        child: StillImage(url, compact: compact),
      ),
    );
  }
}
