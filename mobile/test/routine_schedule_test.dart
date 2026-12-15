import 'package:flutter_test/flutter_test.dart';
import 'package:smart_daily_planner/features/planner/data/models/task_model.dart';

void main() {
  final monday = DateTime(2026, 12, 14);
  final tuesday = DateTime(2026, 12, 15);
  final weekly = Task(
    title: 'Study',
    type: 'routine',
    category: 'Study',
    priority: 'medium',
    dueDate: monday,
    startTime: const TimeOfDay(hour: 9, minute: 0),
    endTime: const TimeOfDay(hour: 11, minute: 0),
    repeatRule: 'weekdays',
    weekdays: const [1],
  );
  test('Monday completion never creates a Tuesday occurrence', () {
    final done = weekly.toggleCompletedOn(monday);
    expect(done.overdueAt(tuesday), isFalse);
    expect(done.toggleCompletedOn(tuesday), same(done));
    expect(done.isCompletedOn(tuesday), isFalse);
    expect(done.isCompletedOn(DateTime(2026, 12, 21)), isFalse);
    expect(done.toggleCompletedOn(monday).isCompletedOn(monday), isFalse);
  });
  test('only scheduled occurrences after end time are overdue', () {
    expect(weekly.overdueAt(DateTime(2026, 12, 21, 10)), isFalse);
    expect(weekly.overdueAt(DateTime(2026, 12, 21, 12)), isTrue);
    expect(weekly.overdueAt(tuesday), isFalse);
    expect(weekly.toggleCompletedOn(DateTime(2026, 12, 7)), same(weekly));
    final deadline = Task(
      title: 'Report',
      category: 'Study',
      priority: 'high',
      dueDate: monday,
    );
    expect(deadline.overdueAt(tuesday), isTrue);
    expect(deadline.toggleCompletedOn(tuesday).overdueAt(tuesday), isFalse);
  });
}
