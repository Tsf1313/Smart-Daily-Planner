import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_daily_planner/features/auth/presentation/pages/sign_in_page.dart';

Future<void> tapLabel(WidgetTester tester, String text) async {
  final target = find.textContaining(text, findRichText: true).first;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('login validates email before calling Firebase', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SignInPage()));
    await tapLabel(tester, 'Login');
    expect(find.text('Enter a valid email address.'), findsOneWidget);
  });

  testWidgets('registration rejects mismatched passwords', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SignInPage()));
    await tapLabel(tester, 'Sign Up');
    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(4));
    for (final (i, value) in [
      'Test',
      'test@example.org',
      'abcdef',
      'abcdefg',
    ].indexed) {
      await tester.enterText(fields.at(i), value);
    }
    await tester.ensureVisible(find.text('Create Account'));
    await tester.tap(find.text('Create Account'));
    await tester.pumpAndSettle();
    expect(find.text('Passwords do not match.'), findsOneWidget);
  });

  testWidgets('reset confirmation, cooldown and return to login', (
    tester,
  ) async {
    final requests = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: SignInPage(
          sendReset: (value) async {
            requests.add(value);
          },
        ),
      ),
    );
    await tapLabel(tester, 'Forgot Password?');
    await tester.enterText(find.byType(TextField), 'test@example.org');
    await tapLabel(tester, 'Send Reset Link');
    expect(requests, ['test@example.org']);
    expect(find.textContaining('Reset Email Sent'), findsOneWidget);
    await tapLabel(tester, 'Resend in');
    expect(requests, hasLength(1));
    await tester.pump(const Duration(seconds: 46));
    await tapLabel(tester, 'Back to Login');
    expect(find.text('Login'), findsOneWidget);
  });
}
