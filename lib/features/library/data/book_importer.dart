import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../reader/data/open_reading_book.dart';
import '../../reader/data/reading_book.dart';
import 'book_repository.dart';

class BookImporter {
  BookImporter(this.repository);
  final BookRepository repository;

  Future<Book?> pick() async {
    final selected = Platform.isWindows
        ? await FilePicker.pickFile(
            type: FileType.custom,
            allowedExtensions: bookFormats,
          )
        : await FilePicker.pickFile();
    if (selected == null) return null;
    return importFile(
      selected.name,
      selected.readAsByteStream(),
      await getApplicationSupportDirectory(),
    );
  }

  Future<Book> importFile(
    String name,
    Stream<List<int>> bytes,
    Directory directory,
  ) async {
    final extension = p.extension(name).toLowerCase().replaceFirst('.', '');
    if (extension == 'pdf' && !Platform.isAndroid) {
      throw const FormatException(
        'PDF reading is currently available on Android.',
      );
    }
    if (!bookFormats.contains(extension) && extension != 'pdf') {
      final formats = Platform.isAndroid
          ? [...bookFormats, 'pdf']
          : bookFormats;
      throw FormatException(
        'Choose a supported book file (${formats.join(', ')}).',
      );
    }
    final shelf = await Directory(p.join(directory.path, 'books'))
        .create(recursive: true);
    final id = const Uuid().v4();
    final file = File(p.join(shelf.path, '$id.$extension'));
    var stored = false;
    final maxBytes = extension == 'cbz' ? maxComicBytes : maxBookBytes;
    try {
      final sink = file.openWrite();
      var size = 0;
      try {
        await sink.addStream(
          bytes.map((chunk) {
            size += chunk.length;
            if (size > maxBytes) {
              throw FormatException(
                extension == 'cbz'
                    ? 'Choose a CBZ up to 1 GB.'
                    : 'This version supports files up to 80 MB.',
              );
            }
            return chunk;
          }),
        );
      } finally {
        await sink.close();
      }
      final hash = (await sha256.bind(file.openRead()).first).toString();
      final existing = await repository.getBookByHash(hash);
      if (existing != null && await File(existing.filePath).exists()) {
        return existing;
      }

      final path = file.path;
      final parsed = await openReadingBook(path, name);
      final book = await repository.saveImportedBook(
        BooksCompanion.insert(
          id: existing?.id ?? id,
          title: parsed.title,
          author: Value(parsed.author),
          filePath: path,
          fileHash: hash,
          fileSize: Value(size),
          chapterCount: Value(parsed.sections.length),
        ),
        missingPath: existing?.filePath,
      );
      stored = book.filePath == path;
      return book;
    } finally {
      if (!stored && await file.exists()) await file.delete();
    }
  }
}
