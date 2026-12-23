// [LEGACY - COMMENTED OUT FOR PHASE 1 ADMIN PANEL]
// Kept for reference only; active Phase 1 Admin code lives in the new modular structure.
// import 'enums.dart';
//
// class BusinessSettings {
//   final String businessName;
//   final String address;
//   final String cityState;
//   final String phone;
//   final String gstin;
//   final String invoicePrefix;
//   final int nextInvoiceSeq;
//   final int nextLeadSeq;
//   final double defaultGstRate;
//   final TaxMode taxMode;
//   final bool splitCgstSgst;
//   final int lowStockThreshold;
//   final bool allowMultipleBillsPerLead;
//   final bool reverseIncentiveOnCancel;
//   final String invoiceFooter;
//
//   const BusinessSettings({
//     required this.businessName,
//     required this.address,
//     required this.cityState,
//     required this.phone,
//     required this.gstin,
//     this.invoicePrefix = 'INV',
//     this.nextInvoiceSeq = 1,
//     this.nextLeadSeq = 1,
//     this.defaultGstRate = 3.0,
//     this.taxMode = TaxMode.exclusive,
//     this.splitCgstSgst = true,
//     this.lowStockThreshold = 6,
//     this.allowMultipleBillsPerLead = true,
//     this.reverseIncentiveOnCancel = true,
//     this.invoiceFooter = 'Thank you for shopping at Subhash Jewellers!',
//   });
//
//   String get fullAddress => '$address, $cityState';
//
//   String formatInvoiceNo(int seq) =>
//       '$invoicePrefix-${seq.toString().padLeft(4, '0')}';
//
//   String formatLeadNo(int seq) => 'LD-${seq.toString().padLeft(4, '0')}';
//
//   BusinessSettings copyWith({
//     String? businessName,
//     String? address,
//     String? cityState,
//     String? phone,
//     String? gstin,
//     String? invoicePrefix,
//     int? nextInvoiceSeq,
//     int? nextLeadSeq,
//     double? defaultGstRate,
//     TaxMode? taxMode,
//     bool? splitCgstSgst,
//     int? lowStockThreshold,
//     bool? allowMultipleBillsPerLead,
//     bool? reverseIncentiveOnCancel,
//     String? invoiceFooter,
//   }) {
//     return BusinessSettings(
//       businessName: businessName ?? this.businessName,
//       address: address ?? this.address,
//       cityState: cityState ?? this.cityState,
//       phone: phone ?? this.phone,
//       gstin: gstin ?? this.gstin,
//       invoicePrefix: invoicePrefix ?? this.invoicePrefix,
//       nextInvoiceSeq: nextInvoiceSeq ?? this.nextInvoiceSeq,
//       nextLeadSeq: nextLeadSeq ?? this.nextLeadSeq,
//       defaultGstRate: defaultGstRate ?? this.defaultGstRate,
//       taxMode: taxMode ?? this.taxMode,
//       splitCgstSgst: splitCgstSgst ?? this.splitCgstSgst,
//       lowStockThreshold: lowStockThreshold ?? this.lowStockThreshold,
//       allowMultipleBillsPerLead:
//           allowMultipleBillsPerLead ?? this.allowMultipleBillsPerLead,
//       reverseIncentiveOnCancel:
//           reverseIncentiveOnCancel ?? this.reverseIncentiveOnCancel,
//       invoiceFooter: invoiceFooter ?? this.invoiceFooter,
//     );
//   }
//
//   Map<String, dynamic> toJson() => {
//         'businessName': businessName,
//         'address': address,
//         'cityState': cityState,
//         'phone': phone,
//         'gstin': gstin,
//         'invoicePrefix': invoicePrefix,
//         'nextInvoiceSeq': nextInvoiceSeq,
//         'nextLeadSeq': nextLeadSeq,
//         'defaultGstRate': defaultGstRate,
//         'taxMode': taxMode.key,
//         'splitCgstSgst': splitCgstSgst,
//         'lowStockThreshold': lowStockThreshold,
//         'allowMultipleBillsPerLead': allowMultipleBillsPerLead,
//         'reverseIncentiveOnCancel': reverseIncentiveOnCancel,
//         'invoiceFooter': invoiceFooter,
//       };
//
//   factory BusinessSettings.fromJson(Map<String, dynamic> json) =>
//       BusinessSettings(
//         businessName: json['businessName'] as String? ?? 'Subhash Jewellers',
//         address: json['address'] as String? ?? 'SCF 32, Sector 8',
//         cityState: json['cityState'] as String? ?? 'Chandigarh',
//         phone: json['phone'] as String? ?? '+91 98150 00032',
//         gstin: json['gstin'] as String? ?? '04AAECS1234F1Z5',
//         invoicePrefix: json['invoicePrefix'] as String? ?? 'INV',
//         nextInvoiceSeq: json['nextInvoiceSeq'] as int? ?? 1,
//         nextLeadSeq: json['nextLeadSeq'] as int? ?? 1,
//         defaultGstRate: (json['defaultGstRate'] as num?)?.toDouble() ?? 3.0,
//         taxMode: TaxMode.fromKey(json['taxMode'] as String? ?? 'exclusive'),
//         splitCgstSgst: json['splitCgstSgst'] as bool? ?? true,
//         lowStockThreshold: json['lowStockThreshold'] as int? ?? 6,
//         allowMultipleBillsPerLead:
//             json['allowMultipleBillsPerLead'] as bool? ?? true,
//         reverseIncentiveOnCancel:
//             json['reverseIncentiveOnCancel'] as bool? ?? true,
//         invoiceFooter: json['invoiceFooter'] as String? ??
//             'Thank you for shopping at Subhash Jewellers!',
//       );
// }
//
// class Employee {
//   final String id;
//   final String code;
//   final String name;
//   final String phone;
//   final StaffRole role;
//   final String? teamId;
//   final String pin;
//   final bool active;
//   final DateTime joinedAt;
//
//   const Employee({
//     required this.id,
//     required this.code,
//     required this.name,
//     required this.phone,
//     required this.role,
//     this.teamId,
//     this.pin = '1234',
//     this.active = true,
//     required this.joinedAt,
//   });
//
//   Employee copyWith({
//     String? id,
//     String? code,
//     String? name,
//     String? phone,
//     StaffRole? role,
//     String? teamId,
//     bool clearTeam = false,
//     String? pin,
//     bool? active,
//     DateTime? joinedAt,
//   }) {
//     return Employee(
//       id: id ?? this.id,
//       code: code ?? this.code,
//       name: name ?? this.name,
//       phone: phone ?? this.phone,
//       role: role ?? this.role,
//       teamId: clearTeam ? null : (teamId ?? this.teamId),
//       pin: pin ?? this.pin,
//       active: active ?? this.active,
//       joinedAt: joinedAt ?? this.joinedAt,
//     );
//   }
//
//   Map<String, dynamic> toJson() => {
//         'id': id,
//         'code': code,
//         'name': name,
//         'phone': phone,
//         'role': role.key,
//         'teamId': teamId,
//         'pin': pin,
//         'active': active,
//         'joinedAt': joinedAt.toIso8601String(),
//       };
//
//   factory Employee.fromJson(Map<String, dynamic> json) => Employee(
//         id: json['id'] as String,
//         code: json['code'] as String? ?? '',
//         name: json['name'] as String,
//         phone: json['phone'] as String? ?? '',
//         role: StaffRole.fromKey(json['role'] as String? ?? 'salesman'),
//         teamId: json['teamId'] as String?,
//         pin: json['pin'] as String? ?? '1234',
//         active: json['active'] as bool? ?? true,
//         joinedAt: DateTime.tryParse(json['joinedAt'] as String? ?? '') ??
//             DateTime.now(),
//       );
// }
//
// class Team {
//   final String id;
//   final String name;
//   final String? leaderId;
//   final String? defaultInchargeId;
//   final String? defaultConsultantId;
//   final String? defaultSalesmanId;
//   final String? defaultHelperId;
//   final String? defaultAssemblerId;
//   final List<String> memberIds;
//   final bool active;
//
//   const Team({
//     required this.id,
//     required this.name,
//     this.leaderId,
//     this.defaultInchargeId,
//     this.defaultConsultantId,
//     this.defaultSalesmanId,
//     this.defaultHelperId,
//     this.defaultAssemblerId,
//     this.memberIds = const [],
//     this.active = true,
//   });
//
//   Team copyWith({
//     String? id,
//     String? name,
//     String? leaderId,
//     String? defaultInchargeId,
//     String? defaultConsultantId,
//     String? defaultSalesmanId,
//     String? defaultHelperId,
//     String? defaultAssemblerId,
//     List<String>? memberIds,
//     bool? active,
//   }) {
//     return Team(
//       id: id ?? this.id,
//       name: name ?? this.name,
//       leaderId: leaderId ?? this.leaderId,
//       defaultInchargeId: defaultInchargeId ?? this.defaultInchargeId,
//       defaultConsultantId: defaultConsultantId ?? this.defaultConsultantId,
//       defaultSalesmanId: defaultSalesmanId ?? this.defaultSalesmanId,
//       defaultHelperId: defaultHelperId ?? this.defaultHelperId,
//       defaultAssemblerId: defaultAssemblerId ?? this.defaultAssemblerId,
//       memberIds: memberIds ?? this.memberIds,
//       active: active ?? this.active,
//     );
//   }
//
//   Map<String, dynamic> toJson() => {
//         'id': id,
//         'name': name,
//         'leaderId': leaderId,
//         'defaultInchargeId': defaultInchargeId,
//         'defaultConsultantId': defaultConsultantId,
//         'defaultSalesmanId': defaultSalesmanId,
//         'defaultHelperId': defaultHelperId,
//         'defaultAssemblerId': defaultAssemblerId,
//         'memberIds': memberIds,
//         'active': active,
//       };
//
//   factory Team.fromJson(Map<String, dynamic> json) => Team(
//         id: json['id'] as String,
//         name: json['name'] as String,
//         leaderId: json['leaderId'] as String?,
//         defaultInchargeId: json['defaultInchargeId'] as String?,
//         defaultConsultantId: json['defaultConsultantId'] as String?,
//         defaultSalesmanId: json['defaultSalesmanId'] as String?,
//         defaultHelperId: json['defaultHelperId'] as String?,
//         defaultAssemblerId: json['defaultAssemblerId'] as String?,
//         memberIds: (json['memberIds'] as List<dynamic>? ?? [])
//             .map((e) => e.toString())
//             .toList(),
//         active: json['active'] as bool? ?? true,
//       );
// }
//
// class RoleAssignmentSnapshot {
//   final String? teamId;
//   final String? teamName;
//   final String? receptionistId;
//   final String? receptionistName;
//   final String? inchargeId;
//   final String? inchargeName;
//   final String? consultantId;
//   final String? consultantName;
//   final String? salesmanId;
//   final String? salesmanName;
//   final String? helperId;
//   final String? helperName;
//   final String? assemblerId;
//   final String? assemblerName;
//   final String? billerId;
//   final String? billerName;
//   final String? cashierId;
//   final String? cashierName;
//
//   const RoleAssignmentSnapshot({
//     this.teamId,
//     this.teamName,
//     this.receptionistId,
//     this.receptionistName,
//     this.inchargeId,
//     this.inchargeName,
//     this.consultantId,
//     this.consultantName,
//     this.salesmanId,
//     this.salesmanName,
//     this.helperId,
//     this.helperName,
//     this.assemblerId,
//     this.assemblerName,
//     this.billerId,
//     this.billerName,
//     this.cashierId,
//     this.cashierName,
//   });
//
//   String? idForRole(StaffRole role) => switch (role) {
//         StaffRole.receptionist => receptionistId,
//         StaffRole.incharge => inchargeId,
//         StaffRole.consultant => consultantId,
//         StaffRole.salesman => salesmanId,
//         StaffRole.helper => helperId,
//         StaffRole.assembler => assemblerId,
//         StaffRole.biller => billerId,
//         StaffRole.cashier => cashierId,
//         _ => null,
//       };
//
//   String? nameForRole(StaffRole role) => switch (role) {
//         StaffRole.receptionist => receptionistName,
//         StaffRole.incharge => inchargeName,
//         StaffRole.consultant => consultantName,
//         StaffRole.salesman => salesmanName,
//         StaffRole.helper => helperName,
//         StaffRole.assembler => assemblerName,
//         StaffRole.biller => billerName,
//         StaffRole.cashier => cashierName,
//         _ => null,
//       };
//
//   List<({StaffRole role, String employeeId, String employeeName})>
//       get incentiveEntries {
//     final result =
//         <({StaffRole role, String employeeId, String employeeName})>[];
//     for (final role in StaffRole.incentiveRoles) {
//       final id = idForRole(role);
//       final name = nameForRole(role);
//       if (id != null && id.isNotEmpty && name != null && name.isNotEmpty) {
//         result.add((role: role, employeeId: id, employeeName: name));
//       }
//     }
//     return result;
//   }
//
//   RoleAssignmentSnapshot copyWith({
//     String? teamId,
//     String? teamName,
//     String? receptionistId,
//     String? receptionistName,
//     String? inchargeId,
//     String? inchargeName,
//     String? consultantId,
//     String? consultantName,
//     String? salesmanId,
//     String? salesmanName,
//     String? helperId,
//     String? helperName,
//     String? assemblerId,
//     String? assemblerName,
//     String? billerId,
//     String? billerName,
//     String? cashierId,
//     String? cashierName,
//   }) {
//     return RoleAssignmentSnapshot(
//       teamId: teamId ?? this.teamId,
//       teamName: teamName ?? this.teamName,
//       receptionistId: receptionistId ?? this.receptionistId,
//       receptionistName: receptionistName ?? this.receptionistName,
//       inchargeId: inchargeId ?? this.inchargeId,
//       inchargeName: inchargeName ?? this.inchargeName,
//       consultantId: consultantId ?? this.consultantId,
//       consultantName: consultantName ?? this.consultantName,
//       salesmanId: salesmanId ?? this.salesmanId,
//       salesmanName: salesmanName ?? this.salesmanName,
//       helperId: helperId ?? this.helperId,
//       helperName: helperName ?? this.helperName,
//       assemblerId: assemblerId ?? this.assemblerId,
//       assemblerName: assemblerName ?? this.assemblerName,
//       billerId: billerId ?? this.billerId,
//       billerName: billerName ?? this.billerName,
//       cashierId: cashierId ?? this.cashierId,
//       cashierName: cashierName ?? this.cashierName,
//     );
//   }
//
//   Map<String, dynamic> toJson() => {
//         'teamId': teamId,
//         'teamName': teamName,
//         'receptionistId': receptionistId,
//         'receptionistName': receptionistName,
//         'inchargeId': inchargeId,
//         'inchargeName': inchargeName,
//         'consultantId': consultantId,
//         'consultantName': consultantName,
//         'salesmanId': salesmanId,
//         'salesmanName': salesmanName,
//         'helperId': helperId,
//         'helperName': helperName,
//         'assemblerId': assemblerId,
//         'assemblerName': assemblerName,
//         'billerId': billerId,
//         'billerName': billerName,
//         'cashierId': cashierId,
//         'cashierName': cashierName,
//       };
//
//   factory RoleAssignmentSnapshot.fromJson(Map<String, dynamic> json) =>
//       RoleAssignmentSnapshot(
//         teamId: json['teamId'] as String?,
//         teamName: json['teamName'] as String?,
//         receptionistId: json['receptionistId'] as String?,
//         receptionistName: json['receptionistName'] as String?,
//         inchargeId: json['inchargeId'] as String?,
//         inchargeName: json['inchargeName'] as String?,
//         consultantId: json['consultantId'] as String?,
//         consultantName: json['consultantName'] as String?,
//         salesmanId: json['salesmanId'] as String?,
//         salesmanName: json['salesmanName'] as String?,
//         helperId: json['helperId'] as String?,
//         helperName: json['helperName'] as String?,
//         assemblerId: json['assemblerId'] as String?,
//         assemblerName: json['assemblerName'] as String?,
//         billerId: json['billerId'] as String?,
//         billerName: json['billerName'] as String?,
//         cashierId: json['cashierId'] as String?,
//         cashierName: json['cashierName'] as String?,
//       );
// }
//
// class Customer {
//   final String id;
//   final String name;
//   final String phone;
//   final String address;
//   final DateTime createdAt;
//
//   const Customer({
//     required this.id,
//     required this.name,
//     required this.phone,
//     this.address = '',
//     required this.createdAt,
//   });
//
//   Customer copyWith({
//     String? id,
//     String? name,
//     String? phone,
//     String? address,
//     DateTime? createdAt,
//   }) {
//     return Customer(
//       id: id ?? this.id,
//       name: name ?? this.name,
//       phone: phone ?? this.phone,
//       address: address ?? this.address,
//       createdAt: createdAt ?? this.createdAt,
//     );
//   }
//
//   Map<String, dynamic> toJson() => {
//         'id': id,
//         'name': name,
//         'phone': phone,
//         'address': address,
//         'createdAt': createdAt.toIso8601String(),
//       };
//
//   factory Customer.fromJson(Map<String, dynamic> json) => Customer(
//         id: json['id'] as String,
//         name: json['name'] as String,
//         phone: json['phone'] as String? ?? '',
//         address: json['address'] as String? ?? '',
//         createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
//             DateTime.now(),
//       );
// }
//
// class FollowUpNote {
//   final String id;
//   final String note;
//   final String addedBy;
//   final DateTime createdAt;
//
//   const FollowUpNote({
//     required this.id,
//     required this.note,
//     required this.addedBy,
//     required this.createdAt,
//   });
//
//   Map<String, dynamic> toJson() => {
//         'id': id,
//         'note': note,
//         'addedBy': addedBy,
//         'createdAt': createdAt.toIso8601String(),
//       };
//
//   factory FollowUpNote.fromJson(Map<String, dynamic> json) => FollowUpNote(
//         id: json['id'] as String,
//         note: json['note'] as String? ?? '',
//         addedBy: json['addedBy'] as String? ?? 'Staff',
//         createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
//             DateTime.now(),
//       );
// }
//
// class Lead {
//   final String id;
//   final String leadNo;
//   final String customerId;
//   final String customerName;
//   final String customerPhone;
//   final String customerAddress;
//   final List<String> requirements;
//   final RoleAssignmentSnapshot assignment;
//   final LeadStatus status;
//   final List<FollowUpNote> notes;
//   final DateTime? followUpDate;
//   final List<String> billIds;
//   final DateTime createdAt;
//   final DateTime updatedAt;
//
//   const Lead({
//     required this.id,
//     required this.leadNo,
//     required this.customerId,
//     required this.customerName,
//     required this.customerPhone,
//     this.customerAddress = '',
//     required this.requirements,
//     required this.assignment,
//     this.status = LeadStatus.assigned,
//     this.notes = const [],
//     this.followUpDate,
//     this.billIds = const [],
//     required this.createdAt,
//     required this.updatedAt,
//   });
//
//   Lead copyWith({
//     String? id,
//     String? leadNo,
//     String? customerId,
//     String? customerName,
//     String? customerPhone,
//     String? customerAddress,
//     List<String>? requirements,
//     RoleAssignmentSnapshot? assignment,
//     LeadStatus? status,
//     List<FollowUpNote>? notes,
//     DateTime? followUpDate,
//     bool clearFollowUpDate = false,
//     List<String>? billIds,
//     DateTime? createdAt,
//     DateTime? updatedAt,
//   }) {
//     return Lead(
//       id: id ?? this.id,
//       leadNo: leadNo ?? this.leadNo,
//       customerId: customerId ?? this.customerId,
//       customerName: customerName ?? this.customerName,
//       customerPhone: customerPhone ?? this.customerPhone,
//       customerAddress: customerAddress ?? this.customerAddress,
//       requirements: requirements ?? this.requirements,
//       assignment: assignment ?? this.assignment,
//       status: status ?? this.status,
//       notes: notes ?? this.notes,
//       followUpDate:
//           clearFollowUpDate ? null : (followUpDate ?? this.followUpDate),
//       billIds: billIds ?? this.billIds,
//       createdAt: createdAt ?? this.createdAt,
//       updatedAt: updatedAt ?? this.updatedAt,
//     );
//   }
//
//   Map<String, dynamic> toJson() => {
//         'id': id,
//         'leadNo': leadNo,
//         'customerId': customerId,
//         'customerName': customerName,
//         'customerPhone': customerPhone,
//         'customerAddress': customerAddress,
//         'requirements': requirements,
//         'assignment': assignment.toJson(),
//         'status': status.key,
//         'notes': notes.map((n) => n.toJson()).toList(),
//         'followUpDate': followUpDate?.toIso8601String(),
//         'billIds': billIds,
//         'createdAt': createdAt.toIso8601String(),
//         'updatedAt': updatedAt.toIso8601String(),
//       };
//
//   factory Lead.fromJson(Map<String, dynamic> json) => Lead(
//         id: json['id'] as String,
//         leadNo: json['leadNo'] as String? ?? '',
//         customerId: json['customerId'] as String? ?? '',
//         customerName: json['customerName'] as String? ?? '',
//         customerPhone: json['customerPhone'] as String? ?? '',
//         customerAddress: json['customerAddress'] as String? ?? '',
//         requirements: (json['requirements'] as List<dynamic>? ?? [])
//             .map((e) => e.toString())
//             .toList(),
//         assignment: RoleAssignmentSnapshot.fromJson(
//           (json['assignment'] as Map<String, dynamic>?) ?? {},
//         ),
//         status: LeadStatus.fromKey(json['status'] as String? ?? 'new'),
//         notes: (json['notes'] as List<dynamic>? ?? [])
//             .map((e) => FollowUpNote.fromJson(e as Map<String, dynamic>))
//             .toList(),
//         followUpDate: json['followUpDate'] != null
//             ? DateTime.tryParse(json['followUpDate'] as String)
//             : null,
//         billIds: (json['billIds'] as List<dynamic>? ?? [])
//             .map((e) => e.toString())
//             .toList(),
//         createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
//             DateTime.now(),
//         updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
//             DateTime.now(),
//       );
// }
