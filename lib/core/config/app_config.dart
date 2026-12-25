/// Application configuration using secure Dart compile-time defines.
///
/// NEVER hardcode or commit Supabase service-role or secret keys here.
/// Run / build with:
///   flutter run --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_KEY
class AppConfig {
  AppConfig._();

  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://utiffhxirwueqjhnauax.supabase.co',
  );

  /// Placeholder by default; inject the real publishable/anon key via
  /// `--dart-define=SUPABASE_PUBLISHABLE_KEY=...`.
  static const String supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'PASTE_YOUR_PUBLISHABLE_KEY_HERE',
  );

  static const String appName = 'Expensey';

  /// Deep link used for Supabase password reset emails on Android.
  static const String passwordResetRedirectUrl = 'expensey://reset-callback';

  static bool get isSupabaseConfigured =>
      supabasePublishableKey.trim().isNotEmpty &&
      supabasePublishableKey != 'PASTE_YOUR_PUBLISHABLE_KEY_HERE';
}
