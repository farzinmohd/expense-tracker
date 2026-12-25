import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/config/app_config.dart';
import 'core/theme/app_theme.dart';
import 'providers/auth_provider.dart';
import 'providers/settings_provider.dart';
import 'screens/admin/admin_shell.dart';
import 'screens/auth/config_missing_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/reset_password_screen.dart';
import 'screens/user/user_shell.dart';

class ExpenseyApp extends ConsumerStatefulWidget {
  const ExpenseyApp({super.key});

  @override
  ConsumerState<ExpenseyApp> createState() => _ExpenseyAppState();
}

class _ExpenseyAppState extends ConsumerState<ExpenseyApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);

    // Unwind any pushed routes before switching root shells (prevents
    // `_dependents.isEmpty` assertions when signing out from nested screens).
    ref.listen<AppAuthState>(authControllerProvider, (prev, next) {
      if (prev?.status != next.status) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _navigatorKey.currentState?.popUntil((route) => route.isFirst);
        });
      }
    });

    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      home: AppConfig.isSupabaseConfigured
          ? const _AuthGate()
          : const ConfigMissingScreen(),
    );
  }
}

class _AuthGate extends ConsumerWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);

    switch (auth.status) {
      case AuthStatus.loading:
        return const Scaffold(
          key: ValueKey('auth_loading'),
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 14),
                Text('Loading Expensey...'),
              ],
            ),
          ),
        );
      case AuthStatus.passwordRecovery:
        return const ResetPasswordScreen(key: ValueKey('auth_recovery'));
      case AuthStatus.inactive:
        return LoginScreen(
          key: const ValueKey('auth_inactive'),
          initialMessage: auth.errorMessage,
        );
      case AuthStatus.unauthenticated:
        return LoginScreen(
          key: const ValueKey('auth_login'),
          initialMessage: auth.errorMessage,
        );
      case AuthStatus.authenticated:
        // Role comes strictly from verified Supabase profiles table.
        if (auth.profile?.isAdmin == true) {
          return const AdminShell(key: ValueKey('shell_admin'));
        }
        return const UserShell(key: ValueKey('shell_user'));
    }
  }
}
