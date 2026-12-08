import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:margin/features/reader/data/reading_book.dart';

void main() {
  late Directory directory;
  setUp(
    () => directory = Directory.systemTemp.createTempSync('margin-reader-'),
  );
  tearDown(() => directory.deleteSync(recursive: true));

  ReadingBook open(String name, List<int> bytes) {
    final file = File.fromUri(directory.uri.resolve(name))
      ..writeAsBytesSync(bytes);
    return ReadingBook.load(file.path, name);
  }

  List<int> zip(Map<String, String> entries) {
    final archive = Archive();
    for (final entry in entries.entries) {
      final bytes = utf8.encode(entry.value);
      archive.addFile(ArchiveFile(entry.key, bytes.length, bytes));
    }
    return ZipEncoder().encode(archive);
  }

  test('uses EPUB spine order and resolves escaped local paths', () {
    final book = open(
      'sample.epub',
      zip({
        'META-INF/container.xml': '<container><rootfiles><rootfile full-path="OPS/book.opf"/></rootfiles></container>',
        'OPS/book.opf': '''
<package xmlns:dc="http://purl.org/dc/elements/1.1/">
  <metadata><dc:title>Margin sample</dc:title><dc:creator>Test Author</dc:creator></metadata>
  <manifest>
    <item id="b" media-type="application/xhtml+xml" href="part%202.xhtml"/>
    <item id="a" media-type="application/xhtml+xml" href="part1.xhtml"/>
  </manifest>
  <spine><itemref idref="a"/><itemref idref="b"/></spine>
</package>
''',
        'OPS/part1.xhtml':
            '<h1>First</h1><p>One <em>word</em>.</p><script>ignore me</script>',
        'OPS/part 2.xhtml': '<h1>Second</h1><p>Another paragraph.</p>',
      }),
    );
    expect(book.title, 'Margin sample');
    expect(book.author, 'Test Author');
    expect(book.sections.map((section) => section.title), ['First', 'Second']);
    expect(book.sections.first.text, 'First\n\nOne word.');
  });

  test('opens UTF-16 plain text and rejects empty content', () {
    expect(
      open('sample.txt', [255, 254, 72, 0, 105, 0]).sections.single.text,
      'Hi',
    );
    expect(() => open('empty.txt', []), throwsFormatException);
  });

  test('extracts DOCX text runs and keeps paragraph breaks', () {
    final book = open(
      'sample.docx',
      zip({
        'word/document.xml':
            '<w:document xmlns:w="urn:word"><w:body>'
            '<w:p><w:r><w:t>Hello </w:t></w:r><w:r><w:t>world</w:t></w:r></w:p>'
            '<w:p><w:r><w:t>Next</w:t></w:r></w:p></w:body></w:document>',
      }),
    );
    expect(book.sections.single.text, 'Hello world\n\nNext');
  });

  test('sorts comic pages numerically', () {
    final book = open(
      'sample.cbz',
      zip({'10.jpg': 'ten', '2.jpg': 'two', 'README': 'skip'}),
    );
    expect(book.sections.map((section) => utf8.decode(section.image!)), [
      'two',
      'ten',
    ]);
  });
}
