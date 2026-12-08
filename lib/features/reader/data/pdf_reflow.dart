import 'dart:math' as math;

class PdfChapter {
  const PdfChapter(this.label, this.page, {this.isSubsection = false});
  final String label;
  final int page;
  final bool isSubsection;
}

class PdfPageText {
  const PdfPageText(
    this.paragraphs, {
    this.headings = const {},
    this.marginLabels = const {},
  });
  final List<String> paragraphs;
  final Set<String> headings;
  final Set<String> marginLabels;
  String get text => paragraphs.join('\n\n');

  static PdfPageText? fromChannel(Object? raw) {
    final lines = switch (raw) {
      String value => _sectionLines([
        _Line(_normalize(value), null, null, null, null, null, null),
      ]),
      List<Object?> values => _sectionLines(_lines(values)),
      _ => const <_Line>[],
    };
    if (_hasColumnGrid(lines)) return null;
    final headings = _headingLines(lines);
    final marginLabels = {
      for (final line in lines)
        if (_isMarginLabel(line)) line.text.trim(),
    };
    final paragraphs = _layoutParagraphs(lines, headings);
    if (paragraphs.isEmpty || paragraphs.any(_unreadable.hasMatch)) return null;
    return PdfPageText(
      paragraphs,
      headings: {...headings, ...paragraphs.where(isPdfHeading)},
      marginLabels: marginLabels,
    );
  }
}

class _Line {
  const _Line(
    this.text,
    this.x,
    this.y,
    this.right,
    this.height,
    this.pageWidth,
    this.pageHeight,
  );
  final String text;
  final double? x;
  final double? y;
  final double? right;
  final double? height;
  final double? pageWidth;
  final double? pageHeight;

  factory _Line.read(Map<Object?, Object?> raw) => _Line(
    _normalize(raw['text'] as String),
    (raw['x'] as num?)?.toDouble(),
    (raw['y'] as num?)?.toDouble(),
    (raw['right'] as num?)?.toDouble(),
    (raw['height'] as num?)?.toDouble(),
    (raw['pageWidth'] as num?)?.toDouble(),
    (raw['pageHeight'] as num?)?.toDouble(),
  );
}

final _unreadable = RegExp(r'[\uFFFD\uE000-\uF8FF]');
final _wordHyphen = RegExp(r'\p{L}-$', unicode: true);
final _lowercase = RegExp(r'^\p{Ll}', unicode: true);
final _sentenceEnd = RegExp(r'[.!?…:;][”’)\]]*$');
final _ornament = RegExp(r'^(?:[*•✦❦·■▪]\s*){1,8}$');
final _chapterHeading = RegExp(
  r'^(?:(?:chapter|part|book)\s+(?:[ivxlcdm]+|\d{1,4}|one|two|three|four|five|six|seven|eight|nine|ten)(?:\s*[:·–—.-]\s*\S.{0,85})?|prologue|epilogue|interlude|introduction|appendix(?:\s+[A-Z0-9]+)?)$',
  caseSensitive: false,
);

String _normalize(String text) {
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

List<_Line> _lines(List<Object?> values) {
  final merged = <_Line>[];
  for (final value in values.whereType<Map<Object?, Object?>>()) {
    if (value['text'] is! String) continue;
    final line = _Line.read(value);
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
        _lowercase.hasMatch(line.text.trimLeft());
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
      merged[merged.length - 1] = _Line(
        [previous.text.trimRight(), line.text.trimLeft()].join(space),
        previous.x,
        previous.y,
        line.right,
        isDropCap ? height : math.max(height, previous.height ?? height),
        line.pageWidth,
        line.pageHeight,
      );
    } else {
      merged.add(line);
    }
  }
  return merged.where((line) {
    final height = line.pageHeight;
    final y = line.y;
    final folio = RegExp(r'^(?:\d{1,4}|[ivxlcdm]{1,8})$', caseSensitive: false);
    return height == null ||
        y == null ||
        (y > height * .065 && y < height * .92) ||
        !folio.hasMatch(line.text.trim()) ||
        (y < height * .065 &&
            line.x != null &&
            line.pageWidth != null &&
            (line.x! / line.pageWidth! - .5).abs() < .12);
  }).toList();
}

String _join(String left, String right) =>
    _wordHyphen.hasMatch(left) && _lowercase.hasMatch(right)
    ? [left.substring(0, left.length - 1), right].join()
    : '$left $right';

bool isPdfHeading(String value) =>
    _chapterHeading.hasMatch(value) ||
    RegExp(r'^Chapter\s+\d+\s+[A-Z][^.!?]{2,85}$').hasMatch(value);

final _chapterNumber = RegExp(r'^\d{1,2}$');
final _numberedTitle = RegExp(r'^\d{1,2}\s+[A-Z][^.!?]{2,75}$');
final _mixedTitle = RegExp(r'^[A-Z][^.!?]{2,75}$');
final _capsPrefix = RegExp(
  r"^(?:[A-Z][A-Z’'-]+|[AI])(?:\s+(?:[A-Z][A-Z’'-]+|[AI])){1,11}(?=\s|$)",
);

bool isPdfSubsection(String value) =>
    !isPdfHeading(value) &&
    value.length <= 85 &&
    _capsPrefix.stringMatch(value) == value &&
    RegExp(r'[A-Z]{2,}\s+.*[A-Z]{2,}').hasMatch(value);

List<_Line> _sectionLines(List<_Line> lines) {
  final rows = <_Line>[
    for (final line in lines)
      for (final row in line.text.split('\n'))
        _Line(
          row,
          line.x,
          line.text.contains('\n') ? null : line.y,
          line.right,
          line.height,
          line.pageWidth,
          line.pageHeight,
        ),
  ];
  final result = <_Line>[];
  for (var i = 0; i < rows.length; i++) {
    final row = rows[i];
    var text = row.text.trim();
    _Line withText(String value) => _Line(
      value,
      row.x,
      row.y,
      row.right,
      row.height,
      row.pageWidth,
      row.pageHeight,
    );

    if (i < 5 && _chapterNumber.hasMatch(text)) {
      final following = rows
          .skip(i + 1)
          .where((row) => row.text.trim().isNotEmpty)
          .take(2)
          .toList();
      if (following.length == 2 &&
          _mixedTitle.hasMatch(following[0].text.trim()) &&
          _splitSubsection(following[1].text.trim()) != null) {
        result.add(withText('Chapter $text · ${following[0].text.trim()}'));
        i = rows.indexOf(following[0], i + 1);
        continue;
      }
    }

    if (i < 5) {
      final chapter = RegExp(
        r'^(\d{1,2})\s+([A-Z].{2,75}?)\s+(?=(?:[AI]\s+)?[A-Z]{2})',
      ).firstMatch(text);
      if (chapter != null &&
          _numberedTitle.hasMatch(chapter[0]!.trim()) &&
          _splitSubsection(text.substring(chapter.end)) != null) {
        result.add(withText('Chapter ${chapter[1]} · ${chapter[2]}'));
        text = text.substring(chapter.end);
      } else if (_numberedTitle.hasMatch(text)) {
        final next = rows
            .skip(i + 1)
            .where((row) => row.text.trim().isNotEmpty)
            .firstOrNull;
        if (next != null && _splitSubsection(next.text.trim()) != null) {
          final space = text.indexOf(' ');
          result.add(
            withText(
              'Chapter ${text.substring(0, space)} · ${text.substring(space + 1)}',
            ),
          );
          continue;
        }
      }
    }

    final section = _splitSubsection(text);
    if (section == null) {
      result.add(row);
    } else {
      result.add(withText(section.$1));
      if (section.$2.isNotEmpty) result.add(withText(section.$2));
    }
  }
  return result;
}

(String, String)? _splitSubsection(String text) {
  var heading = _capsPrefix.stringMatch(text);
  if (heading == null) return null;
  var body = text.substring(heading.length).trimLeft();
  if (body.isNotEmpty && RegExp(r' [AI]$').hasMatch(heading)) {
    body = '${heading[heading.length - 1]} $body';
    heading = heading.substring(0, heading.length - 2);
  }
  if (!isPdfSubsection(heading) ||
      (body.isNotEmpty && !RegExp(r'^[A-Z“][a-zA-Z“ ]*[a-z]').hasMatch(body))) {
    return null;
  }
  return (heading, body);
}

bool _standalone(String value) =>
    isPdfHeading(value) || isPdfSubsection(value) || _ornament.hasMatch(value);

List<String> _plainParagraphs(String input) {
  final result = <String>[];
  var current = '';
  for (final row in _normalize(input).split('\n')) {
    final line = row.trim();
    if (line.isEmpty || _standalone(line)) {
      if (current.isNotEmpty) result.add(current);
      current = '';
      if (line.isNotEmpty) result.add(line);
    } else {
      current = current.isEmpty ? line : _join(current, line);
    }
  }
  if (current.isNotEmpty) result.add(current);
  return result;
}

List<String> _layoutParagraphs(List<_Line> lines, Set<String> headings) {
  final baselineStep = _median([
    for (var i = 1; i < lines.length; i++)
      if (_typicalStep(lines[i - 1], lines[i]) case final double step) step,
  ]);
  bool standalone(String value) =>
      _standalone(value) || headings.contains(value);
  final result = <String>[];
  _Line? previous;
  var current = '';
  for (final line in lines) {
    final parts = _plainParagraphs(line.text);
    if (parts.isEmpty) {
      if (current.isNotEmpty) result.add(current);
      current = '';
      previous = null;
      continue;
    }
    final height = previous?.height;
    final y = previous?.y;
    final x = previous?.x;
    final blockBreak =
        height != null &&
        height > 0 &&
        ((y != null &&
                line.y != null &&
                (line.y! - y > (baselineStep ?? height * 1.5) * 1.35 ||
                    line.y! < y - height * 0.5)) ||
            (x != null &&
                line.x != null &&
                line.x! - x > height * 0.85 &&
                (previous?.right == null ||
                    line.right == null ||
                    line.right! >= previous!.right! - height * 2)));
    if (current.isNotEmpty &&
        (blockBreak || standalone(parts.first) || _isMarginLabel(line))) {
      result.add(current);
      current = '';
    }
    current = current.isEmpty ? parts.first : _join(current, parts.first);
    for (final part in parts.skip(1)) {
      result.add(current);
      current = part;
    }
    if (standalone(parts.last) || _isMarginLabel(line)) {
      result.add(current);
      current = '';
    }
    previous = line;
  }
  if (current.isNotEmpty) result.add(current);
  return result;
}

bool _continues(PdfPageText? before, PdfPageText? after) {
  // Keep at least one paragraph anchored to each original PDF page.
  if (before == null || after == null || after.paragraphs.length < 2) {
    return false;
  }
  final last = before.paragraphs.last;
  final first = after.paragraphs.first;
  return last.length >= 24 &&
      !_standalone(last) &&
      !before.headings.contains(last) &&
      !after.headings.contains(first) &&
      !_sentenceEnd.hasMatch(last) &&
      _lowercase.hasMatch(first);
}

String reflowPdfPage(
  PdfPageText current, {
  PdfPageText? before,
  PdfPageText? after,
}) {
  final readingPage = _withoutRepeatedMargins(current, [before, after]);
  final preceding = before == null
      ? null
      : _withoutRepeatedMargins(before, [current]);
  final following = after == null
      ? null
      : _withoutRepeatedMargins(after, [current]);
  final paragraphs = readingPage.paragraphs
      .skip(_continues(preceding, readingPage) ? 1 : 0)
      .toList();
  if (_continues(readingPage, following)) {
    paragraphs[paragraphs.length - 1] = _join(
      paragraphs.last,
      following!.paragraphs.first,
    );
  }
  return paragraphs.join('\n\n');
}

PdfChapter? findPdfChapter(List<Object?> runs, int page) {
  final lines = _sectionLines(
    _lines(
      runs
          .where((run) => run is Map && !run.containsKey('destination'))
          .toList(),
    ),
  );
  final rows = lines
      .expand((line) => line.text.split('\n'))
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .take(16)
      .toList();
  if (rows.any(
        RegExp(r'^(?:table of )?contents$', caseSensitive: false).hasMatch,
      ) ||
      rows.any(RegExp(r'\.{3,}\s*\d+$').hasMatch)) {
    return null;
  }
  final headings = rows.where(isPdfHeading).toList();
  if (headings.isNotEmpty) return PdfChapter(headings.first, page);

  final prominent = _headingLines(lines);
  final visual = <String>{
    for (final line in lines)
      if (rows.contains(line.text.trim()) &&
          prominent.contains(line.text.trim()) &&
          !isPdfSubsection(line.text.trim()) &&
          (line.pageHeight == null ||
              (line.y != null && line.y! <= line.pageHeight! * .4)))
        line.text.trim(),
  };
  return visual.length == 1 ? PdfChapter(visual.single, page) : null;
}

List<PdfChapter> pdfSubsections(List<Object?> runs, int page) {
  final lines = _sectionLines(
    _lines(
      runs
          .where((run) => run is Map && !run.containsKey('destination'))
          .toList(),
    ),
  );
  return [
    for (final title
        in lines.map((line) => line.text.trim()).where(isPdfSubsection).toSet())
      PdfChapter(title, page, isSubsection: true),
  ];
}

List<PdfChapter> linkedPdfChapters(
  List<Object?> runs,
  int current,
  int pageCount,
) {
  final links = <PdfChapter>[];
  for (final run in runs.whereType<Map<Object?, Object?>>()) {
    final destination = run['destination'];
    final label = run['text'];
    if (destination is! int ||
        label is! String ||
        destination <= current ||
        destination >= pageCount) {
      continue;
    }
    final stripped = label
        .replaceFirst(RegExp(r'\s+(?:\.{2,}\s*)?\d{1,4}$'), '')
        .trim();
    final title =
        RegExp(
          r'^(?:chapter|part|book)$',
          caseSensitive: false,
        ).hasMatch(stripped)
        ? label.trim()
        : stripped;
    if (isPdfHeading(title) ||
        RegExp(r'^\d{1,2}\.\s+\p{L}', unicode: true).hasMatch(title)) {
      links.add(PdfChapter(title, destination));
    }
  }
  return links;
}

bool _hasColumnGrid(List<_Line> lines) {
  var alignedRows = 0;
  for (var i = 1; i < lines.length; i++) {
    final previous = lines[i - 1];
    final current = lines[i];
    final y = current.y;
    final x = current.x;
    final height = current.height;
    if (y != null &&
        x != null &&
        height != null &&
        previous.y != null &&
        previous.right != null &&
        (y - previous.y!).abs() < height * .5 &&
        x - previous.right! > height * 2.2) {
      alignedRows++;
      if (alignedRows >= 3 && alignedRows * 5 >= lines.length) return true;
    }
  }
  return false;
}

bool _isMarginLabel(_Line line) {
  final y = line.y;
  final height = line.pageHeight;
  final text = line.text.trim();
  return y != null &&
      height != null &&
      (y < height * .08 || y > height * .92) &&
      text.isNotEmpty &&
      text.length <= 70 &&
      !text.contains('\n') &&
      !isPdfHeading(text);
}

PdfPageText _withoutRepeatedMargins(
  PdfPageText page,
  List<PdfPageText?> neighbors,
) {
  final repeated = page.marginLabels.intersection({
    for (final neighbor in neighbors.nonNulls) ...neighbor.marginLabels,
  });
  if (repeated.isEmpty) return page;
  final paragraphs = page.paragraphs
      .where((paragraph) => !repeated.contains(paragraph))
      .toList();
  return paragraphs.isEmpty
      ? page
      : PdfPageText(paragraphs, headings: page.headings);
}

double? _median(List<double> values) {
  if (values.isEmpty) return null;
  values.sort();
  return values[(values.length - 1) ~/ 2];
}

double? _typicalStep(_Line before, _Line after) {
  final y = before.y;
  final nextY = after.y;
  final height = before.height;
  final nextHeight = after.height;
  if (y == null ||
      nextY == null ||
      height == null ||
      nextHeight == null ||
      nextHeight < height * .8 ||
      nextHeight > height * 1.2) {
    return null;
  }
  final delta = nextY - y;
  return delta >= height * .8 && delta <= height * 3 ? delta : null;
}

Set<String> _headingLines(List<_Line> lines) {
  final bodySize = _median([
    for (final line in lines)
      if (line.text.trim().length >= 28)
        if (line.height case final double height)
          if (height > 0) height,
  ]);
  if (bodySize == null) {
    return {
      for (final line in lines)
        if (isPdfHeading(line.text.trim()) || isPdfSubsection(line.text.trim()))
          line.text.trim(),
    };
  }
  final result = <String>{};
  for (final (index, line) in lines.indexed) {
    final text = line.text.trim();
    if (isPdfHeading(text) || isPdfSubsection(text)) {
      result.add(text);
      continue;
    }
    final y = line.y;
    final height = line.height;
    if (y == null ||
        height == null ||
        height < bodySize * 1.22 ||
        text.isEmpty ||
        text.length > 90 ||
        text.contains('\n') ||
        _sentenceEnd.hasMatch(text) ||
        !RegExp(r'\p{L}', unicode: true).hasMatch(text)) {
      continue;
    }
    final before = index > 0 ? lines[index - 1] : null;
    final after = index + 1 < lines.length ? lines[index + 1] : null;
    final gapBefore = before?.y == null
        ? double.infinity
        : y - before!.y! - (before.height ?? bodySize);
    final gapAfter = after?.y == null
        ? double.infinity
        : after!.y! - y - height;
    if (gapBefore >= bodySize * .55 && gapAfter >= bodySize * .55) {
      result.add(text);
    }
  }
  return result;
}
