import 'package:shared_preferences/shared_preferences.dart';

import '../../core/services/supabase_service.dart';
import 'role_model.dart';

class RolesRepository {
  static const String _orderPrefKey = 'sj_roles_order';

  const RolesRepository();

  Future<List<RoleModel>> fetchRoles() async {
    final rows = await SupabaseService.client
        .from('roles')
        .select()
        .order('name');
    final list = (rows as List)
        .map((r) => RoleModel.fromJson(r as Map<String, dynamic>))
        .toList();

    final prefs = await SharedPreferences.getInstance();
    final savedOrder = prefs.getStringList(_orderPrefKey) ?? const [];
    if (savedOrder.isNotEmpty) {
      final indexById = {
        for (var i = 0; i < savedOrder.length; i++) savedOrder[i]: i,
      };
      list.sort((a, b) {
        final ai = indexById[a.id] ?? 999999;
        final bi = indexById[b.id] ?? 999999;
        if (ai != bi) return ai.compareTo(bi);
        return a.name.compareTo(b.name);
      });
    }
    return list;
  }

  Future<void> reorderRoles(int oldIndex, int newIndex) async {
    final roles = await fetchRoles();
    if (oldIndex < 0 || oldIndex >= roles.length) return;
    if (newIndex > oldIndex) newIndex -= 1;
    final clampedNew = newIndex.clamp(0, roles.length - 1);
    final moved = roles.removeAt(oldIndex);
    roles.insert(clampedNew, moved);
    await saveRoleOrder(roles.map((r) => r.id).toList());
  }

  Future<void> saveRoleOrder(List<String> roleIds) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_orderPrefKey, roleIds);
  }

  Future<List<PermissionModel>> fetchPermissions() async {
    final rows = await SupabaseService.client
        .from('permissions')
        .select()
        .order('module');
    return (rows as List)
        .map((r) => PermissionModel.fromJson(r as Map<String, dynamic>))
        .toList();
  }

  Future<Set<String>> fetchRolePermissionIds(String roleId) async {
    final rows = await SupabaseService.client
        .from('role_permissions')
        .select('permission_id')
        .eq('role_id', roleId)
        .eq('can_read', true);
    return (rows as List).map((r) => r['permission_id'] as String).toSet();
  }

  Future<void> saveRole({String? id, required RoleModel role}) async {
    if (id == null) {
      await SupabaseService.client.from('roles').insert(role.toPayload());
    } else {
      await SupabaseService.client
          .from('roles')
          .update(role.toPayload())
          .eq('id', id);
    }
  }

  Future<void> toggleActive(String id, bool isActive) async {
    await SupabaseService.client
        .from('roles')
        .update({'is_active': isActive}).eq('id', id);
  }

  Future<void> deleteRole(String id) async {
    await SupabaseService.client.from('roles').delete().eq('id', id);
  }

  Future<void> deleteAllRoles() async {
    await SupabaseService.client
        .from('roles')
        .delete()
        .neq('id', '00000000-0000-0000-0000-000000000000');
  }

  Future<void> toggleRolePermission({
    required String roleId,
    required String permissionId,
    required bool enabled,
  }) async {
    if (enabled) {
      await SupabaseService.client.from('role_permissions').upsert({
        'role_id': roleId,
        'permission_id': permissionId,
        'can_read': true,
        'can_create': true,
        'can_update': true,
        'can_delete': false,
      }, onConflict: 'role_id,permission_id');
    } else {
      await SupabaseService.client
          .from('role_permissions')
          .delete()
          .eq('role_id', roleId)
          .eq('permission_id', permissionId);
    }
  }
}
