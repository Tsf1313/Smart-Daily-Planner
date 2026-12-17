import '../features/alerts/planner_reminders.dart';
import '../core/widgets/planner_components.dart';
import '../features/planner/data/models/task_model.dart' show Task;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../features/planner/data/repositories/live_planner.dart';
import '../features/planner/presentation/pages/task_list_screen.dart';
import '../features/calendar/presentation/pages/calendar_screen.dart';
import '../features/planner/presentation/demo_shell/notifications_screen.dart';
import '../features/planner/presentation/demo_shell/dashboard_screen.dart';
import '../core/network/planner_client.dart';
import '../core/storage/deadline_cache.dart';
import '../features/auth/presentation/pages/auth_style.dart'
    show purple, paper, muted, type;
import '../features/dashboard/presentation/pages/dashboard_page.dart';

class StudentShell extends StatefulWidget {
  const StudentShell({
    super.key,
    required this.api,
    required this.cache,
    required this.displayName,
    required this.profile,
    this.planner,
  });
  final PlannerClient api;
  final DeadlineCache cache;
  final String? displayName;
  final Widget profile;
  final LivePlanner? planner;
  @override
  State<StudentShell> createState() => _StudentShellState();
}

class _StudentShellState extends State<StudentShell> {
  Timer? clock;
  void _openAlerts() {
    if (!mounted || widget.planner == null) return;
    if (ModalRoute.of(context)?.isCurrent == true) select(PlannerTab.alerts);
  }

  int taskListRevision = 0;

  Future<void> created(Task task) async {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    final time = task.isRoutine ? task.startTime : task.dueTime;
    final detail = [
      MaterialLocalizations.of(context).formatMediumDate(task.dueDate),
      if (time != null) time.formatShort(),
    ].join(' · ');
    final view = await showTaskSuccess(context, task.title, detail);
    if (!mounted || !view) return;
    // Clear stale search and status filters so the new task is visible.
    setState(() {
      taskListRevision++;
      active = PlannerTab.tasks;
    });
  }

  @override
  void didUpdateWidget(StudentShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.planner != widget.planner) {
      oldWidget.planner?.onCreated = null;
      widget.planner?.onCreated = created;
    }
  }

  @override
  void initState() {
    super.initState();
    widget.planner?.onCreated = created;
    if (widget.planner != null) {
      PlannerReminders.onOpen = _openAlerts;
      unawaited(PlannerReminders.listenForTaps().catchError((Object _) {}));
      clock = Timer.periodic(
        const Duration(minutes: 1),
        (_) => setState(() {}),
      );
    }
  }

  @override
  void dispose() {
    widget.planner?.onCreated = null;
    if (PlannerReminders.onOpen == _openAlerts) PlannerReminders.onOpen = null;
    clock?.cancel();
    super.dispose();
  }

  PlannerTab active = PlannerTab.home;
  static const destinations = [
    ('Home', Icons.home_rounded),
    ('Tasks', Icons.check_box_rounded),
    ('Calendar', Icons.calendar_month_rounded),
    ('Alerts', Icons.notifications_rounded),
    ('Profile', Icons.person_rounded),
  ];
  void select(PlannerTab tab) {
    if (active != tab) {
      FocusScope.of(context).unfocus();
      setState(() => active = tab);
    }
  }

  @override
  Widget build(BuildContext context) {
    final planner = widget.planner;
    if (planner == null) return shell(null);
    return ListenableBuilder(
      listenable: planner,
      builder: (_, _) => shell(planner),
    );
  }

  Widget shell(LivePlanner? planner) => PopScope(
    canPop: active == PlannerTab.home,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) {
        select(PlannerTab.home);
      }
    },
    child: Scaffold(
      backgroundColor: paper,
      body: SafeArea(
        bottom: false,
        child: Stack(
          fit: StackFit.expand,
          children: [
            IndexedStack(
              index: active == PlannerTab.profile
                  ? 1
                  : planner == null
                  ? 0
                  : switch (active) {
                      PlannerTab.tasks => 2,
                      PlannerTab.calendar => 3,
                      PlannerTab.alerts => 4,
                      _ => 0,
                    },
              children: [
                if (planner == null)
                  DashboardPage(
                    api: widget.api,
                    cache: widget.cache,
                    displayName: widget.displayName,
                    tab: active == PlannerTab.profile
                        ? PlannerTab.home
                        : active,
                    navigate: select,
                  )
                else
                  plannerTab(
                    planner,
                    RefreshIndicator(
                      onRefresh: planner.refresh,
                      child: DashboardScreen(
                        store: planner,
                        displayName: widget.displayName,
                        onSeeAllTasks: () => select(PlannerTab.tasks),
                        onProfile: () => select(PlannerTab.profile),
                      ),
                    ),
                  ),
                widget.profile,
                if (planner != null) ...[
                  plannerTab(
                    planner,
                    TaskListScreen(
                      key: ValueKey(taskListRevision),
                      store: planner,
                    ),
                  ),
                  plannerTab(planner, CalendarScreen(store: planner)),
                  plannerTab(planner, NotificationsScreen(planner: planner)),
                ],
              ],
            ),
            if (planner != null &&
                planner.busy &&
                planner.tasks.isEmpty &&
                active != PlannerTab.profile)
              const ColoredBox(color: paper, child: PlannerSkeleton()),
          ],
        ),
      ),
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        selectedItemColor: purple,
        unselectedItemColor: muted,
        selectedLabelStyle: type(11, weight: FontWeight.w600),
        unselectedLabelStyle: type(11),
        selectedFontSize: 11,
        unselectedFontSize: 11,
        iconSize: 22,
        currentIndex: active.index,
        onTap: (index) => select(PlannerTab.values[index]),
        items: [
          for (final item in destinations)
            BottomNavigationBarItem(
              activeIcon: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: purple.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(item.$2),
              ),
              icon: Icon(
                planner == null
                    ? item.$2
                    : const [
                        Icons.home_outlined,
                        Icons.check_box_outlined,
                        Icons.calendar_month_outlined,
                        Icons.notifications_outlined,
                        Icons.person_outline,
                      ][destinations.indexOf(item)],
              ),
              label: item.$1,
            ),
        ],
      ),
    ),
  );

  Widget plannerTab(LivePlanner planner, Widget page) => Column(
    children: [
      if (planner.busy) const LinearProgressIndicator(),
      if (planner.offlineMode && !planner.busy)
        ConnectionBanner(retry: planner.refresh),
      Expanded(
        child: AbsorbPointer(absorbing: planner.busy, child: page),
      ),
    ],
  );
}
