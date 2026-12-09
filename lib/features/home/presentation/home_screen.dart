import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../library/providers/library_providers.dart';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/margin_brand.dart';
import '../../../core/widgets/section_heading.dart';
import '../../activity/data/reading_activity.dart';
import 'widgets/daily_goal_card.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  String _greeting(int hour) {
    if (hour < 12) return 'Good morning.';
    if (hour < 17) return 'Good afternoon.';
    return 'Good evening.';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentlyReading = ref.watch(currentlyReadingProvider);
    if (currentlyReading.isLoading && !currentlyReading.hasValue) {
      return const Scaffold(body: Center(child: MarginBrand(height: 40)));
    }

    final current = currentlyReading.asData?.value.firstOrNull;
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final now = DateTime.now();
    final activity = ref.watch(readingActivityProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const MarginBrand(),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(color: colors.border),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.local_fire_department_outlined,
                          color: colors.accent,
                          size: 20,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          activity.streakAsOf(now).toString(),
                          style: text.titleMedium,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 32),
              Text(
                DateFormat('EEEE, d MMMM').format(now).toUpperCase(),
                style: text.bodySmall?.copyWith(
                  color: colors.textSecondary,
                  letterSpacing: 1.5,
                  fontSize: 10,
                ),
              ),
              const SizedBox(height: 8),
              Text(_greeting(now.hour), style: text.headlineLarge),
              const SizedBox(height: 6),
              Text(
                'A little reading goes a long way.',
                style: text.bodyMedium?.copyWith(color: colors.textSecondary),
              ),
              const SizedBox(height: 28),
              DailyGoalCard(elapsed: activity.timeOn(now), goalMinutes: 15),
              const SizedBox(height: 32),
              const SectionHeading(title: 'Continue reading'),
              const SizedBox(height: 16),
              if (current == null)
                _emptyReadingCard(context)
              else
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.auto_stories_outlined),
                    title: Text(current.title),
                    subtitle: Text(current.author),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/read/${current.id}'),
                  ),
                ),
              const SizedBox(height: 32),
              SectionHeading(
                title: 'Your week',
                actionLabel: 'Activity',
                onAction: () => context.go('/activity'),
              ),
              const SizedBox(height: 16),
              _weekOverview(context, now, activity),
              const SizedBox(height: 32),
              Center(
                child: Text(
                  'One page at a time.',
                  style: text.headlineMedium?.copyWith(
                    color: colors.textSecondary,
                    fontStyle: FontStyle.italic,
                    fontSize: 18,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _emptyReadingCard(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        children: [
          Icon(Icons.auto_stories_outlined, size: 48, color: colors.accent),
          const SizedBox(height: 18),
          Text(
            'Your next chapter awaits.',
            style: text.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'Import your first book and start building '
            'a reading habit.',
            style: text.bodyMedium?.copyWith(color: colors.textSecondary),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => context.go('/library'),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Import a book'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _weekOverview(
    BuildContext context,
    DateTime now,
    ReadingActivity activity,
  ) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    const days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

    return Row(
      children: List.generate(7, (index) {
        final isToday = now.weekday == index + 1;
        final day = DateTime(
          now.year,
          now.month,
          now.day - now.weekday + index + 1,
        );
        final didRead = activity.timeOn(day) >= ReadingActivity.streakThreshold;

        return Expanded(
          child: Column(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isToday ? colors.accent : colors.border,
                  ),
                ),
                child: Icon(
                  didRead ? Icons.check_rounded : Icons.remove_rounded,
                  size: 14,
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                days[index],
                style: text.bodySmall?.copyWith(
                  color: isToday ? colors.accent : colors.textSecondary,
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}
