import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:margin/core/database/app_database.dart';
import 'package:margin/features/library/data/book_repository.dart';

void main() {
  late AppDatabase database;
  late BookRepository repository;

  BooksCompanion sampleBook() {
    return BooksCompanion.insert(
      id: 'book-001',
      title: 'Sample Book',
      author: const Value('Sample Author'),
      filePath: 'books/sample.epub',
      fileHash: 'sample-hash',
    );
  }

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    repository = BookRepository(database);
  });

  tearDown(() async {
    await database.close();
  });

  test('inserts and retrieves a book', () async {
    await repository.insertBook(sampleBook());

    final book = await repository.getBook('book-001');

    expect(book, isNotNull);
    expect(book!.title, 'Sample Book');
    expect(book.author, 'Sample Author');
    expect(book.progress, 0.0);
  });

  test('detects a previously imported book', () async {
    await repository.insertBook(sampleBook());

    final book = await repository.getBookByHash('sample-hash');

    expect(book, isNotNull);
    expect(book!.id, 'book-001');
  });

  test('updates reading progress', () async {
    await repository.insertBook(sampleBook());

    await repository.updateProgress('book-001', 0.45);

    final book = await repository.getBook('book-001');

    expect(book!.progress, 0.45);
    expect(book.lastOpenedAt, isNotNull);
  });

  test('keeps progress within valid bounds', () async {
    await repository.insertBook(sampleBook());

    await repository.updateProgress('book-001', 1.5);

    final book = await repository.getBook('book-001');

    expect(book!.progress, 1.0);
  });

  test('marks a book as favorite', () async {
    await repository.insertBook(sampleBook());

    await repository.setFavorite('book-001', true);

    final favorites = await repository.watchFavorites().first;

    expect(favorites.length, 1);
    expect(favorites.first.isFavorite, isTrue);
  });

  test('marks a book as finished', () async {
    await repository.insertBook(sampleBook());

    await repository.markFinished('book-001');

    final book = await repository.getBook('book-001');

    expect(book!.isFinished, isTrue);
    expect(book.progress, 1.0);
    expect(book.finishedAt, isNotNull);
  });

  test('deletes a book', () async {
    await repository.insertBook(sampleBook());

    await repository.deleteBook('book-001');

    final book = await repository.getBook('book-001');

    expect(book, isNull);
  });

  test('watches the library', () async {
    await repository.insertBook(sampleBook());

    final books = await repository.watchAllBooks().first;

    expect(books.length, 1);
    expect(books.first.title, 'Sample Book');
  });
}
