import 'package:flutter/foundation.dart';

import '../../../planner/data/models/task_model.dart';
import '../../../planner/data/repositories/task_store.dart';

@immutable
class DashboardState {
  final DateTime now;
  final List<Task> today, overdue, upcoming;
  final int done;
  final bool readOnly;
  const DashboardState._(
    this.now,
    this.today,
    this.overdue,
    this.upcoming,
    this.done,
    this.readOnly,
  );
  static String deadlineLabel(DateTime due, DateTime today, String date) {
    DateTime day(DateTime d) => DateTime.utc(d.year, d.month, d.day);
    final days = day(due).difference(day(today)).inDays;
    return switch (days) {
      0 => 'Due today',
      1 => 'Tomorrow · $date',
      -1 => 'Overdue by 1 day · $date',
      < 0 => 'Overdue by ${-days} days · $date',
      _ => 'In $days days · $date',
    };
  }

  int get pending => today.length - done;
  double get progress => today.isEmpty ? 0 : done / today.length;
  String get greeting => now.hour < 12
      ? 'Good Morning'
      : now.hour < 18
      ? 'Good Afternoon'
      : 'Good Evening';
}

/// Shares the planner repository and the shell's minute tick. No second cache.
class DashboardViewModel implements Listenable {
  final TaskStore _repository;
  final DateTime Function() _clock;
  DashboardViewModel(this._repository, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  @override
  void addListener(VoidCallback listener) => _repository.addListener(listener);
  @override
  void removeListener(VoidCallback listener) =>
      _repository.removeListener(listener);

  DashboardState get state {
    final now = _clock();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final today = <Task>[], overdue = <Task>[], upcoming = <Task>[];
    var done = 0;
    for (final task in _repository.tasks) {
      if (task.overdueAt(now)) {
        overdue.add(task);
      } else if (task.occursOn(now)) {
        today.add(task);
        if (task.isCompletedOn(now)) done++;
      } else if (task.isDeadline &&
          !task.isCompleted &&
          !task.dueDate.isBefore(tomorrow)) {
        upcoming.add(task);
      }
    }
    upcoming.sort((a, b) => a.dueDate.compareTo(b.dueDate));
    return DashboardState._(
      now,
      List.unmodifiable(today),
      List.unmodifiable(overdue),
      List.unmodifiable(upcoming),
      done,
      _repository.offlineMode,
    );
  }

  void toggle(Task task, DateTime occurrence) {
    if (!_repository.offlineMode && task.id != null) {
      _repository.toggleComplete(task.id!, date: occurrence);
    }
  }

  void add(Task task) {
    if (!_repository.offlineMode) _repository.addTask(task);
  }
}
