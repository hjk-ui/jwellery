import '../../core/services/supabase_service.dart';
import 'auth_models.dart';

class AuthRepository {
  const AuthRepository();

  Future<AdminUser?> currentAdmin() async {
    if (!SupabaseService.isReady) return null;
    final session = SupabaseService.client.auth.currentSession;
    if (session == null) return null;
    final row = await SupabaseService.client
        .from('admin_users')
        .select()
        .eq('auth_user_id', session.user.id)
        .maybeSingle();
    if (row == null) return null;
    final admin = AdminUser.fromJson(row);
    return admin.isActive ? admin : null;
  }

  /// Accepts either email or admin username (looked up via `admin_users` if needed).
  Future<AdminUser> signIn({
    required String identifier,
    required String password,
  }) async {
    final input = identifier.trim();
    final email = input;

    final res = await SupabaseService.client.auth.signInWithPassword(
      email: email,
      password: password,
    );
    final user = res.user;
    if (user == null) {
      throw Exception('Authentication failed. Please check credentials.');
    }

    final row = await SupabaseService.client
        .from('admin_users')
        .select()
        .eq('auth_user_id', user.id)
        .maybeSingle();

    if (row == null) {
      await SupabaseService.client.auth.signOut();
      throw Exception(
        'Access denied: This account is not registered as an authorised Admin.',
      );
    }

    final admin = AdminUser.fromJson(row);
    if (!admin.isActive) {
      await SupabaseService.client.auth.signOut();
      throw Exception('This admin account is deactivated.');
    }
    return admin;
  }

  Future<void> sendPasswordReset(String email) async {
    await SupabaseService.client.auth.resetPasswordForEmail(email.trim());
  }

  Future<void> signOut() async {
    if (!SupabaseService.isReady) return;
    await SupabaseService.client.auth.signOut();
  }
}
