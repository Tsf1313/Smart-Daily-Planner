import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_daily_planner/app/app_theme.dart';
import 'package:smart_daily_planner/core/network/planner_client.dart';
import 'package:smart_daily_planner/features/alerts/planner_reminders.dart';
import 'package:smart_daily_planner/features/locations/presentation/pages/saved_locations_page.dart';
import 'package:smart_daily_planner/features/planner/data/repositories/live_planner.dart';
import 'package:smart_daily_planner/features/planner/data/repositories/task_store.dart';
import 'package:smart_daily_planner/features/planner/presentation/pages/add_task_screen.dart';
import 'package:smart_daily_planner/features/planner/presentation/pages/task_list_screen.dart';

void main() {
  final deadline = decodeTask({
    'id': 'deadline',
    'kind': 'deadline',
    'title': 'Report',
    'dueDate': '2027-01-04',
    'dueTime': '15:00',
    'reminderMinutes': 30,
  }, null);

  test('time round trip, overdue, 30-minute reminder and legacy fallback', () {
    expect(encodeTask(deadline)['dueTime'], '15:00');
    expect(deadline.overdueAt(DateTime(2027, 1, 4, 14, 59)), isFalse);
    expect(deadline.overdueAt(DateTime(2027, 1, 4, 15, 1)), isTrue);
    expect(
      upcomingReminders([deadline], DateTime(2027, 1, 4)).single.at,
      DateTime(2027, 1, 4, 14, 30),
    );
    final legacy = deadline.copyWith(clearDueTime: true);
    expect(encodeTask(legacy)['dueTime'], isNull);
    expect(legacy.overdueAt(DateTime(2027, 1, 4, 23, 59)), isFalse);
    expect(
      upcomingReminders([legacy], DateTime(2027, 1, 4)).single.at,
      DateTime(2027, 1, 4, 23, 29),
    );
  });

  test('midnight reminder arrives the previous day', () {
    final early = decodeTask({
      ...encodeTask(deadline),
      'dueTime': '00:05',
      'reminderMinutes': 15,
    }, null);
    expect(
      upcomingReminders([early], DateTime(2027, 1, 3)).single.at,
      DateTime(2027, 1, 3, 23, 50),
    );
  });

  test('weekly schedules only remind on Monday, Wednesday and Friday', () {
    final routine = decodeTask({
      'kind': 'routine',
      'title': 'Study',
      'startDate': '2027-01-04',
      'repeatUntil': '2027-01-10',
      'repeat': 'weekly',
      'weekdays': [1, 3, 5],
      'startTime': '09:00',
      'endTime': '10:00',
      'reminderMinutes': 15,
    }, null);
    expect(encodeTask(routine)['weekdays'], [1, 3, 5]);
    expect(
      upcomingReminders([
        routine,
      ], DateTime(2027, 1, 4)).map((r) => r.at.weekday),
      [1, 3, 5],
    );
  });

  testWidgets('edit a deadline and clear its due time', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: AddTaskScreen(task: deadline, store: TaskStore.empty()),
      ),
    );
    final clear = find.byTooltip('Clear due time');
    await tester.ensureVisible(clear);
    await tester.pumpAndSettle();
    await tester.tap(clear);
    await tester.pumpAndSettle();
    expect(find.text('Add due time (optional)'), findsOneWidget);
  });

  testWidgets('Undo expires after five seconds and keeps the task completed', (
    tester,
  ) async {
    final store = TaskStore.empty()..addTask(deadline);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: TaskListScreen(store: store),
      ),
    );
    await tester.tap(find.byTooltip('Mark as complete'));
    await tester.pumpAndSettle();
    expect(store.tasks.single.isCompleted, isTrue);
    await tester.pump(const Duration(seconds: 4));
    expect(find.text('Undo'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Undo'), findsNothing);
    expect(store.tasks.single.isCompleted, isTrue);
  });

  testWidgets('Undo restores a task after completion', (tester) async {
    final store = TaskStore.empty()..addTask(deadline);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: TaskListScreen(store: store),
      ),
    );
    await tester.tap(find.byTooltip('Mark as complete'));
    await tester.pumpAndSettle();
    expect(store.tasks.single.isCompleted, isTrue);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(store.tasks.single.isCompleted, isFalse);
  });

  testWidgets('Undo remains available after returning from task details', (
    tester,
  ) async {
    final store = TaskStore.empty()..addTask(deadline);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: TaskListScreen(store: store),
      ),
    );
    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();
    expect(find.text('03:00 PM MYT'), findsOneWidget);
    await tester.tap(find.text('Mark as Complete'));
    await tester.pumpAndSettle();
    expect(store.tasks.single.isCompleted, isTrue);
    expect(find.text('My Tasks'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(store.tasks.single.isCompleted, isFalse);
  });

  testWidgets('remove a saved pin with confirmation and reload', (
    tester,
  ) async {
    var removed = false;
    var initial = true;
    final client = MockClient((req) async {
      if (initial) {
        initial = false;
        return http.Response('{}', 503);
      }
      if (req.method == 'DELETE') {
        expect(req.url.path, '/api/v1/saved-locations/one');
        removed = true;
      }
      return http.Response(
        jsonEncode({
          'data': {
            'items': [
              if (!removed)
                {
                  'id': 'one',
                  'latitude': 2.3,
                  'longitude': 111.8,
                  'name': 'Library',
                },
            ],
          },
        }),
        200,
      );
    });
    final api = PlannerClient(
      Uri.parse('https://example.org/api/v1/'),
      client,
      () async => 'test',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: SavedLocationsPage(api: api),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Retry'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Remove saved location'));
    await tester.pumpAndSettle();
    expect(removed, isFalse);
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(removed, isTrue);
    expect(find.textContaining('No saved locations'), findsOneWidget);
  });
}
