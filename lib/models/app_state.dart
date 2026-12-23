// [LEGACY - COMMENTED OUT FOR PHASE 1 ADMIN PANEL]
// Kept for reference only; active Phase 1 Admin code lives in the new modular structure.
// import 'commerce_models.dart';
// import 'core_models.dart';
//
// class AppStateData {
//   final BusinessSettings settings;
//   final List<Employee> employees;
//   final List<Team> teams;
//   final List<Customer> customers;
//   final List<Lead> leads;
//   final List<JewelleryCategory> categories;
//   final List<JewelleryItem> items;
//   final List<ItemVariant> variants;
//   final List<Bill> bills;
//   final List<IncentiveRule> incentiveRules;
//   final List<IncentiveTransaction> incentiveTransactions;
//   final List<StockMovement> stockMovements;
//   final List<AuditLog> auditLogs;
//   final RolePermissionConfig rolePermissions;
//   final String? activeEmployeeId;
//
//   const AppStateData({
//     required this.settings,
//     required this.employees,
//     required this.teams,
//     required this.customers,
//     required this.leads,
//     required this.categories,
//     required this.items,
//     required this.variants,
//     required this.bills,
//     required this.incentiveRules,
//     required this.incentiveTransactions,
//     required this.stockMovements,
//     required this.auditLogs,
//     required this.rolePermissions,
//     this.activeEmployeeId,
//   });
//
//   Employee? get activeEmployee {
//     if (activeEmployeeId == null) return null;
//     for (final e in employees) {
//       if (e.id == activeEmployeeId) return e;
//     }
//     return null;
//   }
//
//   Employee? findEmployee(String? id) {
//     if (id == null) return null;
//     for (final e in employees) {
//       if (e.id == id) return e;
//     }
//     return null;
//   }
//
//   Team? findTeam(String? id) {
//     if (id == null) return null;
//     for (final t in teams) {
//       if (t.id == id) return t;
//     }
//     return null;
//   }
//
//   JewelleryCategory? findCategory(String? id) {
//     if (id == null) return null;
//     for (final c in categories) {
//       if (c.id == id) return c;
//     }
//     return null;
//   }
//
//   JewelleryItem? findItem(String? id) {
//     if (id == null) return null;
//     for (final i in items) {
//       if (i.id == id) return i;
//     }
//     return null;
//   }
//
//   ItemVariant? findVariant(String? id) {
//     if (id == null) return null;
//     for (final v in variants) {
//       if (v.id == id) return v;
//     }
//     return null;
//   }
//
//   Lead? findLead(String? id) {
//     if (id == null) return null;
//     for (final l in leads) {
//       if (l.id == id) return l;
//     }
//     return null;
//   }
//
//   Bill? findBill(String? id) {
//     if (id == null) return null;
//     for (final b in bills) {
//       if (b.id == id) return b;
//     }
//     return null;
//   }
//
//   AppStateData copyWith({
//     BusinessSettings? settings,
//     List<Employee>? employees,
//     List<Team>? teams,
//     List<Customer>? customers,
//     List<Lead>? leads,
//     List<JewelleryCategory>? categories,
//     List<JewelleryItem>? items,
//     List<ItemVariant>? variants,
//     List<Bill>? bills,
//     List<IncentiveRule>? incentiveRules,
//     List<IncentiveTransaction>? incentiveTransactions,
//     List<StockMovement>? stockMovements,
//     List<AuditLog>? auditLogs,
//     RolePermissionConfig? rolePermissions,
//     String? activeEmployeeId,
//     bool clearActiveEmployee = false,
//   }) {
//     return AppStateData(
//       settings: settings ?? this.settings,
//       employees: employees ?? this.employees,
//       teams: teams ?? this.teams,
//       customers: customers ?? this.customers,
//       leads: leads ?? this.leads,
//       categories: categories ?? this.categories,
//       items: items ?? this.items,
//       variants: variants ?? this.variants,
//       bills: bills ?? this.bills,
//       incentiveRules: incentiveRules ?? this.incentiveRules,
//       incentiveTransactions:
//           incentiveTransactions ?? this.incentiveTransactions,
//       stockMovements: stockMovements ?? this.stockMovements,
//       auditLogs: auditLogs ?? this.auditLogs,
//       rolePermissions: rolePermissions ?? this.rolePermissions,
//       activeEmployeeId: clearActiveEmployee
//           ? null
//           : (activeEmployeeId ?? this.activeEmployeeId),
//     );
//   }
//
//   Map<String, dynamic> toJson() => {
//         'settings': settings.toJson(),
//         'employees': employees.map((e) => e.toJson()).toList(),
//         'teams': teams.map((t) => t.toJson()).toList(),
//         'customers': customers.map((c) => c.toJson()).toList(),
//         'leads': leads.map((l) => l.toJson()).toList(),
//         'categories': categories.map((c) => c.toJson()).toList(),
//         'items': items.map((i) => i.toJson()).toList(),
//         'variants': variants.map((v) => v.toJson()).toList(),
//         'bills': bills.map((b) => b.toJson()).toList(),
//         'incentiveRules': incentiveRules.map((r) => r.toJson()).toList(),
//         'incentiveTransactions':
//             incentiveTransactions.map((t) => t.toJson()).toList(),
//         'stockMovements': stockMovements.map((s) => s.toJson()).toList(),
//         'auditLogs': auditLogs.map((a) => a.toJson()).toList(),
//         'rolePermissions': rolePermissions.toJson(),
//         'activeEmployeeId': activeEmployeeId,
//       };
//
//   factory AppStateData.fromJson(Map<String, dynamic> json) => AppStateData(
//         settings: BusinessSettings.fromJson(
//           (json['settings'] as Map<String, dynamic>?) ?? {},
//         ),
//         employees: (json['employees'] as List<dynamic>? ?? [])
//             .map((e) => Employee.fromJson(e as Map<String, dynamic>))
//             .toList(),
//         teams: (json['teams'] as List<dynamic>? ?? [])
//             .map((e) => Team.fromJson(e as Map<String, dynamic>))
//             .toList(),
//         customers: (json['customers'] as List<dynamic>? ?? [])
//             .map((e) => Customer.fromJson(e as Map<String, dynamic>))
//             .toList(),
//         leads: (json['leads'] as List<dynamic>? ?? [])
//             .map((e) => Lead.fromJson(e as Map<String, dynamic>))
//             .toList(),
//         categories: (json['categories'] as List<dynamic>? ?? [])
//             .map((e) => JewelleryCategory.fromJson(e as Map<String, dynamic>))
//             .toList(),
//         items: (json['items'] as List<dynamic>? ?? [])
//             .map((e) => JewelleryItem.fromJson(e as Map<String, dynamic>))
//             .toList(),
//         variants: (json['variants'] as List<dynamic>? ?? [])
//             .map((e) => ItemVariant.fromJson(e as Map<String, dynamic>))
//             .toList(),
//         bills: (json['bills'] as List<dynamic>? ?? [])
//             .map((e) => Bill.fromJson(e as Map<String, dynamic>))
//             .toList(),
//         incentiveRules: (json['incentiveRules'] as List<dynamic>? ?? [])
//             .map((e) => IncentiveRule.fromJson(e as Map<String, dynamic>))
//             .toList(),
//         incentiveTransactions:
//             (json['incentiveTransactions'] as List<dynamic>? ?? [])
//                 .map((e) =>
//                     IncentiveTransaction.fromJson(e as Map<String, dynamic>))
//                 .toList(),
//         stockMovements: (json['stockMovements'] as List<dynamic>? ?? [])
//             .map((e) => StockMovement.fromJson(e as Map<String, dynamic>))
//             .toList(),
//         auditLogs: (json['auditLogs'] as List<dynamic>? ?? [])
//             .map((e) => AuditLog.fromJson(e as Map<String, dynamic>))
//             .toList(),
//         rolePermissions: RolePermissionConfig.fromJson(
//           (json['rolePermissions'] as Map<String, dynamic>?) ?? {},
//         ),
//         activeEmployeeId: json['activeEmployeeId'] as String?,
//       );
// }
