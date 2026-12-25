import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/app_config.dart';
import '../models/user_profile.dart';
import '../services/auth_service.dart';
import '../services/supabase_service.dart';

final authServiceProvider = Provider<AuthService>((ref) => AuthService());

enum AuthStatus { loading, unauthenticated, authenticated, passwordRecovery, inactive }

class AppAuthState {
  final AuthStatus status;
  final UserProfile? profile;
  final String? errorMessage;

  const AppAuthState({
    required this.status,
    this.profile,
    this.errorMessage,
  });

  bool get isAdmin => profile?.isAdmin ?? false;
}

class AuthController extends Notifier<AppAuthState> {
  StreamSubscription<AuthState>? _sub;
  bool _isSigningIn = false;

  @override
  AppAuthState build() {
    if (!AppConfig.isSupabaseConfigured) {
      return const AppAuthState(status: AuthStatus.unauthenticated);
    }

    final authService = ref.read(authServiceProvider);
    _sub?.cancel();
    _sub = authService.authStateChanges.listen((event) async {
      if (event.event == AuthChangeEvent.passwordRecovery) {
        state = AppAuthState(
          status: AuthStatus.passwordRecovery,
          profile: state.profile,
        );
        return;
      }
      if (_isSigningIn) return;
      if (event.event == AuthChangeEvent.signedOut) {
        state = const AppAuthState(status: AuthStatus.unauthenticated);
        return;
      }
      if (event.event == AuthChangeEvent.signedIn ||
          event.event == AuthChangeEvent.tokenRefreshed) {
        if (state.status == AuthStatus.passwordRecovery) return;
        await _loadSessionProfile();
      }
    });

    ref.onDispose(() {
      _sub?.cancel();
    });

    Future.microtask(_loadSessionProfile);
    return const AppAuthState(status: AuthStatus.loading);
  }

  Future<void> _loadSessionProfile() async {
    final authService = ref.read(authServiceProvider);
    final user = authService.currentUser;
    if (user == null) {
      state = const AppAuthState(status: AuthStatus.unauthenticated);
      return;
    }

    try {
      final profile = await authService.fetchProfile(user.id);
      if (profile == null || !profile.isActive || profile.isDeleted) {
        await authService.signOut();
        state = const AppAuthState(
          status: AuthStatus.inactive,
          errorMessage: 'Your account is deactivated or missing a profile. Please contact your administrator.',
        );
        return;
      }
      state = AppAuthState(status: AuthStatus.authenticated, profile: profile);
    } catch (e) {
      state = AppAuthState(
        status: AuthStatus.unauthenticated,
        errorMessage: SupabaseService.friendlyError(e),
      );
    }
  }

  /// Keeps LoginScreen mounted while signing in so errors display directly
  /// on the form instead of being swallowed by a global loading rebuild.
  Future<void> signIn(String email, String password) async {
    final authService = ref.read(authServiceProvider);
    _isSigningIn = true;
    try {
      final profile = await authService.signIn(email: email, password: password);
      state = AppAuthState(status: AuthStatus.authenticated, profile: profile);
    } catch (e) {
      final friendly = SupabaseService.friendlyError(e);
      state = AppAuthState(
        status: AuthStatus.unauthenticated,
        errorMessage: friendly,
      );
      rethrow;
    } finally {
      _isSigningIn = false;
    }
  }

  Future<void> refreshProfile() async {
    await _loadSessionProfile();
  }

  Future<void> completePasswordRecovery() async {
    await _loadSessionProfile();
  }

  Future<void> signOut() async {
    final authService = ref.read(authServiceProvider);
    await authService.signOut();
    state = const AppAuthState(status: AuthStatus.unauthenticated);
  }
}

final authControllerProvider =
    NotifierProvider<AuthController, AppAuthState>(AuthController.new);
