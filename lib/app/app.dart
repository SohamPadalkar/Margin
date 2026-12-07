import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_typography.dart';
import '../core/theme/margin_theme.dart';
import '../core/theme/theme_provider.dart';

class MarginApp extends ConsumerWidget {
  const MarginApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeProvider);

    return MaterialApp(
      title: 'Margin',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(theme),
      themeAnimationDuration: const Duration(milliseconds: 300),
      themeAnimationCurve: Curves.easeInOut,
      home: const ThemePreviewScreen(),
    );
  }
}

class ThemePreviewScreen extends ConsumerWidget {
  const ThemePreviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final typography = Theme.of(context).textTheme;
    final selectedTheme = ref.watch(themeProvider);

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 24),
              Text('margin.', style: typography.displayLarge),
              const SizedBox(height: 8),
              Text(
                'One page at a time.',
                style: typography.bodyLarge?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: 40),

              Text('Make it yours.', style: typography.headlineLarge),
              const SizedBox(height: 16),

              ...MarginTheme.values.map((theme) {
                final isSelected = selectedTheme == theme;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () async {
                      await ref.read(themeProvider.notifier).setTheme(theme);
                    },
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isSelected ? colors.accent : colors.border,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(theme.label, style: typography.titleLarge),
                                const SizedBox(height: 4),
                                Text(
                                  theme.description,
                                  style: typography.bodySmall?.copyWith(
                                    color: colors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            isSelected
                                ? Icons.check_circle_rounded
                                : Icons.circle_outlined,
                            color: isSelected
                                ? colors.accent
                                : colors.textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),

              const SizedBox(height: 24),
              Divider(color: colors.border),
              const SizedBox(height: 24),

              Center(
                child: Text(
                  'CHAPTER ONE',
                  style: typography.bodySmall?.copyWith(
                    letterSpacing: 3,
                    color: colors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: 16),

              Center(
                child: Text(
                  'A slower morning',
                  style: typography.headlineLarge,
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 24),

              Text(
                'There was no particular reason to hurry '
                'that morning. The world outside was still '
                'finding its rhythm, and the sunlight fell '
                'gently across the pages of an unfinished book.',
                style: AppTypography.reader(color: colors.textPrimary),
              ),
              const SizedBox(height: 32),

              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('${selectedTheme.label} theme selected'),
                      ),
                    );
                  },
                  child: const Text('Continue reading'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
