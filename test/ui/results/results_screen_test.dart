import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kore/domain/media.dart';
import 'package:kore/domain/search_failure.dart';
import 'package:kore/domain/search_outcome.dart';
import 'package:kore/ui/app.dart';
import 'package:kore/ui/detail/detail_screen.dart';
import 'package:kore/ui/results/crop.dart';
import 'package:kore/ui/router.dart';
import 'package:kore/ui/search/search_flow.dart';

import '../../fakes.dart';

final onePixelPng = img.encodePng(img.Image(width: 1, height: 1));

void main() {
  late ScriptedFlow flow;

  /// What the fake crop screen returns; null = cancelled.
  File? cropped;
  final cropSources = <File>[];

  setUp(() {
    cropped = File('cropped.jpg');
    cropSources.clear();
  });

  Future<void> pumpResult(
    WidgetTester tester,
    List<TraceMatch> matches, {
    Map<int, Media> known = const {},
  }) async {
    // A phone in portrait, so the headline is on screen.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final result = SearchResult(
      image: File('shot.png'),
      uploaded: onePixelPng,
      outcome: classify(matches),
      media: known,
    );
    flow = ScriptedFlow(SearchDone(result));
    final container = ProviderContainer(
      overrides: [
        ...fakeRepositories(FakeTraceMoe(), FakeAniList()),
        searchFlowProvider.overrideWith(() => flow),
        cropImageProvider.overrideWithValue((image) async {
          cropSources.add(image);
          return cropped;
        }),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const KoreApp()),
    );
    container.read(routerProvider).go(Routes.results);
    await tester.pumpAndSettle();
  }

  double top(WidgetTester tester, String text) =>
      tester.getTopLeft(find.text(text)).dy;

  testWidgets('confident: the top match is the answer', (tester) async {
    await pumpResult(
      tester,
      [match(21, 0.97), match(30, 0.62)],
      known: {21: media(21), 30: media(30)},
    );

    expect(find.text('Show 21'), findsOneWidget);
    expect(find.text('Episode 7 · 12:34'), findsOneWidget);
    expect(find.text('97 %'), findsOneWidget);
    expect(find.text('Not sure, possible matches'), findsNothing);
    expect(find.text('Tap to show'), findsNothing);
    expect(find.text('Other possible matches'), findsOneWidget);
    expect(find.text('Show 30'), findsOneWidget);
  });

  testWidgets('not sure: shown as a candidate, not the answer', (tester) async {
    await pumpResult(
      tester,
      [match(21, 0.82), match(30, 0.70)],
      known: {21: media(21), 30: media(30)},
    );

    expect(find.text('Not sure, possible matches'), findsOneWidget);
    expect(find.text('Show 21'), findsOneWidget);
    expect(find.text('82 %'), findsOneWidget);
  });

  testWidgets('no match: a message, no headline or buttons', (tester) async {
    await pumpResult(tester, []);

    expect(find.text('No match found'), findsOneWidget);
    expect(find.text('Details'), findsNothing);
  });

  testWidgets('adult: still blurred until tapped', (tester) async {
    await pumpResult(
      tester,
      [match(21, 0.95)],
      known: {21: media(21, isAdult: true)},
    );

    expect(find.text('Show 21'), findsOneWidget);
    expect(find.text('Tap to show'), findsOneWidget);

    await tester.tap(find.text('Tap to show'));
    await tester.pumpAndSettle();
    expect(find.text('Tap to show'), findsNothing);
  });

  testWidgets('AniList unreachable: filename as title, blurred', (
    tester,
  ) async {
    await pumpResult(tester, [match(21, 0.95)]);

    expect(find.text('show-21.mkv'), findsOneWidget);
    expect(find.text('Tap to show'), findsOneWidget);
  });

  testWidgets('tapping an alternative swaps it into the main slot', (
    tester,
  ) async {
    await pumpResult(
      tester,
      [match(21, 0.97), match(30, 0.62)],
      known: {21: media(21), 30: media(30)},
    );
    expect(top(tester, 'Show 21'), lessThan(top(tester, 'Show 30')));

    await tester.tap(find.text('Show 30'));
    await tester.pumpAndSettle();

    expect(top(tester, 'Show 30'), lessThan(top(tester, 'Show 21')));
    expect(find.text('Not sure, possible matches'), findsNothing);
  });

  testWidgets('an expired preview shows a placeholder', (tester) async {
    await pumpResult(tester, [match(21, 0.97)], known: {21: media(21)});

    expect(find.text('Preview unavailable'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Details opens the detail screen for the main match', (
    tester,
  ) async {
    await pumpResult(tester, [match(21, 0.97)], known: {21: media(21)});

    await tester.tap(find.text('Details'));
    await tester.pumpAndSettle();

    expect(
      tester.widget<DetailScreen>(find.byType(DetailScreen)).anilistId,
      21,
    );
  });

  group('Crop and try again', () {
    const crop = 'Crop and try again';

    testWidgets('offered when not sure', (tester) async {
      await pumpResult(tester, [match(21, 0.82)], known: {21: media(21)});
      expect(find.text(crop), findsOneWidget);
    });

    testWidgets('offered on no match', (tester) async {
      await pumpResult(tester, []);
      expect(find.text(crop), findsOneWidget);
    });

    testWidgets('not offered when confident', (tester) async {
      await pumpResult(tester, [match(21, 0.97)], known: {21: media(21)});
      expect(find.text(crop), findsNothing);
    });

    testWidgets('crops the result image and searches the crop', (tester) async {
      await pumpResult(tester, []);

      await tester.tap(find.text(crop));
      await tester.pumpAndSettle();

      expect(cropSources.single.path, 'shot.png');
      expect(flow.started.single.path, 'cropped.jpg');
    });

    testWidgets('cancelling the crop keeps the result, no search', (
      tester,
    ) async {
      cropped = null;
      await pumpResult(tester, []);

      await tester.tap(find.text(crop));
      await tester.pumpAndSettle();

      expect(flow.started, isEmpty);
      expect(find.text('No match found'), findsOneWidget);
    });

    testWidgets('a failed retry shows the message and Retry here', (
      tester,
    ) async {
      await pumpResult(tester, []);

      flow.emit(const SearchFailed(Busy()));
      await tester.pumpAndSettle();

      expect(find.text('Busy, try again in a minute'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      expect(flow.retries, 1);
    });
  });
}
