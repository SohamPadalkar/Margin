import 'package:flutter_test/flutter_test.dart';
import 'package:margin/features/reader/data/pdf_reflow.dart';
import 'package:margin/features/reader/data/pdf_typography_profile.dart';

Map<String, Object> line(
  String text,
  double y, {
  double x = 40,
  double right = 200,
  double height = 10,
  double pageWidth = 600,
  double? pageHeight,
}) => {
  'text': text,
  'x': x,
  'y': y,
  'right': right,
  'height': height,
  'pageWidth': pageWidth,
  'pageHeight': ?pageHeight,
};

void main() {
  test('separates a chapter, subsection and body even within one PDF run', () {
    final runs = [
      {
        'text': '1 A Lopsided Arms Race WE DIDN’T SIGN UP FOR THIS I remember the first day.',
      },
    ];
    final page = PdfPageText.fromChannel(runs)!;
    expect(page.paragraphs, [
      'Chapter 1 · A Lopsided Arms Race',
      'WE DIDN’T SIGN UP FOR THIS',
      'I remember the first day.',
    ]);
    expect(page.headings, {
      'Chapter 1 · A Lopsided Arms Race',
      'WE DIDN’T SIGN UP FOR THIS',
    });
    expect(findPdfChapter(runs, 15)?.label, 'Chapter 1 · A Lopsided Arms Race');
    expect(pdfSubsections(runs, 15).single.label, 'WE DIDN’T SIGN UP FOR THIS');
  });

  test(
    'handles a subsection starting with A and a standalone chapter number',
    () {
      final runs = [
        {
          'text': '2\n\nDigital Minimalism\n\nA MINIMAL SOLUTION\nAround the corner stood a man.',
        },
      ];
      final page = PdfPageText.fromChannel(runs)!;
      expect(page.paragraphs, [
        'Chapter 2 · Digital Minimalism',
        'A MINIMAL SOLUTION',
        'Around the corner stood a man.',
      ]);
      expect(
        PdfPageText.fromChannel(
          '2 Digital Minimalism A MINIMAL SOLUTION Around the corner.',
        )?.paragraphs,
        [
          'Chapter 2 · Digital Minimalism',
          'A MINIMAL SOLUTION',
          'Around the corner.',
        ],
      );
    },
  );

  test('keeps table cells in their original PDF layout', () {
    final grid = [
      for (final y in [80.0, 94.0, 108.0, 122.0]) ...[
        line('Register', y, right: 100),
        line('Address', y, x: 180, right: 230),
        line('Value', y, x: 300, right: 340),
      ],
    ];
    final page = PdfPageText.fromChannel(grid)!;
    expect(page.layoutType, 'table');
    expect(page.reflowEligible, isFalse);
    expect(page.text, contains('Register'));
  });

  test('rejoins the decorative initial without a word space', () {
    final runs = [
      {...line('I', 80, right: 51), 'height': 22},
      line('n the beginning there was a very long sentence.', 89, x: 53),
    ];
    expect(
      PdfPageText.fromChannel(runs)?.text,
      'In the beginning there was a very long sentence.',
    );
  });

  test('prefers the navigable PDF destination over a printed page number', () {
    final chapters = linkedPdfChapters(
      [
        {'text': 'Chapter 2 Performance Concepts 37', 'destination': 64},
        {'text': 'Chapter 1', 'destination': 28},
        {'text': '5.1 Cache Memory Principles 139', 'destination': 200},
      ],
      7,
      220,
    );
    expect(chapters.map((chapter) => chapter.label), [
      'Chapter 2 Performance Concepts',
      'Chapter 1',
      '5.1 Cache Memory Principles',
    ]);
    expect(chapters.map((chapter) => chapter.page), [64, 28, 200]);
    expect(chapters.last.level, 2);
  });

  test('infers an isolated title and preserves the body paragraphs', () {
    final runs = [
      {...line('The Last Train', 90), 'height': 18},
      line('The first line of a paragraph starts here.', 132),
      line('The second line continues in the same paragraph.', 147),
      line('The next paragraph is visually separated.', 174),
    ];
    final page = PdfPageText.fromChannel(runs)!;
    expect(page.headings, {'The Last Train'});
    expect(page.paragraphs, [
      'The Last Train',
      'The first line of a paragraph starts here. The second line continues in the same paragraph.',
      'The next paragraph is visually separated.',
    ]);
    expect(findPdfChapter(runs, 4)?.label, 'The Last Train');
  });

  test('removes repeated running headers before joining across a page', () {
    const before = PdfPageText(
      ['Book title', 'By the time she reached the corner'],
      marginLabels: {'Book title'},
    );
    const after = PdfPageText(
      ['Book title', 'the train had left.', 'She sat down.'],
      marginLabels: {'Book title'},
    );
    expect(
      reflowPdfPage(before, after: after),
      'By the time she reached the corner the train had left.',
    );
    expect(reflowPdfPage(after, before: before), 'She sat down.');
  });

  test('reconstructs wrapped lines, paragraph spacing and scene breaks', () {
    final page = PdfPageText.fromChannel([
      line('A long wrapped', 40),
      line('paragraph.', 54),
      line('A second paragraph.', 80, x: 52),
      line('\uF02A \uF02A \uF02A', 105),
      line('The ﬁnal paragraph.', 128),
    ]);
    expect(page?.paragraphs, [
      'A long wrapped paragraph.',
      'A second paragraph.',
      '* * *',
      'The final paragraph.',
    ]);
    final unknown = PdfPageText.fromChannel('Unknown \uE001 glyph')!;
    expect(unknown.reflowEligible, isFalse);
    expect(unknown.fallbackReason, 'unrecognized-glyphs');
  });

  test('preserves word spaces across adjacent font runs', () {
    final page = PdfPageText.fromChannel([
      line('Keep ', 40, right: 65),
      line('spacing.', 40, x: 65),
    ]);
    expect(page?.text, 'Keep spacing.');
  });

  test('joins a conservative page continuation only once', () {
    const left = PdfPageText(['She waited until they had finished']);
    const right = PdfPageText([
      'speaking before she answered.',
      'Her hands shook.',
    ]);
    expect(
      reflowPdfPage(left, after: right),
      'She waited until they had finished speaking before she answered.',
    );
    expect(reflowPdfPage(right, before: left), 'Her hands shook.');
  });

  test('finds a chapter heading and skips the printed contents', () {
    final chapter = findPdfChapter([
      line('Chapter 2 — Home', 80),
      line('The road was long.', 112),
    ], 17);
    expect(chapter?.label, 'Chapter 2 — Home');
    expect(chapter?.page, 17);
    expect(
      findPdfChapter([line('Contents', 40), line('Chapter 2', 100)], 2),
      isNull,
    );
    expect(
      findPdfChapter([line('Chapter 2 begins here in the summary.', 40)], 4),
      isNull,
    );
  });

  test('classifies mixed-case same-height headings from layout evidence', () {
    final page = PdfPageText.fromChannel([
      line(
        'The preceding paragraph contains enough ordinary prose to estimate body size.',
        40,
      ),
      line('Mixed Case Heading', 76, x: 220, right: 380),
      line(
        'The following paragraph also contains enough ordinary prose for comparison.',
        108,
      ),
    ])!;
    expect(page.headings, contains('Mixed Case Heading'));
    expect(page.candidates.single.confidence, greaterThanOrEqualTo(.5));
  });

  test('classifies a sentence-case heading separated by whitespace', () {
    final page = PdfPageText.fromChannel([
      line(
        'A paragraph before this section provides enough ordinary text.',
        40,
      ),
      line('A practical approach', 76),
      line('The section begins with a longer explanatory paragraph here.', 108),
    ])!;
    expect(page.headings, contains('A practical approach'));
  });

  test('finds nested numbered sections and multiple headings on one page', () {
    final chapters = findPdfChapters([
      line('4.2 Cache organization', 60),
      line('A paragraph explains the cache organization in detail.', 82),
      line('4.2.1 Associativity', 130),
      line('A second paragraph explains associativity in detail.', 152),
      line('4.3 Memory hierarchy', 205),
    ], 8);
    expect(chapters.map((chapter) => chapter.label), [
      '4.2 Cache organization',
      '4.2.1 Associativity',
      '4.3 Memory hierarchy',
    ]);
    expect(chapters.map((chapter) => chapter.level), [2, 3, 2]);
    expect(chapters.map((chapter) => chapter.page).toSet(), {8});
  });

  test('does not classify a short sentence or caption as a heading', () {
    final page = PdfPageText.fromChannel([
      line('A short sentence.', 40),
      line('Figure 4.2: A representative memory hierarchy.', 62),
      line('Another ordinary sentence ends here.', 84),
    ])!;
    expect(page.headings, isEmpty);
  });

  test('reconstructs prose columns by reading down each column', () {
    final page = PdfPageText.fromChannel([
      line(
        'Left column begins with this long explanatory prose.',
        40,
        right: 280,
      ),
      line(
        'Right column begins with this separate explanatory prose.',
        40,
        x: 320,
        right: 560,
      ),
      line(
        'Left column continues with another complete sentence.',
        58,
        right: 280,
      ),
      line(
        'Right column continues with another complete sentence.',
        58,
        x: 320,
        right: 560,
      ),
      line('Left column finishes its final sentence here.', 76, right: 280),
      line(
        'Right column finishes its final sentence here.',
        76,
        x: 320,
        right: 560,
      ),
    ])!;
    expect(page.layoutType, 'multi-column');
    expect(page.reflowEligible, isTrue);
    expect(
      page.text.indexOf('Left column begins'),
      lessThan(page.text.indexOf('Right column begins')),
    );
    expect(
      page.text.indexOf('Left column finishes'),
      lessThan(page.text.indexOf('Right column begins')),
    );
  });

  test('extracts but preserves the original layout for image pages', () {
    final page = PdfPageText.fromChannel({
      'page': 3,
      'hasGraphics': true,
      'lines': [line('Figure caption remains available to extraction.', 720)],
    })!;
    expect(page.text, contains('Figure caption'));
    expect(page.reflowEligible, isFalse);
    expect(page.fallbackReason, 'native-graphics');
  });

  test('reports the Android extraction fallback without inventing text', () {
    final page = PdfPageText.fromChannel({
      'page': 6,
      'lines': [],
      'hasGraphics': false,
      'fallbackReason': 'android-api-below-35',
    })!;
    expect(page.paragraphs, isEmpty);
    expect(page.reflowEligible, isFalse);
    expect(page.fallbackReason, 'android-api-below-35');
  });

  test('preserves extracted mathematical and Unicode symbols', () {
    final page = PdfPageText.fromChannel('λ ∑xᵢ ≤ n; café — naïve')!;
    expect(page.text, 'λ ∑xᵢ ≤ n; café — naïve');
    expect(page.reflowEligible, isFalse);
  });

  test('profiles body height and spacing robustly across sampled pages', () {
    final samples = [
      for (final page in [0, 4]) ...[
        for (var index = 0; index < 8; index++)
          PdfTypographySample(
            text: 'Representative body text line with enough words to sample.',
            page: page,
            x: 40,
            y: 120 + index * 15,
            right: 520,
            height: 10,
            pageWidth: 600,
            pageHeight: 800,
          ),
        PdfTypographySample(
          text: 'An oversized title line',
          page: page,
          x: 160,
          y: 60,
          right: 440,
          height: 24,
          pageWidth: 600,
          pageHeight: 800,
        ),
        PdfTypographySample(
          text: 'Running title',
          page: page,
          x: 240,
          y: 20,
          right: 360,
          height: 7,
          pageWidth: 600,
          pageHeight: 800,
        ),
      ],
    ];
    final profile = PdfTypographyProfile.fromSamples(samples);
    expect(profile.bodyTextHeight, 10);
    expect(profile.lineSpacing, 15);
    expect(profile.repeatedMarginLabels, contains('Running title'));
  });
}
