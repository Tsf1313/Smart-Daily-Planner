import '../../../../core/widgets/planner_components.dart';
import '../../../planner/presentation/widgets/planner_pickers.dart';
import '../../../alerts/planner_reminders.dart' show malaysiaNow;
import '../../../planner/presentation/widgets/planner_task_card.dart';

import 'package:material_ui/material_ui.dart';

import '../../../../app/app_theme.dart';
import '../../../planner/data/models/task_model.dart';
import '../../../planner/data/repositories/task_store.dart';
import '../../../planner/data/repositories/live_planner.dart';
import '../../../planner/presentation/pages/add_task_screen.dart';
import '../../../planner/presentation/pages/task_detail_screen.dart';

int _start(Task t) =>
    (t.startTime?.hour ?? 9) * 60 + (t.startTime?.minute ?? 0);
int _end(Task t) => t.endTime == null
    ? _start(t) + 60
    : t.endTime!.hour * 60 + t.endTime!.minute;
typedef RoutineGroup = ({int start, int end, List<Task> tasks});
List<RoutineGroup> groupRoutines(Iterable<Task> routines) {
  final sorted = routines.toList()
    ..sort((a, b) => _start(a).compareTo(_start(b)));
  final groups = <RoutineGroup>[];
  for (final t in sorted) {
    final start = _start(t);
    final end = _end(t);
    if (groups.isEmpty || start >= groups.last.end) {
      groups.add((start: start, end: end, tasks: [t]));
    } else {
      final previous = groups.removeLast();
      previous.tasks.add(t);
      groups.add((
        start: previous.start,
        end: end > previous.end ? end : previous.end,
        tasks: previous.tasks,
      ));
    }
  }
  return groups;
}

class CalendarScreen extends StatefulWidget {
  final TaskStore? store;
  const CalendarScreen({super.key, this.store});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  DateTime _selectedDate = malaysiaNow();
  String _categoryFilter = 'All';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store ?? TaskStore.instance;

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final tasks = _categoryFilter == 'All'
            ? store.tasks
            : store.tasks.where((t) => t.category == _categoryFilter).toList();
        final isWeekly = _tabController.index == 1;

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            title: const Text('Calendar'),
            backgroundColor: AppColors.surface,
            actions: [
              if (store is LivePlanner)
                IconButton(
                  tooltip: "Refresh calendar",
                  onPressed: store.refresh,
                  icon: const Icon(Icons.refresh),
                ),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: InkWell(
                  onTap: _showFilterSheet,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: _categoryFilter == 'All'
                          ? AppColors.primaryLight.withValues(alpha: 0.6)
                          : AppColors.primary,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.filter_list,
                      size: 20,
                      color: _categoryFilter == 'All'
                          ? AppColors.textPrimary
                          : Colors.white,
                    ),
                  ),
                ),
              ),
            ],
            bottom: TabBar(
              controller: _tabController,
              labelColor: AppColors.primary,
              unselectedLabelColor: AppColors.textSecondary,
              indicatorColor: AppColors.primary,
              indicatorSize: TabBarIndicatorSize.tab,
              indicatorWeight: 2.5,
              labelPadding: const EdgeInsets.symmetric(horizontal: 4),
              labelStyle: const TextStyle(
                fontFamily: "Poppins",
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
              tabs: const [
                Tab(text: 'Daily'),
                Tab(text: 'Weekly'),
                Tab(text: 'Monthly'),
              ],
            ),
          ),
          body: Column(
            children: [
              if (_tabController.index != 2)
                _buildWeekHeader(tasks, store.weekStartsMonday, isWeekly),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildDayView(tasks),
                    _buildWeekGridView(tasks, store.weekStartsMonday),
                    _monthView(tasks, store),
                  ],
                ),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton(
            heroTag: null,
            backgroundColor: store.offlineMode
                ? Colors.grey
                : AppColors.primary,
            onPressed: () async {
              if (store.offlineMode) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Offline mode: cannot add tasks.'),
                  ),
                );
                return;
              }
              final newTask = await Navigator.push<Task>(
                context,
                MaterialPageRoute(
                  builder: (_) => AddTaskScreen(
                    store: store,
                    task: Task(
                      title: '',
                      type: 'deadline',
                      category: 'Study',
                      priority: 'medium',
                      dueDate: _selectedDate,
                    ),
                  ),
                ),
              );
              if (newTask != null) {
                store.addTask(newTask);
              }
            },
            child: store.offlineMode
                ? const Icon(Icons.add)
                : const PlannerAddIcon(),
          ),
        );
      },
    );
  }

  Future<void> _jumpToDate() async {
    final store = widget.store ?? TaskStore.instance;
    final date = await plannerDate(
      tasks: store.tasks,
      monday: store.weekStartsMonday,
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(1900),
      lastDate: DateTime(2200, 12, 31),
    );
    if (mounted && date != null) setState(() => _selectedDate = date);
  }

  void _shiftMonth(int delta) {
    final first = DateTime(_selectedDate.year, _selectedDate.month + delta);
    final last = DateUtils.getDaysInMonth(first.year, first.month);
    setState(
      () => _selectedDate = DateTime(
        first.year,
        first.month,
        _selectedDate.day.clamp(1, last),
      ),
    );
  }

  Widget _monthView(List<Task> tasks, TaskStore store) {
    final selected = _selectedDate;
    final today = malaysiaNow();
    final first = DateTime(selected.year, selected.month);
    final offset = first
        .difference(_startOfWeek(first, store.weekStartsMonday))
        .inDays;
    final days = DateUtils.getDaysInMonth(first.year, first.month);
    final agenda = tasks.where((t) => t.occursOn(selected)).toList()
      ..sort(
        (a, b) => a.isDeadline == b.isDeadline
            ? _start(a).compareTo(_start(b))
            : a.isDeadline
            ? -1
            : 1,
      );
    final local = MaterialLocalizations.of(context);
    final week = store.weekStartsMonday
        ? ['M', 'T', 'W', 'T', 'F', 'S', 'S']
        : ['S', 'M', 'T', 'W', 'T', 'F', 'S'];
    Widget cell(int number) {
      if (number < 1 || number > days) {
        return const Expanded(child: SizedBox.shrink());
      }
      final date = DateTime(first.year, first.month, number);
      final active = selected.day == number;
      final current = DateUtils.isSameDay(date, today);
      final occupied = tasks.any((t) => t.occursOn(date));
      return Expanded(
        child: Semantics(
          button: true,
          selected: active,
          label:
              '${local.formatFullDate(date)}${occupied ? ", has tasks" : ""}',
          excludeSemantics: true,
          onTap: () => setState(() => _selectedDate = date),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() => _selectedDate = date),
            child: Container(
              margin: const EdgeInsets.all(1),
              constraints: const BoxConstraints(minHeight: 42),
              decoration: BoxDecoration(
                color: active
                    ? AppColors.primary
                    : current
                    ? AppColors.primaryLight
                    : null,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '$number',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: active || current
                          ? FontWeight.bold
                          : FontWeight.w500,
                      color: active ? Colors.white : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: !occupied
                          ? Colors.transparent
                          : active
                          ? Colors.white
                          : AppColors.primary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
      children: [
        Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Previous month',
                      onPressed: first.year == 1900 && first.month == 1
                          ? null
                          : () => _shiftMonth(-1),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Expanded(
                      child: TextButton(
                        onPressed: _jumpToDate,
                        child: Text(
                          _monthYearLabel(first),
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Next month',
                      onPressed: first.year == 2200 && first.month == 12
                          ? null
                          : () => _shiftMonth(1),
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
                Row(
                  children: [
                    for (final day in week)
                      Expanded(
                        child: Center(
                          child: Text(
                            day,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                for (int start = 1 - offset; start <= days; start += 7)
                  Row(children: [for (int i = 0; i < 7; i++) cell(start + i)]),
              ],
            ),
          ),
        ),
        Row(
          children: [
            Expanded(
              child: Text(
                '${local.formatMediumDate(selected)} · ${agenda.length} ${agenda.length == 1 ? "task" : "tasks"}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            TextButton(
              onPressed: () => setState(() => _selectedDate = today),
              child: const Text('Today'),
            ),
          ],
        ),
        if (agenda.isEmpty) const Center(child: Text('No tasks on this date.')),
        for (final task in agenda)
          PlannerTaskCard(
            task: task,
            now: today,
            occurrence: selected,
            onOpen: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => TaskDetailScreen(
                  store: store,
                  task: task,
                  occurrenceDate: selected,
                ),
              ),
            ),
          ),
      ],
    );
  }

  DateTime _startOfWeek(DateTime date, bool mondayStart) {
    if (mondayStart) {
      return date.subtract(Duration(days: date.weekday - 1));
    }
    return date.subtract(Duration(days: date.weekday % 7));
  }

  Widget _buildWeekHeader(List<Task> tasks, bool mondayStart, bool isWeekly) {
    final startOfWeek = _startOfWeek(_selectedDate, mondayStart);

    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              InkWell(
                onTap: () => setState(() {
                  _selectedDate = _selectedDate.subtract(
                    const Duration(days: 7),
                  );
                }),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.chevron_left,
                    size: 20,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              GestureDetector(
                onTap: () => setState(() => _selectedDate = malaysiaNow()),
                child: Text(
                  _monthYearLabel(_selectedDate),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              InkWell(
                onTap: () => setState(() {
                  _selectedDate = _selectedDate.add(const Duration(days: 7));
                }),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.chevron_right,
                    size: 20,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          Row(
            children: [
              if (isWeekly) const SizedBox(width: 32),
              Expanded(
                child: Row(
                  children: List.generate(7, (i) {
                    final day = startOfWeek.add(Duration(days: i));
                    final isSelected = _isSameDay(day, _selectedDate);
                    final isToday = _isSameDay(day, malaysiaNow());
                    final hasTask = tasks.any((t) => t.occursOn(day));

                    return Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _selectedDate = day),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppColors.primary
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                            border: isToday && !isSelected
                                ? Border.all(
                                    color: AppColors.primary,
                                    width: 1.5,
                                  )
                                : null,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _dayLabel(day.weekday).toUpperCase(),
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: isSelected
                                      ? Colors.white70
                                      : AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${day.day}',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: isSelected
                                      ? Colors.white
                                      : (isToday
                                            ? AppColors.primary
                                            : AppColors.textPrimary),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                width: 4,
                                height: 4,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: hasTask
                                      ? (isSelected
                                            ? Colors.white.withValues(
                                                alpha: 0.85,
                                              )
                                            : AppColors.primary)
                                      : Colors.transparent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDayView(List<Task> tasks) {
    final dayEntries = tasks.where((t) => t.occursOn(_selectedDate)).toList();
    final dayDeadlines = dayEntries.where((t) => t.isDeadline).toList();
    final dayRoutines = dayEntries.where((t) => t.isRoutine).toList()
      ..sort((a, b) => _start(a).compareTo(_start(b)));

    return CustomScrollView(
      slivers: [
        if (dayDeadlines.isNotEmpty)
          SliverToBoxAdapter(
            child: Container(
              width: double.infinity,
              color: AppColors.surface,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'DEADLINES DUE',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ...dayDeadlines.map((task) => _buildDeadlineBanner(task)),
                ],
              ),
            ),
          ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
          sliver: SliverList.builder(
            itemCount: 24,
            itemBuilder: (context, hour) {
              final hourRoutines = dayRoutines
                  .where((t) => (t.startTime?.hour ?? 9) == hour)
                  .toList();
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 50,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        _formatHour(hour),
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textHint,
                        ),
                        textAlign: TextAlign.right,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(height: 1, color: const Color(0xFFE5E7EB)),
                        ...hourRoutines.map(
                          (task) => _buildTimelineEvent(task),
                        ),
                        if (hourRoutines.isEmpty) const SizedBox(height: 48),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildDeadlineBanner(Task task) {
    final color = _eventAccentColor(task);
    final isDone = task.isCompletedOn(_selectedDate);
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => TaskDetailScreen(
            store: widget.store,
            task: task,
            occurrenceDate: _selectedDate,
          ),
        ),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: _eventBgColor(task),
          borderRadius: BorderRadius.circular(10),
          border: Border(left: BorderSide(color: color, width: 3)),
        ),
        child: Row(
          children: [
            Icon(Icons.flag_outlined, size: 15, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                task.title,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: color,
                  decoration: isDone ? TextDecoration.lineThrough : null,
                ),
              ),
            ),
            Text(
              task.dueTime?.formatShort() ?? 'Due',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWeekGridView(List<Task> tasks, bool mondayStart) {
    final startOfWeek = _startOfWeek(_selectedDate, mondayStart);
    var startHour = 7;
    for (final task in tasks.where((t) => t.isRoutine)) {
      final hour = task.startTime?.hour ?? 9;
      if (hour < startHour &&
          List.generate(
            7,
            (i) => startOfWeek.add(Duration(days: i)),
          ).any(task.occursOn)) {
        startHour = hour;
      }
    }
    const int endHour = 23;
    final int totalHours = endHour - startHour + 1;
    const double hourHeight = 62.0;
    const double gutterWidth = 48.0;

    final hasAnyDeadlinesThisWeek = List.generate(7, (i) {
      final day = startOfWeek.add(Duration(days: i));
      return tasks.any((t) => t.isDeadline && t.occursOn(day));
    }).any((has) => has);

    return Container(
      color: AppColors.surface,
      child: Column(
        children: [
          if (hasAnyDeadlinesThisWeek)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: const BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: Color(0xFFE5E7EB), width: 1),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(
                    width: gutterWidth,
                    child: Padding(
                      padding: EdgeInsets.only(top: 4, right: 8),
                      child: Text(
                        'DUE',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textHint,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: List.generate(7, (dayIndex) {
                        final day = startOfWeek.add(Duration(days: dayIndex));
                        final dayDeadlines = tasks
                            .where((t) => t.isDeadline && t.occursOn(day))
                            .toList();

                        if (dayDeadlines.length > 1) {
                          return Expanded(
                            child: Semantics(
                              button: true,
                              label:
                                  '${dayDeadlines.length} deadlines on ${MaterialLocalizations.of(context).formatMediumDate(day)}',
                              child: InkWell(
                                onTap: () => _openGroup(day, dayDeadlines),
                                child: Container(
                                  alignment: Alignment.center,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 1,
                                  ),
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryLight,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '${dayDeadlines.length}',
                                    style: const TextStyle(
                                      color: AppColors.primaryDark,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }
                        return Expanded(
                          child: Column(
                            children: dayDeadlines.map((task) {
                              final color = _eventAccentColor(task);
                              final isDone = task.isCompletedOn(day);
                              return GestureDetector(
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => TaskDetailScreen(
                                      store: widget.store,
                                      task: task,
                                      occurrenceDate: day,
                                    ),
                                  ),
                                ),
                                child: Container(
                                  width: double.infinity,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 2,
                                    vertical: 2,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _eventBgColor(task),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border(
                                      left: BorderSide(
                                        color: color,
                                        width: 2.5,
                                      ),
                                    ),
                                  ),
                                  child: Text(
                                    task.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w700,
                                      color: color,
                                      decoration: isDone
                                          ? TextDecoration.lineThrough
                                          : null,
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        );
                      }),
                    ),
                  ),
                ],
              ),
            ),

          Expanded(
            child: SingleChildScrollView(
              child: SizedBox(
                height: totalHours * hourHeight,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: gutterWidth,
                      child: Column(
                        children: List.generate(totalHours, (idx) {
                          final hour = startHour + idx;
                          return SizedBox(
                            height: hourHeight,
                            child: Align(
                              alignment: Alignment.topRight,
                              child: Padding(
                                padding: const EdgeInsets.only(
                                  top: 4,
                                  right: 8,
                                ),
                                child: Text(
                                  _formatHour(hour),
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: AppColors.textHint,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final colWidth = constraints.maxWidth / 7;

                          return Stack(
                            children: [
                              Column(
                                children: List.generate(totalHours, (_) {
                                  return Container(
                                    height: hourHeight,
                                    decoration: const BoxDecoration(
                                      border: Border(
                                        top: BorderSide(
                                          color: Color(0xFFF0F0F5),
                                          width: 1,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      children: List.generate(7, (col) {
                                        return Expanded(
                                          child: Container(
                                            decoration: BoxDecoration(
                                              border: Border(
                                                left: BorderSide(
                                                  color: const Color(
                                                    0xFFF0F0F5,
                                                  ),
                                                  width: col == 0 ? 1 : 0.8,
                                                ),
                                              ),
                                            ),
                                          ),
                                        );
                                      }),
                                    ),
                                  );
                                }),
                              ),
                              ...List.generate(7, (dayIndex) {
                                final day = startOfWeek.add(
                                  Duration(days: dayIndex),
                                );
                                final dayRoutines = tasks
                                    .where(
                                      (t) => t.isRoutine && t.occursOn(day),
                                    )
                                    .toList();

                                return groupRoutines(dayRoutines).map((group) {
                                  final task = group.tasks.first;
                                  final many = group.tasks.length > 1;
                                  final accentColor = many
                                      ? AppColors.primary
                                      : _eventAccentColor(task);
                                  final bgColor = many
                                      ? AppColors.primaryLight
                                      : _eventBgColor(task);
                                  final isDone = group.tasks.every(
                                    (t) => t.isCompletedOn(day),
                                  );
                                  final top =
                                      (group.start / 60 - startHour) *
                                      hourHeight;
                                  final height =
                                      (group.end - group.start) /
                                      60 *
                                      hourHeight;
                                  return Positioned(
                                    left: dayIndex * colWidth + 1,
                                    top: top,
                                    width: colWidth - 2,
                                    height: height,
                                    child: GestureDetector(
                                      onTap: () => _openGroup(day, group.tasks),
                                      child: Container(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 2,
                                          vertical: height < 26 ? 0 : 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: bgColor,
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          border: Border(
                                            left: BorderSide(
                                              color: accentColor,
                                              width: 3,
                                            ),
                                          ),
                                        ),
                                        child: Text(
                                          many
                                              ? '${group.tasks.length}×'
                                              : isDone
                                              ? '✓ ${task.title}'
                                              : task.title,
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            color: accentColor,
                                            height: 1.2,
                                            decoration: isDone
                                                ? TextDecoration.lineThrough
                                                : null,
                                          ),
                                          maxLines: 3,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ),
                                  );
                                });
                              }).expand((widgets) => widgets),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openGroup(DateTime day, List<Task> tasks) async {
    final task = tasks.length == 1
        ? tasks.first
        : await showModalBottomSheet<Task>(
            context: context,
            showDragHandle: true,
            builder: (ctx) => SafeArea(
              child: ListView(
                shrinkWrap: true,
                children: [
                  ListTile(
                    title: Text(
                      tasks.first.isDeadline
                          ? 'Deadlines · ${MaterialLocalizations.of(context).formatMediumDate(day)}'
                          : 'Overlapping routines',
                    ),
                  ),
                  for (final t in tasks)
                    ListTile(
                      leading: Icon(
                        t.isCompletedOn(day)
                            ? Icons.check_circle
                            : t.isDeadline
                            ? Icons.event_outlined
                            : Icons.schedule,
                      ),
                      title: Text(t.title),
                      subtitle: Text(
                        t.isDeadline
                            ? [
                                t.category,
                                if (t.dueTime != null) t.dueTime!.formatShort(),
                              ].join(' · ')
                            : '${t.startTime?.format()} – ${t.endTime?.format()}',
                      ),
                      onTap: () => Navigator.pop(ctx, t),
                    ),
                ],
              ),
            ),
          );
    if (!mounted || task == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TaskDetailScreen(
          store: widget.store,
          task: task,
          occurrenceDate: day,
        ),
      ),
    );
  }

  Widget _buildTimelineEvent(Task task) {
    final color = _eventAccentColor(task);
    final isDone = task.isCompletedOn(_selectedDate);
    final timeRange =
        '${task.startTime?.formatShort() ?? '9 AM'} – ${task.endTime?.formatShort() ?? '10 AM'}';
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => TaskDetailScreen(
            store: widget.store,
            task: task,
            occurrenceDate: _selectedDate,
          ),
        ),
      ),
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: _eventBgColor(task),
          borderRadius: BorderRadius.circular(10),
          border: Border(left: BorderSide(color: color, width: 3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              task.title,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: color,
                decoration: isDone ? TextDecoration.lineThrough : null,
              ),
            ),
            Text(
              "$timeRange · ${task.category}${isDone ? ' · Completed' : ''}",
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showFilterSheet() {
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
                'Filter Calendar by Category',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
            ...categories.map(
              (cat) => ListTile(
                title: Text(cat),
                trailing: _categoryFilter == cat
                    ? const Icon(Icons.check, color: AppColors.primary)
                    : null,
                onTap: () {
                  setState(() => _categoryFilter = cat);
                  Navigator.pop(context);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Color _eventAccentColor(Task task) {
    if (task.priority == 'high') return AppColors.error;
    if (task.category == 'Health' || task.priority == 'low') {
      return AppColors.secondary;
    }
    if (task.category == 'Study') return AppColors.primary;
    return AppColors.warning;
  }

  Color _eventBgColor(Task task) {
    if (task.priority == 'high') return const Color(0xFFFFE4E6);
    if (task.category == 'Health' || task.priority == 'low') {
      return const Color(0xFFE0FBF4);
    }
    if (task.category == 'Study') return AppColors.primaryLight;
    return const Color(0xFFFEF3C7);
  }

  String _dayLabel(int weekday) {
    const days = ['', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return days[weekday];
  }

  String _monthYearLabel(DateTime date) {
    const months = [
      '',
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${months[date.month]} ${date.year}';
  }

  String _formatHour(int hour) {
    if (hour == 0) return '12 AM';
    if (hour < 12) return '$hour AM';
    if (hour == 12) return '12 PM';
    return '${hour - 12} PM';
  }
}
