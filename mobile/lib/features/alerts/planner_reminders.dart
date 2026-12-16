import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as zones;
import 'package:timezone/timezone.dart' as tz;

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

List<Reminder> upcomingReminders(List<Task> tasks, DateTime now) {
  final result = <Reminder>[];
  final seen = <(Object, DateTime)>{};
  for (final t in tasks) {
    final minutes = t.reminderMinutes;
    if (minutes == null) continue;
    for (int i = 0; i <= 30; i++) {
      final day = DateTime(now.year, now.month, now.day + i);
      if (!t.occursOn(day) || t.isCompletedOn(day)) continue;
      final time = t.isDeadline ? t.dueTime : t.startTime;
      final at = DateTime(
        day.year,
        day.month,
        day.day,
        time?.hour ?? 23,
        time?.minute ?? 59,
      ).subtract(Duration(minutes: minutes));
      if (at.isAfter(now) && seen.add((t.id ?? t, at))) {
        result.add((at: at, task: t));
      }
    }
  }
  return result..sort((a, b) => a.at.compareTo(b.at));
}

class PlannerReminders {
  static final plugin = FlutterLocalNotificationsPlugin();
  static Future<void>? _ready;
  static Future<void> init() => _ready ??= _init();
  static Future<void> _init() async {
    zones.initializeTimeZones();
    await plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
  }

  static Future<void> _tail = Future.value();
  static Future<void> replace(List<Task> tasks, {bool ask = false}) {
    if (!Platform.isAndroid) return Future.value();
    final next = _tail.then((_) async {
      await init();
      for (final request in await plugin.pendingNotificationRequests()) {
        if (request.payload == 'planner') await plugin.cancel(id: request.id);
      }
      final reminders = upcomingReminders(tasks, malaysiaNow());
      if (reminders.isEmpty) return;
      final android = plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (await android?.areNotificationsEnabled() != true) {
        if (!ask) return;
        if (await android?.requestNotificationsPermission() != true) {
          throw StateError('Notifications disabled');
        }
      }
      final exact = await android?.canScheduleExactNotifications() == true;
      int id = 4000;
      for (final reminder in reminders.take(60)) {
        final t = reminder.task;
        final d = reminder.at;
        if (!d.isAfter(malaysiaNow())) continue;
        await plugin.zonedSchedule(
          id: id++,
          payload: 'planner',
          title: t.title,
          body:
              '${t.isRoutine ? "Starts" : "Due"} in ${t.reminderMinutes} minutes',
          scheduledDate: tz.TZDateTime(
            tz.getLocation('Asia/Kuala_Lumpur'),
            d.year,
            d.month,
            d.day,
            d.hour,
            d.minute,
          ),
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              'planner_alerts',
              'Planner reminders',
              importance: Importance.high,
              priority: Priority.high,
            ),
          ),
          androidScheduleMode: exact
              ? AndroidScheduleMode.exactAllowWhileIdle
              : AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    });
    _tail = next.catchError((Object _) {});
    return next;
  }
}
