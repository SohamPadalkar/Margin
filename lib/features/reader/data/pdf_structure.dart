import 'package:flutter/foundation.dart';

import 'pdf_page_classifier.dart';

/// Priority-ordered source of a resolved PDF chapter destination.
enum PdfChapterDestinationSource {
  embeddedOutline,
  internalLink,
  printedContents,
  visualHeading,
}

/// Chapter or section entry presented in the PDF Contents interface.
class PdfChapter {
  const PdfChapter(
    this.label,
    this.page, {
    int? level,
    bool isSubsection = false,
    this.position,
    this.order,
    this.source = PdfChapterDestinationSource.visualHeading,
    this.confidence,
    this.printedPage,
  }) : level = level ?? (isSubsection ? 2 : 1);

  final String label;
  final int page;
  final int level;
  final double? position;
  final int? order;
  final PdfChapterDestinationSource source;
  final double? confidence;
  final int? printedPage;

  bool get isSubsection => level > 1;
}

/// A printed reference parsed from a table-of-contents page (not a body heading).
class PdfContentsReference {
  const PdfContentsReference({
    required this.rawLabel,
    required this.title,
    required this.sourcePage,
    required this.level,
    this.printedPageNumber,
    this.printedPageLabel,
    this.order,
    this.position,
    this.hasDottedLeader = false,
    this.hasRightAlignedPage = false,
  });

  final String rawLabel;
  final String title;
  final int sourcePage;
  final int level;
  final int? printedPageNumber;
  final String? printedPageLabel;
  final int? order;
  final double? position;
  final bool hasDottedLeader;
  final bool hasRightAlignedPage;
}

/// An internal PDF navigation link (`gotoLink`) extracted from a page.
class PdfInternalLink {
  const PdfInternalLink({
    required this.label,
    required this.sourcePage,
    required this.destinationPage,
    this.level = 1,
    this.order,
    this.position,
  });

  final String label;
  final int sourcePage;
  final int destinationPage;
  final int level;
  final int? order;
  final double? position;
}

/// Complete resolved book structure and resolution diagnostics.
class PdfChapterResolutionResult {
  const PdfChapterResolutionResult({
    required this.chapters,
    required this.pageClassifications,
    required this.contentsReferences,
    required this.internalLinks,
    required this.unresolvedContentsCount,
    required this.sourceCounts,
  });

  final List<PdfChapter> chapters;
  final List<PdfPageClassification> pageClassifications;
  final List<PdfContentsReference> contentsReferences;
  final List<PdfInternalLink> internalLinks;
  final int unresolvedContentsCount;
  final Map<PdfChapterDestinationSource, int> sourceCounts;
}

final _numberedPrefixPattern = RegExp(r'^([1-9]\d*(?:\.\d+){1,4})\.?\s+');
final _sentenceEndingRef = RegExp(r'[.!?…:;][”’)\]]*$');
final _hasLetterRef = RegExp(r'\p{L}', unicode: true);
final _contentsHeaderNoise = RegExp(
  r'^(?:table of contents|brief contents|detailed contents|summary of contents|contents at a glance|contents|list of chapters|list of figures|list of tables|chapter|page|section)(?:\s*\(continued\))?$',
  caseSensitive: false,
);
final _bareFolioLine = RegExp(
  r'^(?:\d{1,4}|[ivxlcdm]{1,8})$',
  caseSensitive: false,
);
final _topLevelPrefix = RegExp(
  r'^(?:chapter|part|book|prologue|epilogue|interlude|introduction|preface|foreword|appendix)\b',
  caseSensitive: false,
);

/// Returns hierarchy depth for a heading (`1` for chapter, `2+` for `N.M` subsections).
int pdfHeadingDepth(String value) {
  final numbered = _numberedPrefixPattern.firstMatch(value.trim());
  if (numbered == null) return 1;
  return numbered[1]!.split('.').length;
}

/// Normalizes a heading title for cross-source matching and deduplication.
String normalizePdfHeadingTitle(String title) {
  var normalized = title.trim().toLowerCase();
  normalized = normalized.replaceAll(RegExp(r'(\d+)\.(?=\s|$)'), r'$1');
  normalized = normalized.replaceAll(RegExp(r'[:·–—\-_/_,;“”"’()\[\]]+'), ' ');
  return normalized.replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Strips a leading `Chapter N` or `N.M` prefix from an already-normalized title.
String stripPdfHeadingPrefix(String normalizedTitle) {
  return normalizedTitle
      .replaceFirst(
        RegExp(
          r'^(?:chapter|part|book|section|appendix)\s+(?:[ivxlcdm]+|\d+|one|two|three|four|five|six|seven|eight|nine|ten)\s+',
        ),
        '',
      )
      .replaceFirst(RegExp(r'^\d+(?:\.\d+)*\s+'), '')
      .trim();
}

bool _titlesEquivalent(String a, String b, {bool allowPrefixStrip = false}) {
  final na = normalizePdfHeadingTitle(a);
  final nb = normalizePdfHeadingTitle(b);
  if (na.isEmpty || nb.isEmpty) return false;
  if (na == nb) return true;
  if (!allowPrefixStrip) return false;
  final sa = stripPdfHeadingPrefix(na);
  final sb = stripPdfHeadingPrefix(nb);
  return sa.isNotEmpty && sa == sb && sa.length >= 4;
}

/// Extracts printed table-of-contents references from a classified contents page.
List<PdfContentsReference> extractPdfContentsReferences(
  List<PdfPageLine> rawLines,
  int sourcePage,
) {
  final readingLines = filterFolioPdfLines(rawLines);
  final expanded = [
    for (final line in readingLines)
      for (final part in line.text.split('\n'))
        if (part.trim().isNotEmpty) line.withText(part.trim()),
  ];
  final rows = groupPdfVisualRows(expanded);

  final xs = [
    for (final row in rows)
      if (row.x != null &&
          !_contentsHeaderNoise.hasMatch(row.leftText.trim()) &&
          _hasLetterRef.hasMatch(row.leftText))
        row.x!,
  ]..sort();
  final baseX = xs.isEmpty ? null : xs.first;

  final refs = <PdfContentsReference>[];
  var order = 0;
  for (final row in rows) {
    final left = row.leftText.replaceFirst(RegExp(r'[\s.·]+$'), '').trim();
    if (left.length < 2 ||
        !_hasLetterRef.hasMatch(left) ||
        _contentsHeaderNoise.hasMatch(left) ||
        _bareFolioLine.hasMatch(left) ||
        isPdfCaption(left) ||
        _sentenceEndingRef.hasMatch(left)) {
      continue;
    }
    final isNumbered = isPdfNumberedSection(left);
    final isTopLevel = _topLevelPrefix.hasMatch(left);
    final indented =
        row.x != null &&
        baseX != null &&
        row.x! - baseX >= (row.height ?? 10) * 1.1;
    final level = isNumbered
        ? pdfHeadingDepth(left)
        : isTopLevel
        ? 1
        : indented
        ? 2
        : 1;
    refs.add(
      PdfContentsReference(
        rawLabel: row.text,
        title: left,
        sourcePage: sourcePage,
        level: level,
        printedPageNumber: row.trailingPageNumber,
        printedPageLabel: row.trailingPageLabel,
        order: order++,
        position: row.y,
        hasDottedLeader: row.hasDottedLeader,
        hasRightAlignedPage: row.hasRightAlignedPage,
      ),
    );
  }
  return refs;
}

/// Extracts valid internal PDF navigation links (`gotoLinks`) from channel runs.
List<PdfInternalLink> extractPdfInternalLinks(
  List<Object?> runs,
  int sourcePage,
  int pageCount, {
  PdfPageType? sourcePageType,
  List<PdfPageClassification>? pageClassifications,
}) {
  if (sourcePageType == PdfPageType.alphabeticalIndex) {
    return const [];
  }
  final links = <PdfInternalLink>[];
  var order = 0;
  for (final run in runs.whereType<Map<Object?, Object?>>()) {
    final destination = run['destination'];
    final label = run['text'];
    if (destination is! int ||
        label is! String ||
        destination < 0 ||
        destination >= pageCount ||
        destination == sourcePage) {
      continue;
    }
    if (sourcePageType != PdfPageType.tableOfContents &&
        destination <= sourcePage) {
      continue;
    }
    if (pageClassifications != null &&
        destination < pageClassifications.length) {
      final targetType = pageClassifications[destination].type;
      if (targetType == PdfPageType.tableOfContents ||
          targetType == PdfPageType.alphabeticalIndex) {
        continue;
      }
    }
    final stripped = label
        .replaceFirst(
          RegExp(r'\s+(?:\.{2,}\s*)?(?:\d{1,4}|[ivxlcdm]{1,6})\s*$'),
          '',
        )
        .trim();
    final title =
        RegExp(
          r'^(?:chapter|part|book|section|appendix)$',
          caseSensitive: false,
        ).hasMatch(stripped)
        ? label.trim()
        : stripped;
    if (title.length < 2 ||
        title.length > 120 ||
        _contentsHeaderNoise.hasMatch(title) ||
        isPdfCaption(title) ||
        !_hasLetterRef.hasMatch(title) ||
        _sentenceEndingRef.hasMatch(title)) {
      continue;
    }
    final level = isPdfNumberedSection(title) ? pdfHeadingDepth(title) : 1;
    links.add(
      PdfInternalLink(
        label: title,
        sourcePage: sourcePage,
        destinationPage: destination,
        level: level,
        order: order++,
        position: (run['y'] as num?)?.toDouble(),
      ),
    );
  }
  return links;
}

/// Resolves chapter navigation entries using the 4-tier priority hierarchy:
/// 1. Embedded PDF outlines/bookmarks.
/// 2. Valid internal PDF navigation links.
/// 3. Printed contents entries with verified page destinations.
/// 4. Actual visually detected headings.
PdfChapterResolutionResult resolvePdfChapters({
  required int pageCount,
  required List<PdfPageClassification> pageClassifications,
  required List<List<PdfPageLine>> pagesRawLines,
  required List<PdfChapter> visualHeadings,
  List<PdfInternalLink> internalLinks = const [],
  List<PdfChapter> embeddedOutlines = const [],
}) {
  bool isNavigableBodyPage(int page) {
    if (page < 0 || page >= pageCount) return false;
    final type = pageClassifications[page].type;
    return type != PdfPageType.tableOfContents &&
        type != PdfPageType.alphabeticalIndex &&
        type != PdfPageType.cover &&
        type != PdfPageType.copyrightPublication;
  }

  // Tier 1: Embedded outlines (if provided by native platform/tests).
  final tier1 = [
    for (final (idx, outline) in embeddedOutlines.indexed)
      if (outline.page >= 0 &&
          outline.page < pageCount &&
          outline.label.trim().isNotEmpty)
        PdfChapter(
          outline.label.trim(),
          outline.page,
          level: outline.level,
          position: outline.position,
          order: outline.order ?? idx,
          source: PdfChapterDestinationSource.embeddedOutline,
          confidence: outline.confidence ?? 1.0,
          printedPage: outline.printedPage,
        ),
  ];

  // Tier 2: Valid internal navigation links.
  final tier2 = [
    for (final link in internalLinks)
      if (isNavigableBodyPage(link.destinationPage))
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

  // Tier 4: Visually detected body headings (already excluded from TOC/Index/Cover/Copyright).
  final tier4 = [
    for (final heading in visualHeadings)
      if (isNavigableBodyPage(heading.page))
        PdfChapter(
          heading.label,
          heading.page,
          level: heading.level,
          position: heading.position,
          order: heading.order,
          source: PdfChapterDestinationSource.visualHeading,
          confidence: heading.confidence,
        ),
  ];

  // Extract printed contents references from all classified TOC pages.
  final contentsRefs = <PdfContentsReference>[
    for (var page = 0; page < pageClassifications.length; page++)
      if (pageClassifications[page].type == PdfPageType.tableOfContents)
        ...extractPdfContentsReferences(pagesRawLines[page], page),
  ];

  // Build folio evidence map (only from navigable pages with unique monotonic folios).
  final folioOccurrences = <int, List<int>>{};
  for (var page = 0; page < pageClassifications.length; page++) {
    if (!isNavigableBodyPage(page)) continue;
    final printed = pageClassifications[page].printedPageNumber;
    if (printed != null) {
      folioOccurrences.putIfAbsent(printed, () => []).add(page);
    }
  }
  final uniqueFolioToPhysical = <int, int>{
    for (final entry in folioOccurrences.entries)
      if (entry.value.length == 1) entry.key: entry.value.single,
  };

  // Helper: checks if a title appears cleanly on a candidate physical page.
  bool titleAppearsOnPage(int physicalPage, String title) {
    final normTarget = stripPdfHeadingPrefix(normalizePdfHeadingTitle(title));
    final normFull = normalizePdfHeadingTitle(title);
    if (normFull.isEmpty) return false;
    for (final line in pagesRawLines[physicalPage]) {
      final normLine = normalizePdfHeadingTitle(line.text);
      if (normLine == normFull) return true;
      if (normTarget.length >= 5 &&
          (normLine == normTarget || normLine.contains(normTarget))) {
        return true;
      }
    }
    return false;
  }

  // First pass on printed contents: match directly against visual headings or unique folios + titles.
  final resolvedPagesByRefIndex = <int, int>{};
  final anchors = <({int printed, int physical, int offset})>[];

  for (final entry in uniqueFolioToPhysical.entries) {
    anchors.add((
      printed: entry.key,
      physical: entry.value,
      offset: entry.value - entry.key,
    ));
  }

  final usedVisualHeadingIndices = <int>{};
  for (var i = 0; i < contentsRefs.length; i++) {
    final ref = contentsRefs[i];
    // Skip if Tier 1 or Tier 2 already covers this normalized title.
    final coveredByHigherTier = [...tier1, ...tier2].any(
      (higher) => _titlesEquivalent(
        higher.label,
        ref.title,
        allowPrefixStrip: higher.level == ref.level,
      ),
    );
    if (coveredByHigherTier) continue;

    // 1. Direct match against visual headings.
    int? matchedPage;
    for (var v = 0; v < tier4.length; v++) {
      if (usedVisualHeadingIndices.contains(v)) continue;
      final vh = tier4[v];
      if (_titlesEquivalent(
        vh.label,
        ref.title,
        allowPrefixStrip: vh.level == ref.level,
      )) {
        matchedPage = vh.page;
        usedVisualHeadingIndices.add(v);
        break;
      }
    }

    // 2. Direct match via unique printed folio + page title check.
    if (matchedPage == null && ref.printedPageNumber != null) {
      final folioPage = uniqueFolioToPhysical[ref.printedPageNumber!];
      if (folioPage != null &&
          isNavigableBodyPage(folioPage) &&
          (titleAppearsOnPage(folioPage, ref.title) ||
              pageClassifications[folioPage].type ==
                  PdfPageType.chapterOpening)) {
        matchedPage = folioPage;
      }
    }

    if (matchedPage != null) {
      resolvedPagesByRefIndex[i] = matchedPage;
      if (ref.printedPageNumber != null) {
        anchors.add((
          printed: ref.printedPageNumber!,
          physical: matchedPage,
          offset: matchedPage - ref.printedPageNumber!,
        ));
      }
    }
  }

  // Second pass on printed contents: resolve remaining references ONLY when
  // supported by >= 2 agreeing offset anchors without local contradiction.
  final tier3 = <PdfChapter>[];
  var unresolvedCount = 0;

  for (var i = 0; i < contentsRefs.length; i++) {
    final ref = contentsRefs[i];
    final coveredByHigherTier = [...tier1, ...tier2].any(
      (higher) => _titlesEquivalent(
        higher.label,
        ref.title,
        allowPrefixStrip: higher.level == ref.level,
      ),
    );
    if (coveredByHigherTier) continue;

    var destPage = resolvedPagesByRefIndex[i];
    if (destPage == null && ref.printedPageNumber != null) {
      destPage = _resolveWithVerifiedOffset(
        printedPage: ref.printedPageNumber!,
        title: ref.title,
        anchors: anchors,
        pageCount: pageCount,
        isNavigableBodyPage: isNavigableBodyPage,
        pageClassifications: pageClassifications,
        titleAppearsOnPage: titleAppearsOnPage,
        minPhysical: _previousResolvedPage(resolvedPagesByRefIndex, i),
        maxPhysical: _nextResolvedPage(
          resolvedPagesByRefIndex,
          i,
          contentsRefs.length,
        ),
      );
    }

    if (destPage != null && isNavigableBodyPage(destPage)) {
      resolvedPagesByRefIndex[i] = destPage;
      tier3.add(
        PdfChapter(
          ref.title,
          destPage,
          level: ref.level,
          position: ref.position,
          order: ref.order,
          source: PdfChapterDestinationSource.printedContents,
          confidence: 0.92,
          printedPage: ref.printedPageNumber,
        ),
      );
    } else {
      unresolvedCount++;
    }
  }

  final merged = [...tier1, ...tier2, ...tier3, ...tier4]
    ..sort((a, b) {
      final byPage = a.page.compareTo(b.page);
      if (byPage != 0) return byPage;
      if (a.position != null && b.position != null) {
        final byPos = a.position!.compareTo(b.position!);
        if (byPos != 0) return byPos;
      }
      if (a.order != null && b.order != null) {
        final byOrder = a.order!.compareTo(b.order!);
        if (byOrder != 0) return byOrder;
      }
      final bySource = a.source.index.compareTo(b.source.index);
      if (bySource != 0) return bySource;
      return a.level.compareTo(b.level);
    });

  final deduplicated = _deduplicateChapters(merged);
  final sourceCounts = <PdfChapterDestinationSource, int>{};
  for (final chapter in deduplicated) {
    sourceCounts[chapter.source] = (sourceCounts[chapter.source] ?? 0) + 1;
  }

  if (kDebugMode) {
    final sourceSummary = PdfChapterDestinationSource.values
        .where((s) => (sourceCounts[s] ?? 0) > 0)
        .map((s) => '${s.name}:${sourceCounts[s]}')
        .join(',');
    debugPrint(
      'PDF structure chapters=${deduplicated.length} '
      'sources=${sourceSummary.isEmpty ? 'none' : sourceSummary} '
      'unresolvedContents=$unresolvedCount',
    );
  }

  return PdfChapterResolutionResult(
    chapters: deduplicated,
    pageClassifications: pageClassifications,
    contentsReferences: contentsRefs,
    internalLinks: internalLinks,
    unresolvedContentsCount: unresolvedCount,
    sourceCounts: sourceCounts,
  );
}

int? _previousResolvedPage(Map<int, int> resolved, int index) {
  for (var i = index - 1; i >= 0; i--) {
    if (resolved.containsKey(i)) return resolved[i];
  }
  return null;
}

int? _nextResolvedPage(Map<int, int> resolved, int index, int length) {
  for (var i = index + 1; i < length; i++) {
    if (resolved.containsKey(i)) return resolved[i];
  }
  return null;
}

int? _resolveWithVerifiedOffset({
  required int printedPage,
  required String title,
  required List<({int printed, int physical, int offset})> anchors,
  required int pageCount,
  required bool Function(int page) isNavigableBodyPage,
  required List<PdfPageClassification> pageClassifications,
  required bool Function(int page, String title) titleAppearsOnPage,
  int? minPhysical,
  int? maxPhysical,
}) {
  if (anchors.length < 2) {
    // Without >= 2 supporting anchors, only accept if an anchor has exact title match
    // on a candidate page, otherwise refuse to guess a constant offset.
    return null;
  }

  final sorted = [...anchors]..sort((a, b) => a.printed.compareTo(b.printed));
  ({int printed, int physical, int offset})? before;
  ({int printed, int physical, int offset})? after;
  for (final anchor in sorted) {
    if (anchor.printed <= printedPage) {
      before = anchor;
    } else if (after == null && anchor.printed > printedPage) {
      after = anchor;
    }
  }

  int? verifiedOffset;
  if (before != null && after != null) {
    if (before.offset == after.offset) {
      verifiedOffset = before.offset;
    } else {
      // Offset shifted between surrounding anchors: search bounded range for title match only.
      final low = before.physical + 1;
      final high = after.physical - 1;
      for (var p = low; p <= high && p < pageCount; p++) {
        if (isNavigableBodyPage(p) && titleAppearsOnPage(p, title)) {
          return p;
        }
      }
      return null;
    }
  } else {
    // Check if at least 2 anchors agree on a dominant consistent offset without contradiction.
    final offsetCounts = <int, int>{};
    for (final anchor in sorted) {
      offsetCounts[anchor.offset] = (offsetCounts[anchor.offset] ?? 0) + 1;
    }
    final dominant = offsetCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    if (dominant.isNotEmpty &&
        dominant.first.value >= 2 &&
        offsetCounts.length == 1) {
      verifiedOffset = dominant.first.key;
    }
  }

  if (verifiedOffset == null) return null;
  final candidate = printedPage + verifiedOffset;
  if (candidate < 0 ||
      candidate >= pageCount ||
      !isNavigableBodyPage(candidate)) {
    return null;
  }
  if (minPhysical != null && candidate < minPhysical) return null;
  if (maxPhysical != null && candidate > maxPhysical) return null;

  final observedFolio = pageClassifications[candidate].printedPageNumber;
  if (observedFolio != null && observedFolio != printedPage) {
    return null;
  }
  return candidate;
}

List<PdfChapter> _deduplicateChapters(List<PdfChapter> sorted) {
  final kept = <PdfChapter>[];

  for (final candidate in sorted) {
    // 1. Cross-source deduplication on same/adjacent destination & hierarchy.
    final duplicateIndex = kept.indexWhere((existing) {
      final sameHierarchy = existing.level == candidate.level;
      final nearPage =
          existing.page == candidate.page ||
          ((existing.page - candidate.page).abs() <= 1 &&
              existing.source != candidate.source);
      if (sameHierarchy && nearPage) {
        return _titlesEquivalent(
          existing.label,
          candidate.label,
          allowPrefixStrip: true,
        );
      }
      return false;
    });

    if (duplicateIndex >= 0) {
      final existing = kept[duplicateIndex];
      // Prefer higher-priority source (smaller enum index).
      if (candidate.source.index < existing.source.index) {
        kept[duplicateIndex] = candidate;
      }
      continue;
    }

    // 2. Running-header suppression: skip identical (level, normalizedTitle)
    // when no chapter of equal or higher hierarchy intervened since last seen.
    final normCandidate = normalizePdfHeadingTitle(candidate.label);
    final lastSame = kept.lastIndexWhere(
      (existing) =>
          existing.level == candidate.level &&
          normalizePdfHeadingTitle(existing.label) == normCandidate,
    );
    if (lastSame >= 0) {
      final hasInterveningChapter = kept
          .skip(lastSame + 1)
          .any((other) => other.level <= candidate.level);
      if (!hasInterveningChapter) {
        continue;
      }
    }

    kept.add(candidate);
  }

  return kept;
}
