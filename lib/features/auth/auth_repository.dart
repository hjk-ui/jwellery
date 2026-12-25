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

  /// Accepts Name, 10-digit Staff phone number, or Admin email + password.
  Future<AdminUser> signIn({
    required String identifier,
    required String password,
  }) async {
    final input = identifier.trim();
    final String email;
    if (input.contains('@')) {
      email = input;
    } else if (RegExp(r'^[\d\s+\-()]+$').hasMatch(input)) {
      final digits = input.replaceAll(RegExp(r'\D'), '');
      if (digits.length != 10) {
        throw Exception('Enter a valid 10-digit phone number or Admin email.');
      }
      email = staffEmailFromPhone(digits);
    } else {
      final c = SupabaseService.client;
      final empRows = List<Map<String, dynamic>>.from(
        await c
                .from('employees')
                .select('phone, future_username')
                .ilike('full_name', input)
                .limit(2)
            as List,
      );
      if (empRows.length > 1) {
        throw Exception(
          'Multiple users found with this name. Please use your Phone Number.',
        );
      }
      if (empRows.length == 1) {
        final digits = (empRows.first['phone'] as String? ?? '')
            .replaceAll(RegExp(r'\D'), '');
        final savedAuthEmail =
            (empRows.first['future_username'] as String? ?? '').trim();
        if (digits.length == 10) {
          email = staffEmailFromPhone(digits);
        } else if (savedAuthEmail.contains('@')) {
          email = savedAuthEmail;
        } else {
          throw Exception(
            'This user does not have a valid phone number or login account.',
          );
        }
      } else {
        final adminRows = List<Map<String, dynamic>>.from(
          await c
                  .from('admin_users')
                  .select('email')
                  .ilike('full_name', input)
                  .limit(2)
              as List,
        );
        if (adminRows.length == 1 &&
            (adminRows.first['email'] as String? ?? '').trim().isNotEmpty) {
          email = (adminRows.first['email'] as String).trim();
        } else {
          throw Exception(
            'User not found. Check your Name, Phone Number, or Email.',
          );
        }
      }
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
