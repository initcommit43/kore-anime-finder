import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kore/data/share_receiver.dart';
import 'package:kore/ui/app.dart';
import 'package:kore/ui/search/search_flow.dart';

import '../fakes.dart';

void main() {
  late FakeShareReceiver shares;
  late ScriptedFlow flow;

  Future<void> pumpApp(WidgetTester tester, SearchState initial) async {
    shares = FakeShareReceiver();
    flow = ScriptedFlow(initial);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...fakeRepositories(FakeTraceMoe(), FakeAniList()),
          shareReceiverProvider.overrideWithValue(shares),
          searchFlowProvider.overrideWith(() => flow),
        ],
        child: const KoreApp(),
      ),
    );
    await tester.pump();
  }

  testWidgets('a shared image starts a search', (tester) async {
    await pumpApp(tester, const SearchIdle());

    shares.share(File('/cache/shared/a.png'));
    await tester.pump();

    expect(flow.started.single.path, '/cache/shared/a.png');
  });

  testWidgets('a share while a search runs is ignored, with a snackbar', (
    tester,
  ) async {
    await pumpApp(tester, const SearchRunning());

    shares.share(File('/cache/shared/a.png'));
    await tester.pump();

    expect(flow.started, isEmpty);
    expect(find.text('A search is already running'), findsOneWidget);
  });
}
