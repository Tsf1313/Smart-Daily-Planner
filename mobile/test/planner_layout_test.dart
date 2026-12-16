import 'dart:convert';

import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:smart_daily_planner/core/network/planner_client.dart';
import 'package:smart_daily_planner/features/locations/presentation/pages/map_pin_page.dart';
import 'package:smart_daily_planner/features/auth/presentation/pages/sign_in_page.dart';
import 'package:smart_daily_planner/features/planner/presentation/demo_shell/notifications_screen.dart';
import 'package:smart_daily_planner/features/planner/presentation/demo_shell/preferences_screen.dart';
import 'package:smart_daily_planner/features/profile/presentation/pages/profile_page.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_daily_planner/app/app_theme.dart';
import 'package:smart_daily_planner/features/calendar/presentation/pages/calendar_screen.dart';
import 'package:smart_daily_planner/features/planner/data/models/task_model.dart'
    show Task;
import 'package:smart_daily_planner/features/planner/data/repositories/task_store.dart';
import 'package:smart_daily_planner/features/planner/presentation/pages/add_task_screen.dart';
import 'package:smart_daily_planner/features/planner/presentation/pages/task_list_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final fonts = FontLoader('Poppins');
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      fonts.addFont(rootBundle.load('assets/fonts/Poppins-$weight.ttf'));
    }
    await fonts.load();
  });
  Future<void> show(WidgetTester tester, Widget page) async {
    await tester.binding.setSurfaceSize(const Size(320.4, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.lightTheme, home: page),
    );
    await tester.pumpAndSettle();
  }

  TaskStore sample() {
    final store = TaskStore.empty();
    for (int i = 0; i < 10; i++) {
      store.addTask(
        Task(
          id: '$i',
          title: 'Study $i',
          dueDate: DateTime.now(),
          priority: 'medium',
          category: 'Assignment',
        ),
      );
    }
    return store;
  }

  testWidgets(
    'Calendar handles ten deadlines, month changes and date selection at fractional width',
    (tester) async {
      await show(tester, CalendarScreen(store: sample()));
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Weekly'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('10').last);
      await tester.pumpAndSettle();
      expect(find.textContaining('Deadlines ·'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Monthly'));
      await tester.pumpAndSettle();
      for (final action in ['Next month', 'Previous month']) {
        await tester.tap(find.byTooltip(action));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      expect(find.textContaining('10 tasks'), findsOneWidget);
      await tester.tap(find.text('1').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Today'));
      await tester.pumpAndSettle();
      expect(find.text('Study 9'), findsOneWidget);
    },
  );
  testWidgets('Tasks filters show updated completion and details actions', (
    tester,
  ) async {
    await show(tester, TaskListScreen(store: sample()));
    await tester.tap(find.byTooltip('Mark as complete').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Study 9'), findsOneWidget);
    expect(find.text('Study 8'), findsNothing);
    await tester.tap(find.text('Study 9'));
    await tester.pumpAndSettle();
    expect(find.text('Reopen Task').hitTestable(), findsOneWidget);
    await tester.tap(find.byTooltip('Edit task'));
    await tester.pumpAndSettle();
    expect(find.text('Update Task').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Save stays visible for both task types on a small phone', (
    tester,
  ) async {
    await show(tester, AddTaskScreen(store: TaskStore.empty()));
    expect(find.text('Save Deadline Task').hitTestable(), findsOneWidget);
    await tester.tap(find.text('Routine Activity'));
    await tester.pumpAndSettle();
    expect(find.text('Save Routine Activity').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Alerts keep read actions accessible on a small phone', (
    tester,
  ) async {
    await show(tester, const NotificationsScreen());
    await tester.tap(find.text('Mark all read'));
    await tester.pumpAndSettle();
    expect(find.text('Mark all read'), findsNothing);
    expect(find.text('Task Reminder'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Preferences remain readable with reminder controls disabled', (
    tester,
  ) async {
    final store = TaskStore.empty();
    await show(tester, PreferencesScreen(planner: store));
    await tester.tap(find.text('Task Reminders'));
    await tester.pumpAndSettle();
    expect(store.notificationsEnabled, isFalse);
    expect(find.text('Start Week on Monday'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Long account email and Save Changes fit on a small phone', (
    tester,
  ) async {
    const email =
        'longstudentemailaddressfortesting123456789@students.example.org';
    await show(
      tester,
      EditProfilePage(name: 'Test', email: email, save: (_) async {}),
    );
    expect(find.text(email), findsOneWidget);
    expect(find.text('Save Changes').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Login opens the reset form on a small phone', (tester) async {
    await show(tester, const SignInPage());
    expect(find.text('Welcome Back 👋'), findsOneWidget);
    await tester.ensureVisible(find.text('Forgot Password?'));
    await tester.tap(find.text('Forgot Password?'));
    await tester.pumpAndSettle();
    expect(find.text('Send Reset Link').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Map keeps the saved pin and name while the keyboard opens', (
    tester,
  ) async {
    final client = MockClient(
      (_) async => http.Response.bytes(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
        ),
        200,
        headers: {'content-type': 'image/png'},
      ),
    );
    await show(
      tester,
      MapPinPage(
        api: PlannerClient(
          Uri.parse('https://example.org/api/v1/'),
          MockClient((request) async {
            expect(request.method, 'POST');
            expect(request.url.path, '/api/v1/saved-locations');
            expect(jsonDecode(request.body)['name'], 'Science Library');
            return http.Response('{"data":{"saved":true}}', 200);
          }),
          () async => 'test',
        ),
        locateOnOpen: false,
        latitude: 2.31,
        longitude: 111.84,
        initialName: 'Library',
        tileProvider: NetworkTileProvider(httpClient: client),
      ),
    );
    final map = tester.element(find.byType(FlutterMap));
    await tester.enterText(find.byType(TextField), 'Science Library');
    addTearDown(tester.view.resetViewInsets);
    tester.view.viewInsets = FakeViewPadding(
      bottom: 240 * tester.view.devicePixelRatio,
    );
    await tester.pumpAndSettle();
    expect(tester.element(find.byType(FlutterMap)), same(map));
    expect(find.text('Science Library'), findsOneWidget);
    await tester.tap(find.byTooltip('Save location'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Location saved'), findsOneWidget);
    await tester.ensureVisible(find.text('Confirm Location'));
    await tester.pumpAndSettle();
    expect(find.text('Confirm Location').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
