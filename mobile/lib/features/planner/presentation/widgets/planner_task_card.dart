import 'package:material_ui/material_ui.dart';

import '../../../../app/app_theme.dart';
import '../../data/models/task_model.dart';

String deadlineLabel(DateTime due, DateTime today, String date) {
  DateTime day(DateTime d) => DateTime.utc(d.year, d.month, d.day);
  final days = day(due).difference(day(today)).inDays;
  return switch (days) {
    0 => 'Due today',
    1 => 'Tomorrow · $date',
    -1 => 'Overdue by 1 day · $date',
    < 0 => 'Overdue by ${-days} days · $date',
    _ => 'In $days days · $date',
  };
}

class PlannerTaskCard extends StatelessWidget {
  final Task task;
  final DateTime now;
  final DateTime? occurrence;
  final VoidCallback onOpen;
  final VoidCallback? onToggle;
  const PlannerTaskCard({
    super.key,
    this.occurrence,
    required this.task,
    required this.now,
    required this.onOpen,
    this.onToggle,
  });
  @override
  Widget build(BuildContext context) {
    final done = task.isCompletedOn(occurrence ?? now);
    final lateTask =
        !done &&
        task.overdueAt(now) &&
        (!task.isRepeatingRoutine ||
            occurrence == null ||
            DateUtils.isSameDay(occurrence, now));
    final color = done
        ? AppColors.success
        : switch (task.priority) {
            'high' => AppColors.error,
            'medium' => AppColors.warning,
            _ => AppColors.priorityLow,
          };
    final date = MaterialLocalizations.of(context)
        .formatMediumDate(task.dueDate);
    final dueLabel = done
        ? 'Due $date'
        : task.occursOn(now) && task.overdueAt(now)
        ? 'Overdue today'
        : deadlineLabel(task.dueDate, now, date);
    final time = task.isDeadline
        ? [
            dueLabel,
            if (task.dueTime != null) task.dueTime!.formatShort(),
          ].join(' · ')
        : [
            if (lateTask) "Overdue",
            if (occurrence == null && !task.occursOn(now))
              task.isRepeatingRoutine
                  ? (task.repeatRule == 'daily' ? 'Daily' : 'Weekly')
                  : date,
            task.startTime?.formatShort(),
            task.endTime?.formatShort(),
          ].whereType<String>().join(' – ');
    final details = [
      task.locationName,
      time,
    ].whereType<String>().where((s) => s.isNotEmpty).join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: done ? const Color(0xFFFBFBFF) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: Container(
            decoration: BoxDecoration(
              border: Border(left: BorderSide(color: color, width: 3)),
            ),
            padding: const EdgeInsets.only(right: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (onToggle == null)
                  Padding(
                    padding: const EdgeInsets.all(13),
                    child: Icon(
                      done
                          ? Icons.check_circle
                          : task.isDeadline
                          ? Icons.event_outlined
                          : Icons.schedule,
                      size: 22,
                      color: color,
                    ),
                  )
                else
                  IconButton(
                    onPressed: onToggle,
                    tooltip: onToggle == null
                        ? null
                        : done
                        ? 'Reopen task'
                        : 'Mark as complete',
                    icon: Icon(
                      done ? Icons.check_circle : Icons.radio_button_unchecked,
                      size: 23,
                      color: done ? AppColors.success : const Color(0xFFCBD5E1),
                    ),
                  ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          task.title,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            decoration: done
                                ? TextDecoration.lineThrough
                                : null,
                            color: done
                                ? AppColors.textSecondary
                                : lateTask
                                ? const Color(0xffbe123c)
                                : AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            _badge(
                              done
                                  ? '✓ Done'
                                  : switch (task.priority) {
                                      'high' => '● High',
                                      'medium' => '● Medium',
                                      _ => '● Low',
                                    },
                              color,
                            ),
                            _badge(task.category, AppColors.primary),
                          ],
                        ),
                        if (details.isNotEmpty) ...[
                          const SizedBox(height: 5),
                          Row(
                            children: [
                              Icon(
                                task.locationName?.isNotEmpty == true
                                    ? Icons.location_on
                                    : Icons.schedule,
                                size: 13,
                                color: AppColors.textSecondary,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  details,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(top: 14, left: 4),
                  child: Icon(
                    Icons.chevron_right,
                    size: 18,
                    color: Color(0xff94a3b8),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _badge(String text, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Text(
      text,
      style: TextStyle(
        color: Color.lerp(
          color,
          Colors.black,
          color == AppColors.warning ? 0.48 : 0.26,
        ),
        fontSize: 10,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}
