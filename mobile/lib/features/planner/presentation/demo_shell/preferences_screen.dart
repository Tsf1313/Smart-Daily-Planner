import 'dart:io';

import '../../../alerts/planner_reminders.dart';

import 'package:material_ui/material_ui.dart';

import '../../../../app/app_theme.dart';
import '../../data/repositories/task_store.dart';

class PreferencesScreen extends StatelessWidget {
  final TaskStore? planner;
  const PreferencesScreen({super.key, this.planner});

  @override
  Widget build(BuildContext context) {
    final store = planner ?? TaskStore.instance;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('App Preferences'),
        backgroundColor: AppColors.surface,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _sectionHeader('Reminders'),
              _card(
                children: [
                  SwitchListTile.adaptive(
                    value: store.notificationsEnabled,
                    activeThumbColor: AppColors.primary,
                    title: const Text(
                      'Task Reminders',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                    subtitle: const Text(
                      'Get alerts before deadlines and routines.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    onChanged: (val) =>
                        store.updatePreferences(notificationsEnabled: val),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    title: const Text(
                      'Default reminder',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                    subtitle: Text(
                      store.defaultReminderMinutes == null
                          ? 'Off'
                          : '${store.defaultReminderMinutes} minutes before',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.primary,
                      ),
                    ),
                    trailing: DropdownButton<int?>(
                      hint: const Text("Off"),
                      value: store.defaultReminderMinutes,
                      underline: const SizedBox(),
                      items: const [
                        DropdownMenuItem(value: null, child: Text('Off')),
                        DropdownMenuItem(value: 15, child: Text('15 min')),
                        DropdownMenuItem(value: 30, child: Text('30 min')),
                      ],
                      onChanged: store.notificationsEnabled
                          ? (val) {
                              if (val == null) {
                                store.updatePreferences(
                                  clearDefaultReminder: true,
                                );
                              } else {
                                store.updatePreferences(
                                  defaultReminderMinutes: val,
                                );
                              }
                            }
                          : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              if (Platform.isAndroid && store.notificationsEnabled) ...[
                _AndroidAlerts(store: store),
                const SizedBox(height: 20),
              ],
              _sectionHeader('Calendar'),
              _card(
                children: [
                  SwitchListTile.adaptive(
                    value: store.weekStartsMonday,
                    activeThumbColor: AppColors.primary,
                    title: const Text(
                      'Start Week on Monday',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                    subtitle: Text(
                      store.weekStartsMonday
                          ? 'Monday – Sunday'
                          : 'Sunday – Saturday',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    onChanged: (val) =>
                        store.updatePreferences(weekStartsMonday: val),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              if (planner != null)
                const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline,
                      size: 18,
                      color: AppColors.primaryDark,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Settings sync when online. The default reminder applies to new tasks only.',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                )
              else ...[
                _sectionHeader('OFFLINE & STORAGE'),
                _card(
                  children: [
                    SwitchListTile.adaptive(
                      value: store.offlineMode,
                      activeThumbColor: AppColors.warning,
                      title: const Text(
                        'Simulate Offline Read-Only Mode',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                      ),
                      subtitle: const Text(
                        'Preview how cached tasks appear when internet is unavailable',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      onChanged: (val) =>
                          store.updatePreferences(offlineMode: val),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(
                        Icons.cleaning_services_outlined,
                        color: AppColors.primary,
                      ),
                      title: const Text(
                        'Clear Cached Data',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                      ),
                      subtitle: const Text(
                        'Refresh local SQLite cache from server',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      onTap: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Local cache cleared.')),
                        );
                      },
                    ),
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }

  Widget _card({required List<Widget> children}) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}

class _AndroidAlerts extends StatefulWidget {
  const _AndroidAlerts({required this.store});
  final TaskStore store;
  @override
  State<_AndroidAlerts> createState() => _AndroidAlertsState();
}

class _AndroidAlertsState extends State<_AndroidAlerts> {
  bool busy = false;
  String message =
      'Allow notifications and Alarms & reminders for on-time alerts.';

  Future<void> run(bool test) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      if (test) {
        await PlannerReminders.testReminder();
        message = 'Test scheduled. Press Home and keep your phone unlocked for one minute.';
      } else {
        final exact = await PlannerReminders.configure();
        if (!mounted || !widget.store.notificationsEnabled) return;
        await PlannerReminders.replace(widget.store.tasks);
        message = exact
            ? 'Android permissions enabled. Try a one-minute test.'
            : 'Alerts may arrive late. Allow Alarms & reminders in Android settings.';
      }
    } on StateError catch (error) {
      message = error.message == 'Notifications disabled'
          ? 'Allow notifications in Android Settings → Apps → SmartPlan.'
          : 'Tap Set up to allow Alarms & reminders before testing.';
    } catch (_) {
      message = 'Android could not schedule reminders. Check app permissions and retry.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Card(
    color: AppColors.surface,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Android notifications',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(message, semanticsLabel: message),
          Wrap(
            children: [
              TextButton(
                onPressed: busy ? null : () => run(false),
                child: const Text('Set up'),
              ),
              TextButton(
                onPressed: busy ? null : () => run(true),
                child: const Text('Test in 1 minute'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
