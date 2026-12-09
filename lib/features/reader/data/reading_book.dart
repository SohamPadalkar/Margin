import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;
import 'package:path/path.dart' as p;
import 'package:xml/xml.dart';

const bookFormats = ['epub', 'txt', 'md', 'html', 'htm', 'fb2', 'docx', 'cbz'];
const maxBookBytes = 80 * 1024 * 1024;
const maxComicBytes = 1024 * 1024 * 1024;
const _maxComicPageBytes = 32 * 1024 * 1024;

class ReadingSection {
  const ReadingSection(
    this.title, {
    this.text = '',
    this.comicEntry,
    this.pdfPage,
  });
  final String title;
  final String text;
  final String? comicEntry;
  final int? pdfPage;
}

class ReadingBook {
  const ReadingBook(this.title, this.author, this.sections);
  final String title;
  final String author;
  final List<ReadingSection> sections;

  static ReadingBook load(String path, String filename) {
    final title = p.basenameWithoutExtension(filename);
    final format = p.extension(path).toLowerCase();
    final file = File(path);
    if (format == '.cbz') {
      if (file.lengthSync() > maxComicBytes) {
        throw const FormatException('Choose a CBZ up to 1 GB.');
      }
      return _withComicArchive(path, (archive) => _comic(archive, title));
    }
    if (file.lengthSync() > maxBookBytes) {
      throw const FormatException('This version supports files up to 80 MB.');
    }
    final bytes = file.readAsBytesSync();
    final book = switch (format) {
      '.epub' => _epub(_archive(bytes), title),
      '.docx' => _word(_archive(bytes), title),
      '.fb2' => _fiction(XmlDocument.parse(_decode(bytes)), title),
      '.html' || '.htm' => _textBook(title, _htmlText(_decode(bytes))),
      '.txt' || '.md' => _textBook(title, _decode(bytes)),
      _ => throw const FormatException('Unsupported book format.'),
    };
    if (book.sections.isEmpty) {
      throw const FormatException('This book has no readable content.');
    }
    return book;
  }
}

ReadingBook _textBook(String title, String text) =>
    ReadingBook(title, 'Unknown author', _sections('', text));

List<ReadingSection> _sections(String title, String content) {
  final text = content.trim();
  return text.isEmpty ? [] : [ReadingSection(title, text: text)];
}

String _decode(List<int> bytes) {
  if (bytes.length >= 2 &&
      ((bytes[0] == 255 && bytes[1] == 254) ||
          (bytes[0] == 254 && bytes[1] == 255))) {
    final littleEndian = bytes[0] == 255;
    return String.fromCharCodes([
      for (var i = 2; i + 1 < bytes.length; i += 2)
        littleEndian
            ? bytes[i] | bytes[i + 1] << 8
            : bytes[i] << 8 | bytes[i + 1],
    ]);
  }
  return utf8.decode(bytes);
}

Archive _archive(Uint8List bytes) {
  final archive = ZipDecoder().decodeBytes(bytes);
  final total = archive.files.fold<int>(0, (sum, file) => sum + file.size);
  if (total > 240 * 1024 * 1024 || archive.length > 10000) {
    throw const FormatException('The expanded book is too large to open.');
  }
  return archive;
}

List<int> _entry(Archive archive, String path) {
  final file = archive.findFile(path);
  if (file == null || !file.isFile) {
    throw const FormatException('The book archive is incomplete.');
  }
  return file.content;
}

Iterable<XmlElement> _elements(XmlNode root, String name) => root.descendants
    .whereType<XmlElement>()
    .where((node) => node.localName == name);

String? _value(XmlNode root, String name) {
  final value = _elements(root, name).firstOrNull?.innerText.trim();
  return value == null || value.isEmpty ? null : value;
}

ReadingBook _epub(Archive archive, String fallback) {
  final container = XmlDocument.parse(
    _decode(_entry(archive, 'META-INF/container.xml')),
  );
  final packagePath = _elements(
    container,
    'rootfile',
  ).firstOrNull?.getAttribute('full-path');
  if (packagePath == null) {
    throw const FormatException('The EPUB has no package document.');
  }
  final manifest = XmlDocument.parse(_decode(_entry(archive, packagePath)));
  final items = {
    for (final item in _elements(manifest, 'item'))
      item.getAttribute('id'): item,
  };
  final sections = <ReadingSection>[];
  for (final reference in _elements(manifest, 'itemref')) {
    if (reference.getAttribute('linear') == 'no') continue;
    final item = items[reference.getAttribute('idref')];
    final href = item?.getAttribute('href');
    final media = item?.getAttribute('media-type');
    if (href == null ||
        (media != 'application/xhtml+xml' && media != 'text/html')) {
      continue;
    }
    final uri = Uri.parse(href);
    if (uri.hasScheme || uri.hasAuthority) continue;
    final entryPath = p.posix.normalize(
      p.posix.join(p.posix.dirname(packagePath), Uri.decodeComponent(uri.path)),
    );
    final source = _decode(_entry(archive, entryPath));
    final heading = html.parse(source).querySelector('h1, h2, h3')?.text.trim();
    sections.addAll(
      _sections(
        heading == null || heading.isEmpty
            ? 'Section ${sections.length + 1}'
            : heading,
        _htmlText(source),
      ),
    );
  }
  return ReadingBook(
    _value(manifest, 'title') ?? fallback,
    _value(manifest, 'creator') ?? 'Unknown author',
    sections,
  );
}

String _htmlText(String source) {
  final document = html.parse(source);
  for (final node in document.querySelectorAll(
    'script, style, nav, iframe, template, noscript, svg, [hidden]',
  )) {
    node.remove();
  }
  for (final node in document.querySelectorAll(
    'p, div, blockquote, li, h1, h2, h3, h4, h5, h6, tr, section, pre, hr',
  )) {
    node.append(dom.Text('\u2029'));
  }
  for (final node in document.querySelectorAll('br')) {
    node.replaceWith(dom.Text('\u2028'));
  }
  return (document.body?.text ?? '')
      .split('\u2029')
      .map(
        (line) => line
            .replaceAll(RegExp(r'[ \t\r\n]+'), ' ')
            .replaceAll('\u2028', '\n')
            .trim(),
      )
      .where((line) => line.isNotEmpty)
      .join('\n\n');
}

ReadingBook _fiction(XmlDocument document, String fallback) {
  final metadata = _elements(document, 'title-info').firstOrNull;
  final author = metadata == null
      ? null
      : _elements(metadata, 'author').firstOrNull;
  final name = author == null
      ? ''
      : [
          _value(author, 'first-name'),
          _value(author, 'middle-name'),
          _value(author, 'last-name'),
        ].nonNulls.join(' ');
  return ReadingBook(
    metadata == null ? fallback : _value(metadata, 'book-title') ?? fallback,
    name.isEmpty ? 'Unknown author' : name,
    [
      for (final body in _elements(document, 'body'))
        for (final section in body.childElements.where(
          (node) => node.localName == 'section',
        ))
          ..._sections(
            _value(section, 'title') ?? '',
            _elements(section, 'p').map((node) => node.innerText).join('\n\n'),
          ),
    ],
  );
}

ReadingBook _word(Archive archive, String title) {
  final document = XmlDocument.parse(
    _decode(_entry(archive, 'word/document.xml')),
  );
  final paragraphs = _elements(
    document,
    'p',
  ).map((node) => _elements(node, 't').map((run) => run.innerText).join());
  return _textBook(
    title,
    paragraphs.where((text) => text.trim().isNotEmpty).join('\n\n'),
  );
}

T _withComicArchive<T>(String path, T Function(Archive) read) {
  final input = InputFileStream(path);
  try {
    final archive = ZipDecoder().decodeStream(input, throwOnError: true);
    if (archive.length > 10000) {
      throw const FormatException('This CBZ contains too many entries.');
    }
    return read(archive);
  } on ArchiveException {
    throw const FormatException(
      'This CBZ is damaged or cannot be opened as a ZIP archive.',
    );
  } finally {
    input.closeSync();
  }
}

Uint8List loadComicPage(String path, String entry) =>
    _withComicArchive(path, (archive) {
      final file = archive.findFile(entry);
      if (file == null ||
          !file.isFile ||
          file.size <= 0 ||
          file.size > _maxComicPageBytes) {
        throw const FormatException(
          'This comic page is missing or is too large to open.',
        );
      }
      return file.content;
    });

ReadingBook _comic(Archive archive, String title) {
  final images = archive.files
      .where(
        (file) =>
            file.isFile &&
            file.size > 0 &&
            !file.name
                .replaceAll('\\', '/')
                .split('/')
                .any((part) => part.startsWith('.') || part == '__MACOSX') &&
            const [
              '.jpg',
              '.jpeg',
              '.png',
              '.webp',
              '.gif',
              '.bmp',
            ].contains(p.extension(file.name).toLowerCase()),
      )
      .toList();
  if (images.isEmpty) {
    throw const FormatException('This CBZ has no supported image pages.');
  }
  final digits = RegExp(r'\d+');
  String sortKey(String value) => value.toLowerCase().replaceAllMapped(
    digits,
    (match) => match[0]!.padLeft(16, '0'),
  );
  final keys = {for (final file in images) file.name: sortKey(file.name)};
  images.sort((a, b) {
    final order = keys[a.name]!.compareTo(keys[b.name]!);
    return order == 0 ? a.name.compareTo(b.name) : order;
  });
  return ReadingBook(title, 'Unknown author', [
    for (final (index, file) in images.indexed)
      ReadingSection('Page ${index + 1}', comicEntry: file.name),
  ]);
}
