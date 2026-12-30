import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide TimeOfDay;
import 'package:smart_daily_planner/app/app_theme.dart';
import 'package:smart_daily_planner/features/planner/data/models/task_model.dart';
import 'package:smart_daily_planner/features/planner/presentation/pages/add_task_screen.dart';
import 'package:smart_daily_planner/features/planner/presentation/pages/task_detail_screen.dart';

void main() {
  for (final routine in [true, false]) {
    testWidgets(
      'long address wraps in ${routine ? "routine" : "deadline"} details and editor',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        const address =
            'Stadium Tun Zaidi, Jalan Stadium, 96000 Sibu, Sarawak, Malaysia';
        final task = Task(
          id: 'address-test',
          title: 'Reading',
          category: 'Personal',
          priority: 'high',
          type: routine ? 'routine' : 'deadline',
          dueDate: DateTime.now(),
          locationName: address,
          startTime: routine ? const TimeOfDay(hour: 8, minute: 0) : null,
          endTime: routine ? const TimeOfDay(hour: 9, minute: 0) : null,
          repeatRule: routine ? 'daily' : null,
        );
        for (final screen in [
          TaskDetailScreen(task: task),
          AddTaskScreen(task: task),
        ]) {
          await tester.pumpWidget(
            MaterialApp(theme: AppTheme.lightTheme, home: screen),
          );
          await tester.pumpAndSettle();
          final label = find.text(address);
          expect(label, findsOneWidget);
          expect(tester.getSize(label).height, greaterThan(25));
          expect(tester.getRect(label).right, lessThan(360));
        }
      },
    );
  }
}
