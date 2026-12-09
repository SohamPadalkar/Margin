import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:margin/core/database/app_database.dart';
import 'package:margin/features/library/data/book_importer.dart';
import 'package:margin/features/library/data/book_repository.dart';
import 'package:margin/features/reader/data/open_reading_book.dart';

void main() {
  test(
    'an imported EPUB reopens from the shelf after a database restart',
    () async {
      final directory = await Directory.systemTemp.createTemp('margin-shelf-');
      addTearDown(() => directory.delete(recursive: true));
      final archive = Archive();
      const entries = {
        'META-INF/container.xml': '<container><rootfiles><rootfile full-path="book.opf"/></rootfiles></container>',
        'book.opf':
            '<package><metadata/><manifest>'
            '<item id="first" href="first.xhtml" media-type="application/xhtml+xml"/>'
            '</manifest><spine><itemref idref="first"/></spine></package>',
        'first.xhtml': '<h1>First chapter</h1><p>Available offline.</p>',
      };
      for (final entry in entries.entries) {
        final bytes = utf8.encode(entry.value);
        archive.addFile(ArchiveFile(entry.key, bytes.length, bytes));
      }
      final original = await File.fromUri(
        directory.uri.resolve('original.epub'),
      ).writeAsBytes(ZipEncoder().encode(archive));
      final databaseFile = File.fromUri(directory.uri.resolve('books.sqlite'));
      final database = AppDatabase(NativeDatabase(databaseFile));
      final repository = BookRepository(database);
      final importer = BookImporter(repository);
      final Book imported;
      try {
        imported = await importer.importFile(
          'original.epub',
          original.openRead(),
          directory,
        );
        final duplicate = await importer.importFile(
          'copy.epub',
          original.openRead(),
          directory,
        );
        expect(duplicate.id, imported.id);
        await repository.updateProgress(imported.id, 0.4);
      } finally {
        await database.close();
      }
      await original.delete();

      final reopenedDatabase = AppDatabase(NativeDatabase(databaseFile));
      addTearDown(reopenedDatabase.close);
      final books = await BookRepository(reopenedDatabase)
          .watchAllBooks()
          .first;
      final stored = books.single;
      expect(stored.id, imported.id);
      expect(stored.progress, 0.4);
      final reopened = await openReadingBook(stored.filePath, stored.title);
      expect(
        reopened.sections.single.text,
        'First chapter\n\nAvailable offline.',
      );
    },
  );
}
