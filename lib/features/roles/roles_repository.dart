import '../../core/services/supabase_service.dart';
import 'role_model.dart';

class RolesRepository {
  const RolesRepository();

  Future<List<RoleModel>> fetchRoles() async {
    final rows = await SupabaseService.client
        .from('roles')
        .select()
        .order('name');
    return (rows as List)
        .map((r) => RoleModel.fromJson(r as Map<String, dynamic>))
        .toList();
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
