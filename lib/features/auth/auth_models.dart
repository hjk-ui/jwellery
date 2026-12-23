class AdminUser {
  final String id;
  final String authUserId;
  final String fullName;
  final String? username;
  final String email;
  final String? phone;
  final bool isActive;

  const AdminUser({
    required this.id,
    required this.authUserId,
    required this.fullName,
    this.username,
    required this.email,
    this.phone,
    required this.isActive,
  });

  factory AdminUser.fromJson(Map<String, dynamic> json) => AdminUser(
        id: json['id'] as String,
        authUserId: json['auth_user_id'] as String,
        fullName: json['full_name'] as String? ?? 'Admin',
        username: json['username'] as String?,
        email: json['email'] as String? ?? '',
        phone: json['phone'] as String?,
        isActive: json['is_active'] as bool? ?? false,
      );
}
