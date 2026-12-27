/// Shared input checks, so every form gives the same, clear messages.
/// Each returns null when the value is fine, otherwise the message to show.
class Validators {
  Validators._();

  static const int minPasswordLength = 8;

  static final RegExp _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  static String? required(String? value, String label) =>
      (value ?? '').trim().isEmpty ? '$label is required' : null;

  static String? email(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return 'E-mail address is required';
    if (!_email.hasMatch(text)) return 'Enter a valid e-mail address';
    return null;
  }

  static String? password(String? value) {
    final text = value ?? '';
    if (text.isEmpty) return 'Password is required';
    if (text.length < minPasswordLength) {
      return 'Password must be at least $minPasswordLength characters';
    }
    return null;
  }

  static String? phone(String? value) {
    final digits = (value ?? '').replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return 'Phone number is required';
    if (digits.length < 10 || digits.length > 14) return 'Enter a valid phone number';
    return null;
  }
}
