class PdfTypographySample {
  const PdfTypographySample({
    required this.text,
    required this.page,
    this.x,
    this.y,
    this.right,
    this.height,
    this.pageWidth,
    this.pageHeight,
  });

  final String text;
  final int page;
  final double? x;
  final double? y;
  final double? right;
  final double? height;
  final double? pageWidth;
  final double? pageHeight;

  factory PdfTypographySample.fromChannel(Map<Object?, Object?> raw) =>
      PdfTypographySample(
        text: raw['text'] as String? ?? '',
        page: (raw['page'] as num?)?.toInt() ?? 0,
        x: (raw['x'] as num?)?.toDouble(),
        y: (raw['y'] as num?)?.toDouble(),
        right: (raw['right'] as num?)?.toDouble(),
        height: (raw['height'] as num?)?.toDouble(),
        pageWidth: (raw['pageWidth'] as num?)?.toDouble(),
        pageHeight: (raw['pageHeight'] as num?)?.toDouble(),
      );
}

class PdfTypographyProfile {
  const PdfTypographyProfile({
    required this.bodyTextHeight,
    required this.lineSpacing,
    required this.firstLineIndent,
    required this.centeredLineFraction,
    required this.repeatedMarginLabels,
    required this.repeatedHeadingStyles,
  });

  final double? bodyTextHeight;
  final double? lineSpacing;
  final double? firstLineIndent;
  final double centeredLineFraction;
  final Set<String> repeatedMarginLabels;
  final Set<String> repeatedHeadingStyles;

  bool matchesRepeatedHeadingStyle({
    required double? height,
    required double? x,
    required double? right,
    required double? pageWidth,
  }) {
    final body = bodyTextHeight;
    if (body == null || pageWidth == null) return false;
    return repeatedHeadingStyles.contains(
      _headingStyleKey(height, x, right, pageWidth, body),
    );
  }

  factory PdfTypographyProfile.fromSamples(
    Iterable<PdfTypographySample> source,
  ) {
    final samples = source.where((sample) => sample.text.trim().isNotEmpty);
    final pages = <int, List<PdfTypographySample>>{};
    for (final sample in samples) {
      pages.putIfAbsent(sample.page, () => []).add(sample);
    }

    final bodyLines = [
      for (final sample in samples)
        if (sample.height case final double height)
          if (height > 0 &&
              sample.text.trim().length >= 28 &&
              RegExp(r'\p{L}', unicode: true).hasMatch(sample.text))
            height,
    ];
    final bodyHeight = _robustMedian(bodyLines);

    final lineSpacings = <double>[];
    final indents = <double>[];
    var centered = 0;
    var alignmentSamples = 0;
    final margins = <String, Set<int>>{};
    final headingStyles = <String, Set<int>>{};
    for (final entry in pages.entries) {
      final lines = entry.value
        ..sort((a, b) {
          final ay = a.y;
          final by = b.y;
          if (ay == null || by == null) return 0;
          return ay.compareTo(by);
        });
      PdfTypographySample? previousBody;
      final leftPositions = <double>[];
      for (final line in lines) {
        final text = line.text.trim();
        final y = line.y;
        final height = line.height;
        if (line.pageHeight case final double pageHeight) {
          if (y != null &&
              (y < pageHeight * .08 || y > pageHeight * .92) &&
              text.length <= 70 &&
              text.isNotEmpty) {
            margins.putIfAbsent(text, () => <int>{}).add(entry.key);
          }
        }
        if (line.x case final double x) {
          if (text.length >= 28 && height != null && height > 0) {
            leftPositions.add(x);
          } else if (text.length >= 3 &&
              text.length <= 90 &&
              line.pageWidth != null) {
            final width = line.pageWidth!;
            alignmentSamples++;
            if ((x + (line.right ?? x) - width).abs() <= width * .12) {
              centered++;
            }
            if (height != null &&
                height > 0 &&
                !RegExp(r'[.!?…][”’)\]]*$').hasMatch(text) &&
                y != null &&
                line.pageHeight != null &&
                y > line.pageHeight! * .08 &&
                y < line.pageHeight! * .92) {
              final key = _headingStyleKey(
                height,
                x,
                line.right,
                width,
                bodyHeight ?? height,
              );
              headingStyles.putIfAbsent(key, () => <int>{}).add(entry.key);
            }
          }
        }
        final previousY = previousBody?.y;
        if (bodyHeight != null &&
            height != null &&
            (height - bodyHeight).abs() <= bodyHeight * .18 &&
            y != null &&
            previousY != null) {
          final spacing = y - previousY;
          if (spacing >= bodyHeight * .8 && spacing <= bodyHeight * 3) {
            lineSpacings.add(spacing);
          }
        }
        if (text.length >= 28 &&
            height != null &&
            (bodyHeight == null ||
                (height - bodyHeight).abs() <= bodyHeight * .18)) {
          previousBody = line;
        }
      }
      if (leftPositions.length > 1) {
        final baseline = _robustMedian(leftPositions);
        if (baseline != null) {
          for (final x in leftPositions) {
            if (x - baseline > (bodyHeight ?? 1) * .75 &&
                x - baseline < (bodyHeight ?? 1) * 3) {
              indents.add(x - baseline);
            }
          }
        }
      }
    }

    return PdfTypographyProfile(
      bodyTextHeight: bodyHeight,
      lineSpacing: _robustMedian(lineSpacings),
      firstLineIndent: _robustMedian(indents),
      centeredLineFraction: alignmentSamples == 0
          ? 0
          : centered / alignmentSamples,
      repeatedMarginLabels: {
        for (final entry in margins.entries)
          if (entry.value.length >= 2) entry.key,
      },
      repeatedHeadingStyles: {
        for (final entry in headingStyles.entries)
          if (entry.value.length >= 2) entry.key,
      },
    );
  }
}

String _headingStyleKey(
  double? height,
  double? x,
  double? right,
  double width,
  double bodyHeight,
) {
  final heightBand = height == null || bodyHeight <= 0
      ? 'unknown'
      : ((height / bodyHeight) * 4).round().toString();
  final center = x == null || right == null
      ? false
      : ((x + right) / 2 - width / 2).abs() <= width * .1;
  final indentBand = x == null ? 'unknown' : (x / width * 10).round();
  return '$heightBand:${center ? 'center' : 'left'}:$indentBand';
}

double? _robustMedian(List<double> values) {
  if (values.isEmpty) return null;
  final ordered = [...values]..sort();
  final median = ordered[ordered.length ~/ 2];
  if (ordered.length < 5) return median;
  final deviations = ordered.map((value) => (value - median).abs()).toList()
    ..sort();
  final mad = deviations[deviations.length ~/ 2];
  if (mad == 0) return median;
  final filtered = ordered
      .where((value) => (value - median).abs() <= mad * 3.5)
      .toList();
  return filtered.isEmpty ? median : filtered[filtered.length ~/ 2];
}
