import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:material_ui/material_ui.dart';

import 'auth_style.dart';

bool _resetConnection(FirebaseAuthException e) =>
    const {
      'internal-error',
      'network-request-failed',
      'unknown',
    }.contains(e.code) &&
    (e.message ?? '').toLowerCase().contains('connection reset');

Future<void> signInWithResetRetry(
  Future<void> Function() attempt, {
  required bool Function() active,
}) async {
  try {
    await attempt();
  } on FirebaseAuthException catch (e) {
    if (!_resetConnection(e)) rethrow;
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (active()) {
      await attempt();
    }
  }
}

enum _Page { login, register, reset }

class SignInPage extends StatefulWidget {
  const SignInPage({super.key, this.sendReset});
  final Future<void> Function(String)? sendReset;
  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  final email = TextEditingController(),
      password = TextEditingController(),
      name = TextEditingController(),
      confirm = TextEditingController();
  static const clientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');
  static Future<void>? googleReady;
  _Page page = _Page.login;
  bool busy = false;
  String? error, sentTo;
  Timer? timer;
  int remaining = 0;
  bool get login => page == _Page.login;
  bool get register => page == _Page.register;
  bool get reset => page == _Page.reset;

  @override
  void dispose() {
    timer?.cancel();
    for (final field in [email, password, name, confirm]) {
      field.dispose();
    }
    super.dispose();
  }

  void show(_Page next) {
    if (busy) return;
    FocusScope.of(context).unfocus();
    password.clear();
    confirm.clear();
    setState(() {
      page = next;
      error = null;
      sentTo = null;
    });
  }

  void startCooldown(String address) {
    remaining = 45;
    sentTo = address;
    timer?.cancel();
    timer = Timer.periodic(const Duration(seconds: 1), (t) {
      setState(() => remaining--);
      if (remaining == 0) t.cancel();
    });
  }

  String? validate(String address) {
    if (register && name.text.trim().isEmpty) return 'Enter your full name.';
    if (register && name.text.trim().length > 100) {
      return 'Use a name of 100 characters or fewer.';
    }
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(address)) {
      return 'Enter a valid email address.';
    }
    if (reset) return null;
    if (password.text.isEmpty) return 'Enter your password.';
    if (register && password.text.length < 6) {
      return 'Use at least 6 characters for your password.';
    }
    if (register && password.text != confirm.text) {
      return 'Passwords do not match.';
    }
    return null;
  }

  Future<void> submit({bool google = false}) async {
    if (busy || (reset && remaining > 0)) return;
    FocusScope.of(context).unfocus();
    final address = email.text.trim();
    final displayName = name.text.trim();
    final problem = google ? null : validate(address);
    setState(() {
      error = problem;
      busy = problem == null;
    });
    if (problem != null) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (google) {
        final service = GoogleSignIn.instance;
        await (googleReady ??= service.initialize(serverClientId: clientId));
        final account = await service.authenticate();
        final token = account.authentication.idToken;
        if (token == null) throw StateError('Missing Google token');
        await FirebaseAuth.instance.signInWithCredential(
          GoogleAuthProvider.credential(idToken: token),
        );
      } else if (reset) {
        if (widget.sendReset != null) {
          await widget.sendReset!(address);
        } else {
          await FirebaseAuth.instance.sendPasswordResetEmail(email: address);
        }
        if (mounted) startCooldown(address);
      } else if (register) {
        final result = await FirebaseAuth.instance
            .createUserWithEmailAndPassword(
              email: address,
              password: password.text,
            );
        try {
          await result.user!.updateDisplayName(displayName);
        } catch (_) {
          if (messenger.mounted) {
            messenger.showSnackBar(
              const SnackBar(
                content: Text(
                  'Account created. Please save your name in Profile.',
                ),
              ),
            );
          }
        }
      } else {
        final secret = password.text;
        await signInWithResetRetry(() async {
          await FirebaseAuth.instance.signInWithEmailAndPassword(
            email: address,
            password: secret,
          );
        }, active: () => mounted);
      }
    } on FirebaseAuthException catch (e) {
      error = _resetConnection(e) || e.code == 'network-request-failed'
          ? 'Connection interrupted. Check your internet and try again.'
          : switch (e.code) {
              'invalid-credential' || 'wrong-password' || 'user-not-found' => 'Email or password is incorrect. Try again or reset your password.',
              'invalid-email' => 'Enter a valid email address.',
              'too-many-requests' =>
                'Too many attempts. Please wait before trying again.',
              'weak-password' =>
                'Choose a stronger password with at least six characters.',
              'email-already-in-use' =>
                'That email is already registered. Try signing in.',
              _ => 'Please check your details and try again.',
            };
    } on GoogleSignInException catch (e) {
      if (e.code != GoogleSignInExceptionCode.canceled) {
        error = 'Google sign-in failed. Try again or use email.';
      }
    } catch (_) {
      error = 'Could not complete the request. Please try again.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> openInbox() async {
    try {
      if (await const MethodChannel('smartplan/mail')
              .invokeMethod<bool>('openInbox') ==
          true) {
        return;
      }
    } on PlatformException catch (_) {
      // The device may have no email client.
    } on MissingPluginException catch (_) {
      // Only Android has an inbox integration.
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Open your email inbox manually to find the reset link.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: login && !busy,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && !busy) show(_Page.login);
    },
    child: Scaffold(
      backgroundColor: paper,
      body: SafeArea(
        child: SingleChildScrollView(
          key: ValueKey(page),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: AbsorbPointer(
            absorbing: busy,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (login) const LoginHeader(),
                if (register)
                  Container(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                    decoration: const BoxDecoration(
                      gradient: gradient,
                      borderRadius: BorderRadius.vertical(
                        bottom: Radius.circular(32),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        IconButton(
                          tooltip: 'Back',
                          onPressed: () => show(_Page.login),
                          icon: const Icon(
                            Icons.arrow_back_ios_new,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                        Text(
                          'Create Account ✨',
                          style: type(
                            24,
                            color: Colors.white,
                            weight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Join SmartPlan and start planning smarter',
                          style: type(13, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                Padding(
                  padding: EdgeInsets.fromLTRB(20, login ? 24 : 12, 20, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (reset)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: IconButton(
                            tooltip: 'Back',
                            onPressed: () => show(_Page.login),
                            icon: const Icon(
                              Icons.arrow_back,
                              size: 20,
                              color: ink,
                            ),
                            style: IconButton.styleFrom(
                              backgroundColor: const Color(0xfff0effa),
                            ),
                          ),
                        ),
                      if (register) ...[
                        const SizedBox(height: 12),
                        AuthField(
                          'FULL NAME',
                          'Enter your full name',
                          Icons.person_outline,
                          name,
                        ),
                      ],
                      if (reset) ...[
                        const SizedBox(height: 12),
                        Center(
                          child: Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color: tint,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Icon(
                              Icons.lock_reset,
                              color: purple,
                              size: 32,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Forgot Password? 🔒',
                          textAlign: TextAlign.center,
                          style: type(20, weight: FontWeight.bold),
                        ),
                        Text(
                          "Enter your registered email and we'll send you a reset link.",
                          textAlign: TextAlign.center,
                          style: type(14, color: muted),
                        ),
                        const SizedBox(height: 16),
                      ],
                      AuthField(
                        'EMAIL ADDRESS',
                        'Enter your email',
                        Icons.mail_outline,
                        email,
                        isEmail: true,
                        onSubmit: reset ? () => submit() : null,
                      ),
                      if (!reset)
                        AuthField(
                          'PASSWORD',
                          login ? 'Enter your password' : 'Create a password',
                          Icons.lock_outline,
                          password,
                          secret: true,
                          onSubmit: login ? () => submit() : null,
                        ),
                      if (login)
                        Align(
                          alignment: Alignment.centerRight,
                          child: link('Forgot Password?', _Page.reset),
                        ),
                      if (register) ...[
                        AuthField(
                          'CONFIRM PASSWORD',
                          'Repeat your password',
                          Icons.lock_outline,
                          confirm,
                          secret: true,
                          onSubmit: () => submit(),
                        ),
                        Text.rich(
                          TextSpan(
                            style: type(11, color: muted),
                            children: [
                              const TextSpan(
                                text: 'By signing up, you agree to our ',
                              ),
                              TextSpan(
                                text: 'Terms of Service',
                                style: type(
                                  11,
                                  color: purple,
                                  weight: FontWeight.bold,
                                ),
                              ),
                              const TextSpan(text: ' and '),
                              TextSpan(
                                text: 'Privacy Policy',
                                style: type(
                                  11,
                                  color: purple,
                                  weight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                      ],
                      if (error != null)
                        Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: const Color(0xffffe9ee),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.all(12),
                          child: Text(
                            error!,
                            style: type(13, color: Colors.red.shade800),
                          ),
                        ),
                      AuthButton(
                        login
                            ? 'Login'
                            : register
                            ? 'Create Account'
                            : remaining > 0
                            ? 'Resend in 00:${remaining.toString().padLeft(2, "0")}'
                            : sentTo == null
                            ? 'Send Reset Link'
                            : 'Resend',
                        busy ? null : () => submit(),
                      ),
                      if (login) ...[
                        if (clientId.isNotEmpty) ...[
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Row(
                              children: [
                                const Expanded(child: Divider(color: line)),
                                Text('   OR   ', style: type(11, color: muted)),
                                const Expanded(child: Divider(color: line)),
                              ],
                            ),
                          ),
                          Tooltip(
                            message: 'Sign in with Google',
                            child: OutlinedButton.icon(
                              onPressed: () => submit(google: true),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                                side: const BorderSide(color: line),
                              ),
                              icon: const Text(
                                'G',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              label: const Text('Continue with Google'),
                            ),
                          ),
                        ],
                        link(
                          'Sign Up',
                          _Page.register,
                          prefix: "Don't have an account? ",
                        ),
                      ],
                      if (register)
                        link(
                          'Login',
                          _Page.login,
                          prefix: 'Already have an account? ',
                        ),
                      if (reset) ...[
                        if (sentTo != null)
                          Container(
                            margin: const EdgeInsets.only(top: 18),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              border: Border.all(
                                color: const Color(0xffa7f3d0),
                              ),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Column(
                              children: [
                                const CircleAvatar(
                                  backgroundColor: Color(0xffd1fae5),
                                  child: Icon(
                                    Icons.mark_email_read_outlined,
                                    color: Color(0xff059669),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'Reset Email Sent! ✉️',
                                  style: type(15, weight: FontWeight.bold),
                                ),
                                Text(
                                  'Check your inbox and spam folder at',
                                  style: type(12, color: muted),
                                ),
                                Text(
                                  sentTo!,
                                  style: type(12, weight: FontWeight.bold),
                                ),
                                const SizedBox(height: 12),
                                OutlinedButton.icon(
                                  onPressed: openInbox,
                                  icon: const Icon(Icons.open_in_new, size: 16),
                                  label: const Text('Open Email App'),
                                ),
                              ],
                            ),
                          ),
                        link('← Back to Login', _Page.login),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  Widget link(String label, _Page next, {String prefix = ''}) => TextButton(
    onPressed: () => show(next),
    child: Text.rich(
      TextSpan(
        style: type(13, color: muted),
        children: [
          TextSpan(text: prefix),
          TextSpan(
            text: label,
            style: type(13, color: purple, weight: FontWeight.w600),
          ),
        ],
      ),
    ),
  );
}
