import '../../../../app/app_theme.dart';

import 'package:material_ui/material_ui.dart';

const ink = AppColors.textPrimary;
const muted = AppColors.textSecondary;
const purple = AppColors.primary;
const paper = AppColors.background;
const line = Color(0xffe2e8f0);
const tint = Color(0xffede9ff);
const gradient = LinearGradient(
  colors: [purple, AppColors.primaryDark],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

TextStyle type(
  double size, {
  Color color = ink,
  FontWeight weight = FontWeight.w500,
}) => TextStyle(fontSize: size, fontWeight: weight, color: color);

class LoginHeader extends StatelessWidget {
  const LoginHeader({super.key});
  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 260),
    alignment: Alignment.center,
    width: double.infinity,
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        colors: [AppColors.gradientStart, AppColors.gradientEnd],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ),
      borderRadius: BorderRadius.vertical(bottom: Radius.circular(40)),
    ),
    child: const SafeArea(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.task_alt, size: 60, color: Colors.white),
          SizedBox(height: 12),
          Text(
            'SmartPlan',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          SizedBox(height: 4),
          Text(
            'Welcome Back 👋',
            style: TextStyle(fontSize: 14, color: Colors.white70),
          ),
          Text(
            'Sign in to continue',
            style: TextStyle(fontSize: 13, color: Colors.white54),
          ),
        ],
      ),
    ),
  );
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
            fillColor: Colors.white,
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
  Widget build(BuildContext context) => ElevatedButton(
    onPressed: action,
    child: action == null
        ? const SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Colors.white,
            ),
          )
        : Text(label),
  );
}
