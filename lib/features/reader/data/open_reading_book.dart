import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import 'pdf_reflow.dart';
import 'pdf_typography_profile.dart';
import 'reading_book.dart';

const _pdfChannel = MethodChannel('margin/pdf');
final _pdfProfiles = <String, PdfTypographyProfile>{};
final _pdfProfileJobs = <String, Future<PdfTypographyProfile?>>{};
final _pdfPageClassifications = <String, List<PdfPageClassification>>{};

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
  unawaited(_loadPdfTypographyProfile(path, count));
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
  final cachedClassifications = _pdfPageClassifications[path];
  final classificationOverride =
      cachedClassifications != null &&
          index >= 0 &&
          index < cachedClassifications.length
      ? cachedClassifications[index]
      : null;
  return PdfPageText.fromChannel(
    raw,
    profile: _pdfProfiles[path],
    pageNumber: index,
    classificationOverride: classificationOverride,
  );
}

Future<PdfTypographyProfile?> _loadPdfTypographyProfile(
  String path,
  int pageCount,
) async {
  final cached = _pdfProfiles[path];
  if (cached != null) return cached;
  final inProgress = _pdfProfileJobs[path];
  if (inProgress != null) return inProgress;

  final future = _collectPdfTypographyProfile(path, pageCount);
  _pdfProfileJobs[path] = future;
  try {
    return await future;
  } finally {
    if (identical(_pdfProfileJobs[path], future)) {
      _pdfProfileJobs.remove(path);
    }
  }
}

Future<PdfTypographyProfile?> _collectPdfTypographyProfile(
  String path,
  int pageCount,
) async {
  final sampleCount = pageCount < 32 ? pageCount : 32;
  final pages = {
    for (var index = 0; index < sampleCount; index++)
      ((index * (pageCount - 1)) / (sampleCount - 1 == 0 ? 1 : sampleCount - 1))
          .round(),
  }.toList();
  try {
    final raw = await _pdfChannel.invokeMethod<List<Object?>>(
      'typographySamples',
      {'path': path, 'pages': pages},
    );
    if (raw == null || raw.isEmpty) return null;
    final profile = PdfTypographyProfile.fromSamples(
      raw.whereType<Map<Object?, Object?>>().map(
        PdfTypographySample.fromChannel,
      ),
    );
    if (_pdfProfiles.length >= 16) {
      _pdfProfiles.remove(_pdfProfiles.keys.first);
    }
    _pdfProfiles[path] = profile;
    return profile;
  } on PlatformException catch (error) {
    if (kDebugMode) {
      debugPrint('PDF typography profile unavailable: ${error.message}');
    }
    return null;
  }
}

Future<List<PdfChapter>> readPdfChapters(
  String path,
  int pageCount, {
  required bool Function() isActive,
}) async {
  if (!isActive()) return const [];
  final inFlightProfile = _pdfProfileJobs[path];
  if (inFlightProfile != null) {
    try {
      await inFlightProfile;
    } catch (_) {}
  }
  if (!isActive()) return const [];

  final pageRuns = List<List<Object?>>.generate(
    pageCount,
    (_) => const <Object?>[],
  );
  for (var first = 0; first < pageCount && isActive(); first += 16) {
    final batch = await _pdfChannel.invokeListMethod<List<Object?>>(
      'chapterLines',
      {'path': path, 'page': first},
    );
    if (batch == null) break;
    for (final (offset, data) in batch.indexed) {
      final pageIndex = first + offset;
      if (pageIndex < pageCount) {
        pageRuns[pageIndex] = data;
      }
    }
  }
  if (!isActive()) return const [];

  final resolution = analyzePdfBookStructure(
    pageRuns,
    profile: _pdfProfiles[path],
  );
  if (resolution.pageClassifications.length == pageCount) {
    if (_pdfPageClassifications.length >= 16) {
      _pdfPageClassifications.remove(_pdfPageClassifications.keys.first);
    }
    _pdfPageClassifications[path] = resolution.pageClassifications;
  }
  return resolution.chapters;
}
