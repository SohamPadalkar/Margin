import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:margin/core/database/app_database.dart';
import 'package:margin/core/theme/theme_provider.dart';
import 'package:margin/core/theme/app_theme.dart';
import 'package:margin/core/theme/margin_theme.dart';
import 'package:margin/features/library/data/book_repository.dart';
import 'package:margin/features/library/providers/library_providers.dart';
import 'package:margin/features/reader/data/reading_book.dart';
import 'package:margin/features/reader/presentation/reader_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('reopens the last section and saves and revisits EPUB passages', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = BookRepository(database);
    await tester.runAsync(
      () => repository.insertBook(
        BooksCompanion.insert(
          id: 'test-book',
          title: 'Sample book',
          filePath: '/fixture.epub',
          fileHash: 'fixture',
        ),
      ),
    );
    final book = (await tester.runAsync(
      () => repository.getBook('test-book'),
    ))!;
    const reading = ReadingBook('Sample book', 'Test author', [
      ReadingSection('First', text: 'First passage'),
      ReadingSection('Second', text: 'Second passage'),
    ]);

    Widget screen() => ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        bookRepositoryProvider.overrideWithValue(repository),
        readerBookProvider('test-book')
            .overrideWith((ref) async => (book, reading)),
      ],
      child: MaterialApp(
        theme: AppTheme.build(MarginTheme.paper),
        home: const ReaderScreen(bookId: 'test-book'),
      ),
    );
    await tester.pumpWidget(screen());
    await tester.pumpAndSettle();
    expect(find.text('First passage'), findsOneWidget);

    await tester.tap(find.byTooltip('Next page'));
    await tester.pumpAndSettle();
    expect(find.text('Second passage'), findsOneWidget);
    expect(prefs.getStringList('margin_position_test-book'), ['1', '0']);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(screen());
    await tester.pumpAndSettle();
    expect(find.text('Second passage'), findsOneWidget);

    Future<void> selectPassage(String action) async {
      await tester.longPressAt(
        tester.getTopLeft(find.byType(SelectableText)) + const Offset(20, 16),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(action));
      await tester.pumpAndSettle();
    }

    await selectPassage('Highlight');
    await selectPassage('Save quote');
    await selectPassage('Add note');
    await tester.enterText(find.byType(TextFormField), 'Remember this.');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(prefs.getStringList('margin_passages_test-book'), hasLength(1));
    expect(prefs.getStringList('margin_position_test-book'), ['1', '0']);

    await tester.tap(find.byTooltip('Previous page'));
    await tester.pumpAndSettle();
    await prefs.setDouble('margin_reader_font_size', 28);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(screen());
    await tester.pumpAndSettle();
    expect(find.text('First passage'), findsOneWidget);
    await tester.tap(find.byTooltip('Saved Passages'));
    await tester.pumpAndSettle();
    expect(find.text('Remember this.'), findsOneWidget);
    await tester.tap(find.text('Remember this.'));
    await tester.pumpAndSettle();
    expect(find.text('Second passage'), findsOneWidget);
    final selectedText = tester.widget<SelectableText>(
      find.byType(SelectableText),
    );
    expect(
      selectedText.textSpan!.children!.whereType<TextSpan>().any(
        (span) => span.style?.backgroundColor != null,
      ),
      isTrue,
    );
  });
}
