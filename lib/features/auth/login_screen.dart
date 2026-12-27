import 'forgot_password_screen.dart';
import 'package:flutter/material.dart';
import '../../core/services/api_service.dart';
import '../../core/widgets/partner_logos_strip.dart';
import 'signup_screen.dart';
import '../../core/widgets/app_feedback.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  bool isLoading = false;
  bool obscurePassword = true;

  Future<void> login() async {
    final email = emailController.text.trim();
    final password = passwordController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      AppFeedback.error(context, "Please enter your e-mail or username and password");
      return;
    }

    setState(() => isLoading = true);

    try {
      final user = await ApiService.login(email, password);

      if (!mounted) return;

      int role = int.parse(user["role"].toString());

      if (role == 3) {
        // ✅ AGENT
        Navigator.pushNamedAndRemoveUntil(
          context,
          "/agentHome",
          (route) => false,
        );
      } else {
        // ✅ REGULAR USER
        Navigator.pushNamedAndRemoveUntil(
          context,
          "/home",
          (route) => false,
        );
      }
    } catch (e) {
      if (!mounted) return;

      AppFeedback.error(context, e);
    }

    if (mounted) {
      setState(() => isLoading = false);
    }
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 60),

              /// TITLE
              Center(
                child: Text(
                  "Log in",
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),

              const SizedBox(height: 10),

              Center(
                child: Text(
                  "Welcome back! Please sign in to continue.",
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurface.withValues(alpha: 0.7),
                  ),
                ),
              ),

              const SizedBox(height: 50),

              /// EMAIL
              Text(
                "Email or Username",
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),

              const SizedBox(height: 8),

              TextField(
                controller: emailController,
                style: TextStyle(color: colors.onSurface),
                decoration: const InputDecoration(
                  hintText: "Enter email or username",
                ),
              ),

              const SizedBox(height: 25),

              /// PASSWORD
              Text(
                "Password",
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),

              const SizedBox(height: 8),

              TextField(
                controller: passwordController,
                obscureText: obscurePassword,
                style: TextStyle(color: colors.onSurface),
                decoration: InputDecoration(
                  hintText: "Enter password",
                  suffixIcon: IconButton(
                    icon: Icon(
                      obscurePassword ? Icons.visibility_off : Icons.visibility,
                      color: colors.onSurface.withValues(alpha: 0.6),
                    ),
                    onPressed: () {
                      setState(() {
                        obscurePassword = !obscurePassword;
                      });
                    },
                  ),
                ),
              ),

              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () async {
                    final email = await Navigator.push<String>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ForgotPasswordScreen(
                          initialEmail: emailController.text.trim(),
                        ),
                      ),
                    );
                    if (email != null && mounted) {
                      emailController.text = email;
                      passwordController.clear();
                    }
                  },
                  child: const Text("Forgot password?"),
                ),
              ),

              const SizedBox(height: 14),

              /// LOGIN BUTTON
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  onPressed: isLoading ? null : login,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0BBAF9),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                  child: isLoading
                      ? SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: const Color(0xFF0BBAF9),
                          ),
                        )
                      : const Text(
                          "Login",
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),

              const SizedBox(height: 20),

              /// CREATE ACCOUNT
              SizedBox(
                width: double.infinity,
                height: 55,
                child: OutlinedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const SignupScreen(),
                      ),
                    );
                  },
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: const Color(0xFF0BBAF9)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                  child: Text(
                    "Create Account",
                    style: TextStyle(
                      color: const Color(0xFF0BBAF9),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 40),

              /// FOOTER
              Divider(color: colors.outline.withValues(alpha: 0.3)),

              const SizedBox(height: 20),

              const Center(
                child: PartnerLogosStrip(
                  placement: "app_login",
                  fallbackAssets: [
                    "assets/images/logo1.png",
                    "assets/images/logo2.png",
                    "assets/images/logo3.png",
                  ],
                ),
              ),

              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }
}
