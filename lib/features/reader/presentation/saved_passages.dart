import 'package:material_ui/material_ui.dart';

import '../data/saved_passage.dart';

TextSpan passageTextSpan(
  String text,
  int start,
  int end,
  TextStyle style,
  Color highlight,
  Iterable<SavedPassage> passages,
) {
  final ranges =
      passages
          .where((passage) => passage.start < end && passage.end > start)
          .toList()
        ..sort((left, right) => left.start.compareTo(right.start));
  final children = <TextSpan>[];
  var cursor = start;
  var index = 0;
  while (index < ranges.length) {
    final from = ranges[index].start.clamp(start, end);
    var to = ranges[index].end.clamp(start, end);
    index++;
    while (index < ranges.length && ranges[index].start <= to) {
      to = ranges[index].end.clamp(to, end);
      index++;
    }
    if (from > cursor) {
      children.add(TextSpan(text: text.substring(cursor, from)));
    }
    children.add(
      TextSpan(
        text: text.substring(from, to),
        style: TextStyle(backgroundColor: highlight),
      ),
    );
    cursor = to;
  }
  if (cursor < end) children.add(TextSpan(text: text.substring(cursor, end)));
  return TextSpan(style: style, children: children);
}

Future<String?> editPassageNote(BuildContext context, String note) {
  var draft = note;
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(note.isEmpty ? 'Add note' : 'Edit note'),
      content: TextFormField(
        initialValue: note,
        autofocus: true,
        maxLength: 2000,
        minLines: 2,
        maxLines: 5,
        decoration: const InputDecoration(labelText: 'Note'),
        onChanged: (value) => draft = value,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, draft.trim()),
          child: const Text('Save'),
        ),
      ],
    ),
  );
}

class SavedPassagesSheet extends StatefulWidget {
  const SavedPassagesSheet({
    super.key,
    required this.passages,
    required this.save,
  });

  final List<SavedPassage> passages;
  final Future<bool> Function(List<SavedPassage>) save;

  @override
  State<SavedPassagesSheet> createState() => _SavedPassagesSheetState();
}

class _SavedPassagesSheetState extends State<SavedPassagesSheet> {
  late var _passages = widget.passages;
  bool _saving = false;

  Future<void> _change(SavedPassage passage, String? note) async {
    if (_saving) return;
    setState(() => _saving = true);
    final updated = [
      for (final item in _passages)
        if (item != passage)
          item
        else if (note != null &&
            (note.isNotEmpty || item.quote || item.highlighted))
          SavedPassage(
            section: item.section,
            start: item.start,
            end: item.end,
            text: item.text,
            quote: item.quote,
            highlighted: item.highlighted,
            note: note,
          ),
    ];
    final saved = await widget.save(updated);
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (saved) _passages = updated;
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          Text('Saved Passages', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Expanded(
            child: _passages.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('Select text in the book to save a passage.'),
                    ),
                  )
                : ListView.builder(
                    itemCount: _passages.length,
                    itemBuilder: (context, index) {
                      final passage = _passages[index];
                      return ListTile(
                        leading: Icon(
                          passage.note.isNotEmpty
                              ? Icons.sticky_note_2_outlined
                              : passage.quote
                              ? Icons.format_quote
                              : Icons.highlight,
                        ),
                        title: Text(
                          passage.text,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: passage.note.isEmpty
                            ? null
                            : Text(
                                passage.note,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                        onTap: _saving
                            ? null
                            : () => Navigator.pop(context, passage),
                        trailing: PopupMenuButton<String>(
                          enabled: !_saving,
                          tooltip: 'Passage options',
                          itemBuilder: (context) => [
                            PopupMenuItem(
                              value: 'note',
                              child: Text(
                                passage.note.isEmpty ? 'Add note' : 'Edit note',
                              ),
                            ),
                            const PopupMenuItem(
                              value: 'remove',
                              child: Text('Remove passage'),
                            ),
                          ],
                          onSelected: (action) async {
                            if (action == 'remove') {
                              await _change(passage, null);
                            } else {
                              final note = await editPassageNote(
                                context,
                                passage.note,
                              );
                              if (mounted && note != null) {
                                await _change(passage, note);
                              }
                            }
                          },
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
