import '../lib/features/alerts/reminder_plan.dart';
import '../lib/features/planner/data/models/task_model.dart';

void check(bool ok, String label) {
  if (!ok) throw StateError(label);
  print('PASS $label');
}

void main() {
  final now = malaysiaNow(DateTime.utc(2026, 12, 21, 15, 30));
  final day = DateTime(2026, 12, 22);
  final task = Task(
    id: 'a',
    title: 'Report',
    category: 'Study',
    priority: 'high',
    dueDate: day,
    dueTime: const TimeOfDay(hour: 0, minute: 10),
    reminderMinutes: 30,
  );
  final routine = Task(
    id: 'b',
    title: 'Read',
    type: 'routine',
    category: 'Study',
    priority: 'low',
    dueDate: day,
    startTime: const TimeOfDay(hour: 9, minute: 0),
    reminderMinutes: 15,
  );
  final list = upcomingReminders([routine, task, task], now);
  check(
    list.length == 2 && list.first.at == DateTime(2026, 12, 21, 23, 40),
    '30-minute deadline, midnight MYT and duplicate suppression',
  );
  check(list.last.at == DateTime(2026, 12, 22, 8, 45), '15-minute routine');
  final pending = [
    (id: 4000, payload: alarmKey(list.first, true), title: 'Report'),
  ];
  final kept = AlarmPlan(list, true, pending);
  check(
    kept.cancel.isEmpty && kept.schedule.keys.single == 4001,
    'keep exact alarm on refresh',
  );
  check(
    AlarmPlan(list, false, pending).cancel.single == 4000,
    'permission change',
  );
  check(
    AlarmPlan(list, true, [
          (id: 4000, payload: 'planner', title: 'Old'),
        ]).cancel.single ==
        4000,
    'replace legacy alarms',
  );
  check(
    AlarmPlan([], true, pending).cancel.single == 4000,
    'cancel obsolete alarms',
  );
  check(
    AlarmPlan(list, true, [
          (id: 4000, payload: 'other', title: 'Other'),
        ]).schedule.keys.first ==
        4001,
    'preserve unrelated alarms',
  );
  check(
    AlarmPlan(list, true, [
          (id: 4000, payload: pending.first.payload, title: 'Old'),
        ]).cancel.single ==
        4000,
    'update changed title',
  );
  check(
    upcomingReminders([task.copyWith(isCompleted: true)], now).isEmpty,
    'completed deadline',
  );
  check(upcomingReminders([task], day).isEmpty, 'skip past reminder');
}
