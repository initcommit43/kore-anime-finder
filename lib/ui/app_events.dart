import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/anilist/login.dart';
import '../data/share_receiver.dart';
import '../search/search_flow.dart';

/// Something the app as a whole reacts to, whatever screen is open.
sealed class AppEvent {
  const AppEvent();
}

/// A new result is ready. Searches start from Home, share and crop retry.
class OpenResults extends AppEvent {
  const OpenResults();
}

/// A short message at the bottom of the screen.
class ShowMessage extends AppEvent {
  const ShowMessage(this.text);

  final String text;
}

/// Starts receiving shared images and turns what happens in the search flow
/// and the login into [AppEvent]s. Read once, by the app.
final appEventsProvider = Provider<Stream<AppEvent>>((ref) {
  final events = StreamController<AppEvent>.broadcast(sync: true);
  ref.onDispose(events.close);

  ref.listen(searchFlowProvider, (previous, next) {
    // A swap on Results is SearchDone again; only a new result navigates.
    if (next is SearchDone && previous is! SearchDone) {
      events.add(const OpenResults());
    }
  });

  ref.listen(loginProvider, (previous, next) {
    if (next is! LoggedOut) return;
    if (next.rejected && previous is! LoggedOut) {
      events.add(const ShowMessage('Logged out, log in again'));
    } else if (next.loginFailed &&
        !(previous is LoggedOut && previous.loginFailed)) {
      events.add(const ShowMessage("Couldn't log in to AniList"));
    }
  });

  unawaited(
    ref.read(shareReceiverProvider).start((image) async {
      final start = await ref
          .read(searchFlowProvider.notifier)
          .startSearch(image);
      if (start == SearchStart.busy) {
        events.add(const ShowMessage('A search is already running'));
      }
    }),
  );

  return events.stream;
});
