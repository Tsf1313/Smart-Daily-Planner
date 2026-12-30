import '../../../../core/widgets/planner_components.dart';
import '../widgets/completion_feedback.dart';

import 'package:material_ui/material_ui.dart';

import '../../../../app/app_theme.dart';
import '../../data/models/task_model.dart';
import '../../data/repositories/task_store.dart';
import '../pages/add_task_screen.dart';
import '../widgets/planner_task_card.dart';
import '../pages/task_detail_screen.dart';

import '../../../dashboard/presentation/view_models/dashboard_view_model.dart';

class DashboardScreen extends StatelessWidget {
  final VoidCallback? onSeeAllTasks, onProfile;
  final TaskStore? store;
  final String? displayName;
  const DashboardScreen({
    super.key,
    this.store,
    this.displayName,
    this.onSeeAllTasks,
    this.onProfile,
  });

  @override
  Widget build(BuildContext context) {
    final repository = store ?? TaskStore.instance;
    final vm = DashboardViewModel(repository);
    final name = store == null
        ? repository.userName
        : displayName?.trim() ?? '';
    return ListenableBuilder(
      listenable: vm,
      builder: (context, _) {
        final state = vm.state;
        Widget tile(Task task, {bool upcoming = false}) => PlannerTaskCard(
          task: task,
          now: state.now,
          onOpen: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => TaskDetailScreen(store: store, task: task),
            ),
          ),
          onToggle: upcoming || state.readOnly || task.id == null
              ? null
              : () => toggleWithUndo(context, repository, task, state.now),
        );
        const heading = TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        );
        return Scaffold(
          body: SafeArea(
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 88),
              child: Column(
                children: [
                  _Header(
                    state: state,
                    name: name.isEmpty ? 'Student' : name,
                    onProfile: onProfile,
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (store == null && state.readOnly)
                          const Text('Offline Read-Only Mode active'),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            const Expanded(
                              child: Text("Today's Tasks", style: heading),
                            ),
                            TextButton(
                              onPressed: onSeeAllTasks,
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                              ),
                              child: const Text(
                                'See all →',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (state.today.isEmpty)
                          const Text('No tasks for today.'),
                        for (final task in state.today) tile(task),
                        if (state.overdue.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          const Text('Overdue Tasks', style: heading),
                          const SizedBox(height: 8),
                          for (final task in state.overdue) tile(task),
                        ],
                        const SizedBox(height: 16),
                        const Text('Upcoming Deadlines', style: heading),
                        const SizedBox(height: 8),
                        if (state.upcoming.isEmpty)
                          const Text('No upcoming deadlines 🎉'),
                        for (final task in state.upcoming)
                          tile(task, upcoming: true),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          floatingActionButton: FloatingActionButton(
            heroTag: 'dashboard-add',
            tooltip: state.readOnly ? 'Reconnect to add tasks' : 'Add task',
            backgroundColor: state.readOnly ? Colors.grey : AppColors.primary,
            onPressed: state.readOnly
                ? null
                : () async {
                    final task = await Navigator.push<Task>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => AddTaskScreen(store: store),
                      ),
                    );
                    if (context.mounted && task != null) vm.add(task);
                  },
            child: state.readOnly
                ? const Icon(Icons.add)
                : const PlannerAddIcon(),
          ),
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  final DashboardState state;
  final String name;
  final VoidCallback? onProfile;
  const _Header({required this.state, required this.name, this.onProfile});
  @override
  Widget build(BuildContext context) {
    final percent = (state.progress * 100).round();
    const gradient = BoxDecoration(
      gradient: LinearGradient(
        colors: [AppColors.primary, AppColors.primaryDark],
      ),
    );
    return Column(
      children: [
        Container(
          width: double.infinity,
          decoration: gradient,
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: DefaultTextStyle(
            style: const TextStyle(
              fontFamily: 'Poppins',
              color: Colors.white,
              fontSize: 12,
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${state.greeting}, $name 👋',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            MaterialLocalizations.of(context)
                                .formatFullDate(state.now),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Profile',
                      onPressed: onProfile,
                      icon: CircleAvatar(
                        radius: 19,
                        backgroundColor: Colors.white24,
                        foregroundColor: Colors.white,
                        child: Text(
                          name.characters.first.toUpperCase(),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    SizedBox.square(
                      dimension: 72,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox.square(
                            dimension: 56,
                            child: CircularProgressIndicator(
                              value: state.progress,
                              color: Colors.white,
                              strokeCap: StrokeCap.round,
                              strokeWidth: 6,
                              backgroundColor: Colors.white24,
                            ),
                          ),
                          SizedBox(
                            width: 44,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Column(
                                children: [
                                  Text(
                                    '$percent%',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const Text(
                                    'done',
                                    style: TextStyle(fontSize: 10),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            "Today's Progress",
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '${state.done} of ${state.today.length} tasks completed',
                          ),
                          const SizedBox(height: 8),
                          Text(
                            state.today.isEmpty
                                ? 'No tasks scheduled'
                                : state.pending == 0
                                ? 'All done! 🎉'
                                : percent >= 50
                                ? 'Keep going! Almost there 🎯'
                                : 'Keep going! 🎯',
                            style: const TextStyle(fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Stack(
          children: [
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 16,
              child: DecoratedBox(decoration: gradient),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  _stat(state.done, 'Done', AppColors.success),
                  const SizedBox(width: 10),
                  _stat(state.pending, 'Pending', AppColors.warning),
                  const SizedBox(width: 10),
                  _stat(state.overdue.length, 'Overdue', AppColors.error),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _stat(int number, String label, Color color) => Expanded(
    child: Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        children: [
          Text(
            '$number',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    ),
  );
}
