import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_daily_planner/app/student_shell.dart';
import 'package:smart_daily_planner/core/network/planner_client.dart';
import 'package:smart_daily_planner/core/storage/deadline_cache.dart';

class _Cache extends DeadlineCache {
  _Cache() : super('student', directory: () async => Directory.systemTemp);
  @override
  Future<void> save(List<Deadline> entries) async {}
}

void main() {
  testWidgets(
    'signed-in navigation shares deadlines and keeps search across tabs',
    (tester) async {
      final now = DateTime.now();
      String date(int offset) => DateTime(
        now.year,
        now.month,
        now.day + offset,
      ).toIso8601String().split('T').first;
      var requests = 0;
      final client = MockClient((request) async {
        requests++;
        if (request.url.queryParameters.containsKey('from')) {
          return http.Response(
            jsonEncode({
              'data': {
                'total': 2,
                'items': [
                  {'id': '1', 'kind': 'deadline', 'isCompleted': true},
                  {'id': '2', 'kind': 'deadline', 'isCompleted': false},
                ],
              },
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'data': [
              {'id': '1', 'title': 'Report', 'dueDate': date(0)},
              {'id': '2', 'title': 'Quiz', 'dueDate': date(7)},
            ],
          }),
          200,
        );
      });
      addTearDown(client.close);
      await tester.pumpWidget(
        MaterialApp(
          home: StudentShell(
            api: PlannerClient(
              Uri.parse('https://example.test/api/v1/'),
              client,
              () async => 'token',
            ),
            cache: _Cache(),
            displayName: 'Sam Lee',
            profile: const Text('Account details'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(Finder target) async {
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      expect(find.text('100%'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
      expect(find.text('Pending'), findsOneWidget);
      expect(find.text('Overdue'), findsOneWidget);
      expect(find.textContaining('Sam'), findsOneWidget);
      await tap(find.text('See all →'));
      await tester.enterText(find.byType(TextField), 'quiz');
      await tester.pumpAndSettle();
      expect(find.text('Report'), findsNothing);
      expect(find.text('Quiz'), findsOneWidget);
      await tap(find.byIcon(Icons.calendar_month_rounded));
      expect(find.text('Report'), findsOneWidget);
      await tap(find.byTooltip('Next week'));
      expect(find.text('Quiz'), findsOneWidget);
      await tap(find.byIcon(Icons.notifications_rounded));
      expect(find.text('Quiz'), findsNothing);
      expect(find.text('Report'), findsOneWidget);
      await tap(find.byIcon(Icons.check_box_rounded));
      expect(find.text('Report'), findsNothing);
      await tap(find.byIcon(Icons.home_rounded));
      await tap(find.byTooltip('Open profile'));
      expect(find.text('Account details'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Upcoming deadlines'), findsOneWidget);
      expect(requests, 2);
    },
  );
}
