import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import '../../../../core/network/planner_client.dart';
import '../../../../core/storage/deadline_cache.dart';
import '../models/task_model.dart';
import 'task_store.dart';
import '../../../alerts/planner_reminders.dart';

// Cleanup runs inside one account directory. Windows directory listings
// can use different separators from the paths created during download.
String cachedPhotoName(String path) =>
    path.replaceAll('\\', '/').split('/').last;

typedef PlannerRow = Map<String, dynamic>;

Task decodeTask(PlannerRow r, String? photo) {
  final routine = r['kind'] == 'routine';
  TimeOfDay clock(String value) {
    final parts = value.split(':');
    return TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
  }

  final date = routine
      ? r['startDate']
      : r['dueDate'] ?? r['dueAt'].toString().split('T').first;
  final dates = Set<String>.from(r['completedDates'] ?? []);
  final place = r['location'];
  return Task(
    id: r['id'],
    checklistVersion: r['checklistVersion'] ?? 0,
    subtasks: [
      for (final row in r['subtasks'] ?? const [])
        Subtask(
          row['title'],
          id: row['id'],
          isCompleted: row['isCompleted'] == true,
          completedDates: Set<String>.from(row['completedDates'] ?? []),
        ),
    ],
    title: r['title'],
    description: r['description'],
    type: r['kind'],
    category: r['category'] ?? 'Study',
    priority: r['priority'] ?? 'medium',
    dueDate: DateTime.parse(date),
    dueTime: !routine && r['dueTime'] != null ? clock(r['dueTime']) : null,
    startTime: routine ? clock(r['startTime']) : null,
    endTime: routine ? clock(r['endTime']) : null,
    repeatRule: routine
        ? ({
            'none': 'never',
            'weekly': 'weekdays',
            'daily': 'daily',
          }[r['repeat']])
        : null,
    repeatUntil: DateTime.tryParse(r['repeatUntil'] ?? ''),
    weekdays: List<int>.from(r['weekdays'] ?? []),
    completedDates: dates,
    isCompleted: routine ? dates.contains(date) : r['isCompleted'] == true,
    reminderMinutes: r['reminderMinutes'],
    reminderEnabled: r['reminderMinutes'] != null,
    facilityId: place?['facilityId'],
    locationName: place?['name'],
    latitude: (place?['latitude'] as num?)?.toDouble(),
    longitude: (place?['longitude'] as num?)?.toDouble(),
    photoPath: photo,
    isSynced: true,
  );
}

PlannerRow encodeTask(Task task) {
  String clock(TimeOfDay value) => [
    value.hour,
    value.minute,
  ].map((v) => v.toString().padLeft(2, '0')).join(':');
  return {
    'subtasks': [
      for (final item in task.subtasks)
        {if (item.id != null) 'id': item.id, 'title': item.title},
    ],
    'checklistVersion': task.checklistVersion,
    'title': task.title,
    'description': task.description,
    'kind': task.type,
    'priority': task.priority,
    'category': task.category,
    'reminderMinutes': task.reminderMinutes,
    'location': task.locationName == null
        ? null
        : {
            'name': task.locationName,
            'facilityId': task.facilityId,
            'latitude': task.latitude,
            'longitude': task.longitude,
          },
    if (task.isDeadline) ...{
      'dueDate': Task.dateKey(task.dueDate),
      'dueTime': task.dueTime == null ? null : clock(task.dueTime!),
    } else ...{
      'startDate': Task.dateKey(task.dueDate),
      'startTime': clock(task.startTime!),
      'endTime': clock(task.endTime!),
      'weekdays': task.weekdays,
      'repeat':
          {
            'never': 'none',
            'weekdays': 'weekly',
            'daily': 'daily',
          }[task.repeatRule] ??
          'none',
      'repeatUntil': task.repeatUntil == null
          ? null
          : Task.dateKey(task.repeatUntil!),
    },
  };
}

class LivePlanner extends TaskStore {
  LivePlanner(this.api, this.cache, this.report) : super.empty() {
    offlineMode = true;
  }
  final PlannerClient api;
  final DeadlineCache cache;
  final void Function(String) report;
  void Function(Task)? onCreated;
  bool busy = false, closed = false;

  List<Task> items = [];

  @override
  List<Task> get tasks => List.unmodifiable(items);
  @override
  void dispose() {
    closed = true;
    PlannerReminders.replace([], cancelTest: true).catchError((Object _) {});
    super.dispose();
  }

  final readAlerts = <String>{}, dismissedAlerts = <String>{};
  final _pendingAlerts = <String, bool>{};
  bool _syncAvailable = false, _preferencesDirty = false, _hasLocal = false;
  int _revision = 0;

  Map<String, dynamic> get _values => {
    'enabled': notificationsEnabled,
    'minutes': defaultReminderMinutes,
    'monday': weekStartsMonday,
  };

  Future<void> _cacheState() async {
    final file = await _settings();
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(
      jsonEncode({
        ..._values,
        'dirty': _preferencesDirty,
        'read': readAlerts.toList(),
        'dismissed': dismissedAlerts.toList(),
        'pending': _pendingAlerts,
      }),
      flush: true,
    );
    await tmp.rename(file.path);
  }

  void markAlerts(Iterable<String> keys, {bool dismiss = false}) {
    if (closed) return;
    for (final key in keys) {
      readAlerts.add(key);
      if (dismiss) dismissedAlerts.add(key);
      _pendingAlerts[key] = dismiss || (_pendingAlerts[key] ?? false);
    }
    _queueState();
  }

  void _queueState() {
    preferencesSaved = preferencesSaved
        .then((_) async {
          await _cacheState();
          if (closed || offlineMode || !_syncAvailable) return;
          try {
            if (_preferencesDirty) {
              final revision = _revision;
              await api.request('PUT', 'me/preferences', _values);
              if (revision == _revision) _preferencesDirty = false;
            }
            for (final dismiss in [true, false]) {
              final keys = _pendingAlerts.keys
                  .where((k) => _pendingAlerts[k] == dismiss)
                  .toList();
              for (int i = 0; i < keys.length && !closed; i += 100) {
                final batch = keys.skip(i).take(100).toList();
                await api.request('PUT', 'me/notifications', {
                  'keys': batch,
                  'dismiss': dismiss,
                });
                for (final key in batch) {
                  if (_pendingAlerts[key] == dismiss) {
                    _pendingAlerts.remove(key);
                  }
                }
              }
            }
          } catch (_) {
            if (!closed) {
              report(
                'Settings or alerts saved locally. Refresh to retry sync.',
              );
            }
          }
          await _cacheState();
        })
        .catchError((Object e) {
          if (!closed) report('Could not save settings on this device.');
        });
  }

  void _mergeState(Map state, int revision) {
    _syncAvailable = true;
    final remote = state['preferences'];
    if (remote is Map && !_preferencesDirty && revision == _revision) {
      notificationsEnabled = remote['enabled'] as bool;
      weekStartsMonday = remote['monday'] as bool;
      defaultReminderMinutes = remote['minutes'] as int?;
    } else if (remote == null && _hasLocal) {
      _preferencesDirty = true;
    }
    final ids = items.map((t) => t.id).toSet();
    bool stale(String key) => !ids.contains(key.split(':').elementAtOrNull(1));
    readAlerts.removeWhere(stale);
    dismissedAlerts.removeWhere(stale);
    _pendingAlerts.removeWhere((key, _) => stale(key));
    for (final row in state['alerts'] as List) {
      readAlerts.add(row['key'] as String);
      if (row['dismissed'] == true) dismissedAlerts.add(row['key'] as String);
    }
    _queueState();
  }

  bool preferencesReady = false;
  Future<void> preferencesSaved = Future.value();
  Future<File> _settings() async {
    final root = await cache.directory();
    return File(
      '${root.path}/preferences-${base64Url.encode(utf8.encode(cache.uid))}.json',
    );
  }

  Future<void> _loadPreferences() async {
    if (preferencesReady) return;
    try {
      final file = await _settings();
      if (await file.exists()) {
        final data = jsonDecode(await file.readAsString());
        if (data is Map) {
          _hasLocal = true;
          _preferencesDirty = data['dirty'] == true;
          readAlerts.addAll(List<String>.from(data['read'] ?? []));
          dismissedAlerts.addAll(List<String>.from(data['dismissed'] ?? []));
          _pendingAlerts.addAll(Map<String, bool>.from(data['pending'] ?? {}));
          notificationsEnabled = data['enabled'] != false;
          weekStartsMonday = data['monday'] != false;
          defaultReminderMinutes = const [15, 30].contains(data['minutes'])
              ? data['minutes'] as int
              : null;
        }
      }
    } on Exception {
      if (!closed) report('Could not load preferences. Using defaults.');
    }
    preferencesReady = true;
  }

  @override
  void updatePreferences({
    bool? notificationsEnabled,
    int? defaultReminderMinutes,
    bool clearDefaultReminder = false,
    bool? weekStartsMonday,
    bool? offlineMode,
  }) {
    super.updatePreferences(
      notificationsEnabled: notificationsEnabled,
      defaultReminderMinutes: defaultReminderMinutes,
      clearDefaultReminder: clearDefaultReminder,
      weekStartsMonday: weekStartsMonday,
      offlineMode: offlineMode,
    );
    if (notificationsEnabled == null &&
        defaultReminderMinutes == null &&
        !clearDefaultReminder &&
        weekStartsMonday == null) {
      return;
    }
    preferencesReady = true;
    _revision++;
    _preferencesDirty = true;
    _queueState();
    if (notificationsEnabled != null) {
      PlannerReminders.replace(
        notificationsEnabled ? items : [],
        ask: notificationsEnabled,
        cancelTest: !notificationsEnabled,
      ).catchError((Object e) {
        if (!closed) report('Check Android notification permissions.');
      });
    }
  }

  Future<Directory> folder() async {
    final root = await cache.directory();
    return Directory(
      '${root.path}/planner-${base64Url.encode(utf8.encode(cache.uid))}',
    ).create(recursive: true);
  }

  Future<void> applyRows(
    List rows,
    Directory root, {
    required bool online,
  }) async {
    final next = <Task>[];

    for (final row in rows) {
      final id = row['photoId'] as String?;
      String? path;
      if (id != null) {
        final file = File(
          '${root.path}/${base64Url.encode(utf8.encode(id))}.img',
        );
        if (online && !await file.exists()) {
          try {
            final uri = api.baseUrl.resolve(
              'photos/${Uri.encodeComponent(id)}',
            );
            final res = await api.client
                .get(uri, headers: await api.headers(uri))
                .timeout(const Duration(seconds: 12));
            if (res.statusCode == 401 || res.statusCode == 403) {
              throw ApiFailure(res.statusCode);
            }
            if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
              final temp = File('${file.path}.part');
              await temp.writeAsBytes(res.bodyBytes, flush: true);
              await temp.rename(file.path);
            }
          } on ApiFailure {
            rethrow;
          } on Exception {
            /* Keep the entry available while the photo is offline. */
          }
        }
        path = file.path;
      }
      next.add(decodeTask(row, path));
    }
    items = next;
  }

  Future<void> refresh() => _run(null);
  Future<void> _run(Future<void> Function()? change, {Task? created}) async {
    if (closed || busy || (offlineMode && change != null)) return;
    busy = true;
    notifyListeners();
    bool saved = false;
    try {
      await _loadPreferences();
      if (closed) return;
      if (change != null) {
        await change();
        saved = true;
      }
      final root = await folder();
      await preferencesSaved;
      if (closed) return;
      final revision = _revision;
      Map? accountState;
      final rows = <dynamic>[];
      for (int page = 1; ; page++) {
        final result = await api.request(
          'GET',
          'planner?page=$page&pageSize=100&includeState=1',
        );
        if (page == 1) accountState = result['accountState'] as Map?;
        final batch = result['items'] as List;
        rows.addAll(batch);
        if (rows.length >= result['total']) break;
        if (batch.isEmpty) throw const FormatException('Missing entries');
      }
      if (closed) return;
      await applyRows(rows, root, online: true);
      if (closed) return;
      offlineMode = false;
      if (accountState != null) {
        _mergeState(accountState, revision);
        await preferencesSaved;
        if (closed) return;
      }

      if (!closed) {
        try {
          await PlannerReminders.replace(
            notificationsEnabled ? items : [],
            ask: change != null,
          );
        } catch (e) {
          report(
            e is StateError && e.message == 'Notifications disabled'
                ? 'Planner saved. Allow notifications in Android settings for reminders.'
                : 'Planner saved. Reminder scheduling failed (${e.runtimeType}). Refresh to retry.',
          );
        }
      }
      try {
        final tmp = File('${root.path}/data.tmp');
        await tmp.writeAsString(jsonEncode(rows), flush: true);
        await tmp.rename('${root.path}/data.json');
        final keep = items
            .map((task) => task.photoPath)
            .whereType<String>()
            .map(cachedPhotoName)
            .toSet();
        await for (final file in root.list()) {
          if (file is File &&
              file.path.endsWith('.img') &&
              !keep.contains(cachedPhotoName(file.path))) {
            await file.delete();
          }
        }
      } on FileSystemException {
        report('Offline copy could not be updated.');
      }
      if (!closed && created != null) onCreated?.call(created);
    } catch (e) {
      if (closed) return;
      if (e is ApiFailure && (e.status == 401 || e.status == 403)) {
        items = [];
        offlineMode = true;
        await PlannerReminders.replace(
          [],
          cancelTest: true,
        ).catchError((Object _) {});
        final root = await folder();
        await root.delete(recursive: true);
        report('Access denied. Sign in again.');
      } else if (e is ApiFailure && e.status == 409) {
        report('Checklist changed on another device. Refresh and try again.');
      } else if ((e is FirebaseAuthException &&
              e.code == "network-request-failed") ||
          (e is ApiFailure && const {502, 503, 504}.contains(e.status)) ||
          e is SocketException ||
          e is http.ClientException ||
          e is TimeoutException) {
        offlineMode = true;
        try {
          final root = await folder();
          await applyRows(
            jsonDecode(await File('${root.path}/data.json').readAsString()),
            root,
            online: false,
          );
        } on Exception {
          items = [];
        }
        report(
          saved
              ? 'Saved. Refresh to see changes.'
              : change != null
              ? 'Connection lost. Refresh before retrying the change.'
              : 'Offline. Showing saved tasks only.',
        );
      } else {
        report(
          saved
              ? 'Saved. Refresh to see changes.'
              : change == null
              ? 'Could not load planner. Check the backend.'
              : 'Could not confirm this change. Refresh and check the task.',
        );
      }
    } finally {
      busy = false;
      if (!closed) notifyListeners();
    }
  }

  Future<void> save(Task t, bool edit) async {
    final body = encodeTask(t);
    final path = t.photoPath;
    if (path == null) {
      body['photoId'] = null;
    } else if (!edit ||
        items.firstWhere((v) => v.id == t.id).photoPath != path) {
      final file = File(path);
      if (await file.length() > 5 * 1024 * 1024) {
        throw const FormatException('Photo too large');
      }
      final bytes = await file.readAsBytes();
      final uri = api.baseUrl.resolve('photos');
      final upload = http.MultipartRequest('POST', uri)
        ..headers.addAll(await api.headers(uri))
        ..files.add(
          http.MultipartFile.fromBytes(
            'file',
            bytes,
            filename: 'photo',
            contentType: http.MediaType(
              'image',
              bytes.first == 137 ? 'png' : 'jpeg',
            ),
          ),
        );
      final response = await api.client
          .send(upload)
          .timeout(const Duration(seconds: 25));
      final payload = await response.stream.bytesToString();
      if (response.statusCode != 201) throw ApiFailure(response.statusCode);
      body['photoId'] = jsonDecode(payload)['data']['id'];
    }
    await api.request(
      edit ? 'PATCH' : 'POST',
      edit ? 'entries/${t.id}' : 'entries',
      body,
    );
  }

  @override
  void addTask(Task task) {
    _run(() => save(task, false), created: task);
  }

  @override
  void updateTask(Task updated) {
    _run(() => save(updated, true));
  }

  @override
  void deleteTask(String id) {
    _run(() async {
      await api.request('DELETE', 'entries/$id');
    });
  }

  @override
  bool get savingChecklist => busy || closed;

  @override
  void toggleSubtask(Task task, Subtask item, DateTime day) {
    if (task.id == null || item.id == null || !task.canCompleteOn(day)) return;
    final key = task.checklistKey(day);
    _run(() async {
      await api.request(
        'PUT',
        'entries/${task.id}/subtasks/${item.id}/completion',
        {'isCompleted': !item.doneOn(key), 'date': ?key},
      );
    });
  }

  @override
  Future<void> toggleComplete(String id, {DateTime? date}) async {
    if (closed || busy || offlineMode) return;
    final task = items.firstWhere((t) => t.id == id);
    final day = task.isRoutine && !task.isRepeatingRoutine
        ? task.dueDate
        : date ?? malaysiaNow();
    if (!task.canCompleteOn(day)) return;
    await _run(() async {
      var target = 'entries/$id';
      if (task.isRoutine) {
        final key = Task.dateKey(day);
        final result = await api.request(
          'GET',
          'routine-occurrences?from=$key&to=$key',
        );
        final row = (result['items'] as List).firstWhere(
          (r) => r['entryId'] == id && r['date'] == key,
        );
        target = "routine-occurrences/${row['id']}";
      }
      await api.request('PUT', '$target/completion', {
        'isCompleted': !task.isCompletedOn(day),
      });
    });
  }
}
