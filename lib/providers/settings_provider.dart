import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants/currency_config.dart';
import '../models/company_settings.dart';
import '../services/settings_service.dart';
import 'auth_provider.dart';

final settingsServiceProvider = Provider<SettingsService>((ref) => SettingsService());

/// Light / Dark theme preference stored locally on device.
class ThemeModeController extends Notifier<ThemeMode> {
  static const _key = 'expensey_theme_mode';

  @override
  ThemeMode build() {
    Future.microtask(_load);
    return ThemeMode.light;
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_key);
    if (saved == 'dark') {
      state = ThemeMode.dark;
    } else if (saved == 'system') {
      state = ThemeMode.system;
    } else {
      state = ThemeMode.light;
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, mode.name);
  }
}

final themeModeProvider =
    NotifierProvider<ThemeModeController, ThemeMode>(ThemeModeController.new);

/// Selected currency preference (INR, USD, SAR, AED, QAR, KWD, BHD, OMR).
/// Saved locally and optionally synced to user's profile.
class CurrencyController extends Notifier<AppCurrency> {
  static const _key = 'expensey_currency_code';

  @override
  AppCurrency build() {
    final profileCurrency = ref.watch(
      authControllerProvider.select((s) => s.profile?.preferredCurrency),
    );
    Future.microtask(() => _load(profileCurrency));
    return CurrencyConfig.byCode(profileCurrency ?? 'INR');
  }

  Future<void> _load(String? profileCode) async {
    final prefs = await SharedPreferences.getInstance();
    final local = prefs.getString(_key);
    final chosen = local ?? profileCode ?? 'INR';
    state = CurrencyConfig.byCode(chosen);
  }

  Future<void> setCurrency(AppCurrency currency, {bool persistToProfile = true}) async {
    state = currency;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, currency.code);

    if (persistToProfile) {
      final profile = ref.read(authControllerProvider).profile;
      if (profile != null) {
        try {
          await ref.read(settingsServiceProvider).updateUserProfile(
                userId: profile.id,
                fullName: profile.fullName,
                phone: profile.phone,
                preferredCurrency: currency.code,
              );
        } catch (_) {
          // Local preference still applied immediately.
        }
      }
    }
  }
}

final currencyProvider =
    NotifierProvider<CurrencyController, AppCurrency>(CurrencyController.new);

final companySettingsProvider = FutureProvider<CompanySettings>((ref) async {
  final auth = ref.watch(authControllerProvider);
  if (auth.status != AuthStatus.authenticated) {
    return CompanySettings.defaults();
  }
  return ref.read(settingsServiceProvider).fetchCompanySettings();
});
