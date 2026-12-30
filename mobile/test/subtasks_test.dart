import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_daily_planner/app/app_theme.dart';
import 'package:smart_daily_planner/features/planner/data/repositories/live_planner.dart';
import 'package:smart_daily_planner/features/planner/data/repositories/task_store.dart';
import 'package:smart_daily_planner/features/planner/presentation/pages/add_task_screen.dart';
import 'package:smart_daily_planner/features/planner/presentation/pages/task_detail_screen.dart';

void main() {
  final routine = decodeTask({
    'id': 'r1',
    'title': 'Study',
    'kind': 'routine',
    'startDate': '2027-01-04',
    'repeat': 'daily',
    'startTime': '08:00',
    'endTime': '09:00',
    'checklistVersion': 4,
    'subtasks': [
      {
        'id': 's1',
        'title': 'Read notes',
        'completedDates': ['2027-01-04'],
      },
    ],
  }, null);

  test('editing sends stable IDs and leaves progress to the server', () {
    final body = encodeTask(
      routine.copyWith(
        subtasks: [routine.subtasks.single.renamed('Review notes')],
      ),
    );
    expect(body['checklistVersion'], 4);
    expect(body['subtasks'], [
      {'id': 's1', 'title': 'Review notes'},
    ]);
  });

  testWidgets(
    'routine progress follows the calendar date and respects offline mode',
    (tester) async {
      final store = TaskStore.empty()..addTask(routine);
      Future<void> show(int day) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: TaskDetailScreen(
              task: routine,
              store: store,
              occurrenceDate: DateTime(2027, 1, day),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Read notes'));
        await tester.pumpAndSettle();
      }

      await show(5);
      expect(find.text('0 of 1 completed · 0%'), findsOneWidget);
      await tester.tap(find.text('Read notes'));
      await tester.pumpAndSettle();
      expect(find.text('1 of 1 completed · 100%'), findsOneWidget);
      expect(store.tasks.single.isCompletedOn(DateTime(2027, 1, 5)), isFalse);
      await tester.tap(find.text('Read notes'));
      await tester.pumpAndSettle();
      store.offlineMode = true;
      await show(4);
      expect(find.text('1 of 1 completed · 100%'), findsOneWidget);
      expect(
        tester
            .widget<CheckboxListTile>(find.byType(CheckboxListTile))
            .onChanged,
        isNull,
      );
    },
  );

  testWidgets('create, validate, rename and remove a draft item', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: AddTaskScreen(store: TaskStore.empty()),
      ),
    );
    Future<void> press(Finder target) async {
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await press(find.text('Add subtask'));
    await press(find.text('Add'));
    expect(find.text('Enter a subtask title'), findsOneWidget);
    final field = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextFormField),
    );
    await tester.enterText(field, 'First');
    await press(find.text('Add'));
    await press(find.byTooltip('Rename subtask'));
    await tester.enterText(field, 'Second');
    await press(find.text('Save'));
    expect(find.text('Second'), findsOneWidget);
    await press(find.byTooltip('Remove subtask'));
    expect(find.text('Second'), findsNothing);
  });
}
