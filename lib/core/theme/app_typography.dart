import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

class AppTypography {
  AppTypography._();

  static TextTheme build(AppColors colors) {
    final base = GoogleFonts.interTextTheme();

    return base
        .copyWith(
          displayLarge: GoogleFonts.literata(
            fontSize: 48,
            fontWeight: FontWeight.w500,
            letterSpacing: -2,
          ),
          displayMedium: GoogleFonts.literata(
            fontSize: 36,
            fontWeight: FontWeight.w500,
            letterSpacing: -1.5,
          ),
          headlineLarge: GoogleFonts.literata(
            fontSize: 30,
            fontWeight: FontWeight.w500,
            letterSpacing: -1,
          ),
          headlineMedium: GoogleFonts.literata(
            fontSize: 24,
            fontWeight: FontWeight.w500,
          ),
          titleLarge: GoogleFonts.inter(
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
          titleMedium: GoogleFonts.inter(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
          bodyLarge: GoogleFonts.inter(fontSize: 16, height: 1.6),
          bodyMedium: GoogleFonts.inter(fontSize: 14, height: 1.5),
          bodySmall: GoogleFonts.inter(fontSize: 12, height: 1.4),
          labelLarge: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        )
        .apply(bodyColor: colors.textPrimary, displayColor: colors.textPrimary);
  }

  static TextStyle reader({
    required Color color,
    double fontSize = 19,
    double lineHeight = 1.8,
  }) {
    return GoogleFonts.literata(
      color: color,
      fontSize: fontSize,
      height: lineHeight,
      fontWeight: FontWeight.w400,
    );
  }
}
