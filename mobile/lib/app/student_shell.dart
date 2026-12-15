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
  @override
  void initState() {
    super.initState();
    if (widget.planner != null) {
      clock = Timer.periodic(
        const Duration(minutes: 1),
        (_) => setState(() {}),
      );
    }
  }

  @override
  void dispose() {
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
        child: IndexedStack(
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
                tab: active == PlannerTab.profile ? PlannerTab.home : active,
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
              plannerTab(planner, TaskListScreen(store: planner)),
              plannerTab(planner, CalendarScreen(store: planner)),
              plannerTab(planner, NotificationsScreen(planner: planner)),
            ],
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
        Row(
          children: [
            const Expanded(
              child: Text('Read-only. Reconnect to update tasks.'),
            ),
            TextButton(onPressed: planner.refresh, child: const Text('Retry')),
          ],
        ),
      Expanded(
        child: AbsorbPointer(absorbing: planner.busy, child: page),
      ),
    ],
  );
}
