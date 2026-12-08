import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../activity/data/reading_activity.dart';

class DailyGoalCard extends StatelessWidget {
  final Duration elapsed;
  final int goalMinutes;

  const DailyGoalCard({
    super.key,
    required this.elapsed,
    required this.goalMinutes,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;

    final progress = goalMinutes > 0
        ? (elapsed.inSeconds / (goalMinutes * 60)).clamp(0.0, 1.0).toDouble()
        : 0.0;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        border: Border.all(color: colors.border),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'DAILY READING GOAL',
                  style: text.bodySmall?.copyWith(
                    color: colors.textSecondary,
                    letterSpacing: 1.2,
                    fontSize: 10,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.end,
                  children: [
                    Text(
                      readingDurationLabel(elapsed),
                      style: text.displayMedium,
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 6, bottom: 7),
                      child: Text(
                        'of $goalMinutes min',
                        style: text.bodyMedium?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  progress >= 1
                      ? 'You reached your goal!'
                      : 'Make time for a page today.',
                  style: text.bodySmall?.copyWith(color: colors.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          SizedBox(
            width: 76,
            height: 76,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(
                  value: progress,
                  strokeWidth: 5,
                  strokeCap: StrokeCap.round,
                  backgroundColor: colors.border,
                  color: colors.accent,
                ),
                Center(
                  child: Text(
                    '${(progress * 100).round()}%',
                    style: text.titleMedium,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
