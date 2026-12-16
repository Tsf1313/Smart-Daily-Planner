import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:smart_daily_planner/features/planner/data/models/task_model.dart';
import 'package:smart_daily_planner/features/planner/data/repositories/live_planner.dart';
import 'package:smart_daily_planner/core/network/planner_client.dart';
import 'package:smart_daily_planner/core/storage/deadline_cache.dart';

void main() {
  test(
    'live HTTP round trip to disposable Express app with in-memory data',
    () async {
      final process = await Process.start('node', [
        '-e',
        r"""
 const { createApp }=require('./src/app');
 const server=createApp({verifyFirebaseToken:async()=>({firebaseUid:'dev-test',email:'demo@example.org',name:'Demo'})}).listen(0,'127.0.0.1',()=>console.log(server.address().port))
 """,
      ], workingDirectory: '../backend');
      addTearDown(() => process.kill());
      final port = int.parse(
        String.fromCharCodes(
          await process.stdout.first.timeout(const Duration(seconds: 8)),
        ).trim(),
      );
      final folder = await Directory.systemTemp.createTemp();
      addTearDown(() => folder.delete(recursive: true));
      final client = http.Client();
      addTearDown(client.close);
      final api = PlannerClient(
        Uri.parse('http://127.0.0.1:$port/api/v1/'),
        client,
        () async => 'local-test',
      );
      final messages = <String>[];
      final store = LivePlanner(
        api,
        DeadlineCache('student', directory: () async => folder),
        messages.add,
      );
      Future<void> settle() async {
        for (int i = 0; store.busy && i < 200; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        expect(messages, isEmpty);
        expect(store.busy, isFalse);
      }

      await store.refresh();
      final day = DateTime.now().add(const Duration(days: 2));
      final original = File('${folder.path}/test.png');
      final bytes = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
      );
      await original.writeAsBytes(bytes);
      final task = Task(
        photoPath: original.path,
        title: 'Report',
        dueTime: const TimeOfDay(hour: 15, minute: 5),
        subtasks: const [Subtask('Draft')],
        locationName: 'Library pin',
        latitude: 2.32,
        longitude: 111.84,
        category: 'Assignment',
        priority: 'high',
        dueDate: day,
      );
      Task? created;
      store.onCreated = (value) => created = value;
      store.addTask(task);
      await settle();
      expect(created?.title, task.title);
      final id = store.tasks.single.id!;
      final report = store.tasks.single;
      store.toggleSubtask(report, report.subtasks.single, day);
      await settle();
      expect(store.tasks.single.subtasks.single.isCompleted, isTrue);
      expect(store.tasks.single.isCompleted, isFalse);
      final key = 'Deadline:$id:${Task.dateKey(day)}T00:00';
      store.updatePreferences(
        defaultReminderMinutes: 30,
        weekStartsMonday: false,
      );
      store.markAlerts([key], dismiss: true);
      await store.preferencesSaved;
      final otherFolder = await Directory.systemTemp.createTemp();
      addTearDown(() => otherFolder.delete(recursive: true));
      final second = LivePlanner(
        api,
        DeadlineCache('student', directory: () async => otherFolder),
        messages.add,
      );
      await second.refresh();
      expect(second.tasks.single.subtasks.single.isCompleted, isTrue);
      expect(second.tasks.single.dueTime?.format(), '03:05 PM');
      expect(second.defaultReminderMinutes, 30);
      expect(second.weekStartsMonday, isFalse);
      expect(second.dismissedAlerts, contains(key));
      second.updatePreferences(offlineMode: true);
      second.updatePreferences(defaultReminderMinutes: 15);
      await second.preferencesSaved;
      await store.refresh();
      expect(store.defaultReminderMinutes, 30);
      await second.refresh();
      await store.refresh();
      expect(store.defaultReminderMinutes, 15);
      await original.delete();
      final copy = File(store.tasks.single.photoPath!);
      expect(await copy.readAsBytes(), bytes);
      store.updateTask(
        store.tasks.single.copyWith(title: 'Changed', clearDueTime: true),
      );
      await settle();
      expect(store.tasks.single.title, 'Changed');
      expect(store.tasks.single.dueTime, isNull);
      expect(await File(store.tasks.single.photoPath!).readAsBytes(), bytes);
      expect(store.tasks.single.locationName, 'Library pin');
      expect(store.tasks.single.facilityId, isNull);
      expect(store.tasks.single.latitude, 2.32);
      expect(store.tasks.single.longitude, 111.84);
      store.toggleComplete(id);
      await settle();
      expect(store.tasks.single.isCompleted, isTrue);
      store.deleteTask(id);
      await settle();
      expect(store.tasks, isEmpty);
      expect(await copy.exists(), isFalse);
      store.addTask(
        Task(
          title: 'Study',
          type: 'routine',
          category: 'Study',
          priority: 'medium',
          dueDate: day,
          startTime: const TimeOfDay(hour: 9, minute: 0),
          endTime: const TimeOfDay(hour: 11, minute: 0),
          repeatRule: 'weekdays',
          weekdays: [day.weekday],
        ),
      );
      await settle();
      final routine = store.tasks.single.id!;
      store.toggleComplete(routine, date: day);
      await settle();
      expect(store.tasks.single.isCompletedOn(day), isTrue);
      expect(
        store.tasks.single.isCompletedOn(day.add(const Duration(days: 7))),
        isFalse,
      );
      store.toggleComplete(routine, date: day.add(const Duration(days: 1)));
      await settle();
      expect(store.tasks.single.completedDates, hasLength(1));
      store.toggleComplete(routine, date: day);
      await settle();
      expect(store.tasks.single.isCompletedOn(day), isFalse);
      store.deleteTask(routine);
      await settle();
      expect(store.tasks, isEmpty);
      final last = DateTime(day.year, day.month, day.day + 2);
      store.addTask(
        Task(
          title: 'Reading',
          subtasks: const [Subtask('Read introduction')],
          type: 'routine',
          category: 'Study',
          priority: 'medium',
          dueDate: day,
          startTime: const TimeOfDay(hour: 8, minute: 0),
          endTime: const TimeOfDay(hour: 9, minute: 0),
          repeatRule: 'daily',
          repeatUntil: last,
        ),
      );
      await settle();
      final daily = store.tasks.single;
      store.toggleSubtask(daily, daily.subtasks.single, last);
      await settle();
      final step = store.tasks.single.subtasks.single;
      expect(step.doneOn(Task.dateKey(day)), isFalse);
      expect(step.doneOn(Task.dateKey(last)), isTrue);
      expect(daily.occursOn(last), isTrue);
      expect(daily.occursOn(last.add(const Duration(days: 1))), isFalse);
      store.toggleComplete(daily.id!, date: day);
      await settle();
      await store.refresh();
      expect(store.tasks.single.isCompletedOn(day), isTrue);
      expect(store.tasks.single.isCompletedOn(last), isFalse);
    },
  );
}
