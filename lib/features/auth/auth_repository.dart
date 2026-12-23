import '../../core/services/supabase_service.dart';
import 'auth_models.dart';

class AuthRepository {
  const AuthRepository();

  static String staffEmailFromPhone(String rawPhone) {
    final digits = rawPhone.replaceAll(RegExp(r'\D'), '');
    return 'staff_$digits@subhashjewellers.local';
  }

  Future<AdminUser?> _resolveMember(String authUserId) async {
    final c = SupabaseService.client;

    // 1. Check Admin first
    final adminRow = await c
        .from('admin_users')
        .select()
        .eq('auth_user_id', authUserId)
        .maybeSingle();
    if (adminRow != null) {
      final admin = AdminUser.fromJson(adminRow);
      return admin.isActive ? admin : null;
    }

    // 2. Check Staff (employees + assigned role permissions)
    final empRow = await c
        .from('employees')
        .select('*, roles(name, description)')
        .eq('auth_user_id', authUserId)
        .maybeSingle();
    if (empRow != null) {
      final staff = AdminUser.fromEmployeeJson(empRow);
      return staff.isActive ? staff : null;
    }

    return null;
  }

  Future<AdminUser?> currentAdmin() async {
    if (!SupabaseService.isReady) return null;
    final session = SupabaseService.client.auth.currentSession;
    if (session == null) return null;
    return _resolveMember(session.user.id);
  }

  /// Accepts either Admin email OR 10-digit Staff phone number + password.
  Future<AdminUser> signIn({
    required String identifier,
    required String password,
  }) async {
    final input = identifier.trim();
    final String email;
    if (input.contains('@')) {
      email = input;
    } else {
      final digits = input.replaceAll(RegExp(r'\D'), '');
      if (digits.length != 10) {
        throw Exception('Enter a valid 10-digit phone number or Admin email.');
      }
      email = staffEmailFromPhone(digits);
    }

    final res = await SupabaseService.client.auth.signInWithPassword(
      email: email,
      password: password,
    );
    final user = res.user;
    if (user == null) {
      throw Exception('Authentication failed. Please check credentials.');
    }

    final member = await _resolveMember(user.id);
    if (member == null) {
      await SupabaseService.client.auth.signOut();
      throw Exception(
        'Access denied: Account is inactive or not registered.',
      );
    }
    return member;
  }

  Future<void> sendPasswordReset(String email) async {
    await SupabaseService.client.auth.resetPasswordForEmail(email.trim());
  }

  Future<void> signOut() async {
    if (!SupabaseService.isReady) return;
    await SupabaseService.client.auth.signOut();
  }
}
