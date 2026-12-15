import 'dart:async';

import '../../../planner/data/repositories/live_planner.dart';
import '../../../planner/presentation/pages/task_detail_screen.dart';
import '../../../planner/data/models/task_model.dart' as model;

import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../../../../core/network/planner_client.dart';
import '../../../../core/storage/deadline_cache.dart';

import '../../../auth/presentation/pages/auth_style.dart'
    show gradient, ink, muted, purple, tint, type;

enum PlannerTab { home, tasks, calendar, alerts, profile }

class DashboardPage extends StatefulWidget {
  const DashboardPage({
    super.key,
    required this.api,
    required this.cache,
    this.tab = PlannerTab.home,
    this.displayName,
    this.navigate,
    this.planner,
  });
  final PlannerTab tab;
  final String? displayName;
  final ValueChanged<PlannerTab>? navigate;
  final LivePlanner? planner;
  final PlannerClient api;
  final DeadlineCache cache;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  List<Deadline> entries = [];
  String? notice;
  bool loading = true;
  DayDetails? details;
  Timer? clock;
  String loadedDay = '';

  @override
  void initState() {
    super.initState();
    clock = Timer.periodic(const Duration(minutes: 1), (_) {
      if (loading) return;
      if (loadedDay != keyFor(DateTime.now())) {
        load();
      } else if (details?.routines.isNotEmpty == true) {
        setState(() {});
      }
    });
    if (widget.planner == null) {
      load();
    } else {
      loading = false;
      loadedDay = keyFor(DateTime.now());
    }
  }

  Future<void> load() async {
    final planner = widget.planner;
    if (planner != null) {
      loadedDay = keyFor(DateTime.now());
      return planner.refresh();
    }
    setState(() {
      loading = true;
      details = null;
      loadedDay = keyFor(DateTime.now());
      notice = null;
      entries = [];
    });
    try {
      final fresh = await widget.api.deadlines();
      if (!mounted) return;
      try {
        details = await widget.api.dayDetails(DateTime.parse(loadedDay), fresh);
      } catch (e) {
        if (e is ApiFailure && (e.status == 401 || e.status == 403)) rethrow;
        notice = 'Showing deadlines only. Pull down to retry progress.';
      }
      if (!mounted) return;
      entries = fresh
          .map(
            (d) => Deadline(
              d.id,
              d.title,
              d.dueDate,
              isCompleted: details?.completed[d.id] ?? d.isCompleted,
            ),
          )
          .toList();
      try {
        await widget.cache.save(entries);
      } on FileSystemException {
        notice = 'Loaded deadlines. Offline saving is unavailable.';
      }
    } catch (e) {
      debugPrint('Dashboard load failed: ${e.runtimeType}: $e');
      if (!mounted) return;
      final offline =
          e is TimeoutException ||
          e is SocketException ||
          e is http.ClientException ||
          (e is FirebaseAuthException && e.code == 'network-request-failed');
      if (offline) {
        try {
          final saved = await widget.cache.read();
          entries = saved ?? [];
          notice = saved == null
              ? 'Offline. Open the dashboard online to save a copy.'
              : 'Offline · Showing your last saved deadlines';
        } catch (_) {
          notice = 'Your saved deadlines could not be opened.';
        }
      } else if (e is ApiFailure && (e.status == 401 || e.status == 403)) {
        notice = 'Access denied. Check your account or sign in again.';
        try {
          await widget.cache.clear();
        } on FileSystemException {
          /* Keep access blocked. */
        }
      } else {
        notice = 'Could not load deadlines. Check the server and try again.';
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  DateTime selected = DateUtils.dateOnly(DateTime.now());
  String search = '';
  final searchBox = TextEditingController();
  @override
  void dispose() {
    clock?.cancel();
    searchBox.dispose();
    super.dispose();
  }

  String keyFor(DateTime date) => date.toIso8601String().split('T').first;
  String label(DateTime day) =>
      MaterialLocalizations.of(context).formatMediumDate(day);
  Widget heading(String title) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Text(title, style: type(16, weight: FontWeight.bold)),
  );

  Widget banner(DateTime now, List<Deadline> valid, DayDetails? info) {
    final raw = widget.displayName?.trim() ?? '';
    final name = raw.isEmpty ? 'Student' : raw.split(RegExp(r'\s+')).first;
    final greeting = now.hour < 12
        ? 'Morning'
        : now.hour < 18
        ? 'Afternoon'
        : 'Evening';
    final stats =
        valid
            .where((d) => d.dueDate.compareTo(keyFor(now)) <= 0)
            .every((item) => info?.completed.containsKey(item.id) == true)
        ? info?.counts(valid, now)
        : null;
    final progress = stats?.progress;
    final total = stats == null ? 0 : stats.done + stats.pending;
    Widget stat(String title, int? value, Color color) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              value?.toString() ?? '—',
              style: type(22, color: color, weight: FontWeight.bold),
            ),
            Text(title, style: type(11, color: muted)),
          ],
        ),
      ),
    );
    return Stack(
      children: [
        Positioned.fill(
          bottom: 56,
          child: const DecoratedBox(
            decoration: BoxDecoration(gradient: gradient),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Good $greeting, $name 👋',
                          style: type(
                            18,
                            color: Colors.white,
                            weight: FontWeight.bold,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          MaterialLocalizations.of(context).formatFullDate(now),
                          style: type(12, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Open profile',
                    onPressed: () => widget.navigate?.call(PlannerTab.profile),
                    icon: CircleAvatar(
                      radius: 19,
                      backgroundColor: Colors.white24,
                      child: Text(
                        name.characters.first.toUpperCase(),
                        style: type(
                          16,
                          color: Colors.white,
                          weight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  SizedBox.square(
                    dimension: 64,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Positioned.fill(
                          child: CircularProgressIndicator(
                            value: progress ?? 0,
                            color: Colors.white,
                            backgroundColor: Colors.white24,
                            strokeWidth: 5,
                          ),
                        ),
                        Text(
                          progress == null
                              ? '—'
                              : '${(progress * 100).round()}%',
                          style: type(
                            15,
                            color: Colors.white,
                            weight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Today's Progress",
                          style: type(
                            15,
                            color: Colors.white,
                            weight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          stats == null
                              ? 'Progress unavailable'
                              : total == 0
                              ? 'No data'
                              : '${stats.done} of $total tasks completed',
                          style: type(12, color: Colors.white),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          stats == null
                              ? 'Refresh when online'
                              : total == 0
                              ? 'No tasks in today’s calculation'
                              : progress == 1
                              ? 'All caught up! 🎉'
                              : 'Keep going! 🎯',
                          style: type(11, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  stat('Done', stats?.done, const Color(0xff00bb89)),
                  const SizedBox(width: 10),
                  stat('Pending', stats?.pending, const Color(0xffe59b00)),
                  const SizedBox(width: 10),
                  stat('Overdue', stats?.overdue, const Color(0xffff4266)),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget taskRow(
    String title,
    String subtitle,
    bool? done, {
    bool late = false,
    IconData? empty,
    VoidCallback? toggle,
  }) {
    final color = empty != null
        ? muted
        : done == true
        ? const Color(0xff00b68a)
        : late
        ? const Color(0xfff43f5e)
        : purple;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border(
          left: BorderSide(color: empty == null ? color : tint, width: 3),
        ),
      ),
      child: Row(
        children: [
          if (toggle != null)
            IconButton(
              tooltip: done == true ? 'Reopen $title' : 'Complete $title',
              onPressed: toggle,
              icon: Icon(
                done == true
                    ? Icons.check_circle
                    : Icons.radio_button_unchecked,
                color: color,
              ),
            )
          else
            Icon(
              empty ??
                  (done == true
                      ? Icons.check_circle
                      : done == null
                      ? Icons.event_outlined
                      : Icons.radio_button_unchecked),
              color: color,
              size: 21,
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style:
                      type(
                        14,
                        color: done == true ? muted : ink,
                        weight: FontWeight.w600,
                      ).copyWith(
                        decoration: done == true
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                ),
                const SizedBox(height: 5),
                Text(subtitle, style: type(12, color: late ? color : muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget card(Deadline item) => Card(
    key: ValueKey(item.id),
    color: Colors.white,
    elevation: 0,
    margin: const EdgeInsets.only(bottom: 10),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    child: ListTile(
      leading: const CircleAvatar(
        backgroundColor: tint,
        child: Icon(Icons.event_outlined, color: purple, size: 20),
      ),
      title: Text(item.title, style: type(14, weight: FontWeight.w600)),
      subtitle: Text('Due ${item.dueDate}', style: type(12, color: muted)),
    ),
  );

  Widget calendar(DateTime today) {
    final monday = DateTime(
      selected.year,
      selected.month,
      selected.day - selected.weekday + 1,
    );
    void shift(int n) => setState(
      () =>
          selected = DateTime(selected.year, selected.month, selected.day + n),
    );
    return Column(
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Previous week',
              onPressed: () => shift(-7),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Text(
                MaterialLocalizations.of(context).formatMonthYear(selected),
                textAlign: TextAlign.center,
                style: type(15, weight: FontWeight.bold),
              ),
            ),
            IconButton(
              tooltip: 'Next week',
              onPressed: () => shift(7),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        Row(
          children: List.generate(7, (i) {
            final date = DateTime(monday.year, monday.month, monday.day + i);
            final chosen = DateUtils.isSameDay(date, selected);
            return Expanded(
              child: Semantics(
                selected: chosen,
                button: true,
                label: label(date),
                child: InkWell(
                  onTap: () => setState(() => selected = date),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: chosen ? purple : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${const ['M', 'T', 'W', 'T', 'F', 'S', 'S'][i]}\n${date.day}',
                      textAlign: TextAlign.center,
                      style: type(13, color: chosen ? Colors.white : ink),
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
        TextButton(
          onPressed: () => setState(() => selected = today),
          child: const Text('Today'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final planner = widget.planner;
    if (loading || (planner != null && planner.busy && planner.tasks.isEmpty)) {
      return const Center(child: CircularProgressIndicator());
    }
    final now = DateTime.now();
    final today = DateUtils.dateOnly(now);
    final stamp = keyFor(today);
    final tomorrow = keyFor(DateTime(today.year, today.month, today.day + 1));
    final live = planner?.tasks ?? <model.Task>[];
    if (planner != null) {
      notice = planner.offlineMode
          ? 'Offline · Read-only planner. Pull down to reconnect.'
          : null;
      entries = [
        for (final t in live)
          if (t.isDeadline)
            Deadline(
              t.id!,
              t.title,
              keyFor(t.dueDate),
              isCompleted: t.isCompleted,
            ),
      ];
      DateTime at(model.TimeOfDay time) =>
          DateTime(now.year, now.month, now.day, time.hour, time.minute);
      details = DayDetails(
        stamp,
        {
          for (final t in live)
            if (t.isDeadline) t.id!: t.isCompleted,
        },
        [
          for (final t in live)
            if (t.isRoutine && t.occursOn(today))
              RoutineSlot(
                t.title,
                at(t.startTime!),
                at(t.endTime!),
                t.isCompletedOn(today),
              ),
        ],
      );
    }
    Widget liveRow(model.Task t) {
      final done = t.isCompletedOn(today);
      return InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => TaskDetailScreen(
              store: planner,
              task: t,
              occurrenceDate: today,
            ),
          ),
        ),
        child: taskRow(
          t.title,
          t.isDeadline
              ? 'Deadline · ${keyFor(t.dueDate)}'
              : 'Routine · ${t.startTime!.format()} – ${t.endTime!.format()}',
          done,
          late: t.overdueAt(now),
          toggle: planner == null || planner.busy || planner.offlineMode
              ? null
              : () => planner.toggleComplete(t.id!, date: today),
        ),
      );
    }

    final valid = entries.where((e) {
      final parsed = DateTime.tryParse(e.dueDate);
      return parsed != null && keyFor(parsed) == e.dueDate;
    }).toList()..sort((a, b) => a.dueDate.compareTo(b.dueDate));
    final due = valid.where((e) => e.dueDate == stamp).toList();
    final info = details?.date == stamp ? details : null;
    final future = valid
        .where((e) => e.dueDate.compareTo(stamp) > 0 && e.isCompleted != true)
        .toList();
    final slots = info?.routines ?? const <RoutineSlot>[];
    String time(DateTime d) => TimeOfDay.fromDateTime(d).format(context);
    final alerts = valid
        .where((e) => e.dueDate == stamp || e.dueDate == tomorrow)
        .toList();
    final matches = valid
        .where((e) => e.title.toLowerCase().contains(search))
        .toList();
    final day = valid.where((e) => e.dueDate == keyFor(selected)).toList();
    final available =
        notice == null ||
        entries.isNotEmpty ||
        notice!.startsWith('Offline ·') ||
        notice!.startsWith('Loaded deadlines.') ||
        notice!.startsWith('Showing deadlines only');
    final tab = widget.tab;
    final home = tab == PlannerTab.home;
    final title = switch (tab) {
      PlannerTab.tasks => 'My Tasks',
      PlannerTab.calendar => 'Calendar',
      PlannerTab.alerts => 'Alerts',
      _ => "Today's Tasks",
    };
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(
        key: PageStorageKey(tab),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          if (home && available) banner(now, valid, info),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: heading(title)),
                    if (home && widget.navigate != null)
                      TextButton(
                        onPressed: () => widget.navigate!(PlannerTab.tasks),
                        child: const Text('See all →'),
                      ),
                    IconButton(
                      tooltip: 'Refresh deadlines',
                      onPressed: load,
                      icon: const Icon(Icons.refresh, color: purple),
                    ),
                  ],
                ),
                if (notice != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(notice!, style: type(13, color: muted)),
                  ),
                if (available) ...[
                  if (home) ...[
                    if (planner != null)
                      for (final task in live.where((t) => t.occursOn(today)))
                        liveRow(task),
                    if (planner == null)
                      for (final slot in slots)
                        taskRow(
                          slot.title,
                          'Routine · ${time(slot.start)} – ${time(slot.end)}${!slot.done && now.isAfter(slot.end) ? " · Overdue" : ""}',
                          slot.done,
                          late: !slot.done && now.isAfter(slot.end),
                        ),
                    if (planner == null)
                      for (final item in due)
                        taskRow(
                          item.title,
                          'Deadline · Today',
                          info?.completed[item.id],
                        ),
                    if (due.isEmpty && slots.isEmpty)
                      taskRow(
                        info == null
                            ? 'No deadlines today.'
                            : 'No tasks today.',
                        info == null
                            ? 'Routine details unavailable.'
                            : 'Enjoy your free time.',
                        null,
                        empty: Icons.event_available_outlined,
                      ),
                    if (live.any((t) => t.isDeadline && t.overdueAt(now))) ...[
                      heading('Overdue deadlines'),
                      for (final task in live.where(
                        (t) => t.isDeadline && t.overdueAt(now),
                      ))
                        liveRow(task),
                    ],
                    heading('Upcoming deadlines'),
                    for (final item in future.take(5))
                      if (planner != null)
                        liveRow(live.firstWhere((t) => t.id == item.id))
                      else
                        taskRow(
                          item.title,
                          'Due ${item.dueDate}',
                          info?.completed[item.id],
                        ),
                    if (future.isEmpty)
                      taskRow(
                        'No upcoming deadlines.',
                        'Your next deadlines will appear here.',
                        null,
                        empty: Icons.event_note_outlined,
                      ),
                  ] else if (tab == PlannerTab.tasks) ...[
                    TextField(
                      controller: searchBox,
                      onChanged: (value) =>
                          setState(() => search = value.trim().toLowerCase()),
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        hintText: 'Search deadlines',
                        filled: true,
                        fillColor: Colors.white,
                      ),
                    ),
                    heading('All deadlines'),
                    if (matches.isEmpty)
                      Text(
                        search.isEmpty
                            ? 'No deadlines yet.'
                            : 'No matching deadlines.',
                      ),
                    ...matches.map(card),
                  ] else if (tab == PlannerTab.calendar) ...[
                    calendar(today),
                    heading(label(selected)),
                    if (day.isEmpty) const Text('No deadlines on this date.'),
                    ...day.map(card),
                  ] else if (tab == PlannerTab.alerts) ...[
                    Text(
                      'Deadlines today and tomorrow',
                      style: type(13, color: muted),
                    ),
                    const SizedBox(height: 12),
                    if (alerts.isEmpty)
                      const Text('No deadlines due in this period.'),
                    ...alerts.map(card),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
