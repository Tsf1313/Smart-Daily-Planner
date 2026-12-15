import 'package:material_ui/material_ui.dart';

import '../features/planner/data/repositories/live_planner.dart';
import '../features/planner/presentation/pages/task_list_screen.dart';
import '../features/calendar/presentation/pages/calendar_screen.dart';
import '../features/alerts/planner_reminders.dart';
import '../features/planner/presentation/pages/task_detail_screen.dart';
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
            DashboardPage(
              planner: planner,
              api: widget.api,
              cache: widget.cache,
              displayName: widget.displayName,
              tab: active == PlannerTab.profile || (planner != null)
                  ? PlannerTab.home
                  : active,
              navigate: select,
            ),
            widget.profile,
            if (planner != null) ...[
              plannerTab(planner, TaskListScreen(store: planner)),
              plannerTab(planner, CalendarScreen(store: planner)),
              plannerTab(planner, alerts(planner)),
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
            BottomNavigationBarItem(icon: Icon(item.$2), label: item.$1),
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

  Widget alerts(LivePlanner planner) {
    final now = DateTime.now();
    final reminders = upcomingReminders(planner.tasks, now);
    final due = planner.tasks.where(
      (t) =>
          t.isDeadline &&
          !t.isCompleted &&
          (t.occursOn(now) || t.occursOn(now.add(const Duration(days: 1)))),
    );
    return RefreshIndicator(
      onRefresh: planner.refresh,
      child: ListView(
        padding: const EdgeInsets.all(18),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          Text('Alerts', style: type(22, weight: FontWeight.bold)),
          const SizedBox(height: 12),
          Text('Deadlines today and tomorrow', style: type(15)),
          if (due.isEmpty) const ListTile(title: Text('No deadlines due.')),
          for (final t in due)
            ListTile(
              leading: const Icon(Icons.event),
              title: Text(t.title),
              subtitle: Text(t.occursOn(now) ? 'Today' : 'Tomorrow'),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => TaskDetailScreen(store: planner, task: t),
                ),
              ),
            ),
          Text('Upcoming reminders', style: type(15)),
          Text(
            'Next 30 days · Malaysia time. Date-only deadlines use 11:59 PM.',
            style: type(12, color: muted),
          ),
          if (reminders.isEmpty)
            const ListTile(title: Text('No upcoming reminders.')),
          for (final r in reminders)
            ListTile(
              leading: const Icon(Icons.notifications_outlined),
              title: Text(r.task.title),
              subtitle: Text(r.at.toString().substring(0, 16)),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => TaskDetailScreen(
                    store: planner,
                    task: r.task,
                    occurrenceDate: r.at.add(
                      Duration(minutes: r.task.reminderMinutes!),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
