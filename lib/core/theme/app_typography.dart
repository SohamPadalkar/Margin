import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

class AppTypography {
  AppTypography._();

  static const serifFallback = ['Georgia', 'Noto Serif', 'serif'];

  static TextTheme build(AppColors colors) {
    const heading = TextStyle(
      fontFamilyFallback: serifFallback,
      fontWeight: FontWeight.w500,
    );
    return TextTheme(
      displayLarge: heading.copyWith(fontSize: 48, letterSpacing: -2),
      displayMedium: heading.copyWith(fontSize: 36, letterSpacing: -1.5),
      headlineLarge: heading.copyWith(fontSize: 30, letterSpacing: -1),
      headlineMedium: heading.copyWith(fontSize: 24),
      titleLarge: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
      titleMedium: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      bodyLarge: const TextStyle(fontSize: 16, height: 1.6),
      bodyMedium: const TextStyle(fontSize: 14, height: 1.5),
      bodySmall: const TextStyle(fontSize: 12, height: 1.4),
      labelLarge: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
    ).apply(bodyColor: colors.textPrimary, displayColor: colors.textPrimary);
  }

  static TextStyle reader({
    required Color color,
    double fontSize = 20,
    double lineHeight = 1.65,
  }) {
    return TextStyle(
      color: color,
      fontFamily: 'serif',
      fontFamilyFallback: serifFallback,
      fontSize: fontSize,
      height: lineHeight,
    );
  }
}
