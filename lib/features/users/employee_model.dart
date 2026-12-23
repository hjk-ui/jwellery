class EmployeeModel {
  final String id;
  final String? employeeCode;
  final String fullName;
  final String? photoUrl;
  final String? futureUsername;
  final String? futurePasswordNote;
  final String? roleId;
  final String? roleName;
  final String? roleCode;
  final String phone;
  final String presentAddress;
  final String presentState;
  final String permanentAddress;
  final String aadhaarNumber;
  final String? aadhaarDocUrl;
  final String panNumber;
  final String? panDocUrl;
  final String emergencyContactName;
  final String emergencyContactPhone;
  final String emergencyContactRelation;
  final bool isActive;

  const EmployeeModel({
    required this.id,
    this.employeeCode,
    required this.fullName,
    this.photoUrl,
    this.futureUsername,
    this.futurePasswordNote,
    this.roleId,
    this.roleName,
    this.roleCode,
    required this.phone,
    this.presentAddress = '',
    this.presentState = 'Chandigarh',
    this.permanentAddress = '',
    this.aadhaarNumber = '',
    this.aadhaarDocUrl,
    this.panNumber = '',
    this.panDocUrl,
    this.emergencyContactName = '',
    this.emergencyContactPhone = '',
    this.emergencyContactRelation = '',
    this.isActive = true,
  });

  factory EmployeeModel.fromJson(Map<String, dynamic> json) {
    final role = json['roles'] as Map<String, dynamic>?;
    return EmployeeModel(
      id: json['id'] as String,
      employeeCode: json['employee_code'] as String?,
      fullName: json['full_name'] as String? ?? '',
      photoUrl: json['photo_url'] as String?,
      futureUsername: json['future_username'] as String?,
      futurePasswordNote: json['future_password_note'] as String?,
      roleId: json['role_id'] as String?,
      roleName: role?['name'] as String?,
      roleCode: role?['code'] as String?,
      phone: json['phone'] as String? ?? '',
      presentAddress: json['present_address'] as String? ?? '',
      presentState: json['present_state'] as String? ?? 'Chandigarh',
      permanentAddress: json['permanent_address'] as String? ?? '',
      aadhaarNumber: json['aadhaar_number'] as String? ?? '',
      aadhaarDocUrl: json['aadhaar_doc_url'] as String?,
      panNumber: json['pan_number'] as String? ?? '',
      panDocUrl: json['pan_doc_url'] as String?,
      emergencyContactName: json['emergency_contact_name'] as String? ?? '',
      emergencyContactPhone: json['emergency_contact_phone'] as String? ?? '',
      emergencyContactRelation:
          json['emergency_contact_relation'] as String? ?? '',
      isActive: json['is_active'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toPayload() => {
        'employee_code':
            (employeeCode == null || employeeCode!.trim().isEmpty)
                ? null
                : employeeCode!.trim(),
        'full_name': fullName.trim(),
        'photo_url': photoUrl,
        'future_username':
            (futureUsername == null || futureUsername!.trim().isEmpty)
                ? null
                : futureUsername!.trim(),
        'future_password_note': futurePasswordNote,
        'role_id': roleId,
        'phone': phone.trim(),
        'present_address': presentAddress.trim(),
        'present_state': presentState.trim(),
        'permanent_address': permanentAddress.trim(),
        'aadhaar_number': aadhaarNumber.trim(),
        'aadhaar_doc_url': aadhaarDocUrl,
        'pan_number': panNumber.trim().toUpperCase(),
        'pan_doc_url': panDocUrl,
        'emergency_contact_name': emergencyContactName.trim(),
        'emergency_contact_phone': emergencyContactPhone.trim(),
        'emergency_contact_relation': emergencyContactRelation.trim(),
        'is_active': isActive,
      };
}
