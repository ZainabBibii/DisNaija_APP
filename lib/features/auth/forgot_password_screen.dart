import 'package:flutter/material.dart';

import '../../core/services/api_service.dart';
import '../../core/utils/user_message.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_feedback.dart';

/// Forgot password: (1) enter e-mail and receive a 6-digit code,
/// (2) enter the code and a new password.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, this.initialEmail = ""});

  final String initialEmail;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  static const _blue = Color(0xFF0BBAF9);

  late final TextEditingController _email =
      TextEditingController(text: widget.initialEmail.contains("@") ? widget.initialEmail : "");
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  bool _codeSent = false;
  bool _busy = false;
  bool _obscure = true;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    final email = _email.text.trim();
    final problem = Validators.email(email);
    if (problem != null) {
      AppFeedback.error(context, problem);
      return;
    }
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final message = await ApiService.requestPasswordReset(email);
      if (!mounted) return;
      setState(() => _codeSent = true);
      AppFeedback.successOn(messenger, message);
    } catch (e) {
      AppFeedback.errorOn(messenger, userMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    final code = _code.text.replaceAll(RegExp(r"\D"), "");
    if (code.length != 6) {
      AppFeedback.error(context, "Enter the 6-digit code from the e-mail.");
      return;
    }
    final problem = Validators.password(_password.text);
    if (problem != null) {
      AppFeedback.error(context, problem);
      return;
    }
    if (_password.text != _confirm.text) {
      AppFeedback.error(context, "The two passwords do not match.");
      return;
    }
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      final message = await ApiService.resetPassword(
          _email.text.trim(), code, _password.text);
      AppFeedback.successOn(messenger, message);
      navigator.pop(_email.text.trim());
    } catch (e) {
      AppFeedback.errorOn(messenger, userMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    Widget label(String text) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(text,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(fontWeight: FontWeight.w600)),
        );

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Text("Reset password",
                    style: theme.textTheme.headlineMedium
                        ?.copyWith(fontWeight: FontWeight.bold)),
              ),
              const SizedBox(height: 10),
              Center(
                child: Text(
                  _codeSent
                      ? "Enter the 6-digit code we e-mailed to ${_email.text.trim()} and choose a new password."
                      : "Enter the e-mail address of your account. We will send you a 6-digit code.",
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurface.withValues(alpha: 0.7)),
                ),
              ),
              const SizedBox(height: 40),
              label("Email"),
              TextField(
                controller: _email,
                enabled: !_codeSent,
                keyboardType: TextInputType.emailAddress,
                decoration:
                    const InputDecoration(hintText: "Enter your e-mail"),
              ),
              if (_codeSent) ...[
                const SizedBox(height: 25),
                label("6-digit code"),
                TextField(
                  controller: _code,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  decoration: const InputDecoration(
                      hintText: "Enter the code", counterText: ""),
                ),
                const SizedBox(height: 25),
                label("New password"),
                TextField(
                  controller: _password,
                  obscureText: _obscure,
                  decoration: InputDecoration(
                    hintText: "At least 8 characters",
                    suffixIcon: IconButton(
                      icon: Icon(
                          _obscure ? Icons.visibility_off : Icons.visibility,
                          color: colors.onSurface.withValues(alpha: 0.6)),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
                ),
                const SizedBox(height: 25),
                label("Confirm new password"),
                TextField(
                  controller: _confirm,
                  obscureText: _obscure,
                  decoration: const InputDecoration(
                      hintText: "Enter the new password again"),
                ),
              ],
              const SizedBox(height: 30),
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  onPressed: _busy ? null : (_codeSent ? _reset : _sendCode),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _blue,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30)),
                  ),
                  child: _busy
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: _blue),
                        )
                      : Text(
                          _codeSent ? "Change password" : "Send code",
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w600),
                        ),
                ),
              ),
              if (_codeSent) ...[
                const SizedBox(height: 12),
                Center(
                  child: TextButton(
                    onPressed: _busy
                        ? null
                        : () {
                            setState(() => _codeSent = false);
                            _code.clear();
                          },
                    child: const Text("Didn't get the code? Send a new one"),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
