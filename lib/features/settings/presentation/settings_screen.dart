import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/margin_theme.dart';
import '../../../core/theme/theme_provider.dart';
import '../../../core/widgets/margin_brand.dart';
import '../../../core/widgets/section_heading.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final selected = ref.watch(themeProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Settings.', style: text.displayMedium),
              const SizedBox(height: 8),
              Text(
                'Make Margin feel like yours.',
                style: text.bodyMedium?.copyWith(color: colors.textSecondary),
              ),
              const SizedBox(height: 32),
              const SectionHeading(title: 'Appearance'),
              const SizedBox(height: 8),
              Text(
                'Choose the atmosphere you want to read in.',
                style: text.bodyMedium?.copyWith(color: colors.textSecondary),
              ),
              const SizedBox(height: 20),
              ...MarginTheme.values.map(
                (theme) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _themeTile(
                    context,
                    theme: theme,
                    selected: theme == selected,
                    onTap: () {
                      ref.read(themeProvider.notifier).setTheme(theme);
                    },
                  ),
                ),
              ),
              const SizedBox(height: 32),
              const SectionHeading(title: 'About Margin'),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  border: Border.all(color: colors.border),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  children: [
                    const MarginBrand(height: 40),
                    const SizedBox(height: 8),
                    Text(
                      'One page at a time.',
                      style: text.bodyMedium?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Version 1.1.0',
                      style: text.bodySmall?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _themeTile(
    BuildContext context, {
    required MarginTheme theme,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;

    final preview = switch (theme) {
      MarginTheme.paper => AppColors.paper,
      MarginTheme.dusk => AppColors.dusk,
      MarginTheme.midnight => AppColors.midnight,
    };

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? colors.accent : colors.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 54,
              height: 64,
              decoration: BoxDecoration(
                color: preview.background,
                border: Border.all(color: preview.border),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Aa',
                    style: text.headlineMedium?.copyWith(
                      color: preview.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    width: 24,
                    height: 3,
                    decoration: BoxDecoration(
                      color: preview.accent,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(theme.label, style: text.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                    theme.description,
                    style: text.bodySmall?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              selected ? Icons.check_circle_rounded : Icons.circle_outlined,
              color: selected ? colors.accent : colors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
