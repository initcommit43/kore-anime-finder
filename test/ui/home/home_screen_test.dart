import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kore/data/tracemoe/tracemoe_repository.dart';
import 'package:kore/domain/search_failure.dart';
import 'package:kore/ui/app.dart';
import 'package:kore/ui/home/home_screen.dart';
import 'package:kore/ui/results/results_screen.dart';

import '../../fakes.dart';

void main() {
  late FakeTraceMoe traceMoe;
  late File? picked;

  Future<void> pumpHome(WidgetTester tester) async {
    traceMoe = FakeTraceMoe();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...fakeRepositories(traceMoe, FakeAniList()),
          pickImageProvider.overrideWithValue(() async => picked),
        ],
        child: const KoreApp(),
      ),
    );
    await tester.pump();
  }

  /// A real search that trace.moe answers with [reply].
  Future<void> searchWith(WidgetTester tester, Object reply) async {
    await search(appContainer(tester), traceMoe, reply);
    await tester.pumpAndSettle();
  }

  Finder pickButton() => find.ancestor(
    of: find.text('Pick from gallery'),
    matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
  );

  bool enabled(WidgetTester tester) =>
      tester.widget<ButtonStyleButton>(pickButton()).enabled;

  setUp(() => picked = FakeImage('picked.png'));

  testWidgets('shows the name, tagline and quota', (tester) async {
    await pumpHome(tester);

    expect(find.text('Kore'), findsOneWidget);
    expect(find.text('これ: what anime is this?'), findsOneWidget);
    expect(find.text('96 of 100 searches left today'), findsOneWidget);
  });

  testWidgets('picking an image searches it', (tester) async {
    await pumpHome(tester);
    traceMoe.replies.add(response([]));

    await tester.tap(pickButton());
    await tester.pumpAndSettle();

    expect(traceMoe.preparedPaths, ['picked.png']);
  });

  testWidgets('backing out of the picker starts nothing', (tester) async {
    picked = null;
    await pumpHome(tester);

    await tester.tap(pickButton());
    await tester.pumpAndSettle();

    expect(traceMoe.prepared, isEmpty);
  });

  testWidgets('button is disabled with a spinner while running', (
    tester,
  ) async {
    await pumpHome(tester);
    expect(enabled(tester), isTrue);
    traceMoe.gate = Completer();

    unawaited(search(appContainer(tester), traceMoe, response([])));
    await tester.pump();

    expect(enabled(tester), isFalse);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    traceMoe.gate!.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('a failure shows its message, and Retry searches again', (
    tester,
  ) async {
    await pumpHome(tester);
    await searchWith(tester, const Busy());

    expect(find.text('Busy, try again in a minute'), findsOneWidget);
    traceMoe.replies.add(response([]));
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(traceMoe.searched, hasLength(2));
    expect(find.byType(ResultsScreen), findsOneWidget);
  });

  testWidgets('quota used up has no Retry', (tester) async {
    await pumpHome(tester);
    await searchWith(tester, const QuotaUsedUp());

    expect(find.textContaining('free searches'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets('a finished search opens Results, with Home behind it', (
    tester,
  ) async {
    await pumpHome(tester);
    await searchWith(tester, response([]));

    expect(find.byType(ResultsScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('the quota counter updates after a search', (tester) async {
    await pumpHome(tester);
    traceMoe.quota = const Quota(quota: 100, quotaUsed: 5);
    await searchWith(tester, response([]));

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('95 of 100 searches left today'), findsOneWidget);
  });
}
