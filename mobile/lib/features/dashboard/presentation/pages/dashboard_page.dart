import '../../../alerts/deadline_reminders.dart';

import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../../../../core/network/planner_client.dart';
import '../../../../core/storage/deadline_cache.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({
    super.key,
    required this.api,
    required this.cache,
    this.reminders,
  });
  final DeadlineReminders? reminders;
  final PlannerClient api;
  final DeadlineCache cache;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  List<Deadline> entries = [];
  String? notice;
  bool loading = true;
  bool saving = false;
  Map<String, ReminderChoice> reminders = {};

  Future<void> editReminder(Deadline entry) async {
    final choice = await showModalBottomSheet<ReminderChoice>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: Text(entry.title),
              subtitle: const Text(
                'Around 9:00 AM MYT · Android may delay delivery',
              ),
            ),
            for (final option in ReminderChoice.values)
              if (option != ReminderChoice.off ||
                  reminders.containsKey(entry.id))
                ListTile(
                  title: Text(option.label),
                  selected: reminders[entry.id] == option,
                  enabled:
                      option == ReminderChoice.off ||
                      option.instant(entry)?.isAfter(DateTime.now()) == true,
                  onTap: () => Navigator.pop(context, option),
                ),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    setState(() => saving = true);
    try {
      await widget.reminders!.save(entry, choice);
      if (!mounted) return;
      setState(() {
        if (choice == ReminderChoice.off) {
          reminders.remove(entry.id);
        } else {
          reminders[entry.id] = choice;
        }
      });
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is StateError
                  ? error.message
                  : 'Could not update reminder. Please try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    bool authoritative = false;
    setState(() {
      loading = true;
      notice = null;
      entries = [];
    });
    try {
      final fresh = await widget.api.deadlines();
      if (!mounted) return;
      entries = fresh;
      authoritative = true;
      try {
        await widget.cache.save(fresh);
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
        authoritative = true;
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
      if (mounted && widget.reminders != null) {
        try {
          reminders = await widget.reminders!.restore(
            entries,
            authoritative: authoritative,
          );
        } catch (_) {
          notice ??= 'Could not load reminder settings. Refresh to retry.';
        }
      }
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    final now = DateTime.now().toUtc().add(const Duration(hours: 8));
    final today = DateTime(now.year, now.month, now.day);
    final upcoming = entries.where((entry) {
      final date = DateTime.tryParse(entry.dueDate);
      if (date == null) return false;

      final dateOnly = date.toIso8601String().split('T').first;
      return dateOnly == entry.dueDate && !date.isBefore(today);
    }).toList();
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Upcoming deadlines',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            IconButton(
              tooltip: 'Refresh deadlines',
              onPressed: saving ? null : load,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        if (notice != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(notice!),
          ),
        if (upcoming.isEmpty &&
            (notice == null ||
                entries.isNotEmpty ||
                notice!.startsWith('Offline ·')))
          const Text('No upcoming deadlines.'),
        for (final e in upcoming)
          ListTile(
            title: Text(e.title),
            subtitle: Text(
              [
                'Due ${e.dueDate}',
                if (reminders[e.id] case final choice?)
                  '${choice.label} · 9 AM MYT',
              ].join('\n'),
            ),
            trailing: widget.reminders == null
                ? null
                : IconButton(
                    tooltip: 'Reminder for ${e.title}',
                    onPressed: saving ? null : () => editReminder(e),
                    icon: Icon(
                      reminders.containsKey(e.id)
                          ? Icons.notifications_active
                          : Icons.notifications_none,
                    ),
                  ),
          ),
      ],
    );
  }
}
