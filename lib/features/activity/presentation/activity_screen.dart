import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/section_heading.dart';
import '../../home/presentation/widgets/daily_goal_card.dart';
import '../../library/providers/library_providers.dart';
import '../data/reading_activity.dart';

class ActivityScreen extends ConsumerWidget {
  const ActivityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activity = ref.watch(readingActivityProvider);
    final now = DateTime.now();
    final finished = ref.watch(finishedBooksProvider).asData?.value.length ?? 0;
    final colors = context.colors;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Your activity.', style: text.displayMedium),
              const SizedBox(height: 8),
              Text(
                'Read for at least one minute to count a streak day.',
                style: text.bodyMedium?.copyWith(color: colors.textSecondary),
              ),
              const SizedBox(height: 32),
              DailyGoalCard(elapsed: activity.timeOn(now), goalMinutes: 15),
              const SizedBox(height: 32),
              const SectionHeading(title: 'Reading journey'),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _statCard(
                      context,
                      icon: Icons.local_fire_department_outlined,
                      value: activity.streakAsOf(now).toString(),
                      label: 'Day streak',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _statCard(
                      context,
                      icon: Icons.check_circle_outline,
                      value: finished.toString(),
                      label: 'Books finished',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _statCard(
                      context,
                      icon: Icons.schedule_rounded,
                      value: readingDurationLabel(activity.total),
                      label: 'Time reading',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _statCard(
                      context,
                      icon: Icons.emoji_events_outlined,
                      value: activity.longestStreak.toString(),
                      label: 'Longest streak',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 32),
              const SectionHeading(title: 'Reading history'),
              const SizedBox(height: 16),
              if (activity.readingDays.isEmpty)
                const Text(
                  'Reading time will appear here once you open a book.',
                )
              else
                for (final day in activity.readingDays.take(30))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(DateFormat.yMMMd().format(day)),
                    trailing: Text(readingDurationLabel(activity.timeOn(day))),
                  ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statCard(
    BuildContext context, {
    required IconData icon,
    required String value,
    required String label,
  }) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: colors.accent, size: 23),
          const SizedBox(height: 18),
          Text(value, style: text.displayMedium),
          const SizedBox(height: 4),
          Text(
            label,
            style: text.bodySmall?.copyWith(color: colors.textSecondary),
          ),
        ],
      ),
    );
  }
}
