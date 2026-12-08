import 'dart:io';
import 'dart:isolate';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import 'pdf_reflow.dart';
import 'reading_book.dart';

const _pdfChannel = MethodChannel('margin/pdf');

Future<ReadingBook> openReadingBook(String path, String title) async {
  if (p.extension(path).toLowerCase() != '.pdf') {
    return Isolate.run(() => ReadingBook.load(path, title));
  }
  if (!Platform.isAndroid) {
    throw const FormatException(
      'PDF reading is currently available on Android.',
    );
  }
  final int count;
  try {
    count = await _pdfChannel.invokeMethod<int>('count', {'path': path}) ?? 0;
  } on PlatformException catch (error) {
    throw FormatException(error.message ?? 'Could not open this PDF.');
  }
  if (count < 1 || count > 10000) {
    throw const FormatException('Choose a PDF with 1 to 10,000 pages.');
  }
  return ReadingBook(p.basenameWithoutExtension(title), 'Unknown author', [
    for (var page = 0; page < count; page++)
      ReadingSection('Page ${page + 1}', pdfPage: page),
  ]);
}

Future<Uint8List?> renderPdfPage(String path, int index) => _pdfChannel
    .invokeMethod<Uint8List>('render', {'path': path, 'page': index});

Future<PdfPageText?> readPdfPageText(String path, int index) async {
  final raw = await _pdfChannel.invokeMethod<Object?>('text', {
    'path': path,
    'page': index,
  });
  return PdfPageText.fromChannel(raw);
}

Future<List<PdfChapter>> readPdfChapters(
  String path,
  int pageCount, {
  required bool Function() isActive,
}) async {
  final headings = <PdfChapter>[];
  final seen = <String>{};
  final linked = <PdfChapter>[];
  final subsections = <PdfChapter>[];
  for (var first = 0; first < pageCount && isActive(); first += 16) {
    final batch = await _pdfChannel.invokeListMethod<List<Object?>>(
      'chapterLines',
      {'path': path, 'page': first},
    );
    if (batch == null) break;
    for (final (offset, data) in batch.indexed) {
      linked.addAll(linkedPdfChapters(data, first + offset, pageCount));
      final chapter = findPdfChapter(data, first + offset);
      subsections.addAll(pdfSubsections(data, first + offset));
      if (chapter != null && seen.add(chapter.label.toLowerCase())) {
        headings.add(chapter);
      }
    }
  }

  final chaptersByPage = {
    for (final chapter in linked) chapter.page: chapter,
    for (final chapter in headings) chapter.page: chapter,
  };
  final firstChapter = chaptersByPage.isEmpty
      ? null
      : chaptersByPage.keys.reduce((a, b) => a < b ? a : b);
  final entries = [
    ...chaptersByPage.values,
    for (final section in subsections)
      if (firstChapter != null && section.page >= firstChapter) section,
  ];
  entries.sort((a, b) {
    final byPage = a.page.compareTo(b.page);
    if (byPage != 0 || a.isSubsection == b.isSubsection) return byPage;
    return a.isSubsection ? 1 : -1;
  });
  return entries;
}
