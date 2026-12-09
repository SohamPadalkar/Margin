import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/margin_theme.dart';
import '../../../core/theme/theme_provider.dart';
import '../../activity/data/reading_activity.dart';
import '../../library/providers/library_providers.dart';
import '../data/reading_book.dart';
import '../data/saved_passage.dart';
import '../data/pdf_reflow.dart';
import 'pdf_contents.dart';
import 'reader_pagination.dart';
import '../data/open_reading_book.dart';
import 'reader_session.dart';
import 'fixed_page_view.dart';
import 'saved_passages.dart';

class ReaderScreen extends ConsumerWidget {
  const ReaderScreen({super.key, required this.bookId});
  final String bookId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(readerBookProvider(bookId))
        .when(
          loading: () => Scaffold(
            appBar: AppBar(),
            body: const Center(child: CircularProgressIndicator()),
          ),
          error: (error, _) => Scaffold(
            appBar: AppBar(title: const Text('Reader')),
            body: const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'This book could not be opened. If its file is missing, import it again.',
                ),
              ),
            ),
          ),
          data: (data) => _Reader(book: data.$1, reading: data.$2),
        );
  }
}

final readerBookProvider = FutureProvider.autoDispose
    .family<(Book, ReadingBook), String>((ref, id) async {
      final repository = ref.watch(bookRepositoryProvider);
      final book = await repository.getBook(id);
      if (book == null) throw const FormatException('Book is missing.');
      final path = book.filePath;
      final title = book.title;
      final reading = await openReadingBook(path, title);
      await repository.markOpened(id);
      return (book, reading);
    });

final _pdfPageProvider = FutureProvider.autoDispose
    .family<PdfPageText?, (String, int)>((ref, request) async {
      try {
        return await readPdfPageText(request.$1, request.$2);
      } on PlatformException {
        return null;
      }
    });

final _pdfTextProvider = FutureProvider.autoDispose
    .family<
      ({
        String text,
        Set<String> headings,
        Set<String> subsections,
        bool reflowEligible,
      })?,
      (String, int, int)
    >((ref, request) async {
      final (path, page, count) = request;
      final pages = await Future.wait([
        ref.watch(_pdfPageProvider((path, page)).future),
        if (page > 0) ref.watch(_pdfPageProvider((path, page - 1)).future),
        if (page + 1 < count)
          ref.watch(_pdfPageProvider((path, page + 1)).future),
      ]);
      final current = pages.first;
      if (current == null) return null;
      return (
        text: reflowPdfPage(
          current,
          before: page > 0 ? pages[1] : null,
          after: page + 1 < count ? pages.last : null,
        ),
        headings: current.headings,
        subsections: current.subsections,
        reflowEligible: current.reflowEligible,
      );
    });

class _Reader extends ConsumerStatefulWidget {
  const _Reader({required this.book, required this.reading});
  final Book book;
  final ReadingBook reading;

  @override
  ConsumerState<_Reader> createState() => _ReaderState();
}

class _ReaderState extends ConsumerState<_Reader> {
  static const _readerUi = MethodChannel('margin/reader_ui');
  AppLifecycleListener? _readerUiLifecycle;
  late int _section;
  late int _offset;
  late double _fontSize;
  late double _lineHeight;
  late bool _useSerif;
  late double _margin;
  late bool _reflowPdf;
  late bool _themePdf;
  late ReaderSession _session;
  bool _showControls = true;
  Future<void> _pendingSave = Future.value();
  Object? _layoutKey;
  List<int> _starts = const [0];
  PdfChapter? _pendingSection;
  List<ReaderParagraph> _paragraphs = const [];
  List<SavedPassage> _passages = const [];
  bool _savingPassages = false;
  SavedPassage? _focusedPassage;

  String get _positionKey => 'margin_position_${widget.book.id}';
  String get _passagesKey => 'margin_passages_${widget.book.id}';
  bool get _supportsPassages =>
      widget.book.filePath.toLowerCase().endsWith('.epub');
  List<ReadingSection> get _sections => widget.reading.sections;

  @override
  void initState() {
    super.initState();
    if (Platform.isAndroid) {
      unawaited(_setStatusBarHidden(true));
      _readerUiLifecycle = AppLifecycleListener(
        onResume: () => unawaited(_setStatusBarHidden(true)),
      );
    }
    final prefs = ref.read(sharedPreferencesProvider);
    if (_supportsPassages) {
      _passages = (prefs.getStringList(_passagesKey) ?? const [])
          .map(SavedPassage.decode)
          .nonNulls
          .toList();
    }
    final saved = prefs.getStringList(_positionKey) ?? const [];
    _section = (int.tryParse(saved.firstOrNull ?? '') ?? 0).clamp(
      0,
      _sections.length - 1,
    );
    final section = _sections[_section];
    _offset = (int.tryParse(saved.length > 1 ? saved[1] : '') ?? 0).clamp(
      0,
      section.pdfPage == null ? section.text.length : 0x7fffffff,
    );
    _useSerif = prefs.getBool('margin_reader_serif') ?? true;
    _margin = (prefs.getDouble('margin_reader_margin') ?? 24).clamp(12, 40);
    _reflowPdf = prefs.getBool('margin_pdf_reflow_${widget.book.id}') ?? true;
    _themePdf = prefs.getBool('margin_pdf_theme') ?? true;
    _lineHeight = (prefs.getDouble('margin_reader_line_height') ?? 1.65).clamp(
      1.35,
      2,
    );
    _session = ReaderSession(ref.read(readingActivityProvider.notifier));
    _fontSize = (prefs.getDouble('margin_reader_font_size') ?? 20).clamp(
      15,
      34,
    );
  }

  @override
  void dispose() {
    _readerUiLifecycle?.dispose();
    if (Platform.isAndroid) unawaited(_setStatusBarHidden(false));
    _session.dispose();
    super.dispose();
  }

  Future<void> _setStatusBarHidden(bool hidden) async {
    try {
      await _readerUi.invokeMethod<void>('setStatusBarHidden', hidden);
    } on MissingPluginException {
      // The native host may still be running an earlier build.
    } on PlatformException {
      // The reader is still usable if the host cannot change its system UI.
    }
  }

  void _toggleControls() => setState(() => _showControls = !_showControls);

  Future<bool> _savePassages(List<SavedPassage> passages) async {
    if (_savingPassages) return false;
    _savingPassages = true;
    try {
      final saved = await ref
          .read(sharedPreferencesProvider)
          .setStringList(
            _passagesKey,
            passages.map((passage) => passage.encode()).toList(),
          );
      if (!saved) throw StateError('Could not save passages.');
      if (mounted) setState(() => _passages = passages);
      return true;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save changes. Try again.')),
        );
      }
      return false;
    } finally {
      _savingPassages = false;
    }
  }

  Future<void> _saveSelection(
    int section,
    int start,
    int end, {
    bool highlight = false,
    bool quote = false,
    bool addNote = false,
  }) async {
    final existing = _passages
        .where((item) => item.location == (section, start, end))
        .firstOrNull;
    var note = existing?.note ?? '';
    if (addNote) {
      final edited = await _session.whilePaused(
        () => editPassageNote(context, note),
      );
      if (!mounted || edited == null || edited.isEmpty) return;
      note = edited;
    }
    final passage = SavedPassage(
      section: section,
      start: start,
      end: end,
      text: _sections[section].text.substring(start, end),
      highlighted: highlight || (existing?.highlighted ?? false),
      quote: quote || (existing?.quote ?? false),
      note: note,
    );
    final saved = await _savePassages([
      passage,
      ..._passages.where((item) => item.location != passage.location),
    ]);
    if (saved && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              addNote
                  ? 'Note saved'
                  : quote
                  ? 'Quote saved'
                  : 'Highlight saved',
            ),
            duration: const Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 64),
            action: SnackBarAction(
              label: 'View',
              onPressed: _showSavedPassages,
            ),
          ),
        );
    }
  }

  Future<void> _showSavedPassages() async {
    final selected = await _session.whilePaused(
      () => showModalBottomSheet<SavedPassage>(
        context: context,
        showDragHandle: true,
        builder: (context) =>
            SavedPassagesSheet(passages: _passages, save: _savePassages),
      ),
    );
    if (!mounted || selected == null) return;
    if (selected.section < _sections.length) {
      final text = _sections[selected.section].text;
      if (selected.end <= text.length &&
          text.substring(selected.start, selected.end) == selected.text) {
        _go(selected.section, selected.start, focus: selected);
        return;
      }
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('This passage could not be found in this edition.'),
      ),
    );
  }

  Widget _selectablePage({
    required String text,
    required TextStyle style,
    required Color highlight,
    required int section,
    required int start,
    required int end,
    required TextScaler scaler,
    required TextDirection direction,
  }) {
    return SelectableText.rich(
      passageTextSpan(
        text,
        start,
        end,
        style,
        highlight,
        _passages.where(
          (item) =>
              item.section == section &&
              (item.highlighted || item.location == _focusedPassage?.location),
        ),
      ),
      textScaler: scaler,
      textDirection: direction,
      onTap: _toggleControls,
      contextMenuBuilder: (context, state) {
        final selection = state.textEditingValue.selection;
        final from = start + selection.start;
        final to = start + selection.end;
        final canSave =
            selection.isValid &&
            !selection.isCollapsed &&
            to <= end &&
            _sections[section].text.substring(from, to).trim().isNotEmpty;
        void save({
          bool highlight = false,
          bool quote = false,
          bool note = false,
        }) {
          state.hideToolbar();
          state.userUpdateTextEditingValue(
            state.textEditingValue.copyWith(
              selection: TextSelection.collapsed(offset: selection.end),
            ),
            SelectionChangedCause.toolbar,
          );
          _saveSelection(
            section,
            from,
            to,
            highlight: highlight,
            quote: quote,
            addNote: note,
          );
        }

        return AdaptiveTextSelectionToolbar.buttonItems(
          anchors: state.contextMenuAnchors,
          buttonItems: [
            if (canSave) ...[
              ContextMenuButtonItem(
                label: 'Highlight',
                onPressed: () => save(highlight: true),
              ),
              ContextMenuButtonItem(
                label: 'Save quote',
                onPressed: () => save(quote: true),
              ),
              ContextMenuButtonItem(
                label: 'Add note',
                onPressed: () => save(note: true),
              ),
            ],
            ...state.contextMenuButtonItems,
          ],
        );
      },
    );
  }

  void _go(int section, int offset, {int? textLength, SavedPassage? focus}) {
    final prefs = ref.read(sharedPreferencesProvider);
    final repository = ref.read(bookRepositoryProvider);
    final position = [section.toString(), offset.toString()];
    final length = textLength ?? _sections[section].text.length;
    final progress =
        (section + (length == 0 ? 0 : offset.clamp(0, length) / length)) /
        _sections.length;
    setState(() {
      _section = section;
      _offset = offset;
      _focusedPassage = focus;
    });
    _pendingSave = _pendingSave.then((_) async {
      try {
        if (!await prefs.setStringList(_positionKey, position)) {
          throw StateError('Reading position could not be saved.');
        }
        await repository.updateProgress(widget.book.id, progress);
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Could not save your reading progress.'),
            ),
          );
        }
      }
    });
  }

  Future<void> _contents() async {
    final selected = await _session.whilePaused(
      () => showModalBottomSheet<Object>(
        context: context,
        showDragHandle: true,
        builder: (context) => _sections.first.pdfPage != null
            ? PdfContents(
                path: widget.book.filePath,
                pageCount: _sections.length,
                currentPage: _section,
              )
            : SafeArea(
                child: ListView.builder(
                  itemCount: _sections.length,
                  itemBuilder: (context, index) => ListTile(
                    title: Text(
                      _sections[index].title.isEmpty
                          ? widget.book.title
                          : _sections[index].title,
                    ),
                    selected: index == _section,
                    onTap: () => Navigator.pop(context, index),
                  ),
                ),
              ),
      ),
    );
    if (!mounted) return;
    if (selected is PdfChapter) {
      _pendingSection = _reflowPdf ? selected : null;
      _go(selected.page, 0);
    } else if (selected is int) {
      _pendingSection = null;
      _go(selected, 0);
    }
  }

  Future<void> _appearance({required bool pdf, required bool comic}) async {
    final prefs = ref.read(sharedPreferencesProvider);
    await _session.whilePaused(
      () => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (context) => Consumer(
          builder: (context, sheetRef, _) => StatefulBuilder(
            builder: (context, update) => SafeArea(
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Reading appearance',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final theme in MarginTheme.values)
                            ChoiceChip(
                              label: Text(theme.label),
                              selected: sheetRef.watch(themeProvider) == theme,
                              onSelected: (_) => sheetRef
                                  .read(themeProvider.notifier)
                                  .setTheme(theme),
                            ),
                        ],
                      ),
                      if (pdf) ...[
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Reflow PDF text'),
                          subtitle: const Text(
                            'Uses selectable PDF text on Android 15 and later.',
                          ),
                          value: _reflowPdf,
                          onChanged: (enabled) {
                            setState(() => _reflowPdf = enabled);
                            update(() {});
                            unawaited(
                              prefs.setBool(
                                'margin_pdf_reflow_${widget.book.id}',
                                enabled,
                              ),
                            );
                          },
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Match page to theme'),
                          subtitle: const Text(
                            'Turn off to see original colors.',
                          ),
                          value: _themePdf,
                          onChanged: (enabled) {
                            setState(() => _themePdf = enabled);
                            update(() {});
                            unawaited(
                              prefs.setBool('margin_pdf_theme', enabled),
                            );
                          },
                        ),
                      ],
                      if (!comic && (!pdf || _reflowPdf)) ...[
                        const SizedBox(height: 12),
                        Text('Text size ${_fontSize.round()}'),
                        Slider(
                          value: _fontSize,
                          min: 15,
                          max: 34,
                          divisions: 19,
                          onChanged: (value) {
                            setState(() => _fontSize = value);
                            update(() {});
                          },
                          onChangeEnd: (value) =>
                              prefs.setDouble('margin_reader_font_size', value),
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Serif typeface'),
                          value: _useSerif,
                          onChanged: (enabled) {
                            setState(() => _useSerif = enabled);
                            update(() {});
                            unawaited(
                              prefs.setBool('margin_reader_serif', enabled),
                            );
                          },
                        ),
                        const Text('Page margins'),
                        Slider(
                          value: _margin,
                          min: 12,
                          max: 40,
                          onChanged: (value) {
                            setState(() => _margin = value);
                            update(() {});
                          },
                          onChangeEnd: (value) =>
                              prefs.setDouble('margin_reader_margin', value),
                        ),
                        const Text('Line spacing'),
                        Slider(
                          value: _lineHeight,
                          min: 1.35,
                          max: 2,
                          onChanged: (value) {
                            setState(() => _lineHeight = value);
                            update(() {});
                          },
                          onChangeEnd: (value) => prefs.setDouble(
                            'margin_reader_line_height',
                            value,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final section = _sections[_section];
    final comicEntry = section.comicEntry;
    final pdfPage = section.pdfPage;
    final pdfText = pdfPage != null && _reflowPdf
        ? ref.watch(
            _pdfTextProvider((widget.book.filePath, pdfPage, _sections.length)),
          )
        : null;
    final reflow = pdfText?.asData?.value;
    final text = reflow?.text ?? section.text;
    final headings = reflow?.headings ?? const <String>{};
    final subsections = reflow?.subsections ?? const <String>{};
    final pending = _pendingSection;
    var visibleOffset = _offset;
    if (pending != null &&
        pending.page == _section &&
        pdfText?.isLoading != true) {
      final match = text.indexOf(pending.label);
      if (match >= 0) visibleOffset = match;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !identical(_pendingSection, pending)) return;
        _pendingSection = null;
        if (_section == pending.page && match >= 0) {
          _go(_section, match, textLength: text.length);
        }
      });
    }
    final fixedLayout =
        comicEntry != null ||
        (pdfPage != null && (text.isEmpty || reflow?.reflowEligible == false));
    final style =
        AppTypography.reader(
          color: colors.textPrimary,
          fontSize: _fontSize,
          lineHeight: _lineHeight,
        ).copyWith(
          fontFamily: _useSerif ? 'serif' : 'sans-serif',
          fontFamilyFallback: _useSerif
              ? [
                  ...AppTypography.serifFallback,
                  'Noto Sans Symbols 2',
                  'Segoe UI Symbol',
                ]
              : const [
                  'Arial',
                  'sans-serif',
                  'Noto Sans Symbols 2',
                  'Segoe UI Symbol',
                ],
        );

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: fixedLayout && !_showControls ? 0 : 54,
              child: Visibility(
                visible: _showControls,
                child: Row(
                  children: [
                    const BackButton(),
                    Expanded(
                      child: Text(
                        widget.book.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Contents',
                      onPressed: _contents,
                      icon: const Icon(Icons.format_list_bulleted),
                    ),
                    if (_supportsPassages)
                      IconButton(
                        tooltip: 'Saved Passages',
                        onPressed: _showSavedPassages,
                        icon: const Icon(Icons.bookmark_outline),
                      ),
                    IconButton(
                      tooltip: 'Reading appearance',
                      onPressed: () => _appearance(
                        pdf: pdfPage != null,
                        comic: comicEntry != null,
                      ),
                      icon: const Icon(Icons.text_fields),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final size = Size(
                    math.min(
                      660,
                      math.max(
                        1,
                        constraints.maxWidth - (fixedLayout ? 12 : _margin * 2),
                      ),
                    ),
                    math.max(1, constraints.maxHeight - 68),
                  );
                  final scaler = MediaQuery.textScalerOf(context);
                  final direction =
                      RegExp(r'^[^A-Za-z\u0590-\u08ff]*[\u0590-\u08ff]')
                          .hasMatch(text)
                      ? TextDirection.rtl
                      : TextDirection.ltr;
                  final key = (
                    _section,
                    size,
                    text,
                    style.fontSize,
                    style.height,
                    style.fontFamily,
                    headings,
                    subsections,
                    scaler,
                    direction,
                  );
                  if (_layoutKey != key) {
                    _paragraphs = readerParagraphs(
                      text,
                      headings,
                      subsections: subsections,
                    );
                    _starts = paginateReader(
                      text: text,
                      style: style,
                      paragraphs: _paragraphs,
                      size: size,
                      scaler: scaler,
                      direction: direction,
                    );
                    _layoutKey = key;
                  }
                  final page = _starts.lastIndexWhere(
                    (offset) => offset <= visibleOffset,
                  );
                  final hasPrevious = page > 0 || _section > 0;
                  final hasNext =
                      page + 1 < _starts.length ||
                      _section + 1 < _sections.length;
                  void previous() {
                    if (page > 0) {
                      _go(_section, _starts[page - 1], textLength: text.length);
                    } else if (_section > 0) {
                      final previousSection = _sections[_section - 1];
                      _go(
                        _section - 1,
                        previousSection.pdfPage != null && _reflowPdf
                            ? 0x7fffffff
                            : previousSection.text.length,
                      );
                    }
                  }

                  void next() {
                    if (page + 1 < _starts.length) {
                      _go(_section, _starts[page + 1], textLength: text.length);
                    } else if (_section + 1 < _sections.length) {
                      _go(_section + 1, 0);
                    }
                  }

                  final end = page + 1 < _starts.length
                      ? _starts[page + 1]
                      : text.length;
                  return CallbackShortcuts(
                    bindings: {
                      const SingleActivator(LogicalKeyboardKey.arrowLeft):
                          previous,
                      const SingleActivator(LogicalKeyboardKey.arrowRight):
                          next,
                    },
                    child: Focus(
                      autofocus: true,
                      child: Column(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTapUp: (details) {
                                final ratio =
                                    details.localPosition.dx /
                                    constraints.maxWidth;
                                if (!fixedLayout &&
                                    ratio < 0.18 &&
                                    hasPrevious) {
                                  previous();
                                } else if (!fixedLayout &&
                                    ratio > 0.82 &&
                                    hasNext) {
                                  next();
                                } else {
                                  _toggleControls();
                                }
                              },
                              onHorizontalDragEnd: fixedLayout
                                  ? null
                                  : (details) {
                                      final velocity =
                                          details.primaryVelocity ?? 0;
                                      if (velocity < -120) next();
                                      if (velocity > 120) previous();
                                    },
                              child: Align(
                                alignment: Alignment.topCenter,
                                child: SizedBox(
                                  width: size.width,
                                  child: Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: pdfText?.isLoading == true
                                        ? const Center(
                                            child: CircularProgressIndicator(),
                                          )
                                        : !fixedLayout
                                        ? SingleChildScrollView(
                                            key: ValueKey((
                                              _section,
                                              _starts[page],
                                            )),
                                            child: _supportsPassages
                                                ? _selectablePage(
                                                    text: text,
                                                    style: style,
                                                    highlight: colors.highlight,
                                                    section: _section,
                                                    start: _starts[page],
                                                    end: end,
                                                    scaler: scaler,
                                                    direction: direction,
                                                  )
                                                : Text.rich(
                                                    readerTextSpan(
                                                      text,
                                                      style,
                                                      _paragraphs,
                                                      start: _starts[page],
                                                      end: end,
                                                    ),
                                                    textScaler: scaler,
                                                    textDirection: direction,
                                                  ),
                                          )
                                        : pdfPage != null
                                        ? PdfFixedPage(
                                            key: ValueKey(pdfPage),
                                            path: widget.book.filePath,
                                            page: pdfPage,
                                            themed: _themePdf,
                                            onToggleControls: _toggleControls,
                                            onPrevious: hasPrevious
                                                ? previous
                                                : null,
                                            onNext: hasNext ? next : null,
                                          )
                                        : ComicFixedPage(
                                            key: ValueKey(comicEntry),
                                            path: widget.book.filePath,
                                            entry: comicEntry!,
                                            onToggleControls: _toggleControls,
                                            onPrevious: hasPrevious
                                                ? previous
                                                : null,
                                            onNext: hasNext ? next : null,
                                          ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          SizedBox(
                            height: fixedLayout && !_showControls ? 0 : 54,
                            child: Visibility(
                              visible: _showControls,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  IconButton(
                                    tooltip: 'Previous page',
                                    onPressed: hasPrevious ? previous : null,
                                    icon: const Icon(Icons.chevron_left),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                    ),
                                    child: Text(
                                      !fixedLayout
                                          ? '${pdfPage == null ? 'Section' : 'PDF page'} ${_section + 1}/${_sections.length} · ${page + 1}/${_starts.length}'
                                          : 'Page ${_section + 1} of ${_sections.length}',
                                      style: TextStyle(
                                        color: colors.textSecondary,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Next page',
                                    onPressed: hasNext ? next : null,
                                    icon: const Icon(Icons.chevron_right),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
