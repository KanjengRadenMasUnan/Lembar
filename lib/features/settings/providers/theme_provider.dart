import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/app_theme.dart';

const _themePrefKey = 'lembar_reading_theme';

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('SharedPreferences must be overridden in main()');
});

class ThemeNotifier extends Notifier<AppReadingTheme> {
  @override
  AppReadingTheme build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final savedName = prefs.getString(_themePrefKey);
    return AppReadingTheme.values.firstWhere(
      (t) => t.name == savedName,
      orElse: () => AppReadingTheme.light,
    );
  }

  Future<void> setTheme(AppReadingTheme theme) async {
    state = theme;
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(_themePrefKey, theme.name);
  }

  Future<void> cycleTheme() async {
    await setTheme(state.next);
  }
}

final themeProvider = NotifierProvider<ThemeNotifier, AppReadingTheme>(
  ThemeNotifier.new,
);
