import '../../core/data/admin_static_store.dart';
import 'role_model.dart';

class RolesRepository {
  const RolesRepository();

  Future<List<RoleModel>> fetchRoles() async {
    return AdminStaticStore.instance.roles
        .map((r) => RoleModel.fromJson(r))
        .toList();
  }

  Future<List<PermissionModel>> fetchPermissions() async {
    return AdminStaticStore.instance.permissions
        .map((r) => PermissionModel.fromJson(r))
        .toList();
  }

  Future<Set<String>> fetchRolePermissionIds(String roleId) async {
    return Set<String>.from(
      AdminStaticStore.instance.rolePermissions[roleId] ?? <String>{},
    );
  }

  Future<void> saveRole({String? id, required RoleModel role}) async {
    final store = AdminStaticStore.instance;
    if (id == null) {
      store.roles.add({'id': store.nextId(), ...role.toPayload()});
    } else {
      final row = store.findById(store.roles, id);
      if (row != null) row.addAll(role.toPayload());
    }
  }

  Future<void> toggleActive(String id, bool isActive) async {
    final row = AdminStaticStore.instance
        .findById(AdminStaticStore.instance.roles, id);
    if (row != null) row['is_active'] = isActive;
  }

  Future<void> reorderRoles(int oldIndex, int newIndex) async {
    final list = AdminStaticStore.instance.roles;
    if (oldIndex < 0 || oldIndex >= list.length) return;
    if (newIndex < 0 || newIndex >= list.length) return;
    final moved = list.removeAt(oldIndex);
    list.insert(newIndex, moved);
  }

  Future<void> toggleRolePermission({
    required String roleId,
    required String permissionId,
    required bool enabled,
  }) async {
    final set = AdminStaticStore.instance.rolePermissions
        .putIfAbsent(roleId, () => <String>{});
    if (enabled) {
      set.add(permissionId);
    } else {
      set.remove(permissionId);
    }
  }
}
