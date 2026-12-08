import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/theme_provider.dart';

final readingActivityProvider =
    NotifierProvider<ReadingActivityController, ReadingActivity>(
      ReadingActivityController.new,
    );

class ReadingActivityController extends Notifier<ReadingActivity> {
  static const _key = 'margin_reading_activity_ms';

  @override
  ReadingActivity build() {
    final stored = ref.watch(sharedPreferencesProvider).getString(_key);
    if (stored != null) {
      try {
        final days = Map<String, int>.from(jsonDecode(stored) as Map);
        return ReadingActivity(Map.unmodifiable(days));
      } on FormatException {
        return const ReadingActivity({});
      } on TypeError {
        return const ReadingActivity({});
      }
    }
    return const ReadingActivity({});
  }

  Future<void> record(DateTime end, Duration elapsed) async {
    if (!ref.mounted || elapsed.inMilliseconds <= 0) return;
    final preferences = ref.read(sharedPreferencesProvider);
    state = state.add(end, elapsed);
    await preferences.setString(_key, jsonEncode(state.days));
  }
}

class ReadingActivity {
  const ReadingActivity(this.days);

  static const streakThreshold = Duration(minutes: 1);
  final Map<String, int> days;

  static String dayKey(DateTime date) =>
      date.toIso8601String().split('T').first;

  Duration timeOn(DateTime date) =>
      Duration(milliseconds: days[dayKey(date)] ?? 0);

  Duration get total => Duration(
    milliseconds: days.values.fold(0, (total, time) => total + time),
  );

  ReadingActivity add(DateTime end, Duration elapsed) {
    final updated = {...days};
    var cursor = end.subtract(elapsed);
    while (cursor.isBefore(end)) {
      final midnight = DateTime(cursor.year, cursor.month, cursor.day + 1);
      final boundary = end.isBefore(midnight) ? end : midnight;
      final milliseconds = boundary.difference(cursor).inMilliseconds;
      updated.update(
        dayKey(cursor),
        (time) => time + milliseconds,
        ifAbsent: () => milliseconds,
      );
      cursor = boundary;
    }
    return ReadingActivity(Map.unmodifiable(updated));
  }

  int streakAsOf(DateTime now) {
    var day = now;
    if (timeOn(day) < streakThreshold) day = _previous(day);
    var streak = 0;
    while (timeOn(day) >= streakThreshold) {
      streak++;
      day = _previous(day);
    }
    return streak;
  }

  int get longestStreak {
    final qualified =
        days.keys
            .where((key) => (days[key] ?? 0) >= streakThreshold.inMilliseconds)
            .toList()
          ..sort();
    var longest = 0;
    var run = 0;
    String? previous;
    for (final key in qualified) {
      final day = DateTime.parse(key);
      run = previous == dayKey(_previous(day)) ? run + 1 : 1;
      if (run > longest) longest = run;
      previous = key;
    }
    return longest;
  }

  List<DateTime> get readingDays =>
      days.keys.map(DateTime.parse).toList()..sort((a, b) => b.compareTo(a));

  static DateTime _previous(DateTime day) =>
      DateTime(day.year, day.month, day.day - 1);
}

String readingDurationLabel(Duration elapsed) {
  final hours = elapsed.inHours;
  final minutes = elapsed.inMinutes.remainder(60);
  if (hours > 0) return '$hours h $minutes m';
  if (minutes > 0) return '$minutes m';
  return '${elapsed.inSeconds} s';
}
