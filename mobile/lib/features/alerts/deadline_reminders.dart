import 'dart:convert';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as zones;
import 'package:timezone/timezone.dart' as tz;

import '../../core/network/planner_client.dart';

enum ReminderChoice {
  today('On the due date', 0),
  previous('One day before', 1),
  off('Turn off reminder', -1);

  const ReminderChoice(this.label, this.days);
  final String label;
  final int days;

  DateTime? instant(Deadline entry) {
    final date = DateTime.tryParse(entry.dueDate);
    if (this == off ||
        date == null ||
        date.toIso8601String().split('T').first != entry.dueDate) {
      return null;
    }
    // 09:00 in Malaysia (UTC+8), independent of the device time zone.
    return DateTime.utc(date.year, date.month, date.day - days, 1);
  }
}

class DeadlineReminders {
  DeadlineReminders(this.uid, this.plugin);
  final String uid;
  final FlutterLocalNotificationsPlugin plugin;
  static const prefix = 'smartplan.deadline.v1:';
  late final Future<void> _ready = _initialize();

  Future<void> _initialize() async {
    zones.initializeTimeZones();
    await plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
  }

  String _key(Deadline entry, ReminderChoice choice) =>
      prefix + jsonEncode([uid, entry.id, entry.dueDate, choice.name]);

  Future<Map<String, ReminderChoice>> restore(
    List<Deadline> entries, {
    required bool authoritative,
  }) async {
    await _ready;
    final keys = {
      for (final entry in entries)
        for (final choice in ReminderChoice.values)
          if (choice != ReminderChoice.off)
            _key(entry, choice): (entry, choice),
    };
    final active = <String, ReminderChoice>{};
    for (final request in await plugin.pendingNotificationRequests()) {
      if (request.payload?.startsWith(prefix) != true) continue;
      final match = keys[request.payload];
      if (match == null) {
        if (authoritative) await plugin.cancel(id: request.id);
      } else {
        active[match.$1.id] = match.$2;
      }
    }
    return active;
  }

  Future<void> save(Deadline entry, ReminderChoice choice) async {
    await _ready;
    final pending = await plugin.pendingNotificationRequests();
    final keys = ReminderChoice.values.map((c) => _key(entry, c)).toSet();
    final current = pending.where((r) => keys.contains(r.payload)).firstOrNull;
    if (choice == ReminderChoice.off) {
      if (current != null) await plugin.cancel(id: current.id);
      return;
    }
    final instant = choice.instant(entry);
    if (instant == null || !instant.isAfter(DateTime.now())) {
      throw StateError('This reminder time has passed.');
    }
    final android = plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (await android?.requestNotificationsPermission() != true) {
      throw StateError(
        'Allow notifications in Android Settings and try again.',
      );
    }
    final used = pending.map((r) => r.id).toSet();
    var id = 1000;
    while (used.contains(id)) {
      id++;
    }
    await plugin.zonedSchedule(
      id: current?.id ?? id,
      payload: _key(entry, choice),
      title: 'SmartPlan deadline',
      body: choice == ReminderChoice.today
          ? 'A task is due today. Open your dashboard to review it.'
          : 'A task is due tomorrow. Open your dashboard to review it.',
      scheduledDate: tz.TZDateTime.from(
        instant,
        tz.getLocation('Asia/Kuala_Lumpur'),
      ),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'deadline_reminders',
          'Deadline reminders',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }
}
