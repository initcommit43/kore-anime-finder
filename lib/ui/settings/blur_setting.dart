import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Loaded once. If it can't be loaded, settings keep their defaults.
final preferencesProvider = FutureProvider<SharedPreferences>(
  (ref) => SharedPreferences.getInstance(),
  retry: (_, _) => null,
);

final blurAdultProvider = NotifierProvider<BlurAdult, bool>(BlurAdult.new);

/// The Settings switch "Blur adult images": on by default, persisted. While
/// the saved value is loading it reads as on, so images fail closed.
class BlurAdult extends Notifier<bool> {
  static const key = 'blurAdult';

  @override
  bool build() => ref.watch(preferencesProvider).value?.getBool(key) ?? true;

  Future<void> set(bool blur) async {
    state = blur;
    try {
      final preferences = await ref.read(preferencesProvider.future);
      await preferences.setBool(key, blur);
    } catch (_) {
      // Storage unavailable: the choice holds until the app closes.
    }
  }
}
