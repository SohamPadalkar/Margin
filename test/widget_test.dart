import 'package:flutter_test/flutter_test.dart';
import 'package:margin/core/theme/app_colors.dart';
import 'package:margin/core/theme/app_theme.dart';
import 'package:margin/core/theme/margin_theme.dart';

void main() {
  for (final theme in MarginTheme.values) {
    test('${theme.label} theme has custom colors', () {
      final data = AppTheme.build(theme);

      expect(data.extension<AppColors>(), isNotNull);
      expect(
        data.scaffoldBackgroundColor,
        data.extension<AppColors>()!.background,
      );
    });
  }
}
