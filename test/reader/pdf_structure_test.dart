import 'package:flutter_test/flutter_test.dart';
import 'package:margin/features/reader/data/pdf_reflow.dart';

Map<String, Object> _line(
  String text,
  double y, {
  double x = 40,
  double right = 240,
  double height = 10,
  double pageWidth = 600,
  double pageHeight = 800,
  int? page,
}) => {
  'text': text,
  'x': x,
  'y': y,
  'right': right,
  'height': height,
  'pageWidth': pageWidth,
  'pageHeight': pageHeight,
  'page': ?page,
};

void main() {
  test('contents page with multiple chapters never assigns chapters to contents page', () {
    final tocPage = [
      _line('Table of Contents', 60, x: 200, right: 400, height: 18),
      _line('Chapter 1: Foundations .......... 1', 120),
      _line('Chapter 2: Architecture ......... 25', 145),
      _line('Chapter 3: Memory Systems ....... 52', 170),
      _line('Chapter 4: Concurrency .......... 80', 195),
    ];
    final pageText = PdfPageText.fromChannel(tocPage, pageNumber: 2)!;
    expect(pageText.pageType, PdfPageType.tableOfContents);
    expect(pageText.candidates, isEmpty);
    expect(pageText.headings, isEmpty);
    expect(findPdfChapters(tocPage, 2), isEmpty);

    final resolution = analyzePdfBookStructure([const [], const [], tocPage]);
    expect(resolution.pageClassifications[2].type, PdfPageType.tableOfContents);
    expect(resolution.chapters.where((c) => c.page == 2), isEmpty);
  });

  test('detects contents page without dotted leaders using right-aligned and trailing page refs', () {
    final spaceSeparatedToc = [
      _line('Brief Contents', 60, x: 200, right: 400, height: 18),
      _line('1 Getting Started   1', 120),
      _line('2 Core Abstractions   18', 145),
      _line('3 Storage Engines   44', 170),
      _line('4 Distributed Consensus   79', 195),
    ];
    final pageText = PdfPageText.fromChannel(spaceSeparatedToc, pageNumber: 1)!;
    expect(pageText.pageType, PdfPageType.tableOfContents);
    expect(pageText.headings, isEmpty);
    expect(findPdfChapters(spaceSeparatedToc, 1), isEmpty);

    final rightAlignedToc = [
      _line('Contents', 60, x: 220, right: 380, height: 18),
      _line('Chapter 1: Overview', 120, x: 50, right: 200),
      _line('1', 120, x: 530, right: 540),
      _line('Chapter 2: Pipelines', 145, x: 50, right: 210),
      _line('24', 145, x: 525, right: 540),
      _line('Chapter 3: Verification', 170, x: 50, right: 220),
      _line('51', 170, x: 525, right: 540),
    ];
    final rightPageText = PdfPageText.fromChannel(
      rightAlignedToc,
      pageNumber: 2,
    )!;
    expect(rightPageText.pageType, PdfPageType.tableOfContents);
    expect(findPdfChapters(rightAlignedToc, 2), isEmpty);
  });

  test('detects multi-page contents continuation without repeated header', () {
    final page1 = [
      _line('Table of Contents', 60, x: 180, right: 420, height: 18),
      _line('Chapter 1: Basics', 120, x: 50, right: 200),
      _line('1', 120, x: 530, right: 540),
      _line('Chapter 2: Models', 145, x: 50, right: 200),
      _line('19', 145, x: 525, right: 540),
    ];
    final page2 = [
      _line('Chapter 3: Scheduling', 90, x: 50, right: 220),
      _line('42', 90, x: 525, right: 540),
      _line('Chapter 4: Virtualization', 115, x: 50, right: 230),
      _line('68', 115, x: 525, right: 540),
      _line('Chapter 5: Persistence', 140, x: 50, right: 220),
      _line('95', 140, x: 525, right: 540),
    ];
    final page3 = [
      _line('Chapter 1 · Basics', 90, height: 18),
      _line(
        'Every operating system manages hardware resources on behalf of running programs.',
        140,
        right: 540,
      ),
      _line(
        'This chapter introduces the core abstractions that make sharing safe and predictable.',
        156,
        right: 540,
      ),
    ];

    final resolution = analyzePdfBookStructure([page1, page2, page3]);
    expect(resolution.pageClassifications[0].type, PdfPageType.tableOfContents);
    expect(resolution.pageClassifications[1].type, PdfPageType.tableOfContents);
    expect(resolution.pageClassifications[2].type, PdfPageType.chapterOpening);
    expect(resolution.chapters.map((c) => c.page), [2]);
    expect(resolution.chapters.single.label, 'Chapter 1: Basics');
    expect(
      resolution.chapters.single.source,
      PdfChapterDestinationSource.printedContents,
    );
  });

  test('classifies alphabetical index pages and produces no headings', () {
    final indexPage = [
      _line('Index', 60, x: 250, right: 350, height: 18),
      _line('A', 100, x: 50, right: 62, height: 13),
      _line('abstract syntax trees, 14, 28–31', 120, x: 50, right: 240),
      _line('access control, 102, 118', 136, x: 50, right: 220),
      _line('associativity, see cache mapping', 152, x: 64, right: 250),
      _line('B', 180, x: 50, right: 62, height: 13),
      _line('branch prediction, 45, 72–76', 200, x: 50, right: 230),
      _line('bus arbitration, 88, 91', 216, x: 50, right: 210),
    ];
    final pageText = PdfPageText.fromChannel(indexPage, pageNumber: 120)!;
    expect(pageText.pageType, PdfPageType.alphabeticalIndex);
    expect(pageText.candidates, isEmpty);
    expect(pageText.headings, isEmpty);
    expect(findPdfChapters(indexPage, 120), isEmpty);
  });

  test('classifies bibliography pages and suppresses citation headings', () {
    final bibPage = [
      _line('Bibliography', 60, x: 220, right: 380, height: 18),
      _line(
        '[1] Knuth, D. E. The Art of Computer Programming (1997). Addison-Wesley.',
        110,
        right: 520,
      ),
      _line(
        '[2] Lamport, L. Time, clocks, and the ordering of events (1978), pp. 558–565.',
        135,
        right: 520,
      ),
      _line(
        '[3] Dijkstra, E. W. Cooperating sequential processes (1968). University Press.',
        160,
        right: 520,
      ),
    ];
    final pageText = PdfPageText.fromChannel(bibPage, pageNumber: 110)!;
    expect(pageText.pageType, PdfPageType.bibliographyReferences);
    final chapters = findPdfChapters(bibPage, 110);
    expect(chapters.map((c) => c.label), ['Bibliography']);
  });

  test('preserves valid internal links on contents pages while excluding visual headings there', () {
    final tocWithLinks = [
      _line('Contents', 60, x: 220, right: 380, height: 18),
      _line('Chapter 1: Foundations .......... 1', 120),
      _line('Chapter 2: Execution ............ 20', 145),
      {'text': 'Chapter 1: Foundations 1', 'destination': 3, 'y': 120.0},
      {'text': 'Chapter 2: Execution 20', 'destination': 5, 'y': 145.0},
    ];
    final ch1 = [
      _line('Chapter 1: Foundations', 90, height: 18),
      _line(
        'Foundations begin with a precise definition of state and transitions across time.',
        140,
        right: 540,
      ),
    ];
    final ch2 = [
      _line('Chapter 2: Execution', 90, height: 18),
      _line(
        'Execution pipelines overlap instruction fetch, decode, and memory writeback stages.',
        140,
        right: 540,
      ),
    ];

    final resolution = analyzePdfBookStructure([
      const [],
      tocWithLinks,
      const [],
      ch1,
      const [],
      ch2,
    ]);

    expect(resolution.pageClassifications[1].type, PdfPageType.tableOfContents);
    expect(resolution.chapters.map((c) => c.page), [3, 5]);
    expect(
      resolution.chapters.map((c) => c.source),
      everyElement(PdfChapterDestinationSource.internalLink),
    );
  });

  test('resolves printed vs physical page offsets when supported by evidence and adapts to offset shifts', () {
    // Front matter offset: printed 1 -> physical 4 (offset +3).
    // Mid-book unnumbered plate at physical 7 shifts offset for Chapter 3:
    // printed 5 -> physical 9 (offset +4).
    final toc = [
      _line('Contents', 60, x: 220, right: 380, height: 18),
      _line('Chapter 1: Intro .......... 1', 110),
      _line('1.1 Motivation ............ 2', 130),
      _line('Chapter 2: Design ......... 3', 150),
      _line('Chapter 3: Synthesis ...... 5', 170),
    ];
    // Physical 4 (printed folio 1)
    final p4 = [
      _line('Chapter 1 · Intro', 90, height: 18),
      _line(
        'Introduction body prose explains the goals of the book cleanly.',
        140,
        right: 540,
      ),
      _line('1', 760, x: 295, right: 305, height: 9),
    ];
    // Physical 5 (printed folio 2, graphic-only or missed heading -> resolved via +3 offset)
    final p5 = [
      _line(
        'Additional introductory motivation discussion appears on this second page.',
        120,
        right: 540,
      ),
      _line('2', 760, x: 295, right: 305, height: 9),
    ];
    // Physical 6 (printed folio 3)
    final p6 = [
      _line('Chapter 2 · Design', 90, height: 18),
      _line(
        'Design choices balance latency, throughput, and reliability under load.',
        140,
        right: 540,
      ),
      _line('3', 760, x: 295, right: 305, height: 9),
    ];
    // Physical 7 (unnumbered plate)
    final p7 = [
      {'hasGraphics': true},
    ];
    // Physical 8 (printed folio 4)
    final p8 = [
      _line(
        'Further design notes continue after the architectural diagram plate.',
        120,
        right: 540,
      ),
      _line('4', 760, x: 295, right: 305, height: 9),
    ];
    // Physical 9 (printed folio 5, offset is now +4)
    final p9 = [
      _line('Chapter 3 · Synthesis', 90, height: 18),
      _line(
        'Synthesis brings together all previously examined components.',
        140,
        right: 540,
      ),
      _line('5', 760, x: 295, right: 305, height: 9),
    ];

    final resolution = analyzePdfBookStructure([
      const [],
      toc,
      const [],
      const [],
      p4,
      p5,
      p6,
      p7,
      p8,
      p9,
    ]);

    expect(resolution.unresolvedContentsCount, 0);
    expect(resolution.chapters.map((c) => (c.label, c.page, c.level)), [
      ('Chapter 1: Intro', 4, 1),
      ('1.1 Motivation', 5, 2),
      ('Chapter 2: Design', 6, 1),
      ('Chapter 3: Synthesis', 9, 1),
    ]);
  });

  test(
    'does not fabricate destinations for unresolved printed contents entries',
    () {
      final toc = [
        _line('Contents', 60, x: 220, right: 380, height: 18),
        _line('Chapter 1: Missing Target ...... 12', 110),
        _line('Chapter 2: Also Unverified ..... 48', 135),
      ];
      final resolution = analyzePdfBookStructure([
        toc,
        [_line('Unrelated foreword text without chapter headings.', 120)],
      ]);

      expect(resolution.chapters, isEmpty);
      expect(resolution.unresolvedContentsCount, 2);
    },
  );

  test(
    'distinguishes actual chapter openings from cover and copyright pages',
    () {
      final coverPage = [
        _line('Systems Architecture', 160, x: 160, right: 440, height: 26),
        _line('Third Edition', 220, x: 240, right: 360, height: 14),
        {'hasGraphics': true},
      ];
      final copyrightPage = [
        _line('Copyright © 2025 Margin Press', 120, height: 10),
        _line('All rights reserved. First Edition.', 140, height: 10),
        _line('ISBN 978-0-123456-78-9', 160, height: 10),
        _line('Printed in the United States.', 180, height: 10),
      ];
      final chapterOpening = [
        _line('Chapter 1 · Foundations', 90, height: 18),
        _line(
          'Modern systems rely on layered abstractions to isolate hardware details.',
          140,
          right: 540,
        ),
      ];

      final resolution = analyzePdfBookStructure([
        coverPage,
        copyrightPage,
        chapterOpening,
      ]);
      expect(resolution.pageClassifications[0].type, PdfPageType.cover);
      expect(
        resolution.pageClassifications[1].type,
        PdfPageType.copyrightPublication,
      );
      expect(
        resolution.pageClassifications[2].type,
        PdfPageType.chapterOpening,
      );
      expect(resolution.chapters.map((c) => (c.label, c.page)), [
        ('Chapter 1 · Foundations', 2),
      ]);
    },
  );

  test('recognizes mixed-case subsection headings and keeps reflow consistent with Contents', () {
    final runs = [
      _line(
        'This opening paragraph provides ample context to establish the body font height.',
        60,
        right: 540,
      ),
      _line(
        'Introduction to the Theory of Computation',
        104,
        x: 68,
        right: 360,
      ),
      _line(
        'Subsequent prose expands on formal languages, automata, and decidability.',
        136,
        right: 540,
      ),
    ];
    final pageText = PdfPageText.fromChannel(runs, pageNumber: 4)!;
    final chapters = findPdfChapters(runs, 4);

    expect(
      pageText.headings,
      contains('Introduction to the Theory of Computation'),
    );
    expect(
      pageText.subsections,
      contains('Introduction to the Theory of Computation'),
    );
    expect(chapters.map((c) => c.label), [
      'Introduction to the Theory of Computation',
    ]);
    expect(chapters.single.level, 2);
  });

  test('supports multiple genuine headings on the same page without collapsing them', () {
    final runs = [
      _line('Chapter 4 · Memory Hierarchy', 70, height: 18),
      _line(
        'Modern processors bridge speed gaps using multiple tiers of fast static RAM.',
        110,
        right: 540,
      ),
      _line('4.1 Locality of Reference', 150),
      _line(
        'Temporal and spatial locality explain why small caches achieve high hit rates.',
        172,
        right: 540,
      ),
      _line('4.1.1 Spatial Locality', 210),
      _line(
        'Sequential array traversals benefit directly from multi-word cache lines.',
        232,
        right: 540,
      ),
    ];
    final resolution = analyzePdfBookStructure([runs]);
    expect(resolution.chapters.map((c) => (c.label, c.page, c.level)), [
      ('Chapter 4 · Memory Hierarchy', 0, 1),
      ('4.1 Locality of Reference', 0, 2),
      ('4.1.1 Spatial Locality', 0, 3),
    ]);
  });

  test('does not mistake numbered technical sections for an index and ignores measurements', () {
    final technicalPage = [
      _line('4.2 Cache organization', 70),
      _line(
        'A typical 3.5 inch drive operates much slower than on-die SRAM caches.',
        96,
        right: 540,
      ),
      _line(
        '0.5 mg of thermal paste was applied during the benchmark test.',
        112,
        right: 540,
      ),
      _line('4.2.1 Associativity', 150),
      _line(
        'Set-associative caches reduce conflict misses compared to direct-mapped designs.',
        174,
        right: 540,
      ),
    ];
    final pageText = PdfPageText.fromChannel(technicalPage, pageNumber: 8)!;
    expect(pageText.pageType, PdfPageType.technicalContent);
    expect(pageText.headings, {
      '4.2 Cache organization',
      '4.2.1 Associativity',
    });
    expect(findPdfChapters(technicalPage, 8).map((c) => c.label), [
      '4.2 Cache organization',
      '4.2.1 Associativity',
    ]);
  });

  test('deduplicates chapter references from different detection sources by priority, title, destination, and hierarchy', () {
    final tocPage = [
      _line('Contents', 60, x: 220, right: 380, height: 18),
      _line('Chapter 1: Foundations .......... 1', 120),
      {'text': 'Chapter 1: Foundations 1', 'destination': 2, 'y': 120.0},
    ];
    final ch1Page = [
      _line('Chapter 1 · Foundations', 90, height: 18),
      _line(
        'Foundations prose begins immediately beneath the chapter title.',
        130,
        right: 540,
      ),
      _line('1.1 Scope', 170),
      _line(
        'Subsection prose continues with additional details.',
        192,
        right: 540,
      ),
    ];

    // Without embedded outline: internalLink wins over printedContents & visualHeading for Chapter 1,
    // while 1.1 Scope (level 2) on the same page is preserved.
    final withoutOutline = analyzePdfBookStructure([
      tocPage,
      const [],
      ch1Page,
    ]);
    expect(
      withoutOutline.chapters.map((c) => (c.label, c.page, c.level, c.source)),
      [
        (
          'Chapter 1: Foundations',
          2,
          1,
          PdfChapterDestinationSource.internalLink,
        ),
        ('1.1 Scope', 2, 2, PdfChapterDestinationSource.visualHeading),
      ],
    );

    // With embedded outline: embeddedOutline (Tier 1) wins over internalLink (Tier 2).
    final withOutline = analyzePdfBookStructure(
      [tocPage, const [], ch1Page],
      embeddedOutlines: const [
        PdfChapter(
          'Chapter 1: Foundations',
          2,
          level: 1,
          source: PdfChapterDestinationSource.embeddedOutline,
        ),
      ],
    );
    expect(
      withOutline.chapters.map((c) => (c.label, c.page, c.level, c.source)),
      [
        (
          'Chapter 1: Foundations',
          2,
          1,
          PdfChapterDestinationSource.embeddedOutline,
        ),
        ('1.1 Scope', 2, 2, PdfChapterDestinationSource.visualHeading),
      ],
    );
  });
}
