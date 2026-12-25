import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/services/supabase_service.dart';
import 'auth_models.dart';

class StaffLoginDirectory {
  StaffLoginDirectory._();
  static const String _prefsKey = 'staff_login_directory_v1';

  static Future<void> saveFromEmployees(List<Map<String, dynamic>> rows) async {
    try {
      final map = <String, String>{};
      for (final r in rows) {
        final name = (r['full_name'] as String? ?? '').trim().toLowerCase();
        if (name.isEmpty) continue;
        final digits = (r['phone'] as String? ?? '').replaceAll(
          RegExp(r'\D'),
          '',
        );
        final fu = (r['future_username'] as String? ?? '').trim();
        final email = digits.length == 10
            ? AuthRepository.staffEmailFromPhone(digits)
            : (fu.contains('@') ? fu : '');
        if (email.isNotEmpty) {
          map[name] = email;
        }
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, jsonEncode(map));
    } catch (_) {}
  }

  static Future<void> put(String fullName, String email) async {
    final key = fullName.trim().toLowerCase();
    if (key.isEmpty || !email.contains('@')) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      final map = raw != null && raw.isNotEmpty
          ? Map<String, String>.from(jsonDecode(raw) as Map)
          : <String, String>{};
      map[key] = email.trim();
      await prefs.setString(_prefsKey, jsonEncode(map));
    } catch (_) {}
  }

  static Future<String?> lookup(String fullName) async {
    final key = fullName.trim().toLowerCase();
    if (key.isEmpty) return null;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) return null;
      final map = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      final val = map[key] as String?;
      return (val != null && val.contains('@')) ? val : null;
    } catch (_) {
      return null;
    }
  }
}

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
    var empRow = await c
        .from('employees')
        .select('*, roles(name, description)')
        .eq('auth_user_id', authUserId)
        .maybeSingle();

    // Fallback: match by current auth user's email (future_username or staff_<phone>@...)
    if (empRow == null) {
      final authEmail = (c.auth.currentUser?.email ?? '').trim();
      if (authEmail.isNotEmpty) {
        empRow = await c
            .from('employees')
            .select('*, roles(name, description)')
            .eq('future_username', authEmail)
            .maybeSingle();
        if (empRow == null && authEmail.startsWith('staff_')) {
          final phonePart = authEmail
              .substring(6)
              .split('@')
              .first
              .replaceAll(RegExp(r'\D'), '');
          if (phonePart.length == 10) {
            empRow = await c
                .from('employees')
                .select('*, roles(name, description)')
                .eq('phone', phonePart)
                .maybeSingle();
          }
        }
        if (empRow != null) {
          try {
            await c
                .from('employees')
                .update({'auth_user_id': authUserId})
                .eq('id', empRow['id']);
          } catch (_) {}
        }
      }
    }

    if (empRow != null) {
      final staff = AdminUser.fromEmployeeJson(empRow);
      if (!staff.isActive) {
        debugPrint('Auth _resolveMember: employee ${staff.fullName} is inactive');
      }
      return staff.isActive ? staff : null;
    }

    debugPrint('Auth _resolveMember: no matching admin_users or employees row for $authUserId');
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
      String? resolvedEmail;

      // 1. Try optional SECURITY DEFINER RPC if present in Supabase
      try {
        final rpcRes = await c.rpc(
          'resolve_staff_login_email',
          params: {'p_name': input},
        );
        if (rpcRes is String && rpcRes.contains('@')) {
          resolvedEmail = rpcRes.trim();
        }
      } catch (_) {}

      // 2. Try direct query on employees / admin_users (if RLS permits)
      if (resolvedEmail == null) {
        try {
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
              resolvedEmail = staffEmailFromPhone(digits);
            } else if (savedAuthEmail.contains('@')) {
              resolvedEmail = savedAuthEmail;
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
              resolvedEmail = (adminRows.first['email'] as String).trim();
            }
          }
        } catch (e) {
          if (e.toString().contains('Multiple users found')) rethrow;
        }
      }

      // 3. Fallback to local directory cached from Staff › Users
      resolvedEmail ??= await StaffLoginDirectory.lookup(input);

      if (resolvedEmail == null || !resolvedEmail.contains('@')) {
        throw Exception(
          'User not found for Name login. Use Phone Number or ask Admin to open Staff › User once.',
        );
      }
      email = resolvedEmail;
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
