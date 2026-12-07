class NirasAuthValidation {
  static final RegExp _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');
  static String? email(String value) {
    final normalized = value.trim();
    if (normalized.isEmpty) return 'Enter your email address.';
    if (!_emailPattern.hasMatch(normalized)) return 'Enter a valid email address.';
    return null;
  }
  static String? signInPassword(String value) => value.isEmpty ? 'Enter your password.' : null;
  static String? fullName(String value) => value.trim().length < 2 ? 'Enter your full name.' : null;
  static String? newPassword(String value) {
    if (value.isEmpty) return 'Enter a password.';
    if (value.length < 8) return 'Password must contain at least 8 characters.';
    return null;
  }
}
