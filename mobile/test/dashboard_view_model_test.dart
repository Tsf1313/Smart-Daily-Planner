import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_daily_planner/app/app_theme.dart';
import 'package:smart_daily_planner/features/dashboard/presentation/view_models/dashboard_view_model.dart';
import 'package:smart_daily_planner/features/planner/data/models/task_model.dart'
    show Task;
import 'package:smart_daily_planner/features/planner/data/repositories/task_store.dart';
import 'package:smart_daily_planner/features/planner/presentation/demo_shell/dashboard_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final loader = FontLoader('Poppins');
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      loader.addFont(rootBundle.load('assets/fonts/Poppins-$weight.ttf'));
    }
    await loader.load();
  });
  final day = DateTime(2026, 12, 15);
  Task entry(String id, int offset) => Task(
    id: id,
    title: id,
    dueDate: day.add(Duration(days: offset)),
    category: 'Assignment',
    priority: 'high',
  );
  test('Home separates overdue and future deadlines and follows completion and midnight', () {
    final store = TaskStore.empty();
    var now = day;
    final model = DashboardViewModel(store, clock: () => now);
    expect(model.state.progress, 0);
    final today = entry('Today', 0);
    for (final task in [
      today,
      entry('Late', -1),
      entry('Near', 1),
      entry('Far', 2),
      entry('Finished', 3).copyWith(isCompleted: true),
    ]) {
      model.add(task);
    }
    expect(model.state.upcoming.map((t) => t.id), ['Near', 'Far']);
    expect(model.state.overdue.single.id, 'Late');
    expect(model.state.pending, 1);
    model.toggle(today, now);
    expect(model.state.progress, 1);
    model.toggle(today, now);
    expect(model.state.progress, 0);
    store.updatePreferences(offlineMode: true);
    model.toggle(today, now);
    model.add(entry('Blocked', 0));
    expect(model.state.pending, 1);
    expect(model.state.done, 0);
    now = day.add(const Duration(days: 1));
    expect(model.state.today.single.id, 'Near');
    expect(model.state.overdue.length, 2);
  });
  testWidgets('Home fits a narrow phone with Poppins and opens profile', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final store = TaskStore.empty()
      ..addTask(
        entry(
          'A long assignment with a long description in the title',
          0,
        ).copyWith(dueDate: DateTime.now()),
      );
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: DashboardScreen(
          store: store,
          displayName: 'Thian Swee Feng',
          onProfile: () => tapped = true,
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Profile'));
    expect(tapped, isTrue);
    await tester.tap(find.byTooltip('Mark as complete'));
    await tester.pumpAndSettle();
    expect(find.text('100%'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
