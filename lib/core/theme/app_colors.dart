import 'package:material_ui/material_ui.dart';

@immutable
class AppColors extends ThemeExtension<AppColors> {
  final Color background;
  final Color surface;
  final Color elevatedSurface;
  final Color textPrimary;
  final Color textSecondary;
  final Color accent;
  final Color border;
  final Color highlight;
  final Color success;

  const AppColors({
    required this.background,
    required this.surface,
    required this.elevatedSurface,
    required this.textPrimary,
    required this.textSecondary,
    required this.accent,
    required this.border,
    required this.highlight,
    required this.success,
  });

  static const paper = AppColors(
    background: Color(0xFFF3EBDD),
    surface: Color(0xFFE8DDCB),
    elevatedSurface: Color(0xFFFAF4EA),
    textPrimary: Color(0xFF30271F),
    textSecondary: Color(0xFF796B5B),
    accent: Color(0xFF91633D),
    border: Color(0xFFD9CDBB),
    highlight: Color(0xFFE8CF8B),
    success: Color(0xFF526B45),
  );

  static const dusk = AppColors(
    background: Color(0xFF191C20),
    surface: Color(0xFF25292E),
    elevatedSurface: Color(0xFF30353B),
    textPrimary: Color(0xFFE1E0DB),
    textSecondary: Color(0xFFA0A2A5),
    accent: Color(0xFFB6C3A5),
    border: Color(0xFF373C42),
    highlight: Color(0xFF65572E),
    success: Color(0xFF9DB58C),
  );

  static const midnight = AppColors(
    background: Color(0xFF000000),
    surface: Color(0xFF121212),
    elevatedSurface: Color(0xFF1C1C1C),
    textPrimary: Color(0xFFC9C9C9),
    textSecondary: Color(0xFF858585),
    accent: Color(0xFFC6B18B),
    border: Color(0xFF262626),
    highlight: Color(0xFF51462A),
    success: Color(0xFF8CA780),
  );

  @override
  AppColors copyWith({
    Color? background,
    Color? surface,
    Color? elevatedSurface,
    Color? textPrimary,
    Color? textSecondary,
    Color? accent,
    Color? border,
    Color? highlight,
    Color? success,
  }) {
    return AppColors(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      elevatedSurface: elevatedSurface ?? this.elevatedSurface,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      accent: accent ?? this.accent,
      border: border ?? this.border,
      highlight: highlight ?? this.highlight,
      success: success ?? this.success,
    );
  }

  @override
  AppColors lerp(covariant AppColors? other, double t) {
    if (other == null) return this;

    return AppColors(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      elevatedSurface: Color.lerp(elevatedSurface, other.elevatedSurface, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      border: Color.lerp(border, other.border, t)!,
      highlight: Color.lerp(highlight, other.highlight, t)!,
      success: Color.lerp(success, other.success, t)!,
    );
  }
}

extension AppColorsContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
}
