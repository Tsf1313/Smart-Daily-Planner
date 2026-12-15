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
}
