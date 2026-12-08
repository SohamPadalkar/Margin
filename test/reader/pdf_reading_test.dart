import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:margin/features/reader/data/open_reading_book.dart';
import 'package:margin/core/theme/app_theme.dart';
import 'package:margin/core/theme/margin_theme.dart';
import 'package:margin/features/reader/presentation/fixed_page_view.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('margin/pdf');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('preserves visible line-end hyphens and blank paragraphs', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'text');
      expect(call.arguments, {'path': 'book.pdf', 'page': 4});
      return 'A read-\nable line\ncontinues here.\n\nThe next paragraph.';
    });
    expect(
      (await readPdfPageText('book.pdf', 4))?.text,
      'A read-able line continues here.\n\nThe next paragraph.',
    );
  });

  test(
    'scans PDF chapters in batches and skips repeated running headings',
    () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'typographySamples') return [];
        expect(call.method, 'chapterLines');
        final first = (call.arguments as Map)['page'];
        return first == 0
            ? [
                [
                  {'text': 'Chapter 1'},
                ],
                [
                  {'text': 'Chapter 1'},
                ],
              ]
            : [
                [
                  {'text': 'Chapter 2'},
                ],
              ];
      });
      final chapters = await readPdfChapters(
        'book.pdf',
        17,
        isActive: () => true,
      );
      expect(chapters.map((chapter) => chapter.label), [
        'Chapter 1',
        'Chapter 2',
      ]);
      expect(chapters.map((chapter) => chapter.page), [0, 16]);
    },
  );

  test('keeps numbered subsections without a detected chapter', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'chapterLines');
      return [
        [
          {'text': '4.2 Cache organization'},
          {'text': '4.2.1 Associativity'},
        ],
      ];
    });
    final chapters = await readPdfChapters(
      'textbook.pdf',
      1,
      isActive: () => true,
    );
    expect(chapters.map((chapter) => chapter.label), [
      '4.2 Cache organization',
      '4.2.1 Associativity',
    ]);
    expect(chapters.map((chapter) => chapter.page), [0, 0]);
    expect(chapters.map((chapter) => chapter.level), [2, 3]);
  });

  testWidgets('double tap zooms and another double tap resets', (tester) async {
    final bytes = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aQZkAAAAASUVORK5CYII=',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(MarginTheme.midnight),
        home: Scaffold(
          body: FixedPageImage(
            bytes: bytes,
            themed: true,
            onToggleControls: () {},
          ),
        ),
      ),
    );
    final image = find.byType(InteractiveViewer);
    final transform = tester
        .widget<InteractiveViewer>(image)
        .transformationController!;
    Future<void> doubleTap() async {
      final target = tester.getCenter(image);
      await tester.tapAt(target);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tapAt(target);
      await tester.pump(const Duration(milliseconds: 350));
    }

    expect(find.byType(ColorFiltered), findsOneWidget);
    await doubleTap();
    expect(transform.value.getMaxScaleOnAxis(), 2.5);
    await doubleTap();
    expect(transform.value.getMaxScaleOnAxis(), 1);
  });

  test('signals original layout fallback when the page has no text', () async {
    messenger.setMockMethodCallHandler(channel, (_) async => '  ');
    expect(await readPdfPageText('scanned.pdf', 0), isNull);
  });
}
