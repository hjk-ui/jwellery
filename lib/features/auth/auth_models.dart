import 'dart:convert';

class RolePermissions {
  final bool isFullAdmin;
  final Map<String, Map<String, bool>> matrix;
  final bool reportsView;
  final bool salesTodayOnly;
  final bool salesAll;
  final bool incentiveSelfOnly;
  final bool incentiveAll;
  final bool notificationView;
  final String rawSignature;

  const RolePermissions({
    this.isFullAdmin = false,
    this.matrix = const {},
    this.reportsView = false,
    this.salesTodayOnly = false,
    this.salesAll = false,
    this.incentiveSelfOnly = false,
    this.incentiveAll = false,
    this.notificationView = false,
    this.rawSignature = '',
  });

  factory RolePermissions.full() => const RolePermissions(
        isFullAdmin: true,
        reportsView: true,
        salesAll: true,
        incentiveAll: true,
        notificationView: true,
        rawSignature: '__FULL_ADMIN__',
      );

  factory RolePermissions.fromRoleDescription(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return const RolePermissions();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return const RolePermissions();
      }
      final parsedMatrix = <String, Map<String, bool>>{};
      final rawMatrix = decoded['matrix'];
      if (rawMatrix is Map<String, dynamic>) {
        for (final entry in rawMatrix.entries) {
          if (entry.value is Map<String, dynamic>) {
            parsedMatrix[entry.key] = {
              for (final col in (entry.value as Map<String, dynamic>).entries)
                col.key: col.value == true,
            };
          }
        }
      }
      return RolePermissions(
        isFullAdmin: false,
        matrix: parsedMatrix,
        reportsView: decoded['reports_view'] == true,
        salesTodayOnly: decoded['sales_today_only'] == true,
        salesAll: decoded['sales_all'] == true,
        incentiveSelfOnly: decoded['incentive_self_only'] == true,
        incentiveAll: decoded['incentive_all'] == true,
        notificationView: decoded['notification_view'] == true,
        rawSignature: raw.trim(),
      );
    } catch (_) {
      return const RolePermissions();
    }
  }

  bool can(String moduleKey, String action) {
    if (isFullAdmin) return true;
    return matrix[moduleKey]?[action] ?? false;
  }

  bool canView(String moduleKey) => can(moduleKey, 'view');
  bool canAdd(String moduleKey) => can(moduleKey, 'add');
  bool canEdit(String moduleKey) => can(moduleKey, 'edit');
  bool canDelete(String moduleKey) => can(moduleKey, 'delete');
  bool canCancel(String moduleKey) => can(moduleKey, 'cancel');

  bool get canViewReports => isFullAdmin || reportsView;
  bool get canViewNotifications => isFullAdmin || notificationView;
}

class AdminUser {
  final String id;
  final String authUserId;
  final String fullName;
  final String? username;
  final String email;
  final String? phone;
  final bool isActive;
  final bool isAdmin;
  final String? employeeId;
  final String? roleName;
  final RolePermissions permissions;

  const AdminUser({
    required this.id,
    required this.authUserId,
    required this.fullName,
    this.username,
    required this.email,
    this.phone,
    required this.isActive,
    this.isAdmin = true,
    this.employeeId,
    this.roleName,
    this.permissions = const RolePermissions(isFullAdmin: true),
  });

  factory AdminUser.fromJson(Map<String, dynamic> json) => AdminUser(
        id: json['id'] as String,
        authUserId: json['auth_user_id'] as String,
        fullName: json['full_name'] as String? ?? 'Admin',
        username: json['username'] as String?,
        email: json['email'] as String? ?? '',
        phone: json['phone'] as String?,
        isActive: json['is_active'] as bool? ?? false,
        isAdmin: true,
        roleName: 'Admin',
        permissions: RolePermissions.full(),
      );

  factory AdminUser.fromEmployeeJson(Map<String, dynamic> json) {
    final role = json['roles'] as Map<String, dynamic>?;
    return AdminUser(
      id: json['id'] as String,
      authUserId: json['auth_user_id'] as String? ?? '',
      fullName: json['full_name'] as String? ?? 'Staff',
      username: json['future_username'] as String?,
      email: '',
      phone: json['phone'] as String?,
      isActive: json['is_active'] as bool? ?? false,
      isAdmin: false,
      employeeId: json['id'] as String,
      roleName: role?['name'] as String? ?? 'Staff',
      permissions: RolePermissions.fromRoleDescription(
        role?['description'] as String?,
      ),
    );
  }
}
