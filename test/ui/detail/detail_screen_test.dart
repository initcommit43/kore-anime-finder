import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kore/domain/media.dart';
import 'package:kore/domain/search_outcome.dart';
import 'package:kore/ui/app.dart';
import 'package:kore/ui/router.dart';
import 'package:kore/ui/search/search_flow.dart';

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

  Future<void> pumpDetail(WidgetTester tester, {Media? known}) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    aniList = FakeAniList();
    if (known != null) aniList.known[known.id] = known;
    final result = SearchResult(
      image: File('shot.png'),
      uploaded: img.encodePng(img.Image(width: 1, height: 1)),
      outcome: classify([match(21, 0.95)]),
      media: {21: ?known},
    );
    final container = ProviderContainer(
      overrides: [
        ...fakeRepositories(FakeTraceMoe(), aniList),
        searchFlowProvider.overrideWith(() => ScriptedFlow(SearchDone(result))),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const KoreApp()),
    );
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
    expect(aniList.lookedUp, isEmpty, reason: 'no new AniList request');
  });

  testWidgets('adult: cover blurred until tapped', (tester) async {
    await pumpDetail(tester, known: onePiece(isAdult: true));

    expect(find.text('ONE PIECE'), findsOneWidget);
    expect(find.text('Tap to show'), findsOneWidget);

    await tester.tap(find.text('Tap to show'));
    await tester.pumpAndSettle();
    expect(find.text('Tap to show'), findsNothing);
  });

  testWidgets('AniList unknown: trace.moe data, blurred, note', (tester) async {
    await pumpDetail(tester);

    expect(find.text('show-21.mkv'), findsOneWidget);
    expect(find.text('Episode 7 · 12:34 · 95 %'), findsOneWidget);
    expect(find.text('Tap to show'), findsOneWidget);
    expect(
      find.text("Details unavailable: AniList couldn't be reached."),
      findsOneWidget,
    );
    expect(aniList.lookedUp, isEmpty);
  });
}
