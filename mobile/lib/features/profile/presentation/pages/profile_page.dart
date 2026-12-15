import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../../../auth/presentation/pages/auth_style.dart'
    show gradient, purple, ink, paper, muted, tint, type, AuthButton;

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, required this.user});
  final User user;
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  bool busy = false;
  Future<void> confirm(bool logout) async {
    final email = widget.user.email;
    final label = logout ? 'Log Out' : 'Send Reset Link';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(logout ? 'Log Out' : 'Reset Password'),
        content: Text(
          logout
              ? 'Are you sure you want to log out?'
              : 'Send a password reset link to $email?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(label),
          ),
        ],
      ),
    );
    if (!mounted || ok != true) return;
    setState(() => busy = true);
    try {
      if (logout) {
        await FirebaseAuth.instance.signOut();
      } else if (email != null) {
        await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
        if (mounted) notify('Check your inbox for the reset link.');
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) notify(e.message ?? 'Please try again.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void notify(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final name = user.displayName?.trim() ?? '';
    final email = user.email ?? '';
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(20, 36, 20, 32),
          decoration: const BoxDecoration(
            gradient: gradient,
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
          ),
          child: Column(
            children: [
              _Avatar(name),
              const SizedBox(height: 12),
              Text(
                name.isEmpty ? 'Student' : name,
                textAlign: TextAlign.center,
                style: type(20, color: Colors.white, weight: FontWeight.bold),
              ),
              Text(
                email,
                textAlign: TextAlign.center,
                style: type(13, color: Colors.white),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.person_outline, color: purple),
                      title: Text('Edit Profile', style: type(15)),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: busy
                          ? null
                          : () async {
                              final saved = await Navigator.push<bool>(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => EditProfilePage(
                                    name: name,
                                    email: email,
                                    save: user.updateDisplayName,
                                  ),
                                ),
                              );
                              if (mounted && saved == true) {
                                notify('Profile saved.');
                              }
                            },
                    ),
                    if (email.isNotEmpty &&
                        user.providerData.any(
                          (p) => p.providerId == 'password',
                        )) ...[
                      const Divider(height: 1, indent: 16, endIndent: 16),
                      ListTile(
                        leading: const Icon(Icons.lock_outline, color: purple),
                        title: Text('Reset Password', style: type(15)),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: busy ? null : () => confirm(false),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 24),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  backgroundColor: const Color(0x0ff43f5e),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  foregroundColor: Colors.red,
                  side: const BorderSide(color: Colors.redAccent),
                  minimumSize: const Size(0, 50),
                ),
                onPressed: busy ? null : () => confirm(true),
                icon: const Icon(Icons.logout),
                label: const Text('Log Out'),
              ),
              if (busy) const LinearProgressIndicator(),
            ],
          ),
        ),
      ],
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar(this.name);
  final String name;
  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: 40,
    backgroundColor: tint,
    child: name.isEmpty
        ? const Icon(Icons.person, color: purple)
        : Text(
            name.characters.first.toUpperCase(),
            style: type(30, color: purple, weight: FontWeight.bold),
          ),
  );
}

class EditProfilePage extends StatefulWidget {
  const EditProfilePage({
    super.key,
    required this.name,
    required this.email,
    required this.save,
  });
  final String name, email;
  final Future<void> Function(String) save;
  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  late final controller = TextEditingController(text: widget.name);
  bool busy = false;
  String? error;
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy) return;
    final value = controller.text.trim();
    if (value.isEmpty) {
      setState(() => error = 'Enter a display name.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.save(value);
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        Navigator.pop(context, true);
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = e.message ?? 'Unable to save. Please try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: paper,
    appBar: AppBar(
      backgroundColor: paper,
      foregroundColor: ink,
      title: Text('Edit Profile', style: type(18, weight: FontWeight.bold)),
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(22),
        children: [
          Center(child: _Avatar(widget.name)),
          const SizedBox(height: 28),
          Text('NAME', style: type(11, color: muted)),
          const SizedBox(height: 6),
          TextField(
            controller: controller,
            enabled: !busy,
            maxLength: 100,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              hintText: 'Your full name',
              errorText: error,
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          Text('EMAIL', style: type(11, color: muted)),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(widget.email, style: type(14, color: muted)),
          ),
          const SizedBox(height: 26),
          AuthButton('Save Changes', busy ? null : submit),
        ],
      ),
    ),
  );
}
