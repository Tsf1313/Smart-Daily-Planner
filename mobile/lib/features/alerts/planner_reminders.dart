import 'dart:io';

import 'package:flutter/services.dart' show PlatformException;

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

class PlannerReminders {
  static void Function()? onOpen;
  static bool _pendingOpen = false;
  static void _open(String? payload) {
    if (payload != 'planner' && payload != 'planner-test') return;
    final handler = onOpen;
    if (handler == null) {
      _pendingOpen = true;
    } else {
      handler();
    }
  }

  static Future<void> listenForTaps() async {
    if (!Platform.isAndroid) return;
    await init();
    if (_pendingOpen && onOpen != null) {
      _pendingOpen = false;
      onOpen!();
    }
  }

  static Future<bool> testAndroidAlert() async {
    await init();
    final android = plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) return false;
    if (await android.areNotificationsEnabled() != true &&
        await android.requestNotificationsPermission() != true) {
      return false;
    }
    await plugin.show(
      id: 3999,
      title: 'SmartPlan test reminder',
      body: 'Tap to open your Alerts page.',
      payload: 'planner-test',
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'planner_alerts',
          'Planner reminders',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
    );
    return true;
  }

  static final plugin = FlutterLocalNotificationsPlugin();
  static Future<void>? _ready;
  static Future<void> init() => _ready ??= _init();
  static Future<void> _init() async {
    zones.initializeTimeZones();
    await plugin.initialize(
      onDidReceiveNotificationResponse: (response) => _open(response.payload),
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
    final launch = await plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp == true) {
      _open(launch?.notificationResponse?.payload);
    }
  }

  static Future<void> _tail = Future.value();
  static Future<void> replace(List<Task> tasks, {bool ask = false}) {
    if (!Platform.isAndroid) return Future.value();
    final next = _tail.then((_) async {
      await init();
      for (final request in await plugin.pendingNotificationRequests()) {
        if (request.payload == 'planner') await plugin.cancel(id: request.id);
      }
      // Cancel obsolete tray items before reusing numeric alarm IDs.
      try {
        for (final alert in await plugin.getActiveNotifications()) {
          final tag = alert.tag;
          final id = alert.id;
          if (id == null) continue;
          final obsolete = tag == null
              ? alert.channelId == 'planner_alerts' && id >= 4000 && id < 4060
              : tag.startsWith('planner:') && !isCurrentReminder(tag, tasks);
          if (obsolete) await plugin.cancel(id: id, tag: tag);
        }
      } on PlatformException {
        // A device that cannot list tray items can still schedule alarms.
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
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              'planner_alerts',
              'Planner reminders',
              tag: reminderTag(reminder),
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
