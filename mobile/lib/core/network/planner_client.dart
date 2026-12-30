import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class Deadline {
  const Deadline(this.id, this.title, this.dueDate, {this.isCompleted});
  final bool? isCompleted;
  final String id;
  final String title;
  final String dueDate;

  factory Deadline.fromJson(Map<String, dynamic> json) => Deadline(
    json['id'] as String,
    json['title'] as String,
    json['dueDate'] as String,
    isCompleted: json['isCompleted'] as bool?,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'dueDate': dueDate,
    if (isCompleted != null) 'isCompleted': isCompleted,
  };
}

class ApiFailure implements Exception {
  const ApiFailure(this.status);
  final int status;
}

class PlannerClient {
  PlannerClient(this.baseUrl, this.client, this.idToken);
  final Uri baseUrl;
  final http.Client client;
  final Future<String?> Function() idToken;

  Future<Map<String, String>> headers(Uri uri) async {
    final token = await idToken().timeout(const Duration(seconds: 12));
    if (token == null) throw const ApiFailure(401);

    final local = ['localhost', '127.0.0.1', '10.0.2.2'].contains(uri.host);
    if (uri.scheme != 'https' && !(uri.scheme == 'http' && local)) {
      throw StateError('Use HTTPS for a hosted API.');
    }
    return {'Authorization': 'Bearer $token'};
  }

  Future<dynamic> request(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    final uri = baseUrl.resolve(path);
    final req = http.Request(method, uri);
    req.headers.addAll(await headers(uri));
    if (body != null) {
      req.headers['content-type'] = 'application/json';
      req.bodyBytes = utf8.encode(jsonEncode(body));
    }
    final res = await client.send(req).timeout(const Duration(seconds: 20));
    final bytes = await res.stream.toBytes().timeout(
      const Duration(seconds: 20),
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ApiFailure(res.statusCode);
    }
    return jsonDecode(utf8.decode(bytes))['data'];
  }

  Future<dynamic> _get(Uri uri) async {
    final res = await client
        .get(uri, headers: await headers(uri))
        .timeout(const Duration(seconds: 12));
    if (res.statusCode != 200) throw ApiFailure(res.statusCode);
    return jsonDecode(utf8.decode(res.bodyBytes))['data'];
  }

  Future<List<Deadline>> deadlines() async {
    final data = await _get(baseUrl.resolve('entries')) as List;
    return data
        .map((e) => Deadline.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  // The compact deadline list omits completion. Request details separately.
  Future<DayDetails> dayDetails(DateTime day, List<Deadline> deadlines) async {
    String key(DateTime d) => d.toIso8601String().split('T').first;
    final today = key(day);
    // A one-sided range returns paginated details even for distant deadlines.
    var from = today;
    for (final item in deadlines) {
      final parsed = DateTime.tryParse(item.dueDate);
      if (parsed != null &&
          parsed.year >= 1000 &&
          key(parsed) == item.dueDate &&
          item.dueDate.compareTo(from) < 0) {
        from = item.dueDate;
      }
    }
    final titles = <String, String>{};
    final completed = <String, bool>{};
    var page = 1;
    while (true) {
      final result = await _get(
        baseUrl
            .resolve('entries')
            .replace(
              queryParameters: {
                'from': from,
                'page': '$page',
                'pageSize': '100',
              },
            ),
      ) as Map<String, dynamic>;
      final rows = result['items'] as List;
      for (final row in rows) {
        final id = row['id'] as String;
        if (row['kind'] == 'deadline') {
          completed[id] = row['isCompleted'] as bool;
        } else if (row['kind'] == 'routine') {
          titles[id] = row['title'] as String;
        }
      }
      if (page * 100 >= (result['total'] as int)) break;
      if (rows.isEmpty) throw const FormatException('Incomplete schedule');
      page++;
    }
    final routines = <RoutineSlot>[];
    if (titles.isNotEmpty) {
      final result = await _get(
        baseUrl
            .resolve('routine-occurrences')
            .replace(queryParameters: {'from': today, 'to': today}),
      ) as Map<String, dynamic>;
      for (final row in result['items'] as List) {
        if (row['date'] != today) continue;
        routines.add(
          RoutineSlot(
            titles[row['entryId']] ?? 'Routine',
            DateTime.parse(row['startAt'] as String).toLocal(),
            DateTime.parse(row['endAt'] as String).toLocal(),
            row['isCompleted'] as bool,
          ),
        );
      }
    }
    return DayDetails(today, completed, routines);
  }
}

class RoutineSlot {
  const RoutineSlot(this.title, this.start, this.end, this.done);
  final String title;
  final DateTime start, end;
  final bool done;
}

class DayDetails {
  const DayDetails(this.date, this.completed, this.routines);
  final String date;
  final Map<String, bool> completed;
  final List<RoutineSlot> routines;

  ({int done, int pending, int overdue, double? progress}) counts(
    List<Deadline> valid,
    DateTime now,
  ) {
    final due = valid.where((d) => d.dueDate == date);
    final pastDue = valid
        .where((d) => d.dueDate.compareTo(date) < 0 && completed[d.id] == false)
        .length;
    final lateRoutines = routines
        .where((r) => !r.done && now.isAfter(r.end))
        .length;
    final done =
        due.where((d) => completed[d.id] == true).length +
        routines.where((r) => r.done).length;
    final pending = due.length + routines.length - done - lateRoutines;
    return (
      done: done,
      pending: pending,
      overdue: lateRoutines + pastDue,
      progress: done + pending == 0 ? null : done / (done + pending),
    );
  }
}
