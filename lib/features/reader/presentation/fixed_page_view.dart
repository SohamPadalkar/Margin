import 'dart:isolate';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../data/open_reading_book.dart';
import '../data/reading_book.dart';

class ComicFixedPage extends StatefulWidget {
  const ComicFixedPage({
    super.key,
    required this.path,
    required this.entry,
    required this.onToggleControls,
    this.onPrevious,
    this.onNext,
  });

  final String path;
  final String entry;
  final VoidCallback onToggleControls;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  State<ComicFixedPage> createState() => _ComicFixedPageState();
}

class _ComicFixedPageState extends State<ComicFixedPage> {
  late final Future<Uint8List> _bytes = _load(widget.path, widget.entry);

  static Future<Uint8List> _load(String path, String entry) =>
      Isolate.run(() => loadComicPage(path, entry));

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List>(
      future: _bytes,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final bytes = snapshot.data;
        if (bytes == null) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('This comic page could not be opened.'),
                if (widget.onNext != null)
                  TextButton(
                    onPressed: widget.onNext,
                    child: const Text('Next page'),
                  ),
              ],
            ),
          );
        }
        return FixedPageImage(
          bytes: bytes,
          limitDecodeSize: true,
          onToggleControls: widget.onToggleControls,
          onPrevious: widget.onPrevious,
          onNext: widget.onNext,
        );
      },
    );
  }
}

class PdfFixedPage extends StatefulWidget {
  const PdfFixedPage({
    super.key,
    required this.path,
    required this.page,
    required this.themed,
    required this.onToggleControls,
    this.onPrevious,
    this.onNext,
  });
  final String path;
  final int page;
  final bool themed;
  final VoidCallback onToggleControls;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  State<PdfFixedPage> createState() => _PdfFixedPageState();
}

class _PdfFixedPageState extends State<PdfFixedPage> {
  late final Future<Uint8List?> _bytes = renderPdfPage(
    widget.path,
    widget.page,
  );

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: _bytes,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final bytes = snapshot.data;
        if (bytes == null) {
          return const Center(
            child: Text('This PDF page could not be displayed.'),
          );
        }
        return FixedPageImage(
          bytes: bytes,
          themed: widget.themed,
          onToggleControls: widget.onToggleControls,
          onPrevious: widget.onPrevious,
          onNext: widget.onNext,
        );
      },
    );
  }
}

class FixedPageImage extends StatefulWidget {
  const FixedPageImage({
    super.key,
    required this.bytes,
    this.themed = false,
    this.limitDecodeSize = false,
    required this.onToggleControls,
    this.onPrevious,
    this.onNext,
  });

  final Uint8List bytes;
  final bool themed;
  final bool limitDecodeSize;
  final VoidCallback onToggleControls;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  State<FixedPageImage> createState() => _FixedPageImageState();
}

class _FixedPageImageState extends State<FixedPageImage> {
  final _transform = TransformationController();
  Offset _doubleTap = Offset.zero;
  int? _swipePointer;
  Offset? _swipeStart;

  @override
  void didUpdateWidget(covariant FixedPageImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.bytes != widget.bytes) _transform.value = Matrix4.identity();
  }

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  void _toggleZoom() {
    if (_transform.value.getMaxScaleOnAxis() > 1.01) {
      _transform.value = Matrix4.identity();
      return;
    }
    const scale = 2.5;
    final zoom = Matrix4.diagonal3Values(scale, scale, scale);
    zoom.setTranslationRaw(
      _doubleTap.dx * (1 - scale),
      _doubleTap.dy * (1 - scale),
      0,
    );
    _transform.value = zoom;
  }

  @override
  Widget build(BuildContext context) {
    final source = MemoryImage(widget.bytes);
    final page = Image(
      image: widget.limitDecodeSize
          ? ResizeImage(
              source,
              width: 3200,
              height: 3200,
              policy: ResizeImagePolicy.fit,
            )
          : source,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) =>
          const Center(child: Text('This page could not be displayed.')),
    );
    final colors = context.colors;
    return Listener(
      onPointerDown: (event) {
        if (_swipePointer != null ||
            _transform.value.getMaxScaleOnAxis() > 1.01) {
          _swipeStart = null;
          return;
        }
        _swipePointer = event.pointer;
        _swipeStart = event.position;
      },
      onPointerCancel: (_) {
        _swipePointer = null;
        _swipeStart = null;
      },
      onPointerUp: (event) {
        if (event.pointer != _swipePointer) return;
        final start = _swipeStart;
        _swipePointer = null;
        _swipeStart = null;
        if (start == null || _transform.value.getMaxScaleOnAxis() > 1.01) {
          return;
        }
        final delta = event.position - start;
        if (delta.dx.abs() < 56 || delta.dx.abs() < delta.dy.abs() * 1.5) {
          return;
        }
        if (delta.dx < 0) {
          widget.onNext?.call();
        } else {
          widget.onPrevious?.call();
        }
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onToggleControls,
        onDoubleTapDown: (details) => _doubleTap = details.localPosition,
        onDoubleTap: _toggleZoom,
        child: InteractiveViewer(
          transformationController: _transform,
          maxScale: 6,
          trackpadScrollCausesScale: true,
          child: SizedBox.expand(
            child: widget.themed
                ? ColorFiltered(
                    colorFilter: themedPageFilter(
                      colors.textPrimary,
                      colors.background,
                    ),
                    child: page,
                  )
                : page,
          ),
        ),
      ),
    );
  }
}

ColorFilter themedPageFilter(Color ink, Color paper) {
  List<double> channel(double dark, double light) {
    final range = light - dark;
    return [0.2126 * range, 0.7152 * range, 0.0722 * range, 0, dark * 255];
  }

  return ColorFilter.matrix([
    ...channel(ink.r, paper.r),
    ...channel(ink.g, paper.g),
    ...channel(ink.b, paper.b),
    0,
    0,
    0,
    1,
    0,
  ]);
}
