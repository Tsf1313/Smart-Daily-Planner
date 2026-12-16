import '../../../alerts/planner_reminders.dart' show malaysiaNow;
import '../widgets/completion_feedback.dart';

import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../../../app/app_theme.dart';
import '../../data/models/task_model.dart';
import '../../data/repositories/task_store.dart';
import '../../../../core/widgets/priority_badge.dart';
import 'add_task_screen.dart';

class TaskDetailScreen extends StatelessWidget {
  final Task task;
  final DateTime? occurrenceDate;
  final TaskStore? store;
  const TaskDetailScreen({
    super.key,
    this.store,
    required this.task,
    this.occurrenceDate,
  });

  @override
  Widget build(BuildContext context) {
    final store = this.store ?? TaskStore.instance;

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final currentTask = store.tasks.cast<Task?>().firstWhere(
          (t) => t?.id == task.id,
          orElse: () => task,
        )!;
        final now = malaysiaNow();
        final targetDate = occurrenceDate ?? now;
        final lateOccurrence =
            currentTask.overdueAt(now) &&
            (!currentTask.isRepeatingRoutine ||
                DateUtils.isSameDay(targetDate, now));
        final isDone = currentTask.isCompletedOn(targetDate);

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            title: Text(
              currentTask.isRoutine ? 'Routine Detail' : 'Deadline Detail',
            ),
            backgroundColor: AppColors.surface,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios),
              onPressed: () => Navigator.pop(context),
            ),
            actions: [
              if (!store.offlineMode && !store.savingChecklist) ...[
                IconButton(
                  tooltip: "Edit task",
                  icon: const Icon(
                    Icons.edit_outlined,
                    color: AppColors.primary,
                  ),
                  onPressed: () async {
                    final updated = await Navigator.push<Task>(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            AddTaskScreen(store: store, task: currentTask),
                      ),
                    );
                    if (updated != null) {
                      store.updateTask(updated);
                    }
                  },
                ),
                IconButton(
                  tooltip: "Delete task",
                  icon: const Icon(
                    Icons.delete_outline,
                    color: AppColors.error,
                  ),
                  onPressed: () => _confirmDelete(context, store, currentTask),
                ),
              ],
            ],
          ),
          bottomNavigationBar:
              !store.offlineMode && currentTask.canCompleteOn(targetDate)
              ? SafeArea(
                  top: false,
                  minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: ElevatedButton.icon(
                    onPressed: store.savingChecklist
                        ? null
                        : () => toggleWithUndo(
                            context,
                            store,
                            currentTask,
                            targetDate,
                            closeDetails: true,
                          ),
                    icon: Icon(
                      isDone ? Icons.replay : Icons.check_circle_outline,
                    ),
                    label: Text(isDone ? 'Reopen Task' : 'Mark as Complete'),
                    style: ElevatedButton.styleFrom(
                      foregroundColor: isDone
                          ? AppColors.textPrimary
                          : Colors.white,
                      backgroundColor: isDone
                          ? AppColors.warning
                          : AppColors.success,
                    ),
                  ),
                )
              : null,
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.08),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primaryLight,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              currentTask.isRoutine ? 'Routine' : 'Deadline',
                              style: const TextStyle(
                                color: AppColors.primary,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          PriorityBadge(priority: currentTask.priority),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: isDone
                                  ? AppColors.success.withValues(alpha: 0.1)
                                  : AppColors.warning.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              isDone
                                  ? '✓ Completed'
                                  : lateOccurrence
                                  ? 'Overdue'
                                  : 'Pending',
                              style: TextStyle(
                                color: isDone
                                    ? AppColors.success
                                    : AppColors.warning,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        currentTask.title,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (currentTask.description != null &&
                          currentTask.description!.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        _buildSectionLabel('Description'),
                        Text(
                          currentTask.description!,
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                _buildInfoGrid(currentTask),

                if (currentTask.dueTime != null) ...[
                  const SizedBox(height: 12),
                  _buildInfoTile(
                    Icons.schedule,
                    'Due time',
                    '${currentTask.dueTime!.format()} MYT',
                    AppColors.primary,
                  ),
                ],
                if (currentTask.isRoutine) ...[
                  const SizedBox(height: 12),
                  _buildInfoTile(
                    Icons.access_time,
                    'Time',
                    _formatRoutineTime(currentTask),
                    AppColors.primary,
                  ),
                  const SizedBox(height: 12),
                  _buildInfoTile(
                    Icons.repeat,
                    'Repeat',
                    _formatRepeat(currentTask),
                    AppColors.primary,
                  ),
                  if (currentTask.isRepeatingRoutine &&
                      currentTask.repeatUntil != null) ...[
                    const SizedBox(height: 12),
                    _buildInfoTile(
                      Icons.event_outlined,
                      'Repeat until',
                      MaterialLocalizations.of(context)
                          .formatMediumDate(currentTask.repeatUntil!),
                      AppColors.primary,
                    ),
                  ],
                ],

                const SizedBox(height: 12),
                _buildInfoTile(
                  Icons.notifications_none,
                  'Reminder',
                  currentTask.reminderMinutes != null
                      ? '${currentTask.reminderMinutes} minutes before'
                      : 'Off',
                  AppColors.secondary,
                ),

                if (currentTask.locationName != null) ...[
                  const SizedBox(height: 12),
                  _buildInfoTile(
                    Icons.location_on_outlined,
                    'Location',
                    currentTask.locationName!,
                    AppColors.primary,
                  ),
                ],

                if (currentTask.subtasks.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _checklist(context, currentTask, store, targetDate),
                ],
                if (currentTask.photoPath != null) ...[
                  const SizedBox(height: 12),
                  _buildSectionLabel('Attached Photo'),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.file(
                      File(currentTask.photoPath!),
                      width: double.infinity,
                      height: 200,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        height: 100,
                        alignment: Alignment.center,
                        color: AppColors.primaryLight,
                        child: const Text('Photo unavailable offline'),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  String _formatRoutineTime(Task t) {
    final start = t.startTime?.format() ?? '09:00 AM';
    final end = t.endTime?.format() ?? '10:00 AM';
    return '$start – $end';
  }

  String _formatRepeat(Task t) {
    switch (t.repeatRule) {
      case 'daily':
        return 'Daily';
      case 'weekdays':
        const names = ['', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
        if (t.weekdays.isEmpty) return 'Weekly';
        return 'Weekly (${t.weekdays.map((d) => names[d]).join(', ')})';
      default:
        return 'Never';
    }
  }

  Widget _checklist(
    BuildContext context,
    Task task,
    TaskStore store,
    DateTime date,
  ) {
    final key = task.checklistKey(date);
    final done = task.subtasks.where((item) => item.doneOn(key)).length;
    final total = task.subtasks.length;
    final scheduled = task.canCompleteOn(date);
    final enabled = scheduled && !store.offlineMode && !store.savingChecklist;
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                const Text(
                  'Subtasks',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                if (scheduled)
                  Text(
                    '$done of $total completed · ${(100 * done / total).round()}%',
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
            if (task.isRepeatingRoutine)
              Text(
                scheduled
                    ? MaterialLocalizations.of(context).formatMediumDate(date)
                    : 'Open a scheduled date in Calendar to check items.',
              ),
            if (scheduled) ...[
              const SizedBox(height: 10),
              LinearProgressIndicator(
                value: done / total,
                color: AppColors.success,
              ),
            ],
            for (final item in task.subtasks)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                activeColor: AppColors.success,
                value: scheduled && item.doneOn(key),
                title: Text(
                  item.title,
                  style: TextStyle(
                    decoration: scheduled && item.doneOn(key)
                        ? TextDecoration.lineThrough
                        : null,
                  ),
                ),
                onChanged: enabled
                    ? (_) => store.toggleSubtask(task, item, date)
                    : null,
              ),
          ],
        ),
      ),
    );
  }

  void _confirmDelete(BuildContext context, TaskStore store, Task currentTask) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Task'),
        content: const Text('Are you sure you want to delete this task?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              if (currentTask.id != null) {
                store.deleteTask(currentTask.id!);
              }
              Navigator.pop(context);
              Navigator.pop(context);
            },
            child: const Text(
              'Delete',
              style: TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoGrid(Task t) {
    return Row(
      children: [
        Expanded(
          child: _buildInfoCard(
            Icons.calendar_today_outlined,
            t.isRoutine ? 'Start Date' : 'Due Date',
            '${t.dueDate.day} ${_monthName(t.dueDate.month)} ${t.dueDate.year}',
            AppColors.primary,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildInfoCard(
            Icons.category_outlined,
            'Category',
            t.category,
            AppColors.secondary,
          ),
        ),
      ],
    );
  }

  Widget _buildInfoCard(
    IconData icon,
    String label,
    String value,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(height: 8),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoTile(
    IconData icon,
    String label,
    String value,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }

  String _monthName(int month) {
    const months = [
      '',
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return months[month];
  }
}
