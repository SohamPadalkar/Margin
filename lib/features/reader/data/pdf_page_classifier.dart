import 'dart:math' as math;

/// Semantic page categories used before chapter and heading detection.
enum PdfPageType {
  cover,
  copyrightPublication,
  tableOfContents,
  alphabeticalIndex,
  bibliographyReferences,
  chapterOpening,
  regularContent,
  technicalContent,
  unknown,
}

/// Result of classifying a single physical PDF page.
class PdfPageClassification {
  const PdfPageClassification({
    required this.type,
    required this.confidence,
    this.signals = const [],
    this.printedPageNumber,
    this.printedPageLabel,
  });

  final PdfPageType type;
  final double confidence;
  final List<String> signals;
  final int? printedPageNumber;
  final String? printedPageLabel;
}

/// Normalized line geometry extracted from the native PDF text channel.
class PdfPageLine {
  const PdfPageLine(
    this.text,
    this.x,
    this.y,
    this.right,
    this.height,
    this.pageWidth,
    this.pageHeight, {
    this.page,
  });

  final String text;
  final double? x;
  final double? y;
  final double? right;
  final double? height;
  final double? pageWidth;
  final double? pageHeight;
  final int? page;

  factory PdfPageLine.read(Map<Object?, Object?> raw) => PdfPageLine(
    normalizePdfText(raw['text'] as String),
    (raw['x'] as num?)?.toDouble(),
    (raw['y'] as num?)?.toDouble(),
    (raw['right'] as num?)?.toDouble(),
    (raw['height'] as num?)?.toDouble(),
    (raw['pageWidth'] as num?)?.toDouble(),
    (raw['pageHeight'] as num?)?.toDouble(),
    page: (raw['page'] as num?)?.toInt(),
  );

  PdfPageLine withText(String value) => PdfPageLine(
    value,
    x,
    y,
    right,
    height,
    pageWidth,
    pageHeight,
    page: page,
  );
}

/// Horizontal row grouping lines that share the same visual baseline/band.
class PdfVisualRow {
  const PdfVisualRow({
    required this.lines,
    required this.text,
    required this.leftText,
    this.trailingPageNumber,
    this.trailingPageLabel,
    this.hasDottedLeader = false,
    this.hasRightAlignedPage = false,
    this.y,
    this.x,
    this.right,
    this.height,
    this.pageWidth,
    this.pageHeight,
  });

  final List<PdfPageLine> lines;
  final String text;
  final String leftText;
  final int? trailingPageNumber;
  final String? trailingPageLabel;
  final bool hasDottedLeader;
  final bool hasRightAlignedPage;
  final double? y;
  final double? x;
  final double? right;
  final double? height;
  final double? pageWidth;
  final double? pageHeight;
}

class PdfPagePageFeatures {
  const PdfPagePageFeatures({
    required this.totalLines,
    required this.proseLines,
    required this.sentenceProseLines,
    required this.shortEntryLines,
    required this.contentsTitle,
    required this.dottedLeaderRows,
    required this.rightAlignedPageRefRows,
    required this.trailingPageRefRows,
    required this.monotonicPageRefFraction,
    required this.repeatedChapterOrSectionLabels,
    required this.tocLinkCount,
    required this.indexTitle,
    required this.indexLetterHeaders,
    required this.commaPageRefRows,
    required this.indexSeeRefs,
    required this.alphabeticalOrderRatio,
    required this.bibTitle,
    required this.citationLines,
    required this.numberedBracketCitations,
    required this.copyrightKeywords,
    required this.explicitChapterHeadings,
    required this.numberedSectionCount,
    required this.captionCount,
    required this.hasGraphics,
    required this.layoutType,
    required this.maxLineHeight,
    required this.bodyHeight,
  });

  final int totalLines;
  final int proseLines;
  final int sentenceProseLines;
  final int shortEntryLines;
  final bool contentsTitle;
  final int dottedLeaderRows;
  final int rightAlignedPageRefRows;
  final int trailingPageRefRows;
  final double monotonicPageRefFraction;
  final int repeatedChapterOrSectionLabels;
  final int tocLinkCount;
  final bool indexTitle;
  final int indexLetterHeaders;
  final int commaPageRefRows;
  final int indexSeeRefs;
  final double alphabeticalOrderRatio;
  final bool bibTitle;
  final int citationLines;
  final int numberedBracketCitations;
  final int copyrightKeywords;
  final int explicitChapterHeadings;
  final int numberedSectionCount;
  final int captionCount;
  final bool hasGraphics;
  final String layoutType;
  final double? maxLineHeight;
  final double? bodyHeight;
}

final _lowercaseStart = RegExp(r'^\p{Ll}', unicode: true);
final _sentenceEnding = RegExp(r'[.!?…:;][”’)\]]*$');
final _hasLetter = RegExp(r'\p{L}', unicode: true);
final _folioPattern = RegExp(
  r'^(?:\d{1,4}|[ivxlcdm]{1,8})$',
  caseSensitive: false,
);
final _arabicFolio = RegExp(r'^\d{1,4}$');
final _lowerRomanFolio = RegExp(r'^[ivxlcdm]{1,8}$');
final _labeledFolio = RegExp(
  r'^page\s+(\d{1,4})(?:\s+of\s+\d{1,4})?$',
  caseSensitive: false,
);

final _contentsTitlePattern = RegExp(
  r'^(?:table of contents|brief contents|detailed contents|summary of contents|contents at a glance|contents|list of chapters|list of figures|list of tables|inhaltsverzeichnis|table des matières)(?:\s*(?:\(continued\)|cont\.?|:|\d{1,4}))?$',
  caseSensitive: false,
);
final _indexTitlePattern = RegExp(
  r'^(?:general |subject |author |name |topic )?index(?:\s*(?:\(continued\)|cont\.?|:))?$',
  caseSensitive: false,
);
final _bibTitlePattern = RegExp(
  r'^(?:bibliography|references|works cited|further reading|selected bibliography|notes and references|literature cited)(?:\s*(?:\(continued\)|cont\.?|:))?$',
  caseSensitive: false,
);
final _dottedLeaderRefPattern = RegExp(
  r'^(.+?)\s*(?:\.{2,}|(?:\.\s){2,}\.?)\s*(\d{1,4}|[ivxlcdm]{1,8})\s*$',
  caseSensitive: false,
);
final _trailingArabicRefPattern = RegExp(r'^(.+?)\s+(\d{1,4})\s*$');
final _trailingLowerRomanRefPattern = RegExp(
  r'^(.+?)\s{2,}([ivxlcdm]{1,7})\s*$',
);
final _nonPagePrefixTail = RegExp(
  r'\b(?:chapter|part|book|section|unit|module|appendix|fig(?:ure)?|table|step|version|edition|page|vol(?:ume)?|no|level|phase|in|since|from|circa)$',
  caseSensitive: false,
);
final _chapterOrSectionPrefix = RegExp(
  r'^(?:(?:chapter|part|book|section|unit|module|appendix)\s+(?:[ivxlcdm]+|\d{1,4}|one|two|three|four|five|six|seven|eight|nine|ten)\b|prologue\b|epilogue\b|interlude\b|introduction\b|preface\b|foreword\b|\d+(?:\.\d+)*\.?\s+\p{Lu})',
  caseSensitive: false,
  unicode: true,
);
final _explicitChapterPattern = RegExp(
  r'^(?:(?:chapter|part|book)\s+(?:[ivxlcdm]+|\d{1,4}|one|two|three|four|five|six|seven|eight|nine|ten)(?:\s*[:·–—.-]\s*\S.{0,95})?|prologue|epilogue|interlude|introduction|appendix(?:\s+[A-Z0-9]+)?(?:\s*[:·–—.-]\s*\S.{0,95})?)$',
  caseSensitive: false,
);
final _numberedSectionCheck = RegExp(
  r'^([1-9]\d*(?:\.\d+){1,4})\.?\s+["“(\[]?\p{Lu}[^.!?]{1,110}$',
  unicode: true,
);
final _captionPattern = RegExp(
  r'^(?:(?:fig(?:ure)?|table|tbl|chart|diagram|plate|listing|alg(?:orithm)?|box|exhibit|map|scheme)\s+(?:\d+(?:\.\d+)*|[ivxlcdm]+|[A-Z](?:\.\d+)?)\b|(?:source|note|adapted from)\s*:)',
  caseSensitive: false,
);
final _commaPageRefPattern = RegExp(
  r'^[^.!?]{2,85},\s*(?:\d{1,4}(?:\s*[–—-]\s*\d{1,4})?|[ivxlcdm]{1,6})(?:\s*,\s*(?:\d{1,4}(?:\s*[–—-]\s*\d{1,4})?|[ivxlcdm]{1,6}))*\s*$',
);
final _indexSeePattern = RegExp(r'\bsee(?:\s+also)?\b', caseSensitive: false);
final _singleUpperLetter = RegExp(r'^[A-Z]$');
final _bracketCitation = RegExp(r'^\[\d{1,4}\]\s+\p{L}', unicode: true);
final _citationSignals = [
  RegExp(r'\((?:19|20)\d{2}[a-z]?\)'),
  RegExp(r',\s*(?:19|20)\d{2}[a-z]?\.?$'),
  RegExp(r'\bpp?\.\s*\d+(?:\s*[–—-]\s*\d+)?', caseSensitive: false),
  RegExp(
    r'\b(?:doi:\s*|isbn\b|arxiv:|et al\.|vol\.\s*\d+|no\.\s*\d+|university press|proceedings of|journal of)',
    caseSensitive: false,
  ),
  RegExp(r"[A-Z][a-zA-Z'’-]+,\s+(?:[A-Z]\.\s*){1,3}"),
];
final _copyrightMarkers = [
  RegExp(r'©'),
  RegExp(r'\bcopyright\b', caseSensitive: false),
  RegExp(r'\ball rights reserved\b', caseSensitive: false),
  RegExp(r'\bisbn\b', caseSensitive: false),
  RegExp(r'\bissn\b', caseSensitive: false),
  RegExp(r'\blibrary of congress\b', caseSensitive: false),
  RegExp(r'\bcataloging-in-publication\b', caseSensitive: false),
  RegExp(r'\bprinted in\b', caseSensitive: false),
  RegExp(r'\bpublished by\b', caseSensitive: false),
  RegExp(r'\bfirst (?:edition|published|printing)\b', caseSensitive: false),
  RegExp(r'\bno part of this (?:publication|book)\b', caseSensitive: false),
  RegExp(r'\bpermission in writing\b', caseSensitive: false),
  RegExp(r'\bcover design\b', caseSensitive: false),
];

/// Normalizes common ligatures, PUA bullets, soft hyphens, and line breaks.
String normalizePdfText(String text) {
  const replacements = {
    '\uF02A': '*',
    '\uF0B7': '•',
    '\uFB00': 'ff',
    '\uFB01': 'fi',
    '\uFB02': 'fl',
    '\uFB03': 'ffi',
    '\uFB04': 'ffl',
    '\u00AD': '',
    '\u00A0': ' ',
  };
  return text
      .replaceAllMapped(
        RegExp(r'[\uF02A\uF0B7\uFB00-\uFB04\u00AD\u00A0]'),
        (match) => replacements[match[0]]!,
      )
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n');
}

/// Parses channel line maps and merges horizontal same-line runs and drop caps.
List<PdfPageLine> extractRawPdfLines(List<Object?> values) {
  final merged = <PdfPageLine>[];
  for (final value in values.whereType<Map<Object?, Object?>>()) {
    if (value['text'] is! String || value.containsKey('destination')) continue;
    final line = PdfPageLine.read(value);
    final previous = merged.lastOrNull;
    final y = line.y;
    final x = line.x;
    final height = line.height;
    final right = previous?.right;
    final isDropCap =
        previous != null &&
        height != null &&
        (previous.height ?? 0) > height * 1.5 &&
        RegExp(r'^\p{Lu}$', unicode: true).hasMatch(previous.text.trim()) &&
        _lowercaseStart.hasMatch(line.text.trimLeft());
    if (previous != null &&
        previous.y != null &&
        y != null &&
        x != null &&
        height != null &&
        right != null &&
        line.text.isNotEmpty &&
        previous.text.isNotEmpty &&
        (previous.y! - y).abs() <=
            (isDropCap ? previous.height! : height * 0.35) &&
        (x - right) >= -2 &&
        (x - right) <= height * 1.25) {
      final space =
          (x - right) > height * 0.12 ||
              previous.text.endsWith(' ') ||
              line.text.startsWith(' ')
          ? (isDropCap ? '' : ' ')
          : '';
      merged[merged.length - 1] = PdfPageLine(
        [previous.text.trimRight(), line.text.trimLeft()].join(space),
        previous.x,
        previous.y,
        line.right,
        isDropCap ? height : math.max(height, previous.height ?? height),
        line.pageWidth,
        line.pageHeight,
        page: line.page ?? previous.page,
      );
    } else {
      merged.add(line);
    }
  }
  return merged;
}

/// Removes top/bottom margin folios while preserving centered top chapter digits.
List<PdfPageLine> filterFolioPdfLines(List<PdfPageLine> rawLines) {
  return rawLines.where((line) {
    final height = line.pageHeight;
    final y = line.y;
    return height == null ||
        y == null ||
        (y > height * .065 && y < height * .92) ||
        !_folioPattern.hasMatch(line.text.trim()) ||
        (y < height * .065 &&
            line.x != null &&
            line.pageWidth != null &&
            (line.x! / line.pageWidth! - .5).abs() < .12);
  }).toList();
}

/// Extracts the printed folio (Arabic integer or Roman label) from page margins.
(int?, String?) extractPrintedFolio(List<PdfPageLine> rawLines) {
  for (final line in rawLines) {
    final height = line.pageHeight;
    final y = line.y;
    if (height == null || y == null) continue;
    if (y >= height * .075 && y <= height * .90) continue;
    final text = line.text.trim();
    if (_arabicFolio.hasMatch(text)) {
      final value = int.tryParse(text);
      if (value != null && value >= 1 && value <= 9999) {
        return (value, text);
      }
    }
    final labeled = _labeledFolio.firstMatch(text);
    if (labeled != null) {
      final value = int.tryParse(labeled[1]!);
      if (value != null && value >= 1 && value <= 9999) {
        return (value, labeled[1]!);
      }
    }
    if (_lowerRomanFolio.hasMatch(text)) {
      return (null, text.toLowerCase());
    }
  }
  return (null, null);
}

/// Groups horizontally separated segments sharing a visual row and detects right-aligned page refs.
List<PdfVisualRow> groupPdfVisualRows(List<PdfPageLine> lines) {
  final rows = <List<PdfPageLine>>[];
  for (final line in lines) {
    final text = line.text.trim();
    if (text.isEmpty) continue;
    if (line.y == null || rows.isEmpty || rows.last.first.y == null) {
      rows.add([line]);
      continue;
    }
    final prev = rows.last.first;
    final tol = math.max(line.height ?? 10, prev.height ?? 10) * 0.65;
    if ((line.y! - prev.y!).abs() <= tol) {
      rows.last.add(line);
    } else {
      rows.add([line]);
    }
  }

  final result = <PdfVisualRow>[];
  for (final group in rows) {
    if (group.length == 1) {
      final line = group.single;
      final text = line.text.trim();
      final parsed = _parseSingleLinePageRef(text);
      result.add(
        PdfVisualRow(
          lines: group,
          text: text,
          leftText: parsed.$1,
          trailingPageNumber: parsed.$2,
          trailingPageLabel: parsed.$3,
          hasDottedLeader: parsed.$4,
          hasRightAlignedPage: false,
          y: line.y,
          x: line.x,
          right: line.right,
          height: line.height,
          pageWidth: line.pageWidth,
          pageHeight: line.pageHeight,
        ),
      );
      continue;
    }

    final sorted = [...group]..sort((a, b) => (a.x ?? 0).compareTo(b.x ?? 0));
    final last = sorted.last;
    final prev = sorted[sorted.length - 2];
    final lastText = last.text.trim();
    final leftText = sorted
        .take(sorted.length - 1)
        .map((segment) => segment.text.trim())
        .where((segment) => segment.isNotEmpty)
        .join(' ');
    final height = last.height ?? prev.height ?? 10;
    final pageWidth = last.pageWidth ?? prev.pageWidth;
    final wideGap =
        last.x != null &&
        prev.right != null &&
        last.x! - prev.right! > height * 1.4;
    final nearRightMargin =
        last.x != null && pageWidth != null && last.x! >= pageWidth * 0.68;
    final isPageToken =
        _arabicFolio.hasMatch(lastText) || _lowerRomanFolio.hasMatch(lastText);
    final validLeft =
        leftText.isNotEmpty &&
        _hasLetter.hasMatch(leftText) &&
        !_sentenceEnding.hasMatch(leftText) &&
        !_commaPageRefPattern.hasMatch(leftText);

    if (isPageToken && (wideGap || nearRightMargin) && validLeft) {
      final cleanedLeft = leftText.replaceFirst(RegExp(r'[\s.·]+$'), '').trim();
      final arabic = int.tryParse(lastText);
      result.add(
        PdfVisualRow(
          lines: sorted,
          text: '$cleanedLeft $lastText'.trim(),
          leftText: cleanedLeft,
          trailingPageNumber: arabic,
          trailingPageLabel: lastText.toLowerCase(),
          hasDottedLeader: RegExp(r'\.{2,}|(?:\.\s){2,}').hasMatch(leftText),
          hasRightAlignedPage: true,
          y: sorted.first.y,
          x: sorted.first.x,
          right: last.right,
          height: sorted.first.height,
          pageWidth: pageWidth,
          pageHeight: sorted.first.pageHeight,
        ),
      );
    } else {
      for (final segment in sorted) {
        final text = segment.text.trim();
        final parsed = _parseSingleLinePageRef(text);
        result.add(
          PdfVisualRow(
            lines: [segment],
            text: text,
            leftText: parsed.$1,
            trailingPageNumber: parsed.$2,
            trailingPageLabel: parsed.$3,
            hasDottedLeader: parsed.$4,
            hasRightAlignedPage: false,
            y: segment.y,
            x: segment.x,
            right: segment.right,
            height: segment.height,
            pageWidth: segment.pageWidth,
            pageHeight: segment.pageHeight,
          ),
        );
      }
    }
  }
  return result;
}

(String, int?, String?, bool) _parseSingleLinePageRef(String text) {
  final dotted = _dottedLeaderRefPattern.firstMatch(text);
  if (dotted != null) {
    final left = dotted[1]!.trim();
    final ref = dotted[2]!.trim();
    if (_hasLetter.hasMatch(left) && !_sentenceEnding.hasMatch(left)) {
      return (left, int.tryParse(ref), ref.toLowerCase(), true);
    }
  }
  final roman = _trailingLowerRomanRefPattern.firstMatch(text);
  if (roman != null) {
    final left = roman[1]!.trim();
    final ref = roman[2]!.trim();
    if (_hasLetter.hasMatch(left) &&
        !_sentenceEnding.hasMatch(left) &&
        !left.endsWith(',') &&
        !_nonPagePrefixTail.hasMatch(left)) {
      return (left, null, ref, false);
    }
  }
  final arabic = _trailingArabicRefPattern.firstMatch(text);
  if (arabic != null) {
    final left = arabic[1]!.trim();
    final ref = arabic[2]!.trim();
    final number = int.tryParse(ref);
    final likelyYear =
        number != null &&
        number >= 1800 &&
        number <= 2099 &&
        RegExp(
          r'(?:©|copyright|\bin|\bsince|\bfrom|\bcirca)$',
          caseSensitive: false,
        ).hasMatch(left);
    if (number != null &&
        number >= 1 &&
        number <= 2500 &&
        !likelyYear &&
        _hasLetter.hasMatch(left) &&
        !_sentenceEnding.hasMatch(left) &&
        !left.endsWith(',') &&
        !_nonPagePrefixTail.hasMatch(left)) {
      return (left, number, ref, false);
    }
  }
  return (text, null, null, false);
}

/// Checks whether a line is a figure, table, listing, or diagram caption.
bool isPdfCaption(String text) => _captionPattern.hasMatch(text.trim());

/// Checks whether a line is a numbered technical section such as `4.2 Cache organization`.
bool isPdfNumberedSection(String text) {
  final trimmed = text.trim();
  if (_captionPattern.hasMatch(trimmed)) return false;
  if (_dottedLeaderRefPattern.hasMatch(trimmed)) return false;
  return _numberedSectionCheck.hasMatch(trimmed);
}

/// Checks whether a line matches an explicit chapter/part/appendix opening title.
bool isExplicitPdfChapter(String text) =>
    _explicitChapterPattern.hasMatch(text.trim());

/// Checks whether a line resembles a bibliographic citation entry.
bool isPdfReferenceEntry(String text) {
  final trimmed = text.trim();
  if (_bracketCitation.hasMatch(trimmed)) return true;
  var hits = 0;
  for (final pattern in _citationSignals) {
    if (pattern.hasMatch(trimmed)) hits++;
  }
  return hits >= 2 ||
      (hits >= 1 &&
          (trimmed.contains('et al.') ||
              RegExp(
                r'\b(?:doi:|isbn\b|arxiv:)',
                caseSensitive: false,
              ).hasMatch(trimmed)));
}

/// Classifies a single physical PDF page using multi-signal structural and lexical evidence.
PdfPageClassification classifyPdfPage(
  List<PdfPageLine> rawLines, {
  int? pageNumber,
  int? pageCount,
  int gotoLinkCount = 0,
  bool hasGraphics = false,
  String layoutType = 'single-column',
  double? bodyHeight,
  int explicitHeadingCount = 0,
  int highConfidenceLevel1Count = 0,
}) {
  final (printedNumber, printedLabel) = extractPrintedFolio(rawLines);
  final readingLines = filterFolioPdfLines(rawLines);
  final expandedLines = [
    for (final line in readingLines)
      for (final part in line.text.split('\n'))
        if (part.trim().isNotEmpty) line.withText(part.trim()),
  ];

  if (expandedLines.isEmpty) {
    if (hasGraphics && (pageNumber == 0 || pageNumber == 1)) {
      return PdfPageClassification(
        type: PdfPageType.cover,
        confidence: 0.65,
        signals: const ['graphic-front-page'],
        printedPageNumber: printedNumber,
        printedPageLabel: printedLabel,
      );
    }
    return PdfPageClassification(
      type: PdfPageType.unknown,
      confidence: 0.75,
      signals: [hasGraphics ? 'graphics-no-text' : 'no-text'],
      printedPageNumber: printedNumber,
      printedPageLabel: printedLabel,
    );
  }

  final rows = groupPdfVisualRows(expandedLines);
  final features = _extractFeatures(
    expandedLines,
    rows,
    gotoLinkCount: gotoLinkCount,
    hasGraphics: hasGraphics,
    layoutType: layoutType,
    bodyHeight: bodyHeight,
    explicitHeadingCount: explicitHeadingCount,
  );

  final scores = _scoreSpecialPageTypes(
    features,
    pageNumber: pageNumber,
    pageCount: pageCount,
  );

  // Pick the strongest front/back-matter page type if it clears threshold.
  final specialOrder = [
    PdfPageType.tableOfContents,
    PdfPageType.alphabeticalIndex,
    PdfPageType.bibliographyReferences,
    PdfPageType.copyrightPublication,
    PdfPageType.cover,
  ];
  PdfPageType? bestSpecial;
  var bestScore = 0.0;
  for (final type in specialOrder) {
    final score = scores[type]?.$1 ?? 0.0;
    if (score > bestScore) {
      bestScore = score;
      bestSpecial = type;
    }
  }
  if (bestSpecial != null && bestScore >= 0.55) {
    return PdfPageClassification(
      type: bestSpecial,
      confidence: bestScore.clamp(0.0, 1.0).toDouble(),
      signals: scores[bestSpecial]!.$2,
      printedPageNumber: printedNumber,
      printedPageLabel: printedLabel,
    );
  }

  // Body / technical / chapter opening classification.
  if (features.explicitChapterHeadings > 0 || highConfidenceLevel1Count > 0) {
    final signals = <String>[
      if (features.explicitChapterHeadings > 0) 'explicit-chapter-heading',
      if (highConfidenceLevel1Count > 0) 'level1-visual-heading',
      if (features.proseLines > 0) 'body-prose',
    ];
    final conf = features.explicitChapterHeadings > 0 ? 0.90 : 0.78;
    return PdfPageClassification(
      type: PdfPageType.chapterOpening,
      confidence: conf,
      signals: signals,
      printedPageNumber: printedNumber,
      printedPageLabel: printedLabel,
    );
  }

  final isTechnicalLayout =
      layoutType == 'table' ||
      layoutType == 'equation-heavy' ||
      layoutType == 'figure' ||
      layoutType == 'mixed';
  if (isTechnicalLayout ||
      features.numberedSectionCount > 0 ||
      features.captionCount > 0) {
    final signals = <String>[
      if (isTechnicalLayout) 'layout-$layoutType',
      if (features.numberedSectionCount > 0) 'numbered-sections',
      if (features.captionCount > 0) 'technical-captions',
    ];
    final conf = isTechnicalLayout ? 0.85 : 0.76;
    return PdfPageClassification(
      type: PdfPageType.technicalContent,
      confidence: conf,
      signals: signals,
      printedPageNumber: printedNumber,
      printedPageLabel: printedLabel,
    );
  }

  if (layoutType == 'unknown' &&
      features.totalLines < 2 &&
      features.proseLines == 0) {
    return PdfPageClassification(
      type: PdfPageType.unknown,
      confidence: 0.60,
      signals: const ['insufficient-geometry'],
      printedPageNumber: printedNumber,
      printedPageLabel: printedLabel,
    );
  }

  if (features.proseLines > 0 ||
      features.sentenceProseLines > 0 ||
      features.totalLines >= 2) {
    return PdfPageClassification(
      type: PdfPageType.regularContent,
      confidence: features.proseLines >= 2 ? 0.85 : 0.68,
      signals: [
        if (layoutType == 'multi-column') 'multi-column-prose',
        if (features.proseLines > 0) 'continuous-prose',
      ],
      printedPageNumber: printedNumber,
      printedPageLabel: printedLabel,
    );
  }

  return PdfPageClassification(
    type: PdfPageType.unknown,
    confidence: 0.50,
    signals: const ['ambiguous-page'],
    printedPageNumber: printedNumber,
    printedPageLabel: printedLabel,
  );
}

/// Refines per-page classifications with multi-page continuation context for
/// contents, alphabetical index, and bibliography sections.
List<PdfPageClassification> classifyPdfPages(
  List<List<PdfPageLine>> pagesRawLines, {
  required List<int> gotoLinkCounts,
  required List<bool> hasGraphicsList,
  required List<String> layoutTypes,
  double? bodyHeight,
  List<int>? explicitHeadingCounts,
  List<int>? highConfidenceLevel1Counts,
}) {
  final pageCount = pagesRawLines.length;
  final featureList = <PdfPagePageFeatures>[];
  final initial = <PdfPageClassification>[];

  for (var i = 0; i < pageCount; i++) {
    final raw = pagesRawLines[i];
    final reading = filterFolioPdfLines(raw);
    final expanded = [
      for (final line in reading)
        for (final part in line.text.split('\n'))
          if (part.trim().isNotEmpty) line.withText(part.trim()),
    ];
    final rows = groupPdfVisualRows(expanded);
    final features = _extractFeatures(
      expanded,
      rows,
      gotoLinkCount: gotoLinkCounts[i],
      hasGraphics: hasGraphicsList[i],
      layoutType: layoutTypes[i],
      bodyHeight: bodyHeight,
      explicitHeadingCount: explicitHeadingCounts?[i] ?? 0,
    );
    featureList.add(features);
    initial.add(
      classifyPdfPage(
        raw,
        pageNumber: i,
        pageCount: pageCount,
        gotoLinkCount: gotoLinkCounts[i],
        hasGraphics: hasGraphicsList[i],
        layoutType: layoutTypes[i],
        bodyHeight: bodyHeight,
        explicitHeadingCount: explicitHeadingCounts?[i] ?? 0,
        highConfidenceLevel1Count: highConfidenceLevel1Counts?[i] ?? 0,
      ),
    );
  }

  final refined = [...initial];
  for (var i = 1; i < pageCount; i++) {
    final prev = refined[i - 1];
    final curr = refined[i];
    final f = featureList[i];

    // Continuation across multiple contents pages.
    if (prev.type == PdfPageType.tableOfContents &&
        curr.type != PdfPageType.tableOfContents &&
        curr.type != PdfPageType.alphabeticalIndex &&
        curr.type != PdfPageType.copyrightPublication) {
      final hasTocContinuationSignals =
          f.trailingPageRefRows >= 2 ||
          f.rightAlignedPageRefRows >= 2 ||
          f.dottedLeaderRows >= 1 ||
          f.tocLinkCount >= 2 ||
          (f.repeatedChapterOrSectionLabels >= 2 && f.shortEntryLines >= 3);
      final lowProse =
          f.sentenceProseLines <= 1 &&
          (f.totalLines == 0 || f.proseLines / f.totalLines < 0.25);
      if (hasTocContinuationSignals && lowProse) {
        refined[i] = PdfPageClassification(
          type: PdfPageType.tableOfContents,
          confidence: math.max(curr.confidence, 0.75),
          signals: const ['toc-continuation'],
          printedPageNumber: curr.printedPageNumber,
          printedPageLabel: curr.printedPageLabel,
        );
        continue;
      }
    }

    // Continuation across multiple alphabetical index pages.
    if (prev.type == PdfPageType.alphabeticalIndex &&
        curr.type != PdfPageType.alphabeticalIndex &&
        f.sentenceProseLines == 0 &&
        f.numberedSectionCount == 0 &&
        (f.commaPageRefRows >= 2 ||
            f.indexLetterHeaders >= 1 ||
            (f.shortEntryLines >= 6 && f.alphabeticalOrderRatio >= 0.70))) {
      refined[i] = PdfPageClassification(
        type: PdfPageType.alphabeticalIndex,
        confidence: math.max(curr.confidence, 0.75),
        signals: const ['index-continuation'],
        printedPageNumber: curr.printedPageNumber,
        printedPageLabel: curr.printedPageLabel,
      );
      continue;
    }

    // Continuation across multiple bibliography pages.
    if (prev.type == PdfPageType.bibliographyReferences &&
        curr.type != PdfPageType.bibliographyReferences &&
        curr.type != PdfPageType.alphabeticalIndex &&
        f.citationLines >= 2 &&
        f.sentenceProseLines <= 2) {
      refined[i] = PdfPageClassification(
        type: PdfPageType.bibliographyReferences,
        confidence: math.max(curr.confidence, 0.72),
        signals: const ['bib-continuation'],
        printedPageNumber: curr.printedPageNumber,
        printedPageLabel: curr.printedPageLabel,
      );
    }
  }

  return refined;
}

PdfPagePageFeatures _extractFeatures(
  List<PdfPageLine> lines,
  List<PdfVisualRow> rows, {
  required int gotoLinkCount,
  required bool hasGraphics,
  required String layoutType,
  required double? bodyHeight,
  required int explicitHeadingCount,
}) {
  var proseLines = 0;
  var sentenceProseLines = 0;
  var shortEntryLines = 0;
  var contentsTitle = false;
  var dottedLeaderRows = 0;
  var rightAlignedPageRefRows = 0;
  var trailingPageRefRows = 0;
  var repeatedLabels = 0;
  var indexTitle = false;
  var indexLetterHeaders = 0;
  var commaPageRefRows = 0;
  var indexSeeRefs = 0;
  var bibTitle = false;
  var citationLines = 0;
  var numberedBracketCitations = 0;
  var explicitChapterHeadings = explicitHeadingCount;
  var numberedSectionCount = 0;
  var captionCount = 0;
  double? maxLineHeight;

  final arabicPageRefs = <int>[];
  final indexEntryFirstChars = <int>[];
  final seenCopyright = <int>{};
  final seenLetters = <String>{};

  for (var i = 0; i < lines.length; i++) {
    final text = lines[i].text.trim();
    final h = lines[i].height;
    if (h != null && (maxLineHeight == null || h > maxLineHeight)) {
      maxLineHeight = h;
    }
    if (i < 5 && _contentsTitlePattern.hasMatch(text)) contentsTitle = true;
    if (i < 4 && _indexTitlePattern.hasMatch(text)) indexTitle = true;
    if (i < 4 && _bibTitlePattern.hasMatch(text)) bibTitle = true;

    if (_singleUpperLetter.hasMatch(text) && seenLetters.add(text)) {
      indexLetterHeaders++;
    }
    if (_captionPattern.hasMatch(text)) captionCount++;
    if (isPdfNumberedSection(text)) numberedSectionCount++;
    if (_explicitChapterPattern.hasMatch(text)) explicitChapterHeadings++;
    if (_bracketCitation.hasMatch(text)) numberedBracketCitations++;
    if (isPdfReferenceEntry(text)) citationLines++;
    for (var m = 0; m < _copyrightMarkers.length; m++) {
      if (_copyrightMarkers[m].hasMatch(text)) seenCopyright.add(m);
    }
  }

  for (final row in rows) {
    final text = row.text.trim();
    if (row.hasDottedLeader) dottedLeaderRows++;
    if (row.hasRightAlignedPage) rightAlignedPageRefRows++;
    if (row.trailingPageNumber != null || row.trailingPageLabel != null) {
      trailingPageRefRows++;
      if (row.trailingPageNumber != null) {
        arabicPageRefs.add(row.trailingPageNumber!);
      }
    }
    if (_chapterOrSectionPrefix.hasMatch(row.leftText) &&
        !_captionPattern.hasMatch(row.leftText)) {
      repeatedLabels++;
    }
    final isCommaIndex = _commaPageRefPattern.hasMatch(text);
    if (isCommaIndex) commaPageRefRows++;
    if (_indexSeePattern.hasMatch(text) && text.length <= 75) {
      indexSeeRefs++;
    }
    if (isCommaIndex ||
        (_indexSeePattern.hasMatch(text) && text.length <= 75)) {
      final match = RegExp(r'[A-Za-z]').firstMatch(text);
      if (match != null) {
        indexEntryFirstChars.add(match[0]!.toLowerCase().codeUnitAt(0));
      }
    }

    final isRefOrToc =
        row.hasDottedLeader ||
        row.hasRightAlignedPage ||
        row.trailingPageNumber != null ||
        row.trailingPageLabel != null ||
        isCommaIndex;
    if (!isRefOrToc &&
        text.length >= 45 &&
        !isPdfNumberedSection(text) &&
        !_explicitChapterPattern.hasMatch(text)) {
      proseLines++;
      if (_sentenceEnding.hasMatch(text) && text.length >= 55) {
        sentenceProseLines++;
      }
    } else if (text.length >= 3 &&
        text.length <= 65 &&
        !_sentenceEnding.hasMatch(text)) {
      shortEntryLines++;
    }
  }

  var monotonicPairs = 0;
  if (arabicPageRefs.length >= 2) {
    for (var i = 1; i < arabicPageRefs.length; i++) {
      final prev = arabicPageRefs[i - 1];
      final curr = arabicPageRefs[i];
      if (curr >= prev && curr - prev <= 500) monotonicPairs++;
    }
  }
  final monotonicFraction = arabicPageRefs.length < 2
      ? 0.0
      : monotonicPairs / (arabicPageRefs.length - 1);

  var alphaOrdered = 0;
  if (indexEntryFirstChars.length >= 4) {
    for (var i = 1; i < indexEntryFirstChars.length; i++) {
      if (indexEntryFirstChars[i] >= indexEntryFirstChars[i - 1]) {
        alphaOrdered++;
      }
    }
  }
  final alphaOrderRatio = indexEntryFirstChars.length < 4
      ? 0.0
      : alphaOrdered / (indexEntryFirstChars.length - 1);

  return PdfPagePageFeatures(
    totalLines: rows.length,
    proseLines: proseLines,
    sentenceProseLines: sentenceProseLines,
    shortEntryLines: shortEntryLines,
    contentsTitle: contentsTitle,
    dottedLeaderRows: dottedLeaderRows,
    rightAlignedPageRefRows: rightAlignedPageRefRows,
    trailingPageRefRows: trailingPageRefRows,
    monotonicPageRefFraction: monotonicFraction,
    repeatedChapterOrSectionLabels: repeatedLabels,
    tocLinkCount: gotoLinkCount,
    indexTitle: indexTitle,
    indexLetterHeaders: indexLetterHeaders,
    commaPageRefRows: commaPageRefRows,
    indexSeeRefs: indexSeeRefs,
    alphabeticalOrderRatio: alphaOrderRatio,
    bibTitle: bibTitle,
    citationLines: citationLines,
    numberedBracketCitations: numberedBracketCitations,
    copyrightKeywords: seenCopyright.length,
    explicitChapterHeadings: explicitChapterHeadings,
    numberedSectionCount: numberedSectionCount,
    captionCount: captionCount,
    hasGraphics: hasGraphics,
    layoutType: layoutType,
    maxLineHeight: maxLineHeight,
    bodyHeight: bodyHeight,
  );
}

Map<PdfPageType, (double, List<String>)> _scoreSpecialPageTypes(
  PdfPagePageFeatures f, {
  int? pageNumber,
  int? pageCount,
}) {
  final limitedProse =
      f.proseLines == 0 ||
      (f.totalLines > 0 && f.proseLines / f.totalLines < 0.22);

  // 1. Table of Contents score.
  var tocScore = 0.0;
  final tocSignals = <String>[];
  if (f.contentsTitle) {
    tocScore += 0.45;
    tocSignals.add('contents-title');
  }
  if (f.dottedLeaderRows >= 2) {
    tocScore += 0.45;
    tocSignals.add('dotted-leaders');
  } else if (f.dottedLeaderRows == 1) {
    tocScore += 0.25;
    tocSignals.add('dotted-leader');
  }
  if (f.rightAlignedPageRefRows >= 2) {
    tocScore += 0.42;
    tocSignals.add('right-aligned-page-refs');
  } else if (f.rightAlignedPageRefRows == 1) {
    tocScore += 0.20;
    tocSignals.add('right-aligned-page-ref');
  }
  if (f.trailingPageRefRows >= 3) {
    tocScore += 0.35;
    tocSignals.add('trailing-page-refs');
    if (f.monotonicPageRefFraction >= 0.70) {
      tocScore += 0.12;
      tocSignals.add('monotonic-page-refs');
    }
  } else if (f.trailingPageRefRows == 2 && f.contentsTitle) {
    tocScore += 0.20;
    tocSignals.add('trailing-page-refs');
  }
  if (f.tocLinkCount >= 3) {
    tocScore += 0.40;
    tocSignals.add('internal-nav-links');
  } else if (f.tocLinkCount >= 1) {
    tocScore += 0.16;
    tocSignals.add('internal-nav-link');
  }
  if (f.repeatedChapterOrSectionLabels >= 3) {
    tocScore += 0.25;
    tocSignals.add('repeated-chapter-labels');
  } else if (f.repeatedChapterOrSectionLabels >= 1 && f.contentsTitle) {
    tocScore += 0.15;
    tocSignals.add('chapter-labels');
  }
  if (limitedProse) {
    tocScore += 0.18;
    tocSignals.add('limited-prose');
  }
  if (f.totalLines >= 4 && f.shortEntryLines / f.totalLines >= 0.70) {
    tocScore += 0.12;
    tocSignals.add('dense-short-entries');
  }
  if (f.sentenceProseLines >= 3 &&
      f.dottedLeaderRows == 0 &&
      f.rightAlignedPageRefRows == 0 &&
      !f.contentsTitle) {
    tocScore -= 0.35;
  }
  if (f.commaPageRefRows > f.dottedLeaderRows + f.rightAlignedPageRefRows &&
      f.commaPageRefRows >= 3 &&
      !f.contentsTitle) {
    tocScore -= 0.35;
  }

  // 2. Alphabetical Index score.
  var indexScore = 0.0;
  final indexSignals = <String>[];
  if (f.indexTitle) {
    indexScore += 0.42;
    indexSignals.add('index-title');
  }
  if (f.commaPageRefRows >= 5) {
    indexScore += 0.50;
    indexSignals.add('comma-page-refs');
  } else if (f.commaPageRefRows >= 3) {
    indexScore += 0.40;
    indexSignals.add('comma-page-refs');
  } else if (f.commaPageRefRows >= 1 && f.indexTitle) {
    indexScore += 0.25;
    indexSignals.add('comma-page-refs');
  }
  if (f.indexLetterHeaders >= 2) {
    indexScore += 0.25;
    indexSignals.add('alphabetical-groupings');
  } else if (f.indexLetterHeaders == 1 && f.commaPageRefRows >= 2) {
    indexScore += 0.15;
    indexSignals.add('alphabetical-grouping');
  }
  if (f.indexSeeRefs >= 2) {
    indexScore += 0.18;
    indexSignals.add('index-cross-refs');
  }
  if (f.alphabeticalOrderRatio >= 0.70) {
    indexScore += 0.12;
    indexSignals.add('alphabetical-order');
  }
  if (f.sentenceProseLines <= 1 &&
      (f.totalLines == 0 || f.proseLines / f.totalLines < 0.18)) {
    indexScore += 0.15;
    indexSignals.add('limited-prose');
  }
  if (f.numberedSectionCount >= 2 && f.commaPageRefRows == 0 && !f.indexTitle) {
    indexScore -= 0.50;
  }
  if (f.sentenceProseLines >= 3) {
    indexScore -= 0.35;
  }

  // 3. Bibliography / References score.
  var bibScore = 0.0;
  final bibSignals = <String>[];
  if (f.bibTitle) {
    bibScore += 0.45;
    bibSignals.add('bibliography-title');
  }
  if (f.citationLines >= 3) {
    bibScore += 0.45;
    bibSignals.add('citation-entries');
  } else if (f.citationLines >= 2) {
    bibScore += 0.25;
    bibSignals.add('citation-entries');
  }
  if (f.numberedBracketCitations >= 3) {
    bibScore += 0.30;
    bibSignals.add('bracket-citations');
  }
  if (f.sentenceProseLines >= 4 && f.citationLines < 3 && !f.bibTitle) {
    bibScore -= 0.30;
  }

  // 4. Copyright & publication score.
  var copyrightScore = 0.0;
  final copyrightSignals = <String>[];
  if (f.copyrightKeywords >= 3) {
    copyrightScore += 0.65;
    copyrightSignals.add('publication-markers');
  } else if (f.copyrightKeywords == 2) {
    copyrightScore += 0.45;
    copyrightSignals.add('publication-markers');
  } else if (f.copyrightKeywords == 1) {
    copyrightScore += 0.28;
    copyrightSignals.add('publication-marker');
  }
  if (f.sentenceProseLines <= 1 && f.totalLines <= 30) {
    copyrightScore += 0.15;
    copyrightSignals.add('front-matter-layout');
  }
  if ((pageNumber != null && pageNumber <= 6) ||
      (pageNumber != null &&
          pageCount != null &&
          pageNumber >= pageCount - 2)) {
    copyrightScore += 0.10;
  }
  if (f.explicitChapterHeadings > 0 || f.sentenceProseLines >= 4) {
    copyrightScore -= 0.45;
  }

  // 5. Cover page score.
  var coverScore = 0.0;
  final coverSignals = <String>[];
  if (pageNumber == 0 || pageNumber == 1) {
    coverScore += 0.26;
    coverSignals.add('front-page-index');
  }
  if (f.totalLines <= 7 && f.sentenceProseLines == 0 && f.proseLines == 0) {
    coverScore += 0.24;
    coverSignals.add('short-title-layout');
  }
  if (f.maxLineHeight != null &&
      ((f.bodyHeight != null && f.maxLineHeight! >= f.bodyHeight! * 1.35) ||
          f.maxLineHeight! >= 18)) {
    coverScore += 0.22;
    coverSignals.add('display-typography');
  }
  if (f.hasGraphics && f.totalLines <= 6) {
    coverScore += 0.28;
    coverSignals.add('cover-graphics');
  }
  if (f.explicitChapterHeadings > 0 ||
      f.numberedSectionCount > 0 ||
      f.contentsTitle ||
      f.indexTitle ||
      f.bibTitle ||
      f.copyrightKeywords >= 2 ||
      f.proseLines > 0) {
    coverScore -= 0.65;
  }

  return {
    PdfPageType.tableOfContents: (tocScore, tocSignals),
    PdfPageType.alphabeticalIndex: (indexScore, indexSignals),
    PdfPageType.bibliographyReferences: (bibScore, bibSignals),
    PdfPageType.copyrightPublication: (copyrightScore, copyrightSignals),
    PdfPageType.cover: (coverScore, coverSignals),
  };
}
