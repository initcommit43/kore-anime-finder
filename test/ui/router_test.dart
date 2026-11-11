import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kore/ui/app.dart';
import 'package:kore/ui/detail/detail_screen.dart';
import 'package:kore/ui/home/home_screen.dart';
import 'package:kore/ui/results/results_screen.dart';
import 'package:kore/ui/router.dart';
import 'package:kore/ui/settings/settings_screen.dart';

import '../fakes.dart';

void main() {
  Future<GoRouter> pumpApp(WidgetTester tester) async {
    final container = ProviderContainer(
      overrides: fakeRepositories(FakeTraceMoe(), FakeAniList()),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const KoreApp()),
    );
    return container.read(routerProvider);
  }

  testWidgets('starts on Home', (tester) async {
    await pumpApp(tester);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('Settings button opens Settings', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  testWidgets('Results route', (tester) async {
    final router = await pumpApp(tester);
    router.go(Routes.results);
    await tester.pumpAndSettle();
    expect(find.byType(ResultsScreen), findsOneWidget);
  });

  testWidgets('Detail route passes the AniList id', (tester) async {
    final router = await pumpApp(tester);
    router.go(Routes.detail(21));
    await tester.pumpAndSettle();
    final screen = tester.widget<DetailScreen>(find.byType(DetailScreen));
    expect(screen.anilistId, 21);
  });
}
