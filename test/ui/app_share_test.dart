import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kore/data/share_receiver.dart';
import 'package:kore/ui/app.dart';
import 'package:kore/ui/results/results_screen.dart';

import '../fakes.dart';

void main() {
  late FakeShareReceiver shares;
  late FakeTraceMoe traceMoe;

  Future<void> pumpApp(WidgetTester tester) async {
    // A phone in portrait, so the Results headline is on screen.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    shares = FakeShareReceiver();
    traceMoe = FakeTraceMoe();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...fakeRepositories(traceMoe, FakeAniList()),
          shareReceiverProvider.overrideWithValue(shares),
        ],
        child: const KoreApp(),
      ),
    );
    await tester.pump();
  }

  testWidgets('a shared image is searched and opens Results', (tester) async {
    await pumpApp(tester);
    traceMoe.replies.add(response([match(21, 0.97)]));

    shares.share(FakeImage('/cache/shared/a.png'));
    await tester.pumpAndSettle();

    expect(traceMoe.preparedPaths, ['/cache/shared/a.png']);
    expect(find.byType(ResultsScreen), findsOneWidget);
    expect(find.text('show-21.mkv'), findsOneWidget);
  });

  testWidgets('a share while a search runs is ignored, with a snackbar', (
    tester,
  ) async {
    await pumpApp(tester);
    traceMoe.gate = Completer();
    unawaited(search(appContainer(tester), traceMoe, response([])));
    await tester.pump();

    shares.share(FakeImage('/cache/shared/a.png'));
    await tester.pump();

    expect(find.text('A search is already running'), findsOneWidget);
    traceMoe.gate!.complete();
    await tester.pumpAndSettle();
    expect(traceMoe.preparedPaths, ['shot.png']);
  });
}
