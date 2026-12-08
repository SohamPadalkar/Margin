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
  testWidgets('reopening the reader restores the last section', (tester) async {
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
  });
}
