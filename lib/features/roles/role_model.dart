class RoleModel {
  final String id;
  final String name;
  final String code;
  final String accessType;
  final String description;
  final bool isActive;

  const RoleModel({
    required this.id,
    required this.name,
    required this.code,
    required this.accessType,
    required this.description,
    required this.isActive,
  });

  factory RoleModel.fromJson(Map<String, dynamic> json) => RoleModel(
        id: json['id'] as String,
        name: json['name'] as String? ?? '',
        code: json['code'] as String? ?? '',
        accessType: json['access_type'] as String? ?? 'staff',
        description: json['description'] as String? ?? '',
        isActive: json['is_active'] as bool? ?? true,
      );

  Map<String, dynamic> toPayload() => {
        'name': name.trim(),
        'code': code.trim().toLowerCase(),
        'access_type': accessType,
        'description': description.trim(),
        'is_active': isActive,
      };
}

class PermissionModel {
  final String id;
  final String key;
  final String label;
  final String module;

  const PermissionModel({
    required this.id,
    required this.key,
    required this.label,
    required this.module,
  });

  factory PermissionModel.fromJson(Map<String, dynamic> json) =>
      PermissionModel(
        id: json['id'] as String,
        key: json['key'] as String? ?? '',
        label: json['label'] as String? ?? '',
        module: json['module'] as String? ?? '',
      );
}
