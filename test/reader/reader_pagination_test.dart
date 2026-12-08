import 'package:flutter_test/flutter_test.dart';
import 'package:margin/features/reader/presentation/reader_pagination.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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
