import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';

class BookRepository {
  final AppDatabase _db;

  BookRepository(this._db);

  // Watch all books in the library.
  Stream<List<Book>> watchAllBooks() {
    return (_db.select(
      _db.books,
    )..orderBy([(table) => OrderingTerm.desc(table.importedAt)])).watch();
  }

  // Get a single book.
  Future<Book?> getBook(String id) {
    return (_db.select(
      _db.books,
    )..where((table) => table.id.equals(id))).getSingleOrNull();
  }

  // Check whether a book has already been imported.
  Future<Book?> getBookByHash(String hash) {
    return (_db.select(
      _db.books,
    )..where((table) => table.fileHash.equals(hash))).getSingleOrNull();
  }

  // Insert a new book.
  Future<void> insertBook(BooksCompanion book) async {
    await _db.into(_db.books).insert(book);
  }

  Future<Book> saveImportedBook(
    BooksCompanion book, {
    required String? missingPath,
  }) {
    return _db.transaction(() async {
      final existing = await getBookByHash(book.fileHash.value);
      if (existing == null) {
        await insertBook(book);
        return (await getBook(book.id.value))!;
      }
      if (existing.filePath != missingPath) return existing;
      await (_db.update(_db.books)
            ..where((table) => table.id.equals(existing.id)))
          .write(BooksCompanion(filePath: book.filePath));
      return (await getBook(existing.id))!;
    });
  }

  // Remove a book's database record.
  Future<void> deleteBook(String id) async {
    await (_db.delete(_db.books)..where((table) => table.id.equals(id))).go();
  }

  // Update the book's last opened timestamp.
  Future<void> markOpened(String id) async {
    await (_db.update(_db.books)..where((table) => table.id.equals(id))).write(
      BooksCompanion(lastOpenedAt: Value(DateTime.now())),
    );
  }

  // Update reading completion.
  Future<void> updateProgress(String id, double progress) async {
    final normalized = progress.clamp(0.0, 1.0).toDouble();

    await (_db.update(_db.books)..where((table) => table.id.equals(id))).write(
      BooksCompanion(
        progress: Value(normalized),
        lastOpenedAt: Value(DateTime.now()),
      ),
    );
  }

  // Favorite or unfavorite a book.
  Future<void> setFavorite(String id, bool isFavorite) async {
    await (_db.update(_db.books)..where((table) => table.id.equals(id))).write(
      BooksCompanion(isFavorite: Value(isFavorite)),
    );
  }

  // Mark a book as completed.
  Future<void> markFinished(String id) async {
    await (_db.update(_db.books)..where((table) => table.id.equals(id))).write(
      BooksCompanion(
        isFinished: const Value(true),
        progress: const Value(1.0),
        finishedAt: Value(DateTime.now()),
      ),
    );
  }

  // Watch favorite books.
  Stream<List<Book>> watchFavorites() {
    return (_db.select(_db.books)
          ..where((table) => table.isFavorite.equals(true))
          ..orderBy([(table) => OrderingTerm.desc(table.importedAt)]))
        .watch();
  }

  // Watch books that have been started but not finished.
  Stream<List<Book>> watchCurrentlyReading() {
    return (_db.select(_db.books)
          ..where(
            (table) =>
                table.lastOpenedAt.isNotNull() & table.isFinished.equals(false),
          )
          ..orderBy([(table) => OrderingTerm.desc(table.lastOpenedAt)]))
        .watch();
  }

  // Watch completed books.
  Stream<List<Book>> watchFinishedBooks() {
    return (_db.select(_db.books)
          ..where((table) => table.isFinished.equals(true))
          ..orderBy([(table) => OrderingTerm.desc(table.finishedAt)]))
        .watch();
  }
}
