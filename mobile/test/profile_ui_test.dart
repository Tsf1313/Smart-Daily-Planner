import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_daily_planner/features/profile/presentation/pages/profile_page.dart';

void main() {
  testWidgets('prevents blank names and saves a trimmed name', (tester) async {
    final saved = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push<bool>(
                context,
                MaterialPageRoute(
                  builder: (_) => EditProfilePage(
                    name: 'TSF',
                    email: 'student@example.org',
                    save: (name) async {
                      saved.add(name);
                    },
                  ),
                ),
              ),
              child: const Text('Edit'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(find.text('student@example.org'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '   ');
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a display name.'), findsOneWidget);
    expect(saved, isEmpty);
    await tester.enterText(find.byType(TextField), '  Swee Feng  ');
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();
    expect(saved, ['Swee Feng']);
    expect(find.text('Edit'), findsOneWidget);
  });
}
