import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_daily_planner/core/storage/deadline_cache.dart';
import 'package:smart_daily_planner/features/dashboard/presentation/pages/dashboard_page.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_daily_planner/core/network/planner_client.dart';
import 'package:smart_daily_planner/features/alerts/deadline_reminders.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const entry = Deadline('1', 'Private report', '2099-01-01');
  const channel = MethodChannel('dexterous.com/flutter/local_notifications');
  final pending = <int, Map>{};
  bool allowed = true;
  late DeadlineReminders service;

  setUp(() {
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    pending.clear();
    allowed = true;
    service = DeadlineReminders('alice', FlutterLocalNotificationsPlugin());
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          switch (call.method) {
            case 'initialize':
              return true;
            case 'requestNotificationsPermission':
              return allowed;
            case 'pendingNotificationRequests':
              return pending.values.toList();
            case 'zonedSchedule':
              pending[call.arguments['id']] = call.arguments;
              return null;
            case 'cancel':
              pending.remove(call.arguments['id']);
              return null;
            default:
              throw UnsupportedError(call.method);
          }
        });
  });

  test('9 AM MYT crosses year boundaries and rejects invalid dates', () {
    expect(
      ReminderChoice.previous.instant(entry),
      DateTime.utc(2098, 12, 31, 1),
    );
    expect(ReminderChoice.today.instant(entry), DateTime.utc(2099, 1, 1, 1));
    expect(
      ReminderChoice.today.instant(const Deadline('2', 'Bad', '2026-02-31')),
      isNull,
    );
  });

  test(
    'rescheduling replaces one alarm, preserves other tasks and hides titles',
    () async {
      const other = Deadline('2', 'Exam', '2099-01-02');
      await service.save(entry, ReminderChoice.today);
      expect(pending.values.single['body'], isNot(contains(entry.title)));
      await service.save(other, ReminderChoice.today);
      await service.save(entry, ReminderChoice.previous);
      expect(pending.length, 2);
      expect(await service.restore([entry, other], authoritative: true), {
        '1': ReminderChoice.previous,
        '2': ReminderChoice.today,
      });
      await service.save(entry, ReminderChoice.off);
      expect(pending.length, 1);
      await service.restore([], authoritative: false);
      expect(pending.length, 1);
      await service.restore([], authoritative: true);
      expect(pending, isEmpty);
    },
  );

  test('permission denial and elapsed dates schedule nothing', () async {
    allowed = false;
    await expectLater(
      service.save(entry, ReminderChoice.today),
      throwsStateError,
    );
    allowed = true;
    await expectLater(
      service.save(
        const Deadline('3', 'Past', '2020-01-01'),
        ReminderChoice.today,
      ),
      throwsStateError,
    );
    expect(pending, isEmpty);
  });
  testWidgets('dashboard sets, reloads and disables a reminder', (
    tester,
  ) async {
    final client = MockClient(
      (_) async => http.Response(
        '{"data":[{"id":"1","title":"Private report","dueDate":"2099-01-01"}]}',
        200,
      ),
    );
    final api = PlannerClient(
      Uri.parse('https://example.test/api/v1/'),
      client,
      () async => 'token',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DashboardPage(api: api, cache: _Cache(), reminders: service),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final bell = find.byTooltip('Reminder for Private report');
    await tester.tap(bell);
    await tester.pumpAndSettle();
    await tester.tap(find.text('One day before'));
    await tester.pumpAndSettle();
    expect(pending.length, 1);
    await tester.tap(find.byTooltip('Refresh deadlines'));
    await tester.pumpAndSettle();
    expect(find.textContaining('One day before · 9 AM MYT'), findsOneWidget);
    await tester.tap(bell);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Turn off reminder'));
    await tester.pumpAndSettle();
    expect(pending, isEmpty);
    expect(find.byIcon(Icons.notifications_none), findsOneWidget);
  });
}

class _Cache extends DeadlineCache {
  _Cache() : super('alice', directory: () async => Directory.systemTemp);
  @override
  Future<void> save(List<Deadline> entries) async {}
}
