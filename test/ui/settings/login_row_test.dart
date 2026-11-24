import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kore/ui/app.dart';
import 'package:kore/ui/router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes.dart';

void main() {
  late FakeAniList aniList;
  late FakeBrowser browser;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    aniList = FakeAniList();
    browser = FakeBrowser();
  });

  Future<ProviderContainer> pumpSettings(
    WidgetTester tester, {
    String? saved,
    String clientId = '1234',
  }) async {
    final container = ProviderContainer(
      overrides: [
        ...fakeRepositories(
          FakeTraceMoe(),
          aniList,
          tokens: MemoryTokenStore(saved),
          browser: browser,
          clientId: clientId,
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const KoreApp()),
    );
    unawaited(container.read(routerProvider).push(Routes.settings));
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('logs in and out', (tester) async {
    await pumpSettings(tester);

    await tester.tap(find.text('Log in to AniList'));
    await tester.pumpAndSettle();

    expect(find.text('Kana'), findsOneWidget);
    expect(find.text('Logged in to AniList'), findsOneWidget);

    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();

    expect(find.text('Log in to AniList'), findsOneWidget);
    expect(find.text('Kana'), findsNothing);
  });

  testWidgets('still logged in after a restart', (tester) async {
    await pumpSettings(tester, saved: 'saved-token');

    expect(find.text('Kana'), findsOneWidget);
  });

  testWidgets('a failed login says so', (tester) async {
    aniList.viewerFailing = true;
    await pumpSettings(tester);

    await tester.tap(find.text('Log in to AniList'));
    await tester.pumpAndSettle();

    expect(find.text("Couldn't log in to AniList"), findsOneWidget);
    expect(find.text('Log in to AniList'), findsOneWidget);
  });

  testWidgets('closing the login page says nothing', (tester) async {
    browser.token = null;
    await pumpSettings(tester);

    await tester.tap(find.text('Log in to AniList'));
    await tester.pumpAndSettle();

    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('a revoked token logs out with "log in again"', (tester) async {
    aniList.revoked.add('saved-token');
    await pumpSettings(tester, saved: 'saved-token');

    expect(find.text('Logged out, log in again'), findsWidgets);
    expect(find.text('Log in to AniList'), findsOneWidget);
  });

  testWidgets('without a client id the row is disabled', (tester) async {
    await pumpSettings(tester, clientId: '');

    expect(find.text("Login isn't set up in this build"), findsOneWidget);
    await tester.tap(find.text('Log in to AniList'));
    await tester.pumpAndSettle();
    expect(browser.opened, isEmpty);
  });
}
