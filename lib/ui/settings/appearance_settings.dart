import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/title_language.dart';
import 'blur_setting.dart';

/// Light, dark, or whatever the phone is set to (the default). Persisted.
final themeModeProvider = NotifierProvider<ThemeSetting, ThemeMode>(
  ThemeSetting.new,
);

class ThemeSetting extends Notifier<ThemeMode> {
  static const key = 'themeMode';

  @override
  ThemeMode build() => _byName(
    ThemeMode.values,
    ref.watch(preferencesProvider).value?.getString(key),
    ThemeMode.system,
  );

  Future<void> set(ThemeMode mode) async {
    state = mode;
    await _save(ref, key, mode.name);
  }
}

/// The detail page's leading title. Persisted; romaji by default.
final titleLanguageProvider =
    NotifierProvider<TitleLanguageSetting, TitleLanguage>(
      TitleLanguageSetting.new,
    );

class TitleLanguageSetting extends Notifier<TitleLanguage> {
  static const key = 'titleLanguage';

  @override
  TitleLanguage build() => _byName(
    TitleLanguage.values,
    ref.watch(preferencesProvider).value?.getString(key),
    TitleLanguage.romaji,
  );

  Future<void> set(TitleLanguage language) async {
    state = language;
    await _save(ref, key, language.name);
  }
}

/// A saved value from an older or unknown build falls back to [fallback].
T _byName<T extends Enum>(List<T> values, String? name, T fallback) {
  for (final value in values) {
    if (value.name == name) return value;
  }
  return fallback;
}

Future<void> _save(Ref ref, String key, String value) async {
  try {
    final preferences = await ref.read(preferencesProvider.future);
    await preferences.setString(key, value);
  } catch (_) {
    // Storage unavailable: the choice holds until the app closes.
  }
}
