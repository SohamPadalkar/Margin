import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'pdf_page_classifier.dart';
import 'pdf_structure.dart';
import 'pdf_typography_profile.dart';

export 'pdf_page_classifier.dart';
export 'pdf_structure.dart';

class PdfHeadingCandidate {
  const PdfHeadingCandidate(
    this.label,
    this.confidence,
    this.level, {
    this.position,
    this.order,
  });

  final String label;
  final double confidence;
  final int level;
  final double? position;
  final int? order;
}

class PdfPageText {
  const PdfPageText(
    this.paragraphs, {
    this.headings = const {},
    this.subsections = const {},
    this.marginLabels = const {},
    this.candidates = const [],
    this.layoutType = 'single-column',
    this.reflowEligible = true,
    this.fallbackReason,
    this.bodyTextHeight,
    this.pageType = PdfPageType.regularContent,
    this.classificationConfidence = 0.0,
    this.rejectedHeadingReasons = const {},
  });

  final List<String> paragraphs;
  final Set<String> headings;
  final Set<String> subsections;
  final Set<String> marginLabels;
  final List<PdfHeadingCandidate> candidates;
  final String layoutType;
  final bool reflowEligible;
  final String? fallbackReason;
  final double? bodyTextHeight;
  final PdfPageType pageType;
  final double classificationConfidence;
  final Map<String, int> rejectedHeadingReasons;
  String get text => paragraphs.join('\n\n');

  static PdfPageText? fromChannel(
    Object? raw, {
    PdfTypographyProfile? profile,
    int? pageNumber,
    int? pageCount,
    PdfPageClassification? classificationOverride,
  }) {
    final metadata = raw is Map<Object?, Object?> ? raw : null;
    final rawLinesList = metadata?['lines'] ?? raw;
    final hasGraphics = metadata?['hasGraphics'] == true;
    final page = (metadata?['page'] as num?)?.toInt() ?? pageNumber;
    final rawValues = raw is List<Object?>
        ? raw
        : (rawLinesList is List<Object?> ? rawLinesList : null);
    final rawLines = switch (raw) {
      String value => [
        PdfPageLine(_normalize(value), null, null, null, null, null, null),
      ],
      List<Object?> values => extractRawPdfLines(values),
      Map<Object?, Object?>() when rawLinesList is List<Object?> =>
        extractRawPdfLines(rawLinesList),
      _ => const <PdfPageLine>[],
    };
    final gotoLinkCount = rawValues == null
        ? 0
        : rawValues
              .whereType<Map<Object?, Object?>>()
              .where((item) => item.containsKey('destination'))
              .length;

    if (rawLines.isEmpty) {
      if (metadata == null) return null;
      final classification =
          classificationOverride ??
          classifyPdfPage(
            rawLines,
            pageNumber: page,
            pageCount: pageCount,
            gotoLinkCount: gotoLinkCount,
            hasGraphics: hasGraphics,
          );
      final fallback = PdfPageText(
        const [],
        layoutType: hasGraphics ? 'figure' : 'unknown',
        reflowEligible: false,
        fallbackReason:
            metadata['fallbackReason'] as String? ??
            (hasGraphics ? 'native-graphics' : 'no-extractable-text'),
        pageType: classification.type,
        classificationConfidence: classification.confidence,
      );
      _logAnalysis(page, fallback, profile);
      return fallback;
    }

    final analysis = analyzePdfPageLines(
      rawLines,
      profile: profile,
      pageNumber: page,
      pageCount: pageCount,
      gotoLinkCount: gotoLinkCount,
      hasGraphics: hasGraphics,
      classificationOverride: classificationOverride,
    );
    if (analysis.paragraphs.isEmpty) return null;
    final unreadable = analysis.paragraphs.any(_unreadable.hasMatch);
    final result = PdfPageText(
      analysis.paragraphs,
      headings: analysis.headings,
      subsections: analysis.subsections,
      marginLabels: analysis.marginLabels,
      candidates: analysis.candidates,
      layoutType: analysis.layout.type,
      reflowEligible: analysis.layout.eligible && !unreadable,
      fallbackReason: unreadable
          ? 'unrecognized-glyphs'
          : analysis.layout.reason,
      bodyTextHeight: analysis.bodyHeight,
      pageType: analysis.classification.type,
      classificationConfidence: analysis.classification.confidence,
      rejectedHeadingReasons: analysis.rejectedReasons,
    );
    _logAnalysis(page, result, profile);
    return result;
  }
}

class PdfPageAnalysis {
  const PdfPageAnalysis({
    required this.classification,
    required this.layout,
    required this.candidates,
    required this.headings,
    required this.subsections,
    required this.marginLabels,
    required this.paragraphs,
    required this.rejectedReasons,
    required this.bodyHeight,
  });

  final PdfPageClassification classification;
  final PdfLayoutDecision layout;
  final List<PdfHeadingCandidate> candidates;
  final Set<String> headings;
  final Set<String> subsections;
  final Set<String> marginLabels;
  final List<String> paragraphs;
  final Map<String, int> rejectedReasons;
  final double? bodyHeight;
}

/// Unified single-page analysis pipeline shared by reflow reading mode and chapter detection.
PdfPageAnalysis analyzePdfPageLines(
  List<PdfPageLine> rawLines, {
  PdfTypographyProfile? profile,
  int? pageNumber,
  int? pageCount,
  int gotoLinkCount = 0,
  bool hasGraphics = false,
  PdfPageClassification? classificationOverride,
}) {
  final filteredLines = filterFolioPdfLines(rawLines);
  final candidateSeedLines = _sectionLines(filteredLines);
  final preliminaryLayout = _detectLayout(
    candidateSeedLines,
    hasGraphics: hasGraphics,
  );
  final seedBodyHeight =
      profile?.bodyTextHeight ?? _robustBodyHeight(candidateSeedLines);
  final preClass =
      classificationOverride ??
      classifyPdfPage(
        rawLines,
        pageNumber: pageNumber,
        pageCount: pageCount,
        gotoLinkCount: gotoLinkCount,
        hasGraphics: hasGraphics,
        layoutType: preliminaryLayout.type,
        bodyHeight: seedBodyHeight,
        explicitHeadingCount: candidateSeedLines
            .where((l) => isExplicitPdfChapter(l.text.trim()))
            .length,
      );

  final skipSectionMerging =
      preClass.type == PdfPageType.tableOfContents ||
      preClass.type == PdfPageType.alphabeticalIndex ||
      preClass.type == PdfPageType.copyrightPublication ||
      preClass.type == PdfPageType.cover;

  final lines = skipSectionMerging
      ? _expandNewlines(filteredLines)
      : candidateSeedLines;
  final layout = skipSectionMerging
      ? _detectLayout(lines, hasGraphics: hasGraphics)
      : preliminaryLayout;
  final orderedLines = layout.type == 'multi-column'
      ? _columnReadingOrder(lines)
      : lines;

  final rejectedReasons = <String, int>{};
  final excludedFromBodyHeadings =
      preClass.type == PdfPageType.tableOfContents ||
      preClass.type == PdfPageType.alphabeticalIndex ||
      preClass.type == PdfPageType.copyrightPublication ||
      preClass.type == PdfPageType.cover;

  final List<PdfHeadingCandidate> candidates;
  if (excludedFromBodyHeadings) {
    if (orderedLines.isNotEmpty) {
      rejectedReasons['excluded-page-type:${preClass.type.name}'] =
          orderedLines.length;
    }
    candidates = const [];
  } else {
    candidates = _headingCandidates(
      orderedLines,
      profile: profile,
      layoutType: layout.type,
      isBibliography: preClass.type == PdfPageType.bibliographyReferences,
      rejectedReasons: rejectedReasons,
    );
  }

  final classification =
      classificationOverride ??
      classifyPdfPage(
        rawLines,
        pageNumber: pageNumber,
        pageCount: pageCount,
        gotoLinkCount: gotoLinkCount,
        hasGraphics: hasGraphics,
        layoutType: layout.type,
        bodyHeight: seedBodyHeight,
        explicitHeadingCount: candidates
            .where((c) => c.level == 1 && isExplicitPdfChapter(c.label))
            .length,
        highConfidenceLevel1Count: candidates
            .where((c) => c.level == 1 && c.confidence >= 0.65)
            .length,
      );

  final candidateHeadings = candidates.map((c) => c.label).toSet();
  final candidateSubsections = {
    for (final c in candidates)
      if (c.level > 1 || isPdfSubsection(c.label)) c.label,
  };
  final repeatedMargins = profile?.repeatedMarginLabels ?? const <String>{};
  final readingLines = orderedLines
      .where((line) => !repeatedMargins.contains(line.text.trim()))
      .toList();
  final marginLabels = {
    for (final line in lines)
      if (_isMarginLabel(line)) line.text.trim(),
  };
  final paragraphs = _layoutParagraphs(
    readingLines,
    candidateHeadings,
    profile: profile,
  );
  final allHeadings = excludedFromBodyHeadings
      ? const <String>{}
      : {
          ...candidateHeadings,
          ...paragraphs.where(
            (p) =>
                isPdfHeading(p) && !isPdfCaption(p) && !isPdfReferenceEntry(p),
          ),
        };
  final allSubsections = excludedFromBodyHeadings
      ? const <String>{}
      : {
          ...candidateSubsections,
          ...allHeadings.where(
            (h) => isPdfSubsection(h) || pdfHeadingLevel(h) > 1,
          ),
        };

  return PdfPageAnalysis(
    classification: classification,
    layout: layout,
    candidates: candidates,
    headings: allHeadings,
    subsections: allSubsections,
    marginLabels: marginLabels,
    paragraphs: paragraphs,
    rejectedReasons: rejectedReasons,
    bodyHeight: profile?.bodyTextHeight ?? _robustBodyHeight(lines),
  );
}

typedef _Line = PdfPageLine;

final _unreadable = RegExp(r'[\uFFFD\uE000-\uF8FF]');
final _lowercase = RegExp(r'^\p{Ll}', unicode: true);
final _sentenceEnd = RegExp(r'[.!?…:;][”’)\]]*$');
final _ornament = RegExp(r'^(?:[*•✦❦·■▪]\s*){1,8}$');
final _chapterHeading = RegExp(
  r'^(?:(?:chapter|part|book)\s+(?:[ivxlcdm]+|\d{1,4}|one|two|three|four|five|six|seven|eight|nine|ten)(?:\s*[:·–—.-]\s*\S.{0,85})?|prologue|epilogue|interlude|introduction|appendix(?:\s+[A-Z0-9]+)?)$',
  caseSensitive: false,
);

String _normalize(String text) => normalizePdfText(text);

List<PdfPageLine> _expandNewlines(List<PdfPageLine> lines) => [
  for (final line in lines)
    for (final row in line.text.split('\n'))
      PdfPageLine(
        row,
        line.x,
        line.text.contains('\n') ? null : line.y,
        line.right,
        line.height,
        line.pageWidth,
        line.pageHeight,
        page: line.page,
      ),
];

String _join(String left, String right) =>
    left.endsWith('-') ? '$left$right' : '$left $right';

bool isPdfHeading(String value) =>
    _chapterHeading.hasMatch(value) ||
    _explicitChapterWithTitle.hasMatch(value) ||
    isPdfNumberedSection(value);

final _chapterNumber = RegExp(r'^\d{1,4}$');
final _numberedTitle = RegExp(r'^\d{1,4}\s+\p{L}[^.!?]{2,100}$', unicode: true);
final _explicitChapterWithTitle = RegExp(
  r'^(?:chapter|part|book)\s+(?:[ivxlcdm]+|\d{1,4}|one|two|three|four|five|six|seven|eight|nine|ten)\s+(?!.*[.!?…][”’)\]]*$).{3,110}$',
  caseSensitive: false,
);
final _numberedSectionPrefix = RegExp(r'^([1-9]\d*(?:\.\d+){1,4})\.?\s+');
final _capsPrefix = RegExp(
  r"^(?:[A-Z][A-Z’'-]+|[AI])(?:\s+(?:[A-Z][A-Z’'-]+|[AI])){1,11}(?=\s|$)",
);

bool isPdfSubsection(String value) =>
    !isPdfHeading(value) &&
    value.length <= 110 &&
    _capsPrefix.stringMatch(value) == value &&
    RegExp(r'[A-Z]{2,}\s+.*[A-Z]{2,}').hasMatch(value);

int pdfHeadingLevel(String value) {
  final numbered = _numberedSectionPrefix.firstMatch(value.trim());
  if (numbered == null) return 1;
  return numbered[1]!.split('.').length;
}

List<_Line> _sectionLines(List<_Line> lines) {
  final rows = <_Line>[
    for (final line in lines)
      for (final row in line.text.split('\n'))
        _Line(
          row,
          line.x,
          line.text.contains('\n') ? null : line.y,
          line.right,
          line.height,
          line.pageWidth,
          line.pageHeight,
        ),
  ];
  final result = <_Line>[];
  for (var i = 0; i < rows.length; i++) {
    final row = rows[i];
    var text = row.text.trim();
    _Line withText(String value) => _Line(
      value,
      row.x,
      row.y,
      row.right,
      row.height,
      row.pageWidth,
      row.pageHeight,
    );

    if (_chapterNumber.hasMatch(text)) {
      final following = rows
          .skip(i + 1)
          .where((row) => row.text.trim().isNotEmpty)
          .take(1)
          .toList();
      if (following.isNotEmpty &&
          _titleLike(following.single.text.trim()) &&
          !isPdfHeading(following.single.text.trim())) {
        result.add(withText('Chapter $text · ${following.single.text.trim()}'));
        i = rows.indexOf(following.single, i + 1);
        continue;
      }
    }

    final chapter = RegExp(
      r'^(\d{1,4})\s+(.{3,100}?)\s+(?=(?:[AI]\s+)?[A-Z]{2,})',
    ).firstMatch(text);
    if (chapter != null &&
        _titleLike('${chapter[1]} ${chapter[2]}') &&
        _splitSubsection(text.substring(chapter.end)) != null) {
      result.add(withText('Chapter ${chapter[1]} · ${chapter[2]}'));
      text = text.substring(chapter.end);
    } else if (_numberedTitle.hasMatch(text)) {
      final next = rows
          .skip(i + 1)
          .where((row) => row.text.trim().isNotEmpty)
          .firstOrNull;
      if (next != null && _splitSubsection(next.text.trim()) != null) {
        final space = text.indexOf(' ');
        result.add(
          withText(
            'Chapter ${text.substring(0, space)} · ${text.substring(space + 1)}',
          ),
        );
        continue;
      }
    }

    final section = _splitSubsection(text);
    if (section == null) {
      result.add(row);
    } else {
      result.add(withText(section.$1));
      if (section.$2.isNotEmpty) result.add(withText(section.$2));
    }
  }
  return result;
}

(String, String)? _splitSubsection(String text) {
  if (isPdfNumberedSection(text)) return null;
  var heading = _capsPrefix.stringMatch(text);
  if (heading == null) return null;
  var body = text.substring(heading.length).trimLeft();
  if (body.isNotEmpty && RegExp(r' [AI]$').hasMatch(heading)) {
    body = '${heading[heading.length - 1]} $body';
    heading = heading.substring(0, heading.length - 2);
  }
  if (!isPdfSubsection(heading) ||
      (body.isNotEmpty && !RegExp(r'^[A-Z“][a-zA-Z“ ]*[a-z]').hasMatch(body))) {
    return null;
  }
  return (heading, body);
}

bool _standalone(String value) =>
    isPdfHeading(value) || isPdfSubsection(value) || _ornament.hasMatch(value);

bool _titleLike(String value) {
  final words = value.trim().split(RegExp(r'\s+'));
  return words.length <= 16 &&
      value.length <= 110 &&
      !_sentenceEnd.hasMatch(value) &&
      RegExp(r'\p{L}', unicode: true).hasMatch(value);
}

List<String> _plainParagraphs(String input) {
  final result = <String>[];
  var current = '';
  for (final row in _normalize(input).split('\n')) {
    final line = row.trim();
    if (line.isEmpty || _standalone(line)) {
      if (current.isNotEmpty) result.add(current);
      current = '';
      if (line.isNotEmpty) result.add(line);
    } else {
      current = current.isEmpty ? line : _join(current, line);
    }
  }
  if (current.isNotEmpty) result.add(current);
  return result;
}

List<String> _layoutParagraphs(
  List<_Line> lines,
  Set<String> headings, {
  PdfTypographyProfile? profile,
}) {
  final baselineStep =
      _median([
        for (var i = 1; i < lines.length; i++)
          if (_typicalStep(lines[i - 1], lines[i]) case final double step) step,
      ]) ??
      profile?.lineSpacing;
  bool standalone(String value) =>
      _standalone(value) || headings.contains(value);
  final result = <String>[];
  _Line? previous;
  var current = '';
  for (final line in lines) {
    final parts = _plainParagraphs(line.text);
    if (parts.isEmpty) {
      if (current.isNotEmpty) result.add(current);
      current = '';
      previous = null;
      continue;
    }
    final height = previous?.height;
    final y = previous?.y;
    final x = previous?.x;
    final previousWidth = previous?.x == null || previous?.right == null
        ? null
        : previous!.right! - previous.x!;
    final pageWidth = line.pageWidth ?? previous?.pageWidth;
    final deltaY = y == null || line.y == null ? null : line.y! - y;
    final nominalStep = baselineStep ?? height;
    final whitespaceBreak =
        deltaY != null &&
        nominalStep != null &&
        deltaY > nominalStep + (height ?? nominalStep) * .55;
    final indentationBreak =
        x != null &&
        line.x != null &&
        height != null &&
        line.x! - x > height * 1.15 &&
        (previous?.right == null ||
            line.right == null ||
            line.right! >= previous!.right! - height * 2);
    final shortSentenceBreak =
        previousWidth != null &&
        pageWidth != null &&
        previousWidth < pageWidth * .68 &&
        _sentenceEnd.hasMatch(previous?.text.trim() ?? '');
    final blockBreak =
        height != null &&
        height > 0 &&
        ((y != null &&
                line.y != null &&
                (line.y! - y > (baselineStep ?? height * 1.5) * 1.35 ||
                    line.y! < y - height * 0.5)) ||
            indentationBreak ||
            whitespaceBreak ||
            (shortSentenceBreak &&
                deltaY != null &&
                nominalStep != null &&
                deltaY > nominalStep * 1.15 &&
                line.x != null &&
                x == line.x));
    if (current.isNotEmpty &&
        (blockBreak || standalone(parts.first) || _isMarginLabel(line))) {
      result.add(current);
      current = '';
    }
    current = current.isEmpty ? parts.first : _join(current, parts.first);
    for (final part in parts.skip(1)) {
      result.add(current);
      current = part;
    }
    if (standalone(parts.last) || _isMarginLabel(line)) {
      result.add(current);
      current = '';
    }
    previous = line;
  }
  if (current.isNotEmpty) result.add(current);
  return result;
}

bool _continues(PdfPageText? before, PdfPageText? after) {
  // Keep at least one paragraph anchored to each original PDF page.
  if (before == null || after == null || after.paragraphs.length < 2) {
    return false;
  }
  final last = before.paragraphs.last;
  final first = after.paragraphs.first;
  return last.length >= 24 &&
      !_standalone(last) &&
      !before.headings.contains(last) &&
      !after.headings.contains(first) &&
      !_sentenceEnd.hasMatch(last) &&
      _lowercase.hasMatch(first);
}

String reflowPdfPage(
  PdfPageText current, {
  PdfPageText? before,
  PdfPageText? after,
}) {
  final readingPage = _withoutRepeatedMargins(current, [before, after]);
  final preceding = before == null
      ? null
      : _withoutRepeatedMargins(before, [current]);
  final following = after == null
      ? null
      : _withoutRepeatedMargins(after, [current]);
  final paragraphs = readingPage.paragraphs
      .skip(_continues(preceding, readingPage) ? 1 : 0)
      .toList();
  if (_continues(readingPage, following)) {
    paragraphs[paragraphs.length - 1] = _join(
      paragraphs.last,
      following!.paragraphs.first,
    );
  }
  return paragraphs.join('\n\n');
}

PdfChapter? findPdfChapter(
  List<Object?> runs,
  int page, {
  PdfTypographyProfile? profile,
  PdfPageClassification? classificationOverride,
}) => findPdfChapters(
  runs,
  page,
  profile: profile,
  classificationOverride: classificationOverride,
).firstOrNull;

List<PdfChapter> findPdfChapters(
  List<Object?> runs,
  int page, {
  PdfTypographyProfile? profile,
  PdfPageClassification? classificationOverride,
}) {
  final rawLines = extractRawPdfLines(runs);
  final hasGraphics = runs.whereType<Map<Object?, Object?>>().any(
    (item) => item['hasGraphics'] == true,
  );
  final gotoLinkCount = runs
      .whereType<Map<Object?, Object?>>()
      .where((item) => item.containsKey('destination'))
      .length;
  final analysis = analyzePdfPageLines(
    rawLines,
    profile: profile,
    pageNumber: page,
    gotoLinkCount: gotoLinkCount,
    hasGraphics: hasGraphics,
    classificationOverride: classificationOverride,
  );
  return [
    for (final candidate in analysis.candidates)
      PdfChapter(
        candidate.label,
        page,
        level: candidate.level,
        position: candidate.position,
        order: candidate.order,
        source: PdfChapterDestinationSource.visualHeading,
        confidence: candidate.confidence,
      ),
  ];
}

List<PdfChapter> pdfSubsections(
  List<Object?> runs,
  int page, {
  PdfTypographyProfile? profile,
}) => [
  for (final chapter in findPdfChapters(runs, page, profile: profile))
    if (chapter.isSubsection) chapter,
];

List<PdfHeadingCandidate> _headingCandidates(
  List<_Line> lines, {
  PdfTypographyProfile? profile,
  String layoutType = 'single-column',
  bool isBibliography = false,
  Map<String, int>? rejectedReasons,
}) {
  void reject(String reason) {
    if (rejectedReasons != null) {
      rejectedReasons[reason] = (rejectedReasons[reason] ?? 0) + 1;
    }
  }

  final pageBodyHeight = _robustBodyHeight(lines);
  final bodyHeight = profile?.bodyTextHeight ?? pageBodyHeight;
  final effectiveBodyHeight = bodyHeight ?? 10.0;
  final lineGap =
      profile?.lineSpacing != null && bodyHeight != null && bodyHeight > 0
      ? (profile!.lineSpacing! - bodyHeight).clamp(
          effectiveBodyHeight * .15,
          effectiveBodyHeight * 1.2,
        )
      : effectiveBodyHeight * .45;

  final result = <PdfHeadingCandidate>[];
  for (final (index, line) in lines.indexed) {
    final text = line.text.trim();
    if (text.isEmpty || _ornament.hasMatch(text)) {
      continue;
    }
    if (text.length > 120 || text.contains('\n')) {
      reject('too-long');
      continue;
    }
    if (profile?.repeatedMarginLabels.contains(text) ?? false) {
      reject('repeated-margin');
      continue;
    }
    final y = line.y;
    final height = line.height;
    final pageHeight = line.pageHeight;
    if (pageHeight != null &&
        y != null &&
        (y < pageHeight * .07 || y > pageHeight * .93)) {
      reject('margin-band');
      continue;
    }
    if (RegExp(
      r'^(?:\d{1,4}|[ivxlcdm]{1,8})$',
      caseSensitive: false,
    ).hasMatch(text)) {
      reject('folio');
      continue;
    }
    if (_isContentsRow(text)) {
      reject('contents-entry');
      continue;
    }
    if (isPdfCaption(text)) {
      reject('caption');
      continue;
    }
    if (isBibliography) {
      final isBibHeader =
          index < 4 &&
          RegExp(
            r'^(?:bibliography|references|works cited|further reading|selected bibliography|notes and references|literature cited)$',
            caseSensitive: false,
          ).hasMatch(text);
      if (isBibHeader) {
        result.add(
          PdfHeadingCandidate(text, .92, 1, position: line.y, order: index),
        );
      } else {
        reject('reference-entry');
      }
      continue;
    }
    if (isPdfReferenceEntry(text)) {
      reject('reference-entry');
      continue;
    }
    if (_equationLike(text)) {
      reject('equation');
      continue;
    }

    final sizeRatio = height == null || effectiveBodyHeight <= 0
        ? 1.0
        : height / effectiveBodyHeight;
    if (_isTableCellLine(index, lines, layoutType: layoutType) &&
        sizeRatio < 1.25) {
      reject('table-cell');
      continue;
    }

    if (_chapterHeading.hasMatch(text) ||
        _explicitChapterWithTitle.hasMatch(text) ||
        isPdfNumberedSection(text)) {
      result.add(
        PdfHeadingCandidate(
          text,
          .98,
          pdfHeadingLevel(text),
          position: line.y,
          order: index,
        ),
      );
      continue;
    }

    final before = index > 0 ? lines[index - 1] : null;
    final after = index + 1 < lines.length ? lines[index + 1] : null;
    final gaps = _verticalGaps(line, before, after, bodyHeight);

    if (isPdfSubsection(text)) {
      if (line.y == null ||
          (text.length >= 4 &&
              (before == null || gaps.$1 >= effectiveBodyHeight * .30))) {
        result.add(
          PdfHeadingCandidate(text, .90, 2, position: line.y, order: index),
        );
        continue;
      }
      reject('insufficient-separation');
      continue;
    }

    if (_numberedSectionPrefix.hasMatch(text) ||
        RegExp(r'^\d+(?:\.\d+)*\s+\p{Ll}', unicode: true).hasMatch(text)) {
      reject('numeric-value');
      continue;
    }
    if (_lowercase.hasMatch(text)) {
      reject('starts-lowercase');
      continue;
    }
    if (_sentenceEnd.hasMatch(text)) {
      reject('sentence-punctuation');
      continue;
    }

    final centered = _isCentered(line);
    final indented = _isIndented(
      line,
      lines,
      bodyHeight,
      profile?.firstLineIndent,
    );
    final short = text.length <= 64 || text.split(RegExp(r'\s+')).length <= 10;
    final titleCase = _isTitleCase(text);
    final uppercase =
        text == text.toUpperCase() &&
        RegExp(r'\p{L}', unicode: true).hasMatch(text);
    final sentenceCase = !titleCase && !uppercase && _isSentenceCase(text);
    final repeatedStyle =
        profile?.matchesRepeatedHeadingStyle(
          height: height,
          x: line.x,
          right: line.right,
          pageWidth: line.pageWidth,
        ) ??
        false;
    final beforeSeparated = before == null
        ? (y == null || y > effectiveBodyHeight)
        : gaps.$1 >= math.max(effectiveBodyHeight * .50, lineGap * 1.35);
    final afterSeparated = after == null
        ? (sizeRatio >= 1.25 || centered)
        : gaps.$2 >= math.max(effectiveBodyHeight * .40, lineGap * 1.15);
    final separated =
        beforeSeparated &&
        (afterSeparated || (sizeRatio >= 1.25 && gaps.$2 >= 0));
    final neighboringProse =
        (before?.text.trim().length ?? 0) >= 30 ||
        (after?.text.trim().length ?? 0) >= 30;
    final whitespaceStructure =
        (before == null || gaps.$1 >= effectiveBodyHeight * 1.15) &&
        (after == null
            ? sizeRatio >= 1.25
            : gaps.$2 >= effectiveBodyHeight * .95);

    var score = 0.0;
    if (sizeRatio >= 1.35) {
      score += .28;
    } else if (sizeRatio >= 1.12) {
      score += .16;
    }
    if (beforeSeparated) score += .18;
    if (afterSeparated) score += .18;
    if (whitespaceStructure) score += .14;
    if (centered) {
      score += .18;
      if ((profile?.centeredLineFraction ?? 0) >= .2) score += .04;
    }
    if (indented) score += .10;
    if (short) score += .12;
    if (titleCase || uppercase) score += .10;
    if (sentenceCase) score += .08;
    if (neighboringProse) score += .04;
    if (repeatedStyle) score += .12;

    final structuralEvidence =
        sizeRatio >= 1.12 ||
        centered ||
        indented ||
        repeatedStyle ||
        uppercase ||
        whitespaceStructure;
    if (!separated) {
      reject('insufficient-separation');
      continue;
    }
    if (score < .50 || !structuralEvidence) {
      reject('low-score');
      continue;
    }
    final pageTop = pageHeight != null && y != null && y < pageHeight * .28;
    final level =
        sizeRatio >= 1.35 ||
            (pageTop &&
                (sizeRatio >= 1.2 ||
                    centered ||
                    (before == null && whitespaceStructure)))
        ? 1
        : 2;
    result.add(
      PdfHeadingCandidate(
        text,
        score.clamp(0, 1).toDouble(),
        level,
        position: line.y,
        order: index,
      ),
    );
  }
  return result;
}

bool _isTableCellLine(
  int index,
  List<_Line> lines, {
  required String layoutType,
}) {
  if (layoutType == 'table') return true;
  final line = lines[index];
  final y = line.y;
  if (y == null) return false;
  final textLen = line.text.trim().length;
  if (textLen > 45) return false;
  final tol = math.max(line.height ?? 10, 10) * .6;
  var shortPeers = 0;
  for (var i = 0; i < lines.length; i++) {
    if (i == index) continue;
    final other = lines[i];
    if (other.y == null) continue;
    if ((other.y! - y).abs() <= tol && other.text.trim().length <= 45) {
      shortPeers++;
    }
  }
  return shortPeers >= 2 || (shortPeers >= 1 && textLen <= 24);
}

double? _robustBodyHeight(List<_Line> lines) {
  final candidates = [
    for (final line in lines)
      if (line.text.trim().length >= 28)
        if (line.height case final double height)
          if (height > 0 && !_equationLike(line.text)) height,
  ];
  if (candidates.isEmpty) return null;
  candidates.sort();
  final median = candidates[candidates.length ~/ 2];
  final deviations =
      candidates.map((height) => (height - median).abs()).toList()..sort();
  final mad = deviations[deviations.length ~/ 2];
  final filtered = mad == 0
      ? candidates
      : candidates.where((height) => (height - median).abs() <= mad * 3.5);
  final robust = filtered.toList()..sort();
  return robust[robust.length ~/ 2];
}

(double, double) _verticalGaps(
  _Line line,
  _Line? before,
  _Line? after,
  double? bodyHeight,
) {
  final fallback = bodyHeight ?? line.height ?? 10.0;
  final beforeGap = line.y == null || before?.y == null
      ? (before == null ? line.y ?? 0 : 0.0)
      : line.y! - before!.y! - (before.height ?? fallback);
  final afterGap = line.y == null || after?.y == null
      ? 0.0
      : after!.y! - line.y! - (line.height ?? fallback);
  return (beforeGap, afterGap);
}

bool _isCentered(_Line line) {
  final x = line.x;
  final right = line.right;
  final width = line.pageWidth;
  return x != null &&
      right != null &&
      width != null &&
      ((x + right) / 2 - width / 2).abs() <= width * .1;
}

bool _isIndented(
  _Line line,
  List<_Line> lines,
  double? bodyHeight,
  double? typicalIndent,
) {
  if (line.x == null) return false;
  final starts = [
    for (final other in lines)
      if (other.text.trim().length >= 28)
        if (other.x case final double x) x,
  ];
  if (starts.isEmpty) return false;
  starts.sort();
  final bodyThreshold = (bodyHeight ?? 10) * .75;
  final threshold = typicalIndent == null
      ? bodyThreshold
      : math.min(bodyThreshold, typicalIndent * .6);
  return line.x! - starts[starts.length ~/ 2] >= threshold;
}

const _titleCaseStopWords = {
  'a',
  'an',
  'and',
  'as',
  'at',
  'but',
  'by',
  'for',
  'from',
  'in',
  'into',
  'is',
  'of',
  'on',
  'or',
  'the',
  'to',
  'via',
  'vs',
  'with',
};

bool _isTitleCase(String text) {
  final words = text
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty)
      .toList();
  final eligible = words
      .where((word) => RegExp(r'\p{L}', unicode: true).hasMatch(word))
      .toList();
  if (eligible.isEmpty) return false;
  bool isCap(String word) {
    final clean = word.replaceFirst(RegExp(r'^[“"(\[]+'), '');
    if (clean.isEmpty) return false;
    final first = clean.runes.first;
    return String.fromCharCode(first).toUpperCase() ==
            String.fromCharCode(first) &&
        String.fromCharCode(first).toLowerCase() != String.fromCharCode(first);
  }

  final contentWords = <String>[
    for (var i = 0; i < eligible.length; i++)
      if (i == 0 ||
          i == eligible.length - 1 ||
          !_titleCaseStopWords.contains(eligible[i].toLowerCase()))
        eligible[i],
  ];
  if (contentWords.isEmpty) return false;
  final capitalized = contentWords.where(isCap).length;
  return capitalized / contentWords.length >= .70 && isCap(eligible.first);
}

bool _isSentenceCase(String text) {
  final trimmed = text.trim().replaceFirst(RegExp(r'^[“"(\[]+'), '');
  if (trimmed.isEmpty) return false;
  final first = trimmed.runes.first;
  final startsUpper =
      String.fromCharCode(first).toUpperCase() == String.fromCharCode(first) &&
      String.fromCharCode(first).toLowerCase() != String.fromCharCode(first);
  final hasLower = RegExp(r'\p{Ll}', unicode: true).hasMatch(trimmed);
  final words = trimmed.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  return startsUpper && hasLower && (words.length >= 2 || trimmed.length >= 4);
}

bool _equationLike(String text) {
  final symbols = RegExp(r'[=<>±×÷∑∫√∞∂∇∈∉≤≥≈≠∝∧∨→↔^_]')
      .allMatches(text)
      .length;
  final letters = RegExp(r'\p{L}', unicode: true).allMatches(text).length;
  final mathGlyph = RegExp(r'[∑∫√∞∂∇≤≥≈≠∝]').hasMatch(text) && letters < 20;
  return mathGlyph || (symbols >= 2 && symbols > letters * .15);
}

bool _isContentsRow(String text) =>
    RegExp(r'^(?:table of )?contents$', caseSensitive: false).hasMatch(text) ||
    RegExp(
      r'\.{2,}\s*(?:\d+|[ivxlcdm]+)$',
      caseSensitive: false,
    ).hasMatch(text);

void _logAnalysis(
  int? page,
  PdfPageText result,
  PdfTypographyProfile? profile,
) {
  if (!kDebugMode) return;
  final rejectedSummary = result.rejectedHeadingReasons.entries
      .map((entry) => '${entry.key}:${entry.value}')
      .join(',');
  debugPrint(
    'PDF analysis page=${page == null ? 'unknown' : page + 1} '
    'pageType=${result.pageType.name} '
    'pageConf=${result.classificationConfidence.toStringAsFixed(2)} '
    'bodyHeight=${result.bodyTextHeight?.toStringAsFixed(2) ?? 'unavailable'} '
    'layout=${result.layoutType} '
    'candidateCount=${result.candidates.length} '
    'rejected=${rejectedSummary.isEmpty ? 'none' : rejectedSummary} '
    'paragraphs=${result.paragraphs.length} '
    'reflow=${result.reflowEligible} '
    'fallback=${result.fallbackReason ?? 'none'}',
  );
}

List<PdfChapter> linkedPdfChapters(
  List<Object?> runs,
  int current,
  int pageCount, {
  PdfPageType? sourcePageType,
  List<PdfPageClassification>? pageClassifications,
}) {
  final links = extractPdfInternalLinks(
    runs,
    current,
    pageCount,
    sourcePageType: sourcePageType,
    pageClassifications: pageClassifications,
  );
  return [
    for (final link in links)
      PdfChapter(
        link.label,
        link.destinationPage,
        level: link.level,
        position: link.position,
        order: link.order,
        source: PdfChapterDestinationSource.internalLink,
        confidence: 0.96,
      ),
  ];
}

/// Analyzes an entire book's page runs end-to-end:
/// 1. Classifies every page (with multi-page continuation).
/// 2. Preserves valid internal links (even from excluded contents pages).
/// 3. Detects visual headings only on eligible body/technical pages.
/// 4. Resolves chapter destinations with 4-tier priority & verification.
PdfChapterResolutionResult analyzePdfBookStructure(
  List<List<Object?>> pagesRuns, {
  PdfTypographyProfile? profile,
  List<PdfChapter> embeddedOutlines = const [],
}) {
  final pageCount = pagesRuns.length;
  final pagesRawLines = <List<PdfPageLine>>[];
  final gotoLinkCounts = <int>[];
  final hasGraphicsList = <bool>[];
  final layoutTypes = <String>[];
  final explicitHeadingCounts = <int>[];

  for (var page = 0; page < pageCount; page++) {
    final runs = pagesRuns[page];
    final rawLines = extractRawPdfLines(runs);
    pagesRawLines.add(rawLines);
    final linkCount = runs
        .whereType<Map<Object?, Object?>>()
        .where((item) => item.containsKey('destination'))
        .length;
    gotoLinkCounts.add(linkCount);
    final hasGraphics = runs.whereType<Map<Object?, Object?>>().any(
      (item) => item['hasGraphics'] == true,
    );
    hasGraphicsList.add(hasGraphics);

    final filtered = filterFolioPdfLines(rawLines);
    final expanded = _expandNewlines(filtered);
    final hasPageRefRows = groupPdfVisualRows(expanded).any(
      (row) =>
          row.hasDottedLeader ||
          row.hasRightAlignedPage ||
          row.trailingPageNumber != null ||
          row.trailingPageLabel != null,
    );
    final candidateLines = hasPageRefRows ? expanded : _sectionLines(filtered);
    layoutTypes.add(
      _detectLayout(candidateLines, hasGraphics: hasGraphics).type,
    );
    explicitHeadingCounts.add(
      candidateLines.where((l) => isExplicitPdfChapter(l.text.trim())).length,
    );
  }

  final classifications = classifyPdfPages(
    pagesRawLines,
    gotoLinkCounts: gotoLinkCounts,
    hasGraphicsList: hasGraphicsList,
    layoutTypes: layoutTypes,
    bodyHeight: profile?.bodyTextHeight,
    explicitHeadingCounts: explicitHeadingCounts,
  );

  final internalLinks = <PdfInternalLink>[];
  final visualHeadings = <PdfChapter>[];

  for (var page = 0; page < pageCount; page++) {
    final runs = pagesRuns[page];
    final classification = classifications[page];
    internalLinks.addAll(
      extractPdfInternalLinks(
        runs,
        page,
        pageCount,
        sourcePageType: classification.type,
        pageClassifications: classifications,
      ),
    );

    final analysis = analyzePdfPageLines(
      pagesRawLines[page],
      profile: profile,
      pageNumber: page,
      pageCount: pageCount,
      gotoLinkCount: gotoLinkCounts[page],
      hasGraphics: hasGraphicsList[page],
      classificationOverride: classification,
    );
    for (final candidate in analysis.candidates) {
      visualHeadings.add(
        PdfChapter(
          candidate.label,
          page,
          level: candidate.level,
          position: candidate.position,
          order: candidate.order,
          source: PdfChapterDestinationSource.visualHeading,
          confidence: candidate.confidence,
        ),
      );
    }
  }

  return resolvePdfChapters(
    pageCount: pageCount,
    pageClassifications: classifications,
    pagesRawLines: pagesRawLines,
    visualHeadings: visualHeadings,
    internalLinks: internalLinks,
    embeddedOutlines: embeddedOutlines,
  );
}

class PdfLayoutDecision {
  const PdfLayoutDecision(this.type, this.eligible, [this.reason]);

  final String type;
  final bool eligible;
  final String? reason;
}

PdfLayoutDecision _detectLayout(
  List<_Line> lines, {
  required bool hasGraphics,
}) {
  if (hasGraphics) {
    final figureOnly = lines.length <= 2;
    return PdfLayoutDecision(
      figureOnly ? 'figure' : 'mixed',
      false,
      'native-graphics',
    );
  }
  if (_equationLineFraction(lines) >= .25) {
    return const PdfLayoutDecision(
      'equation-heavy',
      false,
      'equation-layout-ambiguous',
    );
  }

  final positioned = lines
      .where(
        (line) =>
            line.x != null &&
            line.y != null &&
            line.height != null &&
            line.height! > 0,
      )
      .toList();
  if (positioned.length < 6) {
    final proseLines = positioned
        .where((line) => line.text.trim().length >= 45)
        .length;
    if (positioned.isNotEmpty && proseLines < 2) {
      return const PdfLayoutDecision(
        'unknown',
        false,
        'insufficient-prose-geometry',
      );
    }
    return const PdfLayoutDecision('single-column', true);
  }
  final width = positioned
      .map((line) => line.pageWidth ?? line.right ?? 0)
      .reduce((a, b) => a > b ? a : b);
  if (width <= 0) {
    return const PdfLayoutDecision('unknown', false, 'missing-geometry');
  }
  final anchors = <int, List<_Line>>{};
  for (final line in positioned) {
    final band = ((line.x! / width) * 12).round();
    anchors.putIfAbsent(band, () => []).add(line);
  }
  final repeatedAnchors =
      anchors.entries.where((entry) => entry.value.length >= 3).toList()
        ..sort((a, b) => a.key.compareTo(b.key));

  var pairedRows = 0;
  var prosePairs = 0;
  final left = positioned.where((line) => line.x! < width * .48).toList();
  final right = positioned.where((line) => line.x! >= width * .48).toList();
  for (final line in left) {
    final match = right
        .where(
          (candidate) =>
              (candidate.y! - line.y!).abs() <=
              math.max(line.height!, candidate.height!) * .65,
        )
        .firstOrNull;
    if (match != null) {
      pairedRows++;
      if (line.text.trim().length >= 24 && match.text.trim().length >= 24) {
        prosePairs++;
      }
    }
  }
  final shortCellFraction = positioned.isEmpty
      ? 0
      : positioned.where((line) => line.text.trim().length <= 36).length /
            positioned.length;
  if ((repeatedAnchors.length >= 3 &&
          pairedRows >= 3 &&
          shortCellFraction > .55) ||
      (pairedRows >= 4 && prosePairs < 2 && shortCellFraction > .7)) {
    return const PdfLayoutDecision('table', false, 'aligned-table-grid');
  }
  if (pairedRows >= 3 &&
      prosePairs >= 3 &&
      left.length >= 3 &&
      right.length >= 3) {
    return const PdfLayoutDecision('multi-column', true);
  }
  if (repeatedAnchors.length >= 4) {
    return const PdfLayoutDecision(
      'mixed',
      false,
      'irregular-text-positioning',
    );
  }
  return const PdfLayoutDecision('single-column', true);
}

List<_Line> _columnReadingOrder(List<_Line> lines) {
  final positioned = lines.where((line) => line.x != null).toList();
  if (positioned.isEmpty) return lines;
  final pageWidth = positioned
      .map((line) => line.pageWidth ?? line.right ?? 0)
      .reduce((a, b) => a > b ? a : b);
  if (pageWidth <= 0) return lines;
  final left = <_Line>[];
  final right = <_Line>[];
  final unpositioned = <_Line>[];
  for (final line in lines) {
    if (line.x == null) {
      unpositioned.add(line);
    } else if (line.x! < pageWidth * .5) {
      left.add(line);
    } else {
      right.add(line);
    }
  }
  int byY(_Line a, _Line b) => (a.y ?? 0).compareTo(b.y ?? 0);
  left.sort(byY);
  right.sort(byY);
  if (left.isEmpty || right.isEmpty) return lines;
  return [...left, ...right, ...unpositioned];
}

double _equationLineFraction(List<_Line> lines) {
  final textLines = lines
      .where((line) => line.text.trim().length >= 8)
      .toList();
  if (textLines.isEmpty) return 0;
  return textLines.where((line) => _equationLike(line.text)).length /
      textLines.length;
}

bool _isMarginLabel(_Line line) {
  final y = line.y;
  final height = line.pageHeight;
  final text = line.text.trim();
  return y != null &&
      height != null &&
      (y < height * .08 || y > height * .92) &&
      text.isNotEmpty &&
      text.length <= 70 &&
      !text.contains('\n') &&
      !isPdfHeading(text);
}

PdfPageText _withoutRepeatedMargins(
  PdfPageText page,
  List<PdfPageText?> neighbors,
) {
  final repeated = page.marginLabels.intersection({
    for (final neighbor in neighbors.nonNulls) ...neighbor.marginLabels,
  });
  if (repeated.isEmpty) return page;
  final paragraphs = page.paragraphs
      .where((paragraph) => !repeated.contains(paragraph))
      .toList();
  return paragraphs.isEmpty
      ? page
      : PdfPageText(
          paragraphs,
          headings: page.headings,
          subsections: page.subsections,
          marginLabels: page.marginLabels,
          candidates: page.candidates,
          layoutType: page.layoutType,
          reflowEligible: page.reflowEligible,
          fallbackReason: page.fallbackReason,
          bodyTextHeight: page.bodyTextHeight,
          pageType: page.pageType,
          classificationConfidence: page.classificationConfidence,
          rejectedHeadingReasons: page.rejectedHeadingReasons,
        );
}

double? _median(List<double> values) {
  if (values.isEmpty) return null;
  values.sort();
  return values[(values.length - 1) ~/ 2];
}

double? _typicalStep(_Line before, _Line after) {
  final y = before.y;
  final nextY = after.y;
  final height = before.height;
  final nextHeight = after.height;
  if (y == null ||
      nextY == null ||
      height == null ||
      nextHeight == null ||
      nextHeight < height * .8 ||
      nextHeight > height * 1.2) {
    return null;
  }
  final delta = nextY - y;
  return delta >= height * .8 && delta <= height * 3 ? delta : null;
}
