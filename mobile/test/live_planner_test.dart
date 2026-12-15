import 'package:smart_daily_planner/app/app_theme.dart';

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_daily_planner/app/student_shell.dart';
import 'package:smart_daily_planner/core/network/planner_client.dart';
import 'package:smart_daily_planner/core/storage/deadline_cache.dart';
import 'package:smart_daily_planner/features/planner/data/repositories/live_planner.dart';
import 'package:smart_daily_planner/features/alerts/planner_reminders.dart';
import 'package:smart_daily_planner/features/planner/data/models/task_model.dart'
    as model;

void main() {
  test('photo cleanup matches Windows mixed separators and preserves case', () {
    final keep = {
      cachedPhotoName(r'C:\Temp\5474af16/planner-YQ==/cGhvdG8=.img'),
    };
    expect(
      keep,
      contains(cachedPhotoName(r'C:\Temp\5474af16\planner-YQ==\cGhvdG8=.img')),
    );
    expect(keep, contains(cachedPhotoName('/tmp/planner-YQ==/cGhvdG8=.img')));
    expect(
      keep,
      isNot(
        contains(cachedPhotoName(r'C:\Temp\5474af16\planner-YQ==\old.img')),
      ),
    );
  });
  final now = DateTime.now();
  final today = model.Task.dateKey(now);
  final deadline = {
    'id': 'd1',
    'kind': 'deadline',
    'title': 'Real report',
    'subtasks': [
      {'id': 's', 'title': 'Draft', 'isCompleted': true},
    ],
    'dueDate': today,
    'priority': 'high',
    'category': 'Assignment',
    'isCompleted': false,
  };
  test(
    'daily schedule has one inbox card per task and one alarm per occurrence',
    () {
      final day = DateTime(2026, 12, 15, 7);
      final routine = decodeTask({
        'id': 'r',
        'title': 'Reading',
        'kind': 'routine',
        'startDate': '2026-12-15',
        'repeat': 'daily',
        'startTime': '08:00',
        'endTime': '09:00',
        'reminderMinutes': 15,
      }, null);
      final tasks = [routine, routine];
      expect(upcomingReminders(tasks, day), hasLength(31));
      expect(nextPerTask(tasks, day).single.at, DateTime(2026, 12, 15, 7, 45));
      expect(
        nextPerTask(tasks, DateTime(2026, 12, 15, 8)).single.at,
        DateTime(2026, 12, 16, 7, 45),
      );
      expect(malaysiaNow(DateTime.utc(2026, 12, 14, 23)), day);
    },
  );
  test('weekly reminder only on scheduled, unfinished days', () {
    final t = decodeTask({
      'id': 'r1',
      'title': 'Study',
      'kind': 'routine',
      'startDate': '2026-12-14',
      'repeat': 'weekly',
      'weekdays': [1],
      'startTime': '09:00',
      'endTime': '11:00',
      'reminderMinutes': 15,
      'completedDates': ['2026-12-14'],
    }, null);
    expect(
      upcomingReminders([t], DateTime(2026, 12, 14)).first.at,
      DateTime(2026, 12, 21, 8, 45),
    );
    expect(encodeTask(t)['repeat'], 'weekly');
    expect(encodeTask(t)['weekdays'], [1]);
  });
  test(
    'refresh restores only this account offline and blocks writes',
    () async {
      final dir = await Directory.systemTemp.createTemp();
      addTearDown(() => dir.delete(recursive: true));
      bool online = true;
      var writes = 0;
      final client = MockClient((req) async {
        expect(req.headers['Authorization'], 'Bearer test');
        if (req.method != 'GET') writes++;
        if (!online) throw http.ClientException('Offline');
        return http.Response(
          jsonEncode({
            'data': {
              'items': [deadline],
              'total': 1,
            },
          }),
          200,
        );
      });
      LivePlanner store(String uid) => LivePlanner(
        PlannerClient(
          Uri.parse('https://example.org/api/v1/'),
          client,
          () async => 'test',
        ),
        DeadlineCache(uid, directory: () async => dir),
        (_) {},
      );
      final first = store('one');
      await first.refresh();
      expect(first.tasks.single.priority, 'high');
      online = false;
      final second = store('one');
      await second.refresh();
      expect(second.offlineMode, isTrue);
      expect(second.tasks.single.title, 'Real report');
      final cached = second.tasks.single;
      expect(cached.subtasks.single.isCompleted, isTrue);
      second.toggleSubtask(cached, cached.subtasks.single, now);
      second.toggleComplete('d1');
      final other = store('two');
      await other.refresh();
      expect(other.tasks, isEmpty);
      expect(writes, 0);
    },
  );
  test('503 restores read-only photos, denies writes, and clears denied account only', () async {
    final dir = await Directory.systemTemp.createTemp();
    addTearDown(() => dir.delete(recursive: true));
    int status = 200, writes = 0;
    LivePlanner open(String id) => LivePlanner(
      PlannerClient(
        Uri.parse('https://example.org/api/v1/'),
        MockClient((req) async {
          if (req.method != 'GET') writes++;
          if (status != 200) return http.Response('', status);
          if (req.url.path.contains('/photos/')) return http.Response(id, 200);
          return http.Response(
            jsonEncode({
              'data': {
                'total': 1,
                'items': [
                  {...deadline, 'photoId': 'photo', 'title': id},
                ],
              },
            }),
            200,
          );
        }),
        () async => id,
      ),
      DeadlineCache(id, directory: () async => dir),
      (_) {},
    );
    final a = open('a'), b = open('b');
    await a.refresh();
    await b.refresh();
    final fileA = File(a.tasks.single.photoPath!),
        fileB = File(b.tasks.single.photoPath!);
    expect(await fileA.readAsString(), 'a');
    expect(await fileB.readAsString(), 'b');
    final stale = File('${fileA.parent.path}/old.img');
    await stale.writeAsString('obsolete');
    await a.refresh();
    expect(await stale.exists(), isFalse);
    expect(await fileA.readAsString(), 'a');
    status = 503;
    await a.refresh();
    expect(a.offlineMode, isTrue);
    final restart = open('a');
    await restart.refresh();
    expect(restart.tasks.single.title, 'a');
    expect(await File(restart.tasks.single.photoPath!).readAsString(), 'a');
    final t = restart.tasks.single;
    restart.addTask(t);
    restart.updateTask(t);
    restart.deleteTask(t.id!);
    restart.toggleComplete(t.id!);
    await Future<void>.delayed(Duration.zero);
    expect(writes, 0);
    status = 200;
    await restart.refresh();
    expect(restart.offlineMode, isFalse);
    status = 403;
    await restart.refresh();
    expect(restart.tasks, isEmpty);
    expect(await fileA.exists(), isFalse);
    expect(await fileB.exists(), isTrue);
    status = 503;
    await restart.refresh();
    expect(restart.tasks, isEmpty);
  });
  testWidgets('signed in planner tabs use account data, no sample entries', (
    tester,
  ) async {
    final client = MockClient(
      (req) async => http.Response(
        jsonEncode({
          'data': req.url.hasQuery
              ? {
                  'total': 1,
                  'items': [deadline],
                }
              : [deadline],
        }),
        200,
      ),
    );
    final api = PlannerClient(
      Uri.parse('https://example.org/api/v1/'),
      client,
      () async => 'test',
    );
    final cache = _Cache();
    final planner = LivePlanner(api, cache, (_) {})
      ..offlineMode = false
      ..items = [decodeTask(deadline, null)];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: StudentShell(
          planner: planner,
          api: api,
          cache: cache,
          displayName: 'TSF',
          profile: const Text('Profile details'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> tap(String label) async {
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
    }

    expect(find.text('Real report'), findsOneWidget);
    expect(find.textContaining('TSF'), findsOneWidget);
    planner.updatePreferences(offlineMode: true);
    await tap('Tasks');
    expect(find.text('Read-only. Reconnect to update tasks.'), findsOneWidget);
    expect(find.textContaining('Offline Read-Only Mode'), findsNothing);
    planner.updatePreferences(offlineMode: false);
    await tester.pumpAndSettle();
    expect(find.text('Read-only. Reconnect to update tasks.'), findsNothing);
    expect(find.text('Real report'), findsOneWidget);
    expect(find.text('Library Book Return'), findsNothing);
    await tap('Real report');
    expect(find.text('Deadline Detail'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tap('Calendar');
    await tap('Monthly');
    expect(find.text('Real report'), findsOneWidget);
    await tap('Alerts');
    final tomorrow = model.Task.dateKey(
      malaysiaNow().add(const Duration(days: 1)),
    );
    planner.items = [
      decodeTask({
        ...deadline,
        'dueDate': tomorrow,
        'reminderMinutes': 15,
      }, null),
      decodeTask({
        'id': 'reading',
        'title': 'Reading',
        'kind': 'routine',
        'startDate': tomorrow,
        'repeat': 'daily',
        'startTime': '08:00',
        'endTime': '09:00',
        'reminderMinutes': 15,
      }, null),
    ];
    await tap('Home');
    await tap('Alerts');
    expect(find.text('Reading'), findsOneWidget);
    expect(find.text('You have 2 unread notifications'), findsOneWidget);
    await tap('Mark all read');
    expect(find.text('Mark all read'), findsNothing);
    expect(find.text('Weekly Summary'), findsNothing);
    expect(find.text('Real report'), findsOneWidget);
  });
}

class _Cache extends DeadlineCache {
  _Cache() : super('one', directory: () async => Directory.systemTemp);
  @override
  Future<void> save(List<Deadline> entries) async {}
}
