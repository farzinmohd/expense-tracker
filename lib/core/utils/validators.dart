class AppValidators {
  AppValidators._();

  static final RegExp _gmailRegex = RegExp(
    r'^[a-zA-Z0-9._%+-]+@gmail\.com$',
    caseSensitive: false,
  );

  static String? validateGmail(String? value) {
    final trimmed = (value ?? '').trim().toLowerCase();
    if (trimmed.isEmpty) {
      return 'Enter your Gmail address';
    }
    if (!trimmed.endsWith('@gmail.com')) {
      return 'Only @gmail.com email addresses are allowed';
    }
    if (!_gmailRegex.hasMatch(trimmed)) {
      return 'Enter a valid @gmail.com address';
    }
    return null;
  }

  static bool isValidGmail(String value) => validateGmail(value) == null;
}
