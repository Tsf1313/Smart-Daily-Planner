import 'dart:io';

import 'package:smart_daily_planner/features/alerts/admin_invitation.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_daily_planner/app/app_theme.dart';
import 'package:smart_daily_planner/core/network/planner_client.dart';
import 'package:smart_daily_planner/core/storage/deadline_cache.dart';
import 'package:smart_daily_planner/features/alerts/planner_reminders.dart';
import 'package:smart_daily_planner/features/planner/data/repositories/live_planner.dart';
import 'package:smart_daily_planner/features/planner/presentation/demo_shell/notifications_screen.dart';
import 'package:smart_daily_planner/features/dashboard/presentation/view_models/dashboard_view_model.dart';

void main() {
  testWidgets(
    'Invitation remains separate from task alerts and clears on cancellation',
    (tester) async {
      final planner = LivePlanner(
        PlannerClient(
          Uri.parse('https://example.org/api/v1/'),
          MockClient((_) async => throw StateError('No network')),
          () async => 'test',
        ),
        DeadlineCache('test', directory: () async => Directory.systemTemp),
        (_) {},
      );
      addTearDown(planner.dispose);
      Future<void> showOffers(List<AdminInvitation> offers) async {
        await tester.pumpWidget(
          MaterialApp(
            home: NotificationsScreen(planner: planner, invitations: offers),
          ),
        );
        await tester.pumpAndSettle();
      }

      await showOffers([
        AdminInvitation('a@example.org', 'b@example.org', DateTime.utc(2030)),
      ]);
      expect(find.text('No notifications yet'), findsNothing);
      await tester.tap(find.text('Super Admin invitation'));
      await tester.pumpAndSettle();
      expect(find.textContaining('sign in as b@example.org'), findsOneWidget);
      await showOffers([]);
      expect(find.text('Super Admin invitation'), findsNothing);
      expect(find.text('No notifications yet'), findsOneWidget);
    },
  );
  final now = DateTime(2026, 12, 16, 12);
  final routine = {
    'kind': 'routine',
    'id': 'study',
    'title': 'STUDY',
    'startDate': '2026-12-15',
    'startTime': '09:00',
    'endTime': '11:00',
    'repeat': 'none',
  };
  final study = decodeTask(routine, null);
  final reading = decodeTask({
    ...routine,
    'title': 'Reading',
    'id': 'reading',
    'repeat': 'daily',
    'reminderMinutes': 15,
  }, null);
  testWidgets('Home and Alerts agree on missed routines and deadlines', (
    tester,
  ) async {
    final planner =
        LivePlanner(
            PlannerClient(
              Uri.parse('https://example.org/api/v1/'),
              MockClient((_) async => throw StateError('No network')),
              () async => 'test',
            ),
            DeadlineCache('test', directory: () async => Directory.systemTemp),
            (_) {},
          )
          ..items = [
            study,
            reading,
            decodeTask({
              'id': 'd',
              'kind': 'deadline',
              'title': 'Report',
              'dueDate': '2026-12-16',
              'dueTime': '00:35',
            }, null),
          ];
    Future<void> show() async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: NotificationsScreen(planner: planner, clock: () => now),
        ),
      );
      await tester.pumpAndSettle();
    }

    expect(
      DashboardViewModel(planner, clock: () => now).state.overdue,
      hasLength(3),
    );
    await show();
    expect(find.text('Overdue Routine'), findsNWidgets(2));
    expect(find.text('Overdue Task'), findsOneWidget);
    expect(find.text('Reading'), findsOneWidget);
    expect(find.text('2026-12-15 · 11 AM MYT'), findsOneWidget);
    expect(find.text('Task Reminder'), findsNothing);
    planner.dismissedAlerts.add('Overdue:reading:2026-12-16T11:00');
    await show();
    expect(find.text('Overdue Routine'), findsOneWidget);
    expect(find.text('Task Reminder'), findsOneWidget);
    planner.dismissedAlerts.clear();
    planner.items = [
      study.toggleCompletedOn(now),
      reading.toggleCompletedOn(now),
    ];
    await show();
    expect(find.text('Overdue Routine'), findsNothing);
    expect(find.text('Report'), findsNothing);
    expect(find.text('Task Reminder'), findsOneWidget);
    planner.items = [];
    await show();
    expect(find.text('Reading'), findsNothing);
  });
  test('Routine end and Malaysia day boundaries', () {
    expect(
      malaysiaNow(DateTime.utc(2026, 12, 15, 16, 5)),
      DateTime(2026, 12, 16, 0, 5),
    );
    expect(reading.overdueAt(DateTime(2026, 12, 16, 11)), isFalse);
    expect(reading.overdueAt(DateTime(2026, 12, 16, 11, 0, 1)), isTrue);
    expect(reading.overdueAt(DateTime(2026, 12, 17)), isFalse);
    expect(study.overdueAt(DateTime(2026, 12, 17)), isTrue);
  });
  test('Duplicate and stale alarms across midnight', () {
    final row = {
      'id': 'e',
      'kind': 'deadline',
      'title': 'Due',
      'dueDate': '2026-12-17',
      'dueTime': '00:05',
      'reminderMinutes': 15,
    };
    final early = decodeTask(row, null);
    final reminder = upcomingReminders([early, early], now).single;
    expect(reminder.at, DateTime(2026, 12, 16, 23, 50));
    final tag = reminderTag(reminder);
    expect(isCurrentReminder(tag, [early]), isTrue);
    expect(isCurrentReminder(tag, [early.toggleCompletedOn(now)]), isFalse);
    expect(isCurrentReminder(tag, []), isFalse);
    expect(
      isCurrentReminder(tag, [
        decodeTask({...row, 'dueTime': '00:20'}, null),
      ]),
      isFalse,
    );
  });
}
