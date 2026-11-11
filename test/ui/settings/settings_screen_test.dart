import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kore/domain/search_outcome.dart';
import 'package:kore/ui/app.dart';
import 'package:kore/ui/router.dart';
import 'package:kore/ui/search/search_flow.dart';
import 'package:kore/ui/settings/blur_setting.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes.dart';

void main() {
  /// The app showing an adult match, as after a search.
  Future<ProviderContainer> pumpAdultResult(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final result = SearchResult(
      image: File('shot.png'),
      uploaded: img.encodePng(img.Image(width: 1, height: 1)),
      outcome: classify([match(21, 0.95)]),
      media: {21: media(21, isAdult: true)},
    );
    final container = ProviderContainer(
      overrides: [
        ...fakeRepositories(FakeTraceMoe(), FakeAniList()),
        searchFlowProvider.overrideWith(() => ScriptedFlow(SearchDone(result))),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const KoreApp()),
    );
    container.read(routerProvider).go(Routes.results);
    await tester.pumpAndSettle();
    return container;
  }

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('blur is on by default', (tester) async {
    final container = await pumpAdultResult(tester);

    expect(container.read(blurAdultProvider), isTrue);
    expect(find.text('Tap to show'), findsOneWidget);
  });

  testWidgets('switching blur off unblurs an adult still on the result', (
    tester,
  ) async {
    final container = await pumpAdultResult(tester);
    expect(find.text('Tap to show'), findsOneWidget);

    unawaited(container.read(routerProvider).push(Routes.settings));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Blur adult images'));
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);

    container.read(routerProvider).pop();
    await tester.pumpAndSettle();
    expect(find.text('Tap to show'), findsNothing);
  });

  testWidgets('the setting is saved', (tester) async {
    final container = await pumpAdultResult(tester);

    await container.read(blurAdultProvider.notifier).set(false);

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool(BlurAdult.key), isFalse);
  });

  testWidgets('the saved setting survives a restart', (tester) async {
    SharedPreferences.setMockInitialValues({BlurAdult.key: false});

    final container = await pumpAdultResult(tester);

    expect(container.read(blurAdultProvider), isFalse);
    expect(find.text('Tap to show'), findsNothing);
  });

  testWidgets('credits name trace.moe and AniList', (tester) async {
    final container = await pumpAdultResult(tester);
    unawaited(container.read(routerProvider).push(Routes.settings));
    await tester.pumpAndSettle();

    expect(find.textContaining('trace.moe', findRichText: true), findsOne);
    expect(find.textContaining('AniList', findRichText: true), findsOne);
    expect(find.textContaining('non-commercial', findRichText: true), findsOne);
  });
}
