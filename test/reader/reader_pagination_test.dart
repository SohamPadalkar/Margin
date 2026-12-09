import 'package:flutter_test/flutter_test.dart';
import 'package:margin/features/reader/presentation/reader_pagination.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('keeps page offsets valid across a long EPUB section', () {
    final text = List.filled(
      900,
      'A reader can turn the page and reopen the same passage later. '
      'Long EPUB spine items can contain many paragraphs. 📖',
    ).join('\n\n');
    final pages = paginateReader(
      text: text,
      style: const TextStyle(fontSize: 20, height: 1.65),
      paragraphs: readerParagraphs(text, const {}),
      size: const Size(315, 660),
      scaler: TextScaler.noScaling,
      direction: TextDirection.ltr,
    );

    expect(pages.first, 0);
    expect(pages.length, greaterThan(100));
    expect(pages, orderedEquals(pages.toSet().toList()..sort()));
    expect(pages.last, lessThan(text.length));
    expect(
      pages,
      everyElement(
        predicate<int>((offset) {
          return (text.codeUnitAt(offset) & 0xfc00) != 0xdc00;
        }),
      ),
    );
  });

  test('moves a heading with its first body lines and retains every character', () {
    const text =
        'First line.\nSecond line.\n\nNew Heading\n\nFirst body line.\nSecond body line.';
    const style = TextStyle(fontSize: 14, height: 1.2);
    final paragraphs = readerParagraphs(text, {'New Heading'});
    final firstHeading = text.indexOf('New Heading');
    final pages = paginateReader(
      text: text,
      style: style,
      paragraphs: paragraphs,
      size: const Size(350, 77),
      scaler: TextScaler.noScaling,
      direction: TextDirection.ltr,
    );
    expect(pages, contains(firstHeading));
    final slices = [
      for (final (index, start) in pages.indexed)
        readerTextSpan(
          text,
          style,
          paragraphs,
          start: start,
          end: index + 1 < pages.length ? pages[index + 1] : text.length,
        ).toPlainText(),
    ];
    expect(slices.join(), text);
    expect(slices.first, isNot(contains('New Heading')));
  });
}
