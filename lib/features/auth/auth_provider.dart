import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth_models.dart';

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => const AuthRepository(),
);

/// Static-mode AuthRepository (no Supabase required right now).
class AuthRepository {
  const AuthRepository();

  static const _staticAdmin = AdminUser(
    id: 'admin_static',
    authUserId: 'admin_auth_static',
    fullName: 'Subhash Admin',
    username: 'admin',
    email: 'admin@subhashjewellers.com',
    phone: '9815000032',
    isActive: true,
  );

  Future<AdminUser?> currentAdmin() async => _staticAdmin;

  Future<AdminUser> signIn({
    required String identifier,
    required String password,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final email = identifier.trim().toLowerCase();
    if ((email == 'admin@subhashjewellers.com' || email == 'admin') &&
        password.trim() == 'admin123') {
      return _staticAdmin;
    }
    throw Exception(
      'Invalid admin credentials. Use admin@subhashjewellers.com / admin123',
    );
  }

  Future<void> sendPasswordReset(String email) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
  }

  Future<void> signOut() async {}
}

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
    // Static mode: boot directly to authenticated Admin Dashboard (or Login on logout).
    return const AuthState(
      status: AuthStatus.authenticated,
      admin: AuthRepository._staticAdmin,
    );
  }

  Future<void> configureSupabase(String url, String anonKey) async {}

  Future<void> signIn(String email, String password) async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      final admin = await _repo.signIn(identifier: email, password: password);
      state = AuthState(status: AuthStatus.authenticated, admin: admin);
    } catch (e) {
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        loading: false,
        error: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  Future<String?> forgotPassword(String email) async {
    await _repo.sendPasswordReset(email);
    return null;
  }

  Future<void> signOut() async {
    await _repo.signOut();
    state = const AuthState(status: AuthStatus.unauthenticated);
  }
}
