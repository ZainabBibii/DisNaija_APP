import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../utils/user_message.dart';

/// One look for every message the app shows: errors, successes and notes.
///
///     AppFeedback.error(context, e);            // any error or text
///     AppFeedback.success(context, "Saved");
///     AppFeedback.info(context, "You are offline …");
class AppFeedback {
  AppFeedback._();

  static void error(BuildContext context, Object error, {String? fallback}) {
    final message = error is String
        ? error
        : userMessage(error, fallback: fallback ?? 'Something went wrong. Please try again.');
    _show(context, message, Icons.error_outline, const Color(0xFFD32F2F));
  }

  static void success(BuildContext context, String message) =>
      _show(context, message, Icons.check_circle_outline, const Color(0xFF2E7D32));

  static void info(BuildContext context, String message) =>
      _show(context, message, Icons.info_outline, const Color(0xFF37474F));

  /// Same as [error] / [success] / [info] for code that saved the messenger
  /// before an `await` (the screen's context may be gone by then).
  static void errorOn(ScaffoldMessengerState messenger, Object error, {String? fallback}) {
    final message = error is String
        ? error
        : userMessage(error, fallback: fallback ?? 'Something went wrong. Please try again.');
    _showOn(messenger, message, Icons.error_outline, const Color(0xFFD32F2F));
  }

  static void successOn(ScaffoldMessengerState messenger, String message) =>
      _showOn(messenger, message, Icons.check_circle_outline, const Color(0xFF2E7D32));

  static void infoOn(ScaffoldMessengerState messenger, String message) =>
      _showOn(messenger, message, Icons.info_outline, const Color(0xFF37474F));

  static void _show(BuildContext context, String message, IconData icon, Color color) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    _showOn(messenger, message, icon, color);
  }

  static void _showOn(ScaffoldMessengerState messenger, String message, IconData icon, Color color) {
    final text = message.replaceFirst(RegExp(r'^(Exception|Error):\s*'), '').trim();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: color,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          duration: Duration(seconds: text.length > 80 ? 5 : 3),
          content: Row(
            children: [
              Icon(icon, color: Colors.white, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.3)),
              ),
            ],
          ),
        ),
      );
  }
}

/// Full-screen (or section) message with an icon, a title, a short
/// explanation and an optional button. Used for errors and empty lists.
class AppStateView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Color? color;
  final bool compact;

  const AppStateView({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
    this.color,
    this.compact = false,
  });

  /// Something failed to load. [error] may be an exception or a message.
  factory AppStateView.error({
    Key? key,
    Object? error,
    String title = 'Something went wrong',
    VoidCallback? onRetry,
    bool compact = false,
  }) {
    final message = error == null
        ? 'Please try again.'
        : error is String
            ? error
            : userMessage(error);
    return AppStateView(
      key: key,
      icon: Icons.cloud_off_outlined,
      title: title,
      message: message,
      actionLabel: onRetry == null ? null : 'Try again',
      onAction: onRetry,
      color: const Color(0xFFD32F2F),
      compact: compact,
    );
  }

  /// Nothing to show yet.
  factory AppStateView.empty({
    Key? key,
    IconData icon = Icons.inbox_outlined,
    required String title,
    String? message,
    String? actionLabel,
    VoidCallback? onAction,
    bool compact = false,
  }) =>
      AppStateView(
        key: key,
        icon: icon,
        title: title,
        message: message,
        actionLabel: actionLabel,
        onAction: onAction,
        compact: compact,
      );

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tint = color ?? AppColors.primary;
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 28, vertical: compact ? 20 : 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: EdgeInsets.all(compact ? 14 : 20),
              decoration: BoxDecoration(color: tint.withValues(alpha: 0.1), shape: BoxShape.circle),
              child: Icon(icon, size: compact ? 30 : 44, color: tint),
            ),
            SizedBox(height: compact ? 12 : 20),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: compact ? 16 : 19, fontWeight: FontWeight.w700, color: colors.onSurface),
            ),
            if (message != null && message!.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, height: 1.4, color: colors.onSurface.withValues(alpha: 0.65)),
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              SizedBox(height: compact ? 14 : 22),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: onAction,
                icon: Icon(actionLabel == 'Try again' ? Icons.refresh : Icons.arrow_forward, size: 18),
                label: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
