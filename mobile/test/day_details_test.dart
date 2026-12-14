import 'package:flutter_test/flutter_test.dart';
import 'package:smart_daily_planner/core/network/planner_client.dart';

void main() {
  final now = DateTime(2026, 12, 14, 12);
  final past = RoutineSlot(
    'Read',
    DateTime(2026, 12, 14, 9),
    DateTime(2026, 12, 14, 10),
    false,
  );
  final later = RoutineSlot(
    'Read',
    DateTime(2026, 12, 14, 14),
    DateTime(2026, 12, 14, 15),
    false,
  );
  test('counts occurrences separately and excludes overdue from progress', () {
    final stats = DayDetails(
      '2026-12-14',
      {'a': true},
      [past, later],
    ).counts([const Deadline('a', 'Report', '2026-12-14')], now);
    expect(stats.done, 1);
    expect(stats.pending, 1);
    expect(stats.overdue, 1);
    expect(stats.progress, 0.5);
  });
  test('no percentage when only overdue routines exist', () {
    expect(
      DayDetails('2026-12-14', {}, [past]).counts([], now).progress,
      isNull,
    );
  });
}
