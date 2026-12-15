import '../../../planner/data/repositories/live_planner.dart';
import '../../../planner/presentation/demo_shell/preferences_screen.dart';

import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

import '../../data/profile_photo.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../../../auth/presentation/pages/auth_style.dart'
    show gradient, purple, ink, paper, muted, tint, type, AuthButton;

class ProfilePage extends StatefulWidget {
  const ProfilePage({
    super.key,
    required this.user,
    required this.photos,
    required this.offline,
    this.planner,
    required this.retry,
  });
  final LivePlanner? planner;
  final bool offline;
  final VoidCallback? retry;
  final ProfilePhoto photos;
  final User user;
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  bool busy = false;
  Uint8List? photo;
  bool loading = false, failed = false;
  @override
  void initState() {
    super.initState();
    if (!widget.offline) load();
  }

  @override
  void didUpdateWidget(ProfilePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.offline && !widget.offline) {
      load();
    }
  }

  Future<void> load() async {
    loading = true;
    try {
      final data = await widget.photos.load();
      if (mounted) {
        setState(() {
          photo = data;
          failed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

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
              _Avatar(name, photo),
              if (failed && !widget.offline)
                TextButton(
                  onPressed: loading
                      ? null
                      : () {
                          setState(() => loading = true);
                          load();
                        },
                  child: const Text(
                    'Photo unavailable · Retry',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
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
              if (widget.offline)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Profile is read-only offline.'),
                  trailing: TextButton(
                    onPressed: widget.retry,
                    child: const Text('Retry'),
                  ),
                ),
              Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    ListTile(
                      leading: _profileIcon(Icons.person_outline, purple),
                      title: Text('Edit Profile', style: type(15)),
                      trailing: const Icon(Icons.chevron_right),
                      enabled: !widget.offline && !loading,
                      onTap: widget.offline || busy || loading
                          ? null
                          : () async {
                              final saved = await Navigator.push<bool>(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => EditProfilePage(
                                    name: name,
                                    email: email,
                                    save: user.updateDisplayName,
                                    initialPhoto: photo,
                                    savePhoto: (bytes) async {
                                      await widget.photos.save(bytes);
                                      if (mounted) {
                                        setState(() {
                                          photo = bytes;
                                          failed = false;
                                        });
                                      }
                                    },
                                  ),
                                ),
                              );
                              if (mounted && saved == true) {
                                notify('Profile saved.');
                              }
                            },
                    ),
                    if (widget.planner != null) ...[
                      const Divider(height: 1, indent: 16, endIndent: 16),
                      ListTile(
                        leading: _profileIcon(
                          Icons.tune,
                          const Color(0xff087f68),
                        ),
                        title: Text('App Preferences', style: type(15)),
                        subtitle: Text(
                          'Reminders and calendar',
                          style: type(12, color: muted),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: widget.planner!.preferencesReady
                            ? () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => PreferencesScreen(
                                    planner: widget.planner,
                                  ),
                                ),
                              )
                            : null,
                      ),
                    ],
                    if (email.isNotEmpty &&
                        user.providerData.any(
                          (p) => p.providerId == 'password',
                        )) ...[
                      const Divider(height: 1, indent: 16, endIndent: 16),
                      ListTile(
                        leading: _profileIcon(
                          Icons.lock_outline,
                          const Color(0xff4f46e5),
                        ),
                        title: Text('Reset Password', style: type(15)),
                        trailing: const Icon(Icons.chevron_right),
                        enabled: !widget.offline,
                        onTap: widget.offline || busy
                            ? null
                            : () => confirm(false),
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

Widget _profileIcon(IconData icon, Color color) => Container(
  padding: const EdgeInsets.all(9),
  decoration: BoxDecoration(
    color: color.withValues(alpha: 0.10),
    borderRadius: BorderRadius.circular(12),
  ),
  child: Icon(icon, color: color, size: 21),
);

class _Avatar extends StatelessWidget {
  const _Avatar(this.name, this.photo);
  final Uint8List? photo;
  final String name;
  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: 40,
    foregroundImage: photo == null ? null : MemoryImage(photo!),
    onForegroundImageError: photo == null ? null : (_, _) {},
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
    this.initialPhoto,
    this.savePhoto,
    this.pickPhoto,
  });
  final Uint8List? initialPhoto;
  final Future<void> Function(Uint8List?)? savePhoto;
  final Future<Uint8List?> Function(ImageSource)? pickPhoto;
  final String name, email;
  final Future<void> Function(String) save;
  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  late final controller = TextEditingController(text: widget.name);
  bool busy = false;
  String? error, photoError;
  late Uint8List? photo = widget.initialPhoto;
  Future<void> choose() async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take photo'),
              onTap: () => Navigator.pop(ctx, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(ctx, 'gallery'),
            ),
            if (photo != null)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Colors.red),
                title: const Text('Remove photo'),
                onTap: () => Navigator.pop(ctx, 'remove'),
              ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'remove') {
      setState(() {
        photo = null;
        photoError = null;
      });
      return;
    }
    setState(() {
      busy = true;
      error = null;
      photoError = null;
    });
    try {
      final source = action == 'camera'
          ? ImageSource.camera
          : ImageSource.gallery;
      Uint8List? bytes;
      if (widget.pickPhoto != null) {
        bytes = await widget.pickPhoto!(source);
      } else {
        final image = await ImagePicker().pickImage(
          source: source,
          maxWidth: 1024,
          maxHeight: 1024,
          requestFullMetadata: false,
        );
        if (image != null) bytes = await squarePhoto(await image.readAsBytes());
      }
      if (mounted && bytes != null) setState(() => photo = bytes);
    } catch (_) {
      if (mounted) {
        setState(
          () => photoError = 'Unable to open this photo. Try another image.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy) return;
    final value = controller.text.trim();
    final changed = photo != widget.initialPhoto;
    if (value.isEmpty && !(changed && widget.name.isEmpty)) {
      setState(() => error = 'Enter a display name.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
      photoError = null;
    });
    try {
      if (value != widget.name.trim()) await widget.save(value);
      if (changed) await widget.savePhoto!(photo);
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
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          photoError =
              'Photo not saved. Reconnect and tap Save Changes to retry.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: paper,
    appBar: AppBar(
      backgroundColor: Colors.white,
      foregroundColor: ink,
      title: Text('Edit Profile', style: type(18, weight: FontWeight.bold)),
    ),
    bottomNavigationBar: SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      child: AuthButton('Save Changes', busy ? null : submit),
    ),
    body: SafeArea(
      child: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.all(22),
        children: [
          Center(
            child: Stack(
              children: [
                _Avatar(widget.name, photo),
                if (widget.savePhoto != null)
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: IconButton.filled(
                      tooltip: 'Edit profile picture',
                      onPressed: busy ? null : choose,
                      icon: const Icon(Icons.photo_camera_outlined, size: 18),
                      style: IconButton.styleFrom(
                        backgroundColor: purple,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (widget.savePhoto != null)
            TextButton(
              onPressed: busy ? null : choose,
              child: Text(
                photo == null
                    ? 'Add profile picture'
                    : 'Change profile picture',
              ),
            ),
          if (photoError != null)
            Text(
              photoError!,
              textAlign: TextAlign.center,
              style: type(13, color: Colors.red.shade800),
            ),
          const SizedBox(height: 28),
          Text('Name', style: type(14, weight: FontWeight.w600)),
          const SizedBox(height: 6),
          TextField(
            controller: controller,
            enabled: !busy,
            maxLength: 100,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.person_outline, color: purple),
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
          Text('Email', style: type(14, weight: FontWeight.w600)),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const Icon(Icons.mail_outline, color: muted, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(widget.email, style: type(14, color: muted)),
                ),
                const Tooltip(
                  message: 'Sign-in email is read-only',
                  child: Icon(Icons.lock_outline, size: 18, color: muted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 26),
        ],
      ),
    ),
  );
}
