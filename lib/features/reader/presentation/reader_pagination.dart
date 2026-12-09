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
  // Bound each native layout even when an EPUB spine item holds many chapters.
  const layoutWindow = 4096;
  final starts = [0];
  final headingOffsets = {
    for (final paragraph in paragraphs)
      if (paragraph.heading) paragraph.start,
  };
  var paragraphIndex = 0;
  while (true) {
    final start = starts.last;
    var limit = (start + layoutWindow).clamp(start, text.length);
    if (limit < text.length && (text.codeUnitAt(limit) & 0xfc00) == 0xdc00) {
      limit--;
    }
    final painter = TextPainter(
      text: readerTextSpan(text, style, paragraphs, start: start, end: limit),
      textDirection: direction,
      textScaler: scaler,
    );
    try {
      painter.layout(maxWidth: size.width);
      final lines = painter.computeLineMetrics();

      // Resolving a line's character offset requires a native text hit test.
      // Only do that for lines near a page break.
      int offsetAt(int index) {
        final line = lines[index];
        final top = line.baseline - line.ascent;
        final bottom = line.baseline + line.descent;
        final position = painter.getPositionForOffset(
          Offset(line.left + line.width / 2, (top + bottom) / 2),
        );
        return start + painter.getLineBoundary(position).start;
      }

      var first = 0;
      while (first < lines.length - 1) {
        final top = lines[first].baseline - lines[first].ascent;
        var end = first + 1;
        while (end < lines.length &&
            lines[end].baseline + lines[end].descent - top <= size.height) {
          end++;
        }
        if (end == lines.length) break;

        var offset = offsetAt(end);
        while (offset <= starts.last && end + 1 < lines.length) {
          end++;
          offset = offsetAt(end);
        }
        if (offset <= starts.last || offset >= limit) break;

        while (paragraphIndex + 1 < paragraphs.length &&
            paragraphs[paragraphIndex + 1].start <= offset) {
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
            final candidateOffset = offsetAt(candidate);
            if (candidateOffset <= starts.last) continue;
            final paragraphStart = candidateOffset == paragraph.start;
            final headingStart = headingOffsets.contains(candidateOffset);
            if (paragraphStart || headingStart) {
              end = candidate;
              offset = candidateOffset;
              break;
            }
          }
        }
        starts.add(offset);
        first = end;
      }
    } finally {
      painter.dispose();
    }
    if (limit == text.length) return starts;
    // Re-layout the unfinished last page in the next window. A tall viewport
    // may fit the entire window, so guarantee forward progress in that case.
    if (starts.last == start) starts.add(limit);
  }
}
