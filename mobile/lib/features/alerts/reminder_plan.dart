import '../planner/data/models/task_model.dart';

typedef Reminder = ({DateTime at, Task task});
// Planner clock fields represent Malaysian wall time, even on an emulator set to UTC.
DateTime malaysiaNow([DateTime? instant]) {
  final wall = (instant ?? DateTime.now()).toUtc().add(
    const Duration(hours: 8),
  );
  return DateTime(
    wall.year,
    wall.month,
    wall.day,
    wall.hour,
    wall.minute,
    wall.second,
  );
}

List<Reminder> nextPerTask(List<Task> tasks, DateTime now) {
  final seen = <Object>{};
  return upcomingReminders(
    tasks,
    now,
  ).where((r) => seen.add(r.task.id ?? r.task)).toList();
}

DateTime reminderTime(Task task, DateTime day) {
  final time = task.isDeadline ? task.dueTime : task.startTime;
  return DateTime(
    day.year,
    day.month,
    day.day,
    time?.hour ?? 23,
    time?.minute ?? 59,
  ).subtract(Duration(minutes: task.reminderMinutes!));
}

// Match a delivered Android notification to its original occurrence, even
// when the reminder was scheduled on the evening before a midnight deadline.
String reminderTag(Reminder reminder) =>
    'planner:${reminder.task.id}:${reminder.at.toIso8601String()}:${reminder.task.reminderMinutes}';

bool isCurrentReminder(String tag, Iterable<Task> tasks) {
  final parts = tag.split(':');
  if (parts.length < 4 || parts.first != 'planner') return false;
  final at = DateTime.tryParse(parts.sublist(2, parts.length - 1).join(':'));
  if (at == null) return false;
  for (final task in tasks) {
    final minutes = task.reminderMinutes;
    if (task.id != parts[1] ||
        minutes == null ||
        minutes.toString() != parts.last) {
      continue;
    }
    final day = at.add(Duration(minutes: minutes));
    return task.occursOn(day) &&
        !task.isCompletedOn(day) &&
        reminderTime(task, day) == at;
  }
  return false;
}

List<Reminder> upcomingReminders(List<Task> tasks, DateTime now) {
  final result = <Reminder>[];
  final seen = <(Object, DateTime)>{};
  for (final t in tasks) {
    final minutes = t.reminderMinutes;
    if (minutes == null) continue;
    for (int i = 0; i <= 30; i++) {
      final day = DateTime(now.year, now.month, now.day + i);
      if (!t.occursOn(day) || t.isCompletedOn(day)) continue;
      final at = reminderTime(t, day);
      if (at.isAfter(now) && seen.add((t.id ?? t, at))) {
        result.add((at: at, task: t));
      }
    }
  }
  return result..sort((a, b) => a.at.compareTo(b.at));
}

// Keep unchanged alarms intact across refreshes, including immediately before delivery.
String alarmKey(Reminder r, bool exact) =>
    'smartplan.v2:${exact ? "exact" : "approx"}:${reminderTag(r)}';

class AlarmPlan {
  final cancel = <int>[];
  final schedule = <int, Reminder>{};

  AlarmPlan(
    Iterable<Reminder> reminders,
    bool exact,
    Iterable<({int id, String? payload, String? title})> pending,
  ) {
    final wanted = {for (final r in reminders.take(60)) alarmKey(r, exact): r};
    final used = <int>{};
    for (final item in pending) {
      final key = item.payload ?? '';
      if (key == 'planner' ||
          key.startsWith('smartplan.v2:') ||
          key.startsWith('smartplan.deadline.v1:')) {
        if (wanted.containsKey(key) && wanted[key]!.task.title == item.title) {
          wanted.remove(key);
        } else {
          cancel.add(item.id);
          continue;
        }
      }
      used.add(item.id);
    }
    var id = 4000;
    for (final reminder in wanted.values) {
      while (used.contains(id)) {
        id++;
      }
      schedule[id++] = reminder;
    }
  }
}
