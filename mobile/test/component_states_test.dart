import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_daily_planner/app/app_theme.dart';
import 'package:smart_daily_planner/core/widgets/planner_components.dart';
import 'package:smart_daily_planner/features/planner/presentation/widgets/planner_pickers.dart';
import 'package:smart_daily_planner/features/planner/data/repositories/task_store.dart';
import 'package:smart_daily_planner/features/planner/presentation/pages/task_list_screen.dart';

void main() {
  Future<void> launch(
    WidgetTester tester,
    VoidCallback Function(BuildContext) callback,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: Builder(
            builder: (ctx) =>
                TextButton(onPressed: callback(ctx), child: const Text('Open')),
          ),
        ),
      ),
    );
    await tap(tester, 'Open');
  }

  testWidgets('Task success can open the list or be dismissed', (tester) async {
    bool? view;
    await launch(
      tester,
      (ctx) => () async {
        view = await showTaskSuccess(ctx, 'Study', 'Wed, Dec 16');
      },
    );
    await tap(tester, 'View in Task List');
    expect(view, isTrue);
    await tap(tester, 'Open');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(view, isFalse);
  });
  testWidgets('Skeleton and reconnect action work at narrow width', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 560));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var retries = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: Column(
            children: [
              ConnectionBanner(retry: () => retries++),
              const Expanded(child: PlannerSkeleton()),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Syncing tasks…'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    expect(retries, 1);
  });
  testWidgets('Time wheel, noon, midnight and quick choices', (tester) async {
    TimeOfDay? saved;
    await launch(
      tester,
      (ctx) => () async {
        saved = await plannerTime(
          context: ctx,
          initialTime: const TimeOfDay(hour: 0, minute: 5),
        );
      },
    );
    await tap(tester, 'Confirm Time');
    expect(saved, const TimeOfDay(hour: 0, minute: 5));
    await tap(tester, 'Open');
    await tap(tester, '12:00 PM');
    await tap(tester, 'Confirm Time');
    expect(saved, const TimeOfDay(hour: 12, minute: 0));
    await tap(tester, 'Open');
    await tester.drag(
      find.byType(ListWheelScrollView).first,
      const Offset(0, -66),
    );
    await tester.pumpAndSettle();
    await tap(tester, 'Confirm Time');
    expect(saved, const TimeOfDay(hour: 1, minute: 5));
    await tap(tester, 'Open');
    await tap(tester, '8:00 PM');
    await tap(tester, 'AM');
    await tap(tester, 'Confirm Time');
    expect(saved, const TimeOfDay(hour: 8, minute: 0));
  });
  testWidgets('Date bounds and leap day are respected', (tester) async {
    DateTime? saved;
    await launch(
      tester,
      (ctx) => () async {
        saved = await plannerDate(
          context: ctx,
          initialDate: DateTime(2028, 2, 28),
          firstDate: DateTime(2028, 2, 28),
          lastDate: DateTime(2028, 3, 1),
          tasks: [],
          monday: false,
        );
      },
    );
    await tap(tester, '27');
    await tap(tester, 'Confirm Date');
    expect(saved, DateTime(2028, 2, 28));
    await tap(tester, 'Open');
    await tap(tester, '29');
    await tap(tester, 'Confirm Date');
    expect(saved, DateTime(2028, 2, 29));
  });
  testWidgets('Cancel and confirm return different delete decisions', (
    tester,
  ) async {
    bool? deleted;
    await launch(
      tester,
      (ctx) => () async {
        deleted = await confirmTaskDeletion(ctx, 'Study');
      },
    );
    await tap(tester, 'Cancel');
    expect(deleted, isFalse);
    await tap(tester, 'Open');
    await tap(tester, 'Delete');
    expect(deleted, isTrue);
  });
  testWidgets('Empty task list offers a working first task action', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: TaskListScreen(store: TaskStore.empty()),
      ),
    );
    await tap(tester, '+  Create First Task');
    expect(find.text('Add New Task'), findsOneWidget);
  });
}

Future<void> tap(WidgetTester tester, String label) async {
  final target = find.text(label);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}
