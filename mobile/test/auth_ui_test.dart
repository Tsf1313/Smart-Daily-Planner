import 'package:firebase_auth/firebase_auth.dart';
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
  for (final code in ['internal-error', 'invalid-credential']) {
    test('limits attempts for $code', () async {
      int count = 0;
      final failure = FirebaseAuthException(
        code: code,
        message: 'An internal error has occurred. [ Connection reset ]',
      );
      await expectLater(
        signInWithResetRetry(() async {
          count++;
          throw failure;
        }, active: () => true),
        throwsA(same(failure)),
      );
      expect(count, code == 'internal-error' ? 2 : 1);
    });
  }
  test('recovers from a single reset', () async {
    int count = 0;
    await signInWithResetRetry(() async {
      if (++count == 1) {
        throw FirebaseAuthException(
          code: 'internal-error',
          message: 'Connection reset',
        );
      }
    }, active: () => true);
    expect(count, 2);
  });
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
