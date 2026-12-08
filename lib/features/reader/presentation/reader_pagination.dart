import 'package:material_ui/material_ui.dart';

class ReaderParagraph {
  const ReaderParagraph(
    this.start,
    this.end,
    this.heading, {
    this.subsection = false,
  });
  final int start;
  final int end;
  final bool heading;
  final bool subsection;
}

List<ReaderParagraph> readerParagraphs(
  String text,
  Set<String> headings, {
  Set<String> subsections = const {},
}) {
  var offset = 0;
  return [
    for (final paragraph in text.split('\n\n'))
      ReaderParagraph(
        offset,
        (offset += paragraph.length + 2) - 2,
        headings.contains(paragraph.trim()),
        subsection: subsections.contains(paragraph.trim()),
      ),
  ];
}

TextSpan readerTextSpan(
  String text,
  TextStyle style,
  List<ReaderParagraph> paragraphs, {
  int start = 0,
  int? end,
}) {
  final limit = end ?? text.length;
  final spans = <TextSpan>[];
  var cursor = start;
  for (final paragraph in paragraphs) {
    if (!paragraph.heading ||
        paragraph.end <= start ||
        paragraph.start >= limit) {
      continue;
    }
    final headStart = paragraph.start.clamp(start, limit);
    final headEnd = paragraph.end.clamp(start, limit);
    if (cursor < headStart) {
      spans.add(TextSpan(text: text.substring(cursor, headStart)));
    }
    spans.add(
      TextSpan(
        text: text.substring(headStart, headEnd),
        style: TextStyle(
          fontSize:
              (style.fontSize ?? 20) * (paragraph.subsection ? 1.04 : 1.22),
          letterSpacing: paragraph.subsection ? .7 : null,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    cursor = headEnd;
  }
  if (cursor < limit) spans.add(TextSpan(text: text.substring(cursor, limit)));
  return TextSpan(style: style, children: spans);
}

List<int> paginateReader({
  required String text,
  required TextStyle style,
  required List<ReaderParagraph> paragraphs,
  required Size size,
  required TextScaler scaler,
  required TextDirection direction,
}) {
  if (text.isEmpty || size.width <= 1 || size.height <= 1) return const [0];
  final painter = TextPainter(
    text: readerTextSpan(text, style, paragraphs),
    textDirection: direction,
    textScaler: scaler,
  )..layout(maxWidth: size.width);
  try {
    final lines = <({int offset, double top, double bottom})>[];
    for (final line in painter.computeLineMetrics()) {
      final top = line.baseline - line.ascent;
      final bottom = line.baseline + line.descent;
      final position = painter.getPositionForOffset(
        Offset(line.left + line.width / 2, (top + bottom) / 2),
      );
      final offset = painter.getLineBoundary(position).start;
      if (lines.isEmpty || offset > lines.last.offset) {
        lines.add((offset: offset, top: top, bottom: bottom));
      }
    }
    final starts = [0];
    final headingOffsets = {
      for (final paragraph in paragraphs)
        if (paragraph.heading) paragraph.start,
    };
    var first = 0;
    var paragraphIndex = 0;
    while (first < lines.length - 1) {
      var end = first + 1;
      while (end < lines.length &&
          lines[end].bottom - lines[first].top <= size.height) {
        end++;
      }
      if (end == lines.length) break;

      while (paragraphIndex + 1 < paragraphs.length &&
          paragraphs[paragraphIndex + 1].start <= lines[end].offset) {
        paragraphIndex++;
      }

      // Prefer a nearby paragraph boundary and keep a heading with its text.
      if (paragraphs.isNotEmpty) {
        final paragraph = paragraphs[paragraphIndex];
        for (
          var candidate = end - 1;
          candidate > first && candidate >= end - 3;
          candidate--
        ) {
          final paragraphStart = lines[candidate].offset == paragraph.start;
          final headingStart = headingOffsets.contains(lines[candidate].offset);
          if (paragraphStart || headingStart) {
            end = candidate;
            break;
          }
        }
      }
      if (lines[end].offset >= text.length) break;
      starts.add(lines[end].offset);
      first = end;
    }
    return starts;
  } finally {
    painter.dispose();
  }
}
