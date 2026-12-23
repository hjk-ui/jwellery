import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/supabase_service.dart';
import 'auth_models.dart';
import 'auth_repository.dart';

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => const AuthRepository(),
);

enum AuthStatus { initializing, needsSupabaseConfig, unauthenticated, authenticated }

class AuthState {
  final AuthStatus status;
  final AdminUser? admin;
  final bool loading;
  final String? error;

  const AuthState({
    required this.status,
    this.admin,
    this.loading = false,
    this.error,
  });

  AuthState copyWith({
    AuthStatus? status,
    AdminUser? admin,
    bool clearAdmin = false,
    bool? loading,
    String? error,
    bool clearError = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      admin: clearAdmin ? null : (admin ?? this.admin),
      loading: loading ?? this.loading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

final adminAuthProvider =
    NotifierProvider<AdminAuthNotifier, AuthState>(AdminAuthNotifier.new);

class AdminAuthNotifier extends Notifier<AuthState> {
  late final AuthRepository _repo;

  @override
  AuthState build() {
    _repo = ref.read(authRepositoryProvider);
    _bootstrap();
    return const AuthState(status: AuthStatus.initializing);
  }

  Future<void> _bootstrap() async {
    try {
      final ready = await SupabaseService.initializeFromSaved();
      if (!ready) {
        state = const AuthState(status: AuthStatus.needsSupabaseConfig);
        return;
      }
      final admin = await _repo.currentAdmin();
      if (admin != null) {
        state = AuthState(status: AuthStatus.authenticated, admin: admin);
      } else {
        state = const AuthState(status: AuthStatus.unauthenticated);
      }
    } catch (e) {
      state = AuthState(
        status: AuthStatus.needsSupabaseConfig,
        error: SupabaseService.readableError(e),
      );
    }
  }

  Future<void> configureSupabase(String url, String anonKey) async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      await SupabaseService.configureAndInit(url, anonKey);
      final admin = await _repo.currentAdmin();
      state = AuthState(
        status: admin != null
            ? AuthStatus.authenticated
            : AuthStatus.unauthenticated,
        admin: admin,
      );
    } catch (e) {
      state = state.copyWith(
        loading: false,
        error: SupabaseService.readableError(e),
      );
    }
  }

  Future<void> signIn(String email, String password) async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      final admin = await _repo.signIn(identifier: email, password: password);
      state = AuthState(status: AuthStatus.authenticated, admin: admin);
    } catch (e) {
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        loading: false,
        error: SupabaseService.readableError(e),
      );
    }
  }

  Future<String?> forgotPassword(String email) async {
    try {
      await _repo.sendPasswordReset(email);
      return null;
    } catch (e) {
      return SupabaseService.readableError(e);
    }
  }

  Future<void> signOut() async {
    await _repo.signOut();
    state = const AuthState(status: AuthStatus.unauthenticated);
  }
}
