import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'margin_theme.dart';

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('SharedPreferences not initialized');
});

final themeProvider = NotifierProvider<ThemeController, MarginTheme>(
  ThemeController.new,
);

class ThemeController extends Notifier<MarginTheme> {
  static const _storageKey = 'margin_app_theme';

  @override
  MarginTheme build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final saved = prefs.getString(_storageKey);

    return MarginTheme.values.firstWhere(
      (theme) => theme.name == saved,
      orElse: () => MarginTheme.paper,
    );
  }

  Future<void> setTheme(MarginTheme theme) async {
    state = theme;

    await ref
        .read(sharedPreferencesProvider)
        .setString(_storageKey, theme.name);
  }
}
