import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kore/domain/media.dart';
import 'package:kore/domain/search_failure.dart';
import 'package:kore/domain/search_outcome.dart';
import 'package:kore/ui/app.dart';
import 'package:kore/ui/detail/detail_screen.dart';
import 'package:kore/ui/results/crop.dart';

import '../../fakes.dart';

void main() {
  late FakeTraceMoe traceMoe;
  late ProviderContainer container;

  /// What the fake crop screen returns; null = cancelled.
  File? cropped;
  final cropSources = <File>[];

  setUp(() {
    cropped = FakeImage('cropped.jpg');
    cropSources.clear();
  });

  /// The app after a real search that trace.moe answers with [matches] and
  /// AniList with [known].
  Future<void> pumpResult(
    WidgetTester tester,
    List<TraceMatch> matches, {
    List<Media> known = const [],
  }) async {
    // A phone in portrait, so the headline is on screen.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    traceMoe = FakeTraceMoe();
    final aniList = FakeAniList();
    for (final m in known) {
      aniList.known[m.id] = m;
    }
    container = ProviderContainer(
      overrides: [
        ...fakeRepositories(traceMoe, aniList),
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
    await search(container, traceMoe, response(matches));
    await tester.pumpAndSettle();
  }

  double top(WidgetTester tester, String text) =>
      tester.getTopLeft(find.text(text)).dy;

  testWidgets('confident: the top match is the answer', (tester) async {
    await pumpResult(
      tester,
      [match(21, 0.97), match(30, 0.62)],
      known: [media(21), media(30)],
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
      known: [media(21), media(30)],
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
      known: [media(21, isAdult: true)],
    );

    expect(find.text('Show 21'), findsOneWidget);
    expect(find.text('Tap to show'), findsOneWidget);

    await tester.tap(find.text('Tap to show'));
    await tester.pumpAndSettle();
    expect(find.text('Tap to show'), findsNothing);
  });

  testWidgets('a reveal on Results holds on Details', (tester) async {
    await pumpResult(
      tester,
      [match(21, 0.95)],
      known: [media(21, isAdult: true)],
    );
    await tester.tap(find.text('Tap to show'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Details'));
    await tester.pumpAndSettle();

    expect(find.byType(DetailScreen), findsOneWidget);
    expect(find.text('Tap to show'), findsNothing);
  });

  testWidgets('tapping an alternative swaps it into the main slot', (
    tester,
  ) async {
    await pumpResult(
      tester,
      [match(21, 0.97), match(30, 0.62)],
      known: [media(21), media(30)],
    );
    expect(top(tester, 'Show 21'), lessThan(top(tester, 'Show 30')));

    await tester.tap(find.text('Show 30'));
    await tester.pumpAndSettle();

    expect(top(tester, 'Show 30'), lessThan(top(tester, 'Show 21')));
    expect(find.text('Not sure, possible matches'), findsNothing);
  });

  testWidgets('an expired preview shows a placeholder', (tester) async {
    await pumpResult(tester, [match(21, 0.97)], known: [media(21)]);

    expect(find.text('Preview unavailable'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Details opens the detail screen for the main match', (
    tester,
  ) async {
    await pumpResult(tester, [match(21, 0.97)], known: [media(21)]);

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
      await pumpResult(tester, [match(21, 0.82)], known: [media(21)]);
      expect(find.text(crop), findsOneWidget);
    });

    testWidgets('offered on no match', (tester) async {
      await pumpResult(tester, []);
      expect(find.text(crop), findsOneWidget);
    });

    testWidgets('not offered when confident', (tester) async {
      await pumpResult(tester, [match(21, 0.97)], known: [media(21)]);
      expect(find.text(crop), findsNothing);
    });

    testWidgets('crops the result image and searches the crop', (tester) async {
      await pumpResult(tester, []);
      traceMoe.replies.add(response([match(21, 0.97)]));

      await tester.tap(find.text(crop));
      await tester.pumpAndSettle();

      expect(cropSources.single.path, 'shot.png');
      expect(traceMoe.preparedPaths, ['shot.png', 'cropped.jpg']);
      expect(find.text('show-21.mkv'), findsOneWidget);
    });

    testWidgets('cancelling the crop keeps the result, no search', (
      tester,
    ) async {
      cropped = null;
      await pumpResult(tester, []);

      await tester.tap(find.text(crop));
      await tester.pumpAndSettle();

      expect(traceMoe.preparedPaths, ['shot.png']);
      expect(find.text('No match found'), findsOneWidget);
    });

    testWidgets('crop → failure → Retry here → result', (tester) async {
      await pumpResult(tester, []);
      traceMoe.replies
        ..add(const Busy())
        ..add(response([match(21, 0.97)]));

      await tester.tap(find.text(crop));
      await tester.pumpAndSettle();
      expect(find.text('Busy, try again in a minute'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(traceMoe.preparedPaths, ['shot.png', 'cropped.jpg']);
      expect(traceMoe.searched, hasLength(3), reason: 'retry re-sends');
      expect(find.text('show-21.mkv'), findsOneWidget);
    });
  });
}
