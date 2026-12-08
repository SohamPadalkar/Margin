import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:margin/core/theme/theme_provider.dart';
import 'package:margin/features/activity/data/reading_activity.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('splits a session across local midnight', () {
    final activity = const ReadingActivity({})
        .add(DateTime(2026, 12, 7, 0, 0, 30), const Duration(minutes: 2));
    expect(activity.timeOn(DateTime(2026, 12, 6)), const Duration(seconds: 90));
    expect(activity.timeOn(DateTime(2026, 12, 7)), const Duration(seconds: 30));
    expect(activity.total, const Duration(minutes: 2));
  });

  test(
    'keeps the current streak through today and resets after a missed day',
    () {
      const activity = ReadingActivity({
        '2026-12-01': 60000,
        '2026-12-02': 65000,
        '2026-12-03': 72000,
        '2026-12-05': 90000,
        '2026-12-06': 5000,
      });
      expect(activity.streakAsOf(DateTime(2026, 12, 6)), 1);
      expect(activity.streakAsOf(DateTime(2026, 12, 7)), 0);
      expect(activity.longestStreak, 3);
    },
  );

  test('restores time in a fresh provider container', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    ProviderContainer create() => ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    final first = create();
    await first
        .read(readingActivityProvider.notifier)
        .record(DateTime(2026, 12, 7, 20), const Duration(seconds: 75));
    first.dispose();
    final second = create();
    addTearDown(second.dispose);
    expect(second.read(readingActivityProvider).total.inSeconds, 75);
  });
}
