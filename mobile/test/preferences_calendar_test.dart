import 'dart:io';

import 'package:material_ui/material_ui.dart' hide TimeOfDay;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:smart_daily_planner/core/network/planner_client.dart';
import 'package:smart_daily_planner/core/storage/deadline_cache.dart';
import 'package:smart_daily_planner/features/planner/data/models/task_model.dart';
import 'package:smart_daily_planner/features/planner/data/repositories/live_planner.dart';
import 'package:smart_daily_planner/features/planner/data/repositories/task_store.dart';
import 'package:smart_daily_planner/features/planner/presentation/demo_shell/preferences_screen.dart';
import 'package:smart_daily_planner/features/calendar/presentation/pages/calendar_screen.dart';

Task routine(String title, int start, int end) => Task(
  id: title,
  title: title,
  category: 'Study',
  type: 'routine',
  priority: 'medium',
  dueDate: DateTime.now(),
  startTime: TimeOfDay(hour: start, minute: 0),
  endTime: TimeOfDay(hour: end, minute: 0),
);

void main() {
  test(
    'preferences survive reopening for only the signed-in account',
    () async {
      final root = await Directory.systemTemp.createTemp();
      addTearDown(() => root.delete(recursive: true));
      final api = PlannerClient(
        Uri.parse('https://example.org/'),
        MockClient(
          (_) async => http.Response('{"data":{"items":[],"total":0}}', 200),
        ),
        () async => 'test',
      );
      LivePlanner open(String uid) => LivePlanner(
        api,
        DeadlineCache(uid, directory: () async => root),
        fail,
      );
      final a = open('a');
      await a.refresh();
      a.updatePreferences(defaultReminderMinutes: 30, weekStartsMonday: false);
      a.updatePreferences(notificationsEnabled: false);
      await a.preferencesSaved;
      final b = open('b');
      await b.refresh();
      expect(b.notificationsEnabled, isTrue);
      expect(b.weekStartsMonday, isTrue);
      expect(b.defaultReminderMinutes, isNull);
      final again = open('a');
      await again.refresh();
      expect(again.notificationsEnabled, isFalse);
      expect(again.weekStartsMonday, isFalse);
      expect(again.defaultReminderMinutes, 30);
    },
  );
  testWidgets('live preferences omit simulated offline controls', (
    tester,
  ) async {
    final store = TaskStore.empty();
    await tester.pumpWidget(
      MaterialApp(home: PreferencesScreen(planner: store)),
    );
    expect(find.textContaining('Simulate Offline'), findsNothing);
    await tester.tap(find.text('Task Reminders'));
    await tester.pumpAndSettle();
    expect(store.notificationsEnabled, isFalse);
    await tester.tap(find.text('Start Week on Monday'));
    await tester.pumpAndSettle();
    expect(store.weekStartsMonday, isFalse);
  });
  test('connected overlaps form a group, adjacent events remain separate', () {
    final groups = groupRoutines([
      routine('B', 9, 11),
      routine('C', 11, 12),
      routine('A', 8, 10),
    ]);
    expect(groups.map((g) => g.tasks.length), [2, 1]);
    expect(groups.first.start, 480);
    expect(groups.first.end, 660);
  });
  testWidgets('both routines at the same time are reachable in weekly view', (
    tester,
  ) async {
    final store = TaskStore.empty()
      ..addTask(routine('Reading', 8, 9))
      ..addTask(routine('Writing', 8, 9));
    await tester.pumpWidget(MaterialApp(home: CalendarScreen(store: store)));
    await tester.tap(find.text('Weekly'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2×'));
    await tester.pumpAndSettle();
    expect(find.text('Overlapping routines'), findsOneWidget);
    await tester.tap(find.text('Writing').last);
    await tester.pumpAndSettle();
    expect(find.text('Routine Detail'), findsOneWidget);
  });
}
