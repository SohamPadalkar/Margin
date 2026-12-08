import 'package:flutter_test/flutter_test.dart';
import 'package:margin/features/reader/data/pdf_reflow.dart';

Map<String, Object> line(
  String text,
  double y, {
  double x = 40,
  double right = 200,
}) => {'text': text, 'x': x, 'y': y, 'right': right, 'height': 10};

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
    expect(PdfPageText.fromChannel(grid), isNull);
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
    ]);
    expect(chapters.map((chapter) => chapter.page), [64, 28]);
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
    expect(PdfPageText.fromChannel('Unknown \uE001 glyph'), isNull);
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
}
