import 'package:material_ui/material_ui.dart';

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
  });
  final PlannerClient api;
  final DeadlineCache cache;
  final String? displayName;
  final Widget profile;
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
  Widget build(BuildContext context) => PopScope(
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
          index: active == PlannerTab.profile ? 1 : 0,
          children: [
            DashboardPage(
              api: widget.api,
              cache: widget.cache,
              displayName: widget.displayName,
              tab: active == PlannerTab.profile ? PlannerTab.home : active,
              navigate: select,
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                  child: Text(
                    'Profile',
                    style: type(22, weight: FontWeight.bold),
                  ),
                ),
                Expanded(child: widget.profile),
              ],
            ),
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
}
