import 'dart:io';

import 'package:flutter/services.dart' show PlatformException;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as zones;
import 'package:timezone/timezone.dart' as tz;

import '../planner/data/models/task_model.dart';

import 'reminder_plan.dart';
export 'reminder_plan.dart';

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

  static const testId = 3900;
  static AndroidFlutterLocalNotificationsPlugin get android => plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >()!;

  static NotificationDetails details({String? tag}) => NotificationDetails(
    android: AndroidNotificationDetails(
      'planner_alerts',
      'Planner reminders',
      icon: 'ic_planner_reminder',
      tag: tag,
      importance: Importance.high,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
    ),
  );

  static Future<bool> configure() async {
    await init();
    if (await android.areNotificationsEnabled() != true &&
        await android.requestNotificationsPermission() != true) {
      throw StateError('Notifications disabled');
    }
    if (await android.canScheduleExactNotifications() != true) {
      await android.requestExactAlarmsPermission();
    }
    return await android.canScheduleExactNotifications() == true;
  }

  static Future<void> testReminder() async {
    await init();
    if (await android.areNotificationsEnabled() != true)
      throw StateError('Notifications disabled');
    if (await android.canScheduleExactNotifications() != true)
      throw StateError('Exact alarms disabled');
    await plugin.zonedSchedule(
      id: testId,
      title: 'SmartPlan reminder test',
      body: 'Your Android reminders are working.',
      scheduledDate: tz.TZDateTime.now(tz.getLocation('Asia/Kuala_Lumpur'))
          .add(const Duration(minutes: 1)),
      notificationDetails: details(),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
    );
  }

  static Future<void> _tail = Future.value();
  static Future<void> replace(
    List<Task> tasks, {
    bool ask = false,
    bool cancelTest = false,
  }) {
    if (!Platform.isAndroid) return Future.value();
    final next = _tail.then((_) async {
      await init();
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
      final platform = android;
      var enabled =
          reminders.isNotEmpty &&
          await platform.areNotificationsEnabled() == true;
      if (!enabled && ask && reminders.isNotEmpty) {
        enabled = await platform.requestNotificationsPermission() == true;
      }
      final exact =
          enabled && await platform.canScheduleExactNotifications() == true;
      final pending = await plugin.pendingNotificationRequests();
      final plan = AlarmPlan(
        enabled ? reminders : const <Reminder>[],
        exact,
        pending.map((p) => (id: p.id, payload: p.payload, title: p.title)),
      );
      for (final id in plan.cancel) {
        await plugin.cancel(id: id);
      }
      if (cancelTest && pending.any((p) => p.id == testId)) {
        await plugin.cancel(id: testId);
      }
      if (!enabled && ask && reminders.isNotEmpty) {
        throw StateError('Notifications disabled');
      }
      for (final entry in plan.schedule.entries) {
        final reminder = entry.value;
        final t = reminder.task;
        final d = reminder.at;
        if (!d.isAfter(malaysiaNow())) continue;
        await plugin.zonedSchedule(
          id: entry.key,
          payload: alarmKey(reminder, exact),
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
          notificationDetails: details(tag: reminderTag(reminder)),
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
