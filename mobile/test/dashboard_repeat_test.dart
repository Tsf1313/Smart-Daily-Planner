import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_daily_planner/app/app_theme.dart';
import 'package:smart_daily_planner/features/planner/data/models/task_model.dart'
    as model;
import 'package:smart_daily_planner/features/planner/data/repositories/task_store.dart';
import 'package:smart_daily_planner/features/planner/presentation/demo_shell/dashboard_screen.dart';
import 'package:smart_daily_planner/features/planner/presentation/pages/add_task_screen.dart';

void main() {
  testWidgets('dashboard scrolls past four tasks and three deadlines', (
    tester,
  ) async {
    final store = TaskStore.empty();
    final now = DateTime.now();
    for (int i = 0; i < 6; i++) {
      for (final offset in [0, i + 1]) {
        store.addTask(
          model.Task(
            id: '$i-$offset',
            title: offset == 0 ? 'Today $i' : 'Upcoming $i',
            dueDate: DateTime(now.year, now.month, now.day + offset),
            category: 'Study',
            priority: 'medium',
          ),
        );
      }
    }
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: DashboardScreen(store: store, displayName: 'TSF'),
      ),
    );
    for (int i = 0; i < 6; i++) {
      expect(find.text('Today $i'), findsOneWidget);
      expect(find.text('Upcoming $i'), findsOneWidget);
    }
    await tester.ensureVisible(find.text('Upcoming 5'));
    await tester.pumpAndSettle();
    expect(find.text('Upcoming 5').hitTestable(), findsOneWidget);
  });
  for (final rule in ['Daily', 'Weekly']) {
    testWidgets('$rule end date can be set, edited and cleared', (
      tester,
    ) async {
      model.Task? saved;
      Future<void> tap(String label) async {
        final target = find.text(label);
        await tester.pumpAndSettle();
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Builder(
            builder: (ctx) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  saved = await Navigator.push<model.Task>(
                    ctx,
                    MaterialPageRoute(
                      builder: (_) => AddTaskScreen(task: saved),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tap('Open');
      await tap('Routine Activity');
      await tester.enterText(find.byType(TextFormField).first, 'Test routine');
      expect(find.text('No end date'), findsNothing);
      await tap(rule);
      await tap('No end date');
      await tap('Confirm Date');
      await tap('Save Routine Activity');
      expect(saved!.repeatUntil, saved!.dueDate);
      expect(saved!.occursOn(saved!.dueDate), isTrue);
      expect(
        saved!.occursOn(saved!.dueDate.add(const Duration(days: 7))),
        isFalse,
      );
      await tap('Open');
      final clear = find.byTooltip('Clear end date');
      await tester.ensureVisible(clear);
      await tester.tap(clear);
      await tester.pumpAndSettle();
      expect(find.text('No end date'), findsOneWidget);
      await tap('Update Task');
      expect(saved!.repeatUntil, isNull);
    });
  }
}
