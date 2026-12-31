import 'package:expensey/core/theme/app_theme.dart';
import 'package:expensey/providers/auth_provider.dart';
import 'package:expensey/providers/settings_provider.dart';
import 'package:expensey/screens/admin/admin_settings_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeAuthController extends AuthController {
  @override
  AppAuthState build() => const AppAuthState(status: AuthStatus.unauthenticated);
}

class _FakeThemeController extends ThemeModeController {
  @override
  ThemeMode build() => ThemeMode.light;

  @override
  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
  }
}

void main() {
  testWidgets('toggling Dark Mode in AdminSettingsScreen does not throw', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(_FakeAuthController.new),
          themeModeProvider.overrideWith(_FakeThemeController.new),
        ],
        child: Consumer(
          builder: (ctx, ref, _) {
            final mode = ref.watch(themeModeProvider);
            return MaterialApp(
              theme: AppTheme.light,
              darkTheme: AppTheme.dark,
              themeMode: mode,
              home: const AdminSettingsScreen(),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Toggle ON
    await tester.tap(find.byType(SwitchListTile));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    // Toggle OFF
    await tester.tap(find.byType(SwitchListTile));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(find.byType(AdminSettingsScreen), findsOneWidget);
  });
}
