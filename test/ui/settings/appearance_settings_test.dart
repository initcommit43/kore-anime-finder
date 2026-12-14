import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kore/domain/title_language.dart';
import 'package:kore/ui/app.dart';
import 'package:kore/ui/router.dart';
import 'package:kore/ui/settings/appearance_settings.dart';
import 'package:kore/ui/settings/blur_setting.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes.dart';

void main() {
  Future<ProviderContainer> pumpSettings(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: fakeRepositories(FakeTraceMoe(), FakeAniList()),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const KoreApp()),
    );
    await container.read(preferencesProvider.future);
    unawaited(container.read(routerProvider).push(Routes.settings));
    await tester.pumpAndSettle();
    return container;
  }

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('the theme follows the phone until one is picked', (
    tester,
  ) async {
    final container = await pumpSettings(tester);
    MaterialApp app() => tester.widget(find.byType(MaterialApp));
    expect(app().themeMode, ThemeMode.system);

    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();

    expect(container.read(themeModeProvider), ThemeMode.dark);
    expect(app().themeMode, ThemeMode.dark);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString(ThemeSetting.key), 'dark');
  });

  testWidgets('the title language is picked from a sheet and saved', (
    tester,
  ) async {
    final container = await pumpSettings(tester);
    expect(container.read(titleLanguageProvider), TitleLanguage.romaji);

    await tester.tap(find.text('Title language'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();

    expect(container.read(titleLanguageProvider), TitleLanguage.english);
    expect(find.text('English · Romaji underneath'), findsOneWidget);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString(TitleLanguageSetting.key), 'english');
  });

  testWidgets('saved choices are read back on start', (tester) async {
    SharedPreferences.setMockInitialValues({
      ThemeSetting.key: 'light',
      TitleLanguageSetting.key: 'native',
    });
    final container = await pumpSettings(tester);

    expect(container.read(themeModeProvider), ThemeMode.light);
    expect(container.read(titleLanguageProvider), TitleLanguage.native);
  });

  testWidgets('an unknown saved value falls back to the default', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({ThemeSetting.key: 'sepia'});
    final container = await pumpSettings(tester);

    expect(container.read(themeModeProvider), ThemeMode.system);
  });
}
