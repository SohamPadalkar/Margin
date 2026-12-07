import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../data/book_repository.dart';

final bookRepositoryProvider = Provider<BookRepository>((ref) {
  return BookRepository(ref.watch(databaseProvider));
});

final libraryBooksProvider = StreamProvider<List<Book>>((ref) {
  return ref.watch(bookRepositoryProvider).watchAllBooks();
});

final favoriteBooksProvider = StreamProvider<List<Book>>((ref) {
  return ref.watch(bookRepositoryProvider).watchFavorites();
});

final currentlyReadingProvider = StreamProvider<List<Book>>((ref) {
  return ref.watch(bookRepositoryProvider).watchCurrentlyReading();
});

final finishedBooksProvider = StreamProvider<List<Book>>((ref) {
  return ref.watch(bookRepositoryProvider).watchFinishedBooks();
});

final bookProvider = FutureProvider.family<Book?, String>((ref, id) {
  return ref.watch(bookRepositoryProvider).getBook(id);
});
