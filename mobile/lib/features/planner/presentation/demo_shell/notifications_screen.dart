import '../../../alerts/admin_invitation.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../data/repositories/live_planner.dart';
import '../../data/models/task_model.dart';
import '../../../alerts/planner_reminders.dart';
import '../pages/task_detail_screen.dart';

import 'package:material_ui/material_ui.dart';

import '../../../../app/app_theme.dart';

class NotificationsScreen extends StatefulWidget {
  final LivePlanner? planner;
  final DateTime Function()? clock;
  final List<AdminInvitation> invitations;
  final Future<void> Function()? checkInvitations;
  final bool invitationError;
  const NotificationsScreen({
    super.key,
    this.planner,
    this.clock,
    this.invitations = const [],
    this.checkInvitations,
    this.invitationError = false,
  });

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  void mark(_NotifItem n) {
    n.isRead = true;
    if (n.id != null) widget.planner?.markAlerts([n.id!]);
  }

  List<_NotifItem> liveItems(LivePlanner planner) {
    final now = widget.clock?.call() ?? malaysiaNow();
    final reminders = planner.notificationsEnabled
        ? nextPerTask(planner.tasks, now)
        : <Reminder>[];
    final withReminder = reminders.map((r) => r.task.id ?? r.task).toSet();
    final result = <_NotifItem>[];
    final shown = <Object>{};
    void add(
      Task task,
      DateTime day,
      String tag,
      String title,
      String time,
      IconData icon,
      Color color,
    ) {
      final scheduled = tag == 'Reminder'
          ? day.subtract(Duration(minutes: task.reminderMinutes!))
          : day;
      final id =
          '$tag:${task.id}:${scheduled.toIso8601String().substring(0, 16)}';
      if (planner.dismissedAlerts.contains(id) || !shown.add(task.id ?? task)) {
        return;
      }
      result.add(
        _NotifItem(
          id: id,
          isRead: planner.readAlerts.contains(id),
          title: title,
          body: task.title,
          time: time,
          icon: icon,
          color: color,
          open: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => TaskDetailScreen(
                store: planner,
                task: task,
                occurrenceDate: day,
              ),
            ),
          ),
        ),
      );
    }

    for (final t in planner.tasks) {
      if (t.overdueAt(now)) {
        if (t.isRoutine) {
          // One-off routines retain their original day. Repeats follow Home's
          // current-day rule, even when tomorrow already has a reminder.
          final date = t.isRepeatingRoutine ? now : t.dueDate;
          final end = t.endTime;
          final at = DateTime(
            date.year,
            date.month,
            date.day,
            end?.hour ?? 0,
            end?.minute ?? 0,
          );
          add(
            t,
            at,
            'Overdue',
            'Overdue Routine',
            [
              Task.dateKey(at),
              if (end != null) '${end.formatShort()} MYT',
            ].join(' · '),
            Icons.error_outline,
            AppColors.error,
          );
          continue;
        }
        add(
          t,
          t.dueTime == null ? t.dueDate : t.deadlineAt,
          'Overdue',
          'Overdue Task',
          [
            Task.dateKey(t.dueDate),
            if (t.dueTime != null) t.dueTime!.formatShort(),
          ].join(' · '),
          Icons.error_outline,
          AppColors.error,
        );
      } else if (t.isDeadline &&
          !t.isCompleted &&
          !withReminder.contains(t.id ?? t) &&
          (t.occursOn(now) ||
              t.occursOn(DateTime(now.year, now.month, now.day + 1)))) {
        add(
          t,
          t.dueTime == null ? t.dueDate : t.deadlineAt,
          'Deadline',
          'Upcoming Deadline',
          [
            t.occursOn(now) ? 'Today' : 'Tomorrow',
            if (t.dueTime != null) t.dueTime!.formatShort(),
          ].join(' · '),
          Icons.event_outlined,
          AppColors.secondary,
        );
      }
    }
    for (final r in reminders) {
      add(
        r.task,
        r.at.add(Duration(minutes: r.task.reminderMinutes!)),
        'Reminder',
        'Task Reminder',
        '${r.at.toString().substring(0, 16)} MYT',
        Icons.notifications_active_outlined,
        AppColors.primary,
      );
    }
    return result;
  }

  late final List<_NotifItem> samples = [
    _NotifItem(
      icon: Icons.alarm,
      color: AppColors.primary,
      title: 'Task Reminder',
      body: 'Submit Assignment Report is due in 1 hour!',
      time: '10 min ago',
      isRead: false,
    ),
    _NotifItem(
      icon: Icons.warning_amber,
      color: AppColors.error,
      title: 'Overdue Task',
      body: 'Library Book Return was due yesterday.',
      time: '1 hour ago',
      isRead: false,
    ),
    _NotifItem(
      icon: Icons.check_circle,
      color: AppColors.success,
      title: 'Task Completed',
      body: 'Great job! You completed "Study for Midterm".',
      time: '2 hours ago',
      isRead: true,
    ),
    _NotifItem(
      icon: Icons.calendar_today,
      color: AppColors.secondary,
      title: 'Upcoming Deadline',
      body: 'Lab Report is due tomorrow at 11:59 PM.',
      time: 'Yesterday',
      isRead: true,
    ),
    _NotifItem(
      icon: Icons.alarm,
      color: AppColors.primary,
      title: 'Task Reminder',
      body: 'Group Meeting starts in 30 minutes.',
      time: 'Yesterday',
      isRead: true,
    ),
    _NotifItem(
      icon: Icons.info_outline,
      color: AppColors.warning,
      title: 'Weekly Summary',
      body: 'You completed 8 out of 12 tasks this week. Keep it up!',
      time: '3 days ago',
      isRead: true,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final planner = widget.planner;
    final items = planner == null ? samples : liveItems(planner);
    final unread = items.where((n) => !n.isRead).length;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Notifications'),
        backgroundColor: AppColors.surface,
        actions: [
          if (planner != null)
            IconButton(
              tooltip: 'Refresh',
              onPressed: () {
                widget.checkInvitations?.call();
                planner.refresh();
              },
              icon: const Icon(Icons.refresh),
            ),
        ],
      ),
      body:
          items.isEmpty && widget.invitations.isEmpty && !widget.invitationError
          ? _buildEmpty()
          : Column(
              children: [
                if (unread > 0)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          "You have $unread unread notification${unread > 1 ? 's' : ''}",
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.primaryDark,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        TextButton(
                          onPressed: () => setState(() {
                            planner?.markAlerts(
                              items
                                  .where((n) => !n.isRead)
                                  .map((n) => n.id)
                                  .whereType<String>(),
                            );
                            for (final item in items) {
                              item.isRead = true;
                            }
                          }),
                          child: const Text(
                            'Mark all read',
                            style: TextStyle(
                              color: AppColors.primaryDark,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount:
                        items.length +
                        widget.invitations.length +
                        (widget.invitationError ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (widget.invitationError && index == 0) {
                        return ListTile(
                          title: const Text('Couldn’t check admin invitations'),
                          trailing: TextButton(
                            onPressed: widget.checkInvitations,
                            child: const Text('Retry'),
                          ),
                        );
                      }
                      final offset = index - (widget.invitationError ? 1 : 0);
                      if (offset < widget.invitations.length) {
                        return _invitation(widget.invitations[offset]);
                      }
                      final i = offset - widget.invitations.length;
                      return _NotificationCard(
                        item: items[i],
                        onTap: () {
                          final n = items[i];
                          setState(() => mark(n));
                          n.open?.call();
                        },
                        onDismiss: () => setState(() {
                          final id = items[i].id;
                          if (id == null) {
                            samples.removeAt(i);
                          } else {
                            planner?.markAlerts([id], dismiss: true);
                          }
                        }),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }

  Widget _invitation(AdminInvitation offer) => Card(
    color: AppColors.surface,
    margin: const EdgeInsets.only(bottom: 12),
    child: ExpansionTile(
      leading: Icon(
        Icons.admin_panel_settings_outlined,
        color: AppColors.primaryDark,
      ),
      title: const Text('Super Admin invitation'),
      subtitle: Text('From ${offer.sender}\nExpires ${offer.expiryLabel}'),
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      children: [
        Text(
          'To review this invitation, open the SmartPlan admin website and sign in as ${offer.recipient}. Select Accept transfer only if you agree to take over. ${offer.sender} will immediately lose admin access.',
        ),
      ],
    ),
  );

  Widget _buildEmpty() => const EmptyState(
    icon: Icons.notifications_none,
    title: 'No notifications yet',
    subtitle: 'Upcoming deadlines and reminders will appear here.',
  );
}

class _NotifItem {
  final IconData icon;
  final Color color;
  final String title;
  final String body;
  final String time;
  final String? id;
  final VoidCallback? open;
  bool isRead;

  _NotifItem({
    required this.icon,
    required this.color,
    required this.title,
    required this.body,
    required this.time,
    this.id,
    this.open,
    this.isRead = false,
  });
}

class _NotificationCard extends StatelessWidget {
  final _NotifItem item;
  final VoidCallback onTap;
  final VoidCallback onDismiss;

  const _NotificationCard({
    required this.item,
    required this.onTap,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: ValueKey(item.id ?? item),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onDismiss(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: AppColors.error.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(Icons.delete_outline, color: AppColors.error),
      ),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: item.id?.startsWith('Reminder:') == true
                ? const Border(
                    left: BorderSide(color: AppColors.primary, width: 4),
                  )
                : Border.all(
                    color: item.isRead
                        ? const Color(0xFFE5E7EB)
                        : item.color.withValues(alpha: .28),
                  ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: item.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(item.icon, color: item.color, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: TextStyle(
                        fontWeight: item.isRead
                            ? FontWeight.w500
                            : FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.body,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(
                          Icons.access_time,
                          size: 12,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            item.time,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                        if (!item.isRead) ...[
                          const SizedBox(width: 8),
                          Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
