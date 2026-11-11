import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kore/domain/search_failure.dart';
import 'package:kore/domain/search_outcome.dart';
import 'package:kore/ui/app.dart';
import 'package:kore/ui/home/home_screen.dart';
import 'package:kore/ui/results/results_screen.dart';
import 'package:kore/ui/search/search_flow.dart';

import '../../fakes.dart';

/// A search flow the test drives directly.
class ScriptedFlow extends SearchFlow {
  ScriptedFlow(this.initial);

  final SearchState initial;
  final started = <File>[];
  int retries = 0;

  @override
  SearchState build() => initial;

  void emit(SearchState next) => state = next;

  @override
  Future<void> startSearch(File image) async => started.add(image);

  @override
  Future<void> retry() async => retries++;
}

void main() {
  late ScriptedFlow flow;
  late File? picked;

  Future<void> pumpHome(WidgetTester tester, SearchState initial) async {
    flow = ScriptedFlow(initial);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...fakeRepositories(FakeTraceMoe(), FakeAniList()),
          searchFlowProvider.overrideWith(() => flow),
          pickImageProvider.overrideWithValue(() async => picked),
        ],
        child: const KoreApp(),
      ),
    );
    await tester.pump();
  }

  Finder pickButton() => find.ancestor(
    of: find.text('Pick from gallery'),
    matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
  );

  bool enabled(WidgetTester tester) =>
      tester.widget<ButtonStyleButton>(pickButton()).enabled;

  setUp(() => picked = File('picked.png'));

  testWidgets('shows the name, tagline and quota', (tester) async {
    await pumpHome(tester, const SearchIdle());

    expect(find.text('Kore'), findsOneWidget);
    expect(find.text('これ: what anime is this?'), findsOneWidget);
    expect(find.text('96 of 100 searches left today'), findsOneWidget);
  });

  testWidgets('picking an image starts a search', (tester) async {
    await pumpHome(tester, const SearchIdle());

    await tester.tap(pickButton());
    await tester.pump();

    expect(flow.started.single.path, 'picked.png');
  });

  testWidgets('backing out of the picker starts nothing', (tester) async {
    picked = null;
    await pumpHome(tester, const SearchIdle());

    await tester.tap(pickButton());
    await tester.pump();

    expect(flow.started, isEmpty);
  });

  testWidgets('button is disabled with a spinner while running', (
    tester,
  ) async {
    await pumpHome(tester, const SearchIdle());
    expect(enabled(tester), isTrue);

    flow.emit(const SearchRunning());
    await tester.pump();

    expect(enabled(tester), isFalse);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('a failure shows its message and Retry', (tester) async {
    await pumpHome(tester, const SearchFailed(Busy()));

    expect(find.text('Busy, try again in a minute'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    expect(flow.retries, 1);
  });

  testWidgets('quota used up has no Retry', (tester) async {
    await pumpHome(tester, const SearchFailed(QuotaUsedUp()));

    expect(find.textContaining('free searches'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets('a finished search opens Results, with Home behind it', (
    tester,
  ) async {
    await pumpHome(tester, const SearchIdle());

    flow.emit(
      SearchDone(
        SearchResult(
          image: File('picked.png'),
          uploaded: Uint8List(0),
          outcome: const NoMatch(),
          media: const {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ResultsScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
  });
}
