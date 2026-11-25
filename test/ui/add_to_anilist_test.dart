import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kore/domain/list_entry.dart';
import 'package:kore/domain/anilist_failure.dart';
import 'package:kore/domain/episode.dart';
import 'package:kore/domain/search_outcome.dart';
import 'package:kore/ui/app.dart';
import 'package:kore/ui/router.dart';

import '../fakes.dart';

void main() {
  late FakeAniList aniList;

  setUp(() => aniList = FakeAniList()..known[21] = media(21));

  /// The result for a match of show 21 at episode 7 (of 12).
  Future<ProviderContainer> pumpResult(
    WidgetTester tester, {
    bool loggedIn = true,
    TraceMatch? found,
  }) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final traceMoe = FakeTraceMoe();
    final container = ProviderContainer(
      overrides: fakeRepositories(
        traceMoe,
        aniList,
        tokens: MemoryTokenStore(loggedIn ? 'saved-token' : null),
      ),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const KoreApp()),
    );
    await tester.pumpAndSettle();
    await search(container, traceMoe, response([found ?? match(21, 0.95)]));
    await tester.pumpAndSettle();
    return container;
  }

  Finder button(String label) => find.widgetWithText(FilledButton, label);

  Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('not on the list: adds as Watching at the matched episode', (
    tester,
  ) async {
    await pumpResult(tester);

    await tapAndSettle(tester, button('Add to AniList'));
    expect(find.text('Watching'), findsOneWidget);
    expect(find.text('7 / 12'), findsOneWidget);
    await tapAndSettle(tester, button('Save'));

    expect(aniList.saved.single, (
      mediaId: 21,
      status: ListStatus.watching,
      progress: 7,
    ));
    expect(find.text('Save'), findsNothing, reason: 'sheet closed');
    expect(button('On your list · Watching'), findsOneWidget);
  });

  testWidgets('behind the match: updates progress', (tester) async {
    aniList.entries[21] = const ListEntry(
      status: ListStatus.watching,
      progress: 4,
    );
    await pumpResult(tester);

    await tapAndSettle(tester, button('Update progress 4 → 7'));
    expect(find.text('7 / 12'), findsOneWidget);
    await tapAndSettle(tester, button('Save'));

    expect(aniList.saved.single.progress, 7);
    expect(button('On your list · Watching'), findsOneWidget);
  });

  testWidgets('the stepper changes progress, within the episode count', (
    tester,
  ) async {
    await pumpResult(tester);
    await tapAndSettle(tester, button('Add to AniList'));

    for (var i = 0; i < 8; i++) {
      await tester.tap(find.byTooltip('One more'));
      await tester.pump();
    }
    expect(find.text('12 / 12'), findsOneWidget);
    await tapAndSettle(tester, button('Save'));

    expect(aniList.saved.single.progress, 12);
  });

  testWidgets('completed: on your list, opens the sheet unchanged', (
    tester,
  ) async {
    aniList.entries[21] = const ListEntry(
      status: ListStatus.completed,
      progress: 12,
    );
    await pumpResult(tester);

    await tapAndSettle(tester, button('On your list · Completed'));

    expect(find.text('Completed'), findsWidgets);
    expect(find.text('12 / 12'), findsOneWidget);
  });

  testWidgets('no episode (a movie): status only', (tester) async {
    await pumpResult(
      tester,
      found: TraceMatch(
        anilistId: 21,
        filename: 'movie.mkv',
        episode: Episode.parse(null),
        from: 754,
        similarity: 0.95,
        imageUrl: 'https://media.trace.moe/image/21.jpg?size=l',
      ),
    );

    await tapAndSettle(tester, button('Add to AniList'));
    expect(find.text('Episodes watched'), findsNothing);
    await tapAndSettle(tester, button('Save'));

    expect(aniList.saved.single.progress, isNull);
  });

  testWidgets('List entry unknown: disabled, "Couldn\'t check your list"', (
    tester,
  ) async {
    aniList.failing = true;
    await pumpResult(tester);

    final add = tester.widget<FilledButton>(button("Couldn't check your list"));
    expect(add.onPressed, isNull);
  });

  testWidgets('logged out: the button logs in, then offers to add', (
    tester,
  ) async {
    await pumpResult(tester, loggedIn: false);

    await tapAndSettle(tester, button('Add to AniList'));

    expect(find.text('Save'), findsNothing, reason: 'logged in, no sheet yet');
    await tapAndSettle(tester, button('Add to AniList'));
    expect(find.text('7 / 12'), findsOneWidget);
  });

  testWidgets('busy: the sheet stays open and says so', (tester) async {
    aniList.saveFailure = const AniListBusy();
    await pumpResult(tester);

    await tapAndSettle(tester, button('Add to AniList'));
    await tapAndSettle(tester, button('Save'));

    expect(find.text('Busy, try again in a minute'), findsOneWidget);
    expect(button('Save'), findsOneWidget);
  });

  testWidgets('any other failure: the sheet stays open with an error', (
    tester,
  ) async {
    aniList.saveFailure = const AniListFailed();
    await pumpResult(tester);

    await tapAndSettle(tester, button('Add to AniList'));
    await tapAndSettle(tester, button('Save'));

    expect(find.text("Couldn't save. Try again."), findsOneWidget);
  });

  testWidgets('token rejected while saving: sheet closes, logged out', (
    tester,
  ) async {
    await pumpResult(tester);
    aniList.revoked.add('saved-token');

    await tapAndSettle(tester, button('Add to AniList'));
    await tapAndSettle(tester, button('Save'));

    expect(find.text('Save'), findsNothing);
    expect(find.text('Logged out, log in again'), findsOneWidget);
    expect(button('Add to AniList'), findsOneWidget);
  });

  testWidgets('Detail has the same button', (tester) async {
    final container = await pumpResult(tester);

    unawaited(container.read(routerProvider).push(Routes.detail(21)));
    await tester.pumpAndSettle();
    await tapAndSettle(tester, button('Add to AniList'));
    await tapAndSettle(tester, button('Save'));

    expect(button('On your list · Watching'), findsOneWidget);
  });
}
