import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';

class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});

  void _showImportMessage(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Book importing is coming in the next milestone.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('Your library.', style: text.displayMedium),
                  ),
                  IconButton(
                    tooltip: 'Import book',
                    onPressed: () => _showImportMessage(context),
                    icon: Icon(
                      Icons.add_rounded,
                      color: colors.accent,
                      size: 28,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'A collection of worlds waiting to be explored.',
                style: text.bodyMedium?.copyWith(color: colors.textSecondary),
              ),
              const SizedBox(height: 24),
              Divider(color: colors.border),
              const SizedBox(height: 12),
              Text(
                '0 BOOKS',
                style: text.bodySmall?.copyWith(
                  color: colors.textSecondary,
                  letterSpacing: 1.5,
                ),
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        Icon(
                          Icons.menu_book_outlined,
                          size: 72,
                          color: colors.accent,
                        ),
                        const SizedBox(height: 24),
                        Text(
                          'Every story starts somewhere.',
                          style: text.headlineMedium,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Add an EPUB book to begin your collection.',
                          style: text.bodyMedium?.copyWith(
                            color: colors.textSecondary,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 24),
                        FilledButton.icon(
                          onPressed: () => _showImportMessage(context),
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('Import your first book'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
