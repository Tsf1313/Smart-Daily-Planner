import 'package:material_ui/material_ui.dart';

import '../../data/models/task_model.dart' show Task;
import '../../data/repositories/task_store.dart';

Future<void> toggleWithUndo(
  BuildContext context,
  TaskStore store,
  Task task,
  DateTime date, {
  bool closeDetails = false,
}) async {
  final id = task.id;
  if (id == null ||
      store.offlineMode ||
      store.savingChecklist ||
      !task.canCompleteOn(date)) {
    return;
  }
  final messenger = ScaffoldMessenger.of(context);
  final wasDone = task.isCompletedOn(date);
  bool matches(bool done) =>
      !store.offlineMode &&
      !store.savingChecklist &&
      store.tasks.any(
        (t) =>
            t.id == id &&
            t.canCompleteOn(date) &&
            t.isCompletedOn(date) == done,
      );
  if (!matches(wasDone)) return;
  await store.toggleComplete(id, date: date);
  if (!context.mounted || !matches(!wasDone)) return;
  if (closeDetails && ModalRoute.of(context)?.isCurrent == true) {
    Navigator.pop(context);
  }
  messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text(wasDone ? 'Task reopened' : 'Task completed'),
        duration: const Duration(seconds: 5),
        persist: false,
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () {
            if (matches(!wasDone)) store.toggleComplete(id, date: date);
          },
        ),
      ),
    );
}
