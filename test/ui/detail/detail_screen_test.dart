import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kore/domain/media.dart';
import 'package:kore/ui/app.dart';
import 'package:kore/ui/router.dart';

import '../../fakes.dart';

Media onePiece({bool isAdult = false}) => Media(
  id: 21,
  title: 'ONE PIECE',
  coverUrl: 'https://img.anili.st/21.jpg',
  isAdult: isAdult,
  description: 'Gold Roger was known as the Pirate King.<br><br>Example.',
  genres: const ['Action', 'Adventure'],
  status: 'RELEASING',
  episodes: null,
  format: 'TV',
);

void main() {
  late FakeAniList aniList;

  /// [failing]: AniList is unreachable during the search; with [recovers] it
  /// is back by the time Details opens.
  Future<void> pumpDetail(
    WidgetTester tester, {
    Media? known,
    bool failing = false,
    bool recovers = true,
  }) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    aniList = FakeAniList()..failing = failing;
    if (known != null) aniList.known[known.id] = known;
    final traceMoe = FakeTraceMoe();
    final container = ProviderContainer(
      overrides: fakeRepositories(traceMoe, aniList),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const KoreApp()),
    );
    await search(container, traceMoe, response([match(21, 0.95)]));
    await tester.pumpAndSettle();
    if (recovers) aniList.failing = false;
    container.read(routerProvider).go(Routes.detail(21));
    await tester.pumpAndSettle();
  }

  testWidgets('shows title, info, genres and plain synopsis', (tester) async {
    await pumpDetail(tester, known: onePiece());

    expect(find.text('ONE PIECE'), findsOneWidget);
    expect(find.text('TV · Airing'), findsOneWidget);
    expect(find.text('Episode 7 · 12:34 · 95 %'), findsOneWidget);
    expect(find.text('Action'), findsOneWidget);
    expect(find.text('Adventure'), findsOneWidget);
    expect(
      find.text('Gold Roger was known as the Pirate King.\n\nExample.'),
      findsOneWidget,
    );
    expect(find.text('Tap to show'), findsNothing);
    expect(find.text('Add to AniList'), findsOneWidget);
    expect(aniList.lookedUp, hasLength(1), reason: 'only the search asked');
  });

  testWidgets('adult: cover blurred until tapped', (tester) async {
    await pumpDetail(tester, known: onePiece(isAdult: true));

    expect(find.text('ONE PIECE'), findsOneWidget);
    expect(find.text('Tap to show'), findsOneWidget);

    await tester.tap(find.text('Tap to show'));
    await tester.pumpAndSettle();
    expect(find.text('Tap to show'), findsNothing);
  });

  testWidgets('AniList doesn\'t know it: a note instead of the synopsis', (
    tester,
  ) async {
    await pumpDetail(tester);

    expect(find.text('show-21.mkv'), findsOneWidget);
    expect(find.text('AniList has no details for this anime.'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
  });

  testWidgets('AniList unreachable during the search: Details asks again', (
    tester,
  ) async {
    await pumpDetail(tester, known: onePiece(), failing: true);

    expect(aniList.lookedUp, hasLength(2));
    expect(find.text('ONE PIECE'), findsOneWidget);
  });

  testWidgets('still unreachable: Try again asks once more', (tester) async {
    await pumpDetail(tester, known: onePiece(), failing: true, recovers: false);

    expect(
      find.text("Details unavailable: AniList couldn't be reached."),
      findsOneWidget,
    );

    aniList.failing = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(find.text('ONE PIECE'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
  });
}
