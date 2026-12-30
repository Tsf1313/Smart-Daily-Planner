import '../../../../core/widgets/planner_components.dart';
import '../../../alerts/planner_reminders.dart' show malaysiaNow;
import '../widgets/completion_feedback.dart';

import 'package:material_ui/material_ui.dart';

import '../../../../app/app_theme.dart';
import '../../data/models/task_model.dart';
import '../../data/repositories/task_store.dart';
import '../../data/repositories/live_planner.dart';
import '../widgets/planner_task_card.dart';
import '../../../../core/widgets/empty_state.dart';
import 'add_task_screen.dart';
import 'task_detail_screen.dart';

class TaskListScreen extends StatefulWidget {
  final TaskStore? store;
  const TaskListScreen({super.key, this.store});

  @override
  State<TaskListScreen> createState() => _TaskListScreenState();
}

class _TaskListScreenState extends State<TaskListScreen> {
  String _selectedFilter = 'all';
  String _selectedCategory = 'All';
  bool _isSearching = false;
  final _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Task> _filterTasks(List<Task> all, String filter, DateTime today) {
    return all.where((t) {
      final isDoneToday = t.isCompletedOn(today);
      final matchesStatus = switch (filter) {
        'pending' =>
          t.canCompleteOn(today) && !isDoneToday && !t.overdueAt(today),
        'done' => isDoneToday,
        'overdue' => t.overdueAt(today),
        _ => true,
      };
      final matchesCategory =
          _selectedCategory == 'All' || t.category == _selectedCategory;
      final matchesSearch =
          _searchQuery.isEmpty ||
          t.title.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          t.category.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          (t.locationName ?? '').toLowerCase().contains(
            _searchQuery.toLowerCase(),
          );
      return matchesStatus && matchesCategory && matchesSearch;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store ?? TaskStore.instance;

    Future<void> addTask() async {
      final newTask = await Navigator.push<Task>(
        context,
        MaterialPageRoute(builder: (_) => AddTaskScreen(store: store)),
      );
      if (newTask != null) {
        store.addTask(newTask);
      }
    }

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final now = malaysiaNow();
        final lists = {
          for (final filter in ['all', 'pending', 'done', 'overdue'])
            filter: _filterTasks(store.tasks, filter, now),
        };
        final filtered = lists[_selectedFilter]!;

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            title: _isSearching
                ? TextField(
                    controller: _searchController,
                    autofocus: true,
                    decoration: const InputDecoration(
                      hintText: 'Tasks or places',
                      border: InputBorder.none,
                      filled: false,
                    ),
                    onChanged: (v) => setState(() => _searchQuery = v),
                  )
                : const Text('My Tasks'),
            backgroundColor: AppColors.surface,
            actions: [
              if (store is LivePlanner)
                IconButton(
                  tooltip: "Refresh tasks",
                  onPressed: store.refresh,
                  icon: const Icon(Icons.refresh),
                ),
              IconButton(
                tooltip: _isSearching ? "Close search" : "Search tasks",
                icon: Icon(_isSearching ? Icons.close : Icons.search),
                onPressed: () {
                  setState(() {
                    _isSearching = !_isSearching;
                    if (!_isSearching) {
                      _searchController.clear();
                      _searchQuery = '';
                    }
                  });
                },
              ),
              IconButton(
                tooltip: "Filter by category",
                icon: const Icon(Icons.filter_list),
                onPressed: _showCategoryFilterSheet,
              ),
            ],
          ),
          body: Column(
            children: [
              if (widget.store == null && store.offlineMode)
                _buildOfflineBanner(),
              _buildFilterChips(lists),
              if (_selectedCategory != 'All')
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 16),
                    child: InputChip(
                      label: Text(_selectedCategory),
                      onDeleted: () =>
                          setState(() => _selectedCategory = 'All'),
                    ),
                  ),
                ),
              Expanded(
                child: filtered.isEmpty
                    ? EmptyState(
                        icon: Icons.event_available_outlined,
                        title: store.tasks.isEmpty
                            ? 'No Tasks Scheduled'
                            : 'No tasks here!',
                        subtitle: store.tasks.isEmpty
                            ? (store.offlineMode
                                  ? 'Reconnect to load your tasks.'
                                  : 'Add your first study session or deadline.')
                            : 'Try another filter or search term.',
                        buttonLabel: store.tasks.isEmpty && !store.offlineMode
                            ? '+  Create First Task'
                            : null,
                        onButtonTap: addTask,
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          final task = filtered[index];
                          final card = PlannerTaskCard(
                            task: task,
                            now: now,
                            onToggle:
                                store.offlineMode ||
                                    task.id == null ||
                                    !task.canCompleteOn(now)
                                ? null
                                : () => toggleWithUndo(
                                    this.context,
                                    store,
                                    task,
                                    now,
                                  ),
                            onOpen: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => TaskDetailScreen(
                                  store: widget.store,
                                  task: task,
                                ),
                              ),
                            ),
                          );
                          if (widget.store != null ||
                              store.offlineMode ||
                              task.id == null) {
                            return card;
                          }
                          return Dismissible(
                            key: ValueKey(task.id),
                            direction: DismissDirection.endToStart,
                            confirmDismiss: (_) =>
                                confirmTaskDeletion(context, task.title),
                            onDismissed: (_) => store.deleteTask(task.id!),
                            background: const Align(
                              alignment: Alignment.centerRight,
                              child: Icon(
                                Icons.delete_outline,
                                color: AppColors.error,
                              ),
                            ),
                            child: card,
                          );
                        },
                      ),
              ),
            ],
          ),
          floatingActionButton: store.tasks.isEmpty && !store.offlineMode
              ? null
              : FloatingActionButton(
                  heroTag: null,
                  onPressed: store.offlineMode ? _showOfflineToast : addTask,
                  backgroundColor: store.offlineMode
                      ? Colors.grey
                      : AppColors.primary,
                  child: store.offlineMode
                      ? const Icon(Icons.add)
                      : const PlannerAddIcon(),
                ),
        );
      },
    );
  }

  Widget _buildOfflineBanner() {
    return Container(
      width: double.infinity,
      color: AppColors.warning.withValues(alpha: 0.15),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: const Row(
        children: [
          Icon(Icons.cloud_off, size: 16, color: AppColors.warning),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Offline Read-Only Mode: Viewing cached tasks. Editing disabled.',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.warning,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showOfflineToast() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Offline mode: connect to internet to edit tasks.'),
      ),
    );
  }

  void _showCategoryFilterSheet() {
    const categories = ['All', 'Study', 'Assignment', 'Health', 'Personal'];
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Filter by Category',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
            ...categories.map(
              (cat) => ListTile(
                title: Text(cat),
                trailing: _selectedCategory == cat
                    ? const Icon(Icons.check, color: AppColors.primary)
                    : null,
                onTap: () {
                  setState(() => _selectedCategory = cat);
                  Navigator.pop(context);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChips(Map<String, List<Task>> lists) => Material(
    color: Colors.white,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      child: Row(
        children: [
          for (final key in lists.keys)
            Expanded(
              child: Semantics(
                selected: _selectedFilter == key,
                child: TextButton(
                  onPressed: () => setState(() => _selectedFilter = key),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    minimumSize: const Size(0, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                    backgroundColor: _selectedFilter == key
                        ? AppColors.primary
                        : Colors.transparent,
                    foregroundColor: _selectedFilter == key
                        ? Colors.white
                        : AppColors.textSecondary,
                  ),
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 3,
                    children: [
                      Text(
                        key[0].toUpperCase() + key.substring(1),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '(${lists[key]!.length})',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
