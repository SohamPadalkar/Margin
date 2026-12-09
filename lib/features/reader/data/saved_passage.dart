import 'dart:convert';

class SavedPassage {
  const SavedPassage({
    required this.section,
    required this.start,
    required this.end,
    required this.text,
    this.highlighted = false,
    this.quote = false,
    this.note = '',
  });

  final int section;
  final int start;
  final int end;
  final String text;
  final bool highlighted;
  final bool quote;
  final String note;

  (int, int, int) get location => (section, start, end);

  String encode() => jsonEncode({
    'section': section,
    'start': start,
    'end': end,
    'text': text,
    'highlighted': highlighted,
    'quote': quote,
    'note': note,
  });

  static SavedPassage? decode(String value) {
    try {
      if (jsonDecode(value)
          case {
            'section': final int section,
            'start': final int start,
            'end': final int end,
            'text': final String text,
            'highlighted': final bool highlighted,
            'quote': final bool quote,
            'note': final String note,
          }
          when section >= 0 &&
              start >= 0 &&
              end > start &&
              text.length == end - start) {
        return SavedPassage(
          section: section,
          start: start,
          end: end,
          text: text,
          highlighted: highlighted,
          quote: quote,
          note: note,
        );
      }
    } on FormatException {
      return null;
    }
    return null;
  }
}
