import 'package:material_ui/material_ui.dart';

const ink = Color(0xff211c50);
const muted = Color(0xff64748b);
const purple = Color(0xff6c5cff);
const paper = Color(0xfff6f5ff);
const line = Color(0xffe2e8f0);
const tint = Color(0xffede9ff);
const gradient = LinearGradient(
  colors: [purple, Color(0xff5040e8)],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

TextStyle type(
  double size, {
  Color color = ink,
  FontWeight weight = FontWeight.w500,
}) => TextStyle(
  fontFamily: 'Poppins',
  fontSize: size,
  fontWeight: weight,
  color: color,
);

class LoginHeader extends StatelessWidget {
  const LoginHeader({super.key});
  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(
        child: ClipPath(
          clipper: _Slope(),
          child: const DecoratedBox(
            decoration: BoxDecoration(gradient: gradient),
          ),
        ),
      ),
      Center(
        child: Column(
          children: [
            const SizedBox(height: 88),
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(
                Icons.event_note_outlined,
                color: Colors.white,
                size: 32,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Welcome Back 👋',
              style: type(24, color: Colors.white, weight: FontWeight.bold),
            ),
            Text(
              'Sign in to continue planning',
              style: type(13, color: Colors.white),
            ),
            const SizedBox(height: 72),
          ],
        ),
      ),
    ],
  );
}

class _Slope extends CustomClipper<Path> {
  @override
  Path getClip(Size size) => Path()
    ..lineTo(size.width, 0)
    ..lineTo(size.width, size.height - 68)
    ..lineTo(0, size.height)
    ..close();
  @override
  bool shouldReclip(_Slope oldClipper) => false;
}

class AuthField extends StatefulWidget {
  const AuthField(
    this.label,
    this.hint,
    this.icon,
    this.controller, {
    super.key,
    this.secret = false,
    this.isEmail = false,
    this.onSubmit,
  });
  final String label, hint;
  final IconData icon;
  final TextEditingController controller;
  final bool secret, isEmail;
  final VoidCallback? onSubmit;
  @override
  State<AuthField> createState() => _AuthFieldState();
}

class _AuthFieldState extends State<AuthField> {
  bool hidden = true;
  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: line, width: 1.4),
    );
    const iconColor = Color(0xff94a3bb);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.label,
          style: type(11, color: muted, weight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: widget.controller,
          style: type(14),
          obscureText: widget.secret && hidden,
          autocorrect: !widget.secret && !widget.isEmail,
          enableSuggestions: !widget.secret,
          keyboardType: widget.isEmail ? TextInputType.emailAddress : null,
          textInputAction: widget.onSubmit == null
              ? TextInputAction.next
              : TextInputAction.done,
          onSubmitted: widget.onSubmit == null
              ? null
              : (_) => widget.onSubmit!(),
          decoration: InputDecoration(
            hintText: widget.hint,
            hintStyle: type(14, color: iconColor),
            filled: true,
            fillColor: paper,
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
            prefixIcon: Icon(widget.icon, size: 19, color: iconColor),
            enabledBorder: border,
            focusedBorder: border.copyWith(
              borderSide: const BorderSide(color: purple, width: 1.5),
            ),
            suffixIcon: widget.secret
                ? IconButton(
                    tooltip: hidden ? 'Show password' : 'Hide password',
                    icon: Icon(
                      hidden
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      color: iconColor,
                      size: 19,
                    ),
                    onPressed: () => setState(() => hidden = !hidden),
                  )
                : null,
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}

class AuthButton extends StatelessWidget {
  const AuthButton(this.label, this.action, {super.key});
  final String label;
  final VoidCallback? action;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: gradient,
      borderRadius: BorderRadius.circular(26),
      boxShadow: const [
        BoxShadow(
          color: Color(0x336c5cff),
          offset: Offset(0, 6),
          blurRadius: 12,
        ),
      ],
    ),
    child: TextButton(
      onPressed: action,
      style: TextButton.styleFrom(minimumSize: const Size.fromHeight(53)),
      child: action == null
          ? const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(
                color: Colors.white,
                strokeWidth: 2,
              ),
            )
          : Text(
              label,
              style: type(16, color: Colors.white, weight: FontWeight.bold),
            ),
    ),
  );
}
