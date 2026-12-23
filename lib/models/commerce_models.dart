// [LEGACY - COMMENTED OUT FOR PHASE 1 ADMIN PANEL]
// Kept for reference only; active Phase 1 Admin code lives in the new modular structure.
// import 'core_models.dart';
// import 'enums.dart';
//
// class JewelleryCategory {
//   final String id;
//   final String name;
//   final String hsnCode;
//   final double gstRate;
//   final bool active;
//
//   const JewelleryCategory({
//     required this.id,
//     required this.name,
//     required this.hsnCode,
//     this.gstRate = 3.0,
//     this.active = true,
//   });
//
//   JewelleryCategory copyWith({
//     String? id,
//     String? name,
//     String? hsnCode,
//     double? gstRate,
//     bool? active,
//   }) {
//     return JewelleryCategory(
//       id: id ?? this.id,
//       name: name ?? this.name,
//       hsnCode: hsnCode ?? this.hsnCode,
//       gstRate: gstRate ?? this.gstRate,
//       active: active ?? this.active,
//     );
//   }
//
//   Map<String, dynamic> toJson() => {
//         'id': id,
//         'name': name,
//         'hsnCode': hsnCode,
//         'gstRate': gstRate,
//         'active': active,
//       };
//
//   factory JewelleryCategory.fromJson(Map<String, dynamic> json) =>
//       JewelleryCategory(
//         id: json['id'] as String,
//         name: json['name'] as String,
//         hsnCode: json['hsnCode'] as String? ?? '7113',
//         gstRate: (json['gstRate'] as num?)?.toDouble() ?? 3.0,
//         active: json['active'] as bool? ?? true,
//       );
// }
//
// class JewelleryItem {
//   final String id;
//   final String categoryId;
//   final String name;
//   final String subcategory;
//   final String hsnCode;
//   final double gstRate;
//   final String unit;
//   final bool active;
//
//   const JewelleryItem({
//     required this.id,
//     required this.categoryId,
//     required this.name,
//     this.subcategory = '',
//     required this.hsnCode,
//     this.gstRate = 3.0,
//     this.unit = 'PC',
//     this.active = true,
//   });
//
//   JewelleryItem copyWith({
//     String? id,
//     String? categoryId,
//     String? name,
//     String? subcategory,
//     String? hsnCode,
//     double? gstRate,
//     String? unit,
//     bool? active,
//   }) {
//     return JewelleryItem(
//       id: id ?? this.id,
//       categoryId: categoryId ?? this.categoryId,
//       name: name ?? this.name,
//       subcategory: subcategory ?? this.subcategory,
//       hsnCode: hsnCode ?? this.hsnCode,
//       gstRate: gstRate ?? this.gstRate,
//       unit: unit ?? this.unit,
//       active: active ?? this.active,
//     );
//   }
//
//   Map<String, dynamic> toJson() => {
//         'id': id,
//         'categoryId': categoryId,
//         'name': name,
//         'subcategory': subcategory,
//         'hsnCode': hsnCode,
//         'gstRate': gstRate,
//         'unit': unit,
//         'active': active,
//       };
//
//   factory JewelleryItem.fromJson(Map<String, dynamic> json) => JewelleryItem(
//         id: json['id'] as String,
//         categoryId: json['categoryId'] as String,
//         name: json['name'] as String,
//         subcategory: json['subcategory'] as String? ?? '',
//         hsnCode: json['hsnCode'] as String? ?? '7113',
//         gstRate: (json['gstRate'] as num?)?.toDouble() ?? 3.0,
//         unit: json['unit'] as String? ?? 'PC',
//         active: json['active'] as bool? ?? true,
//       );
// }
//
// class ItemVariant {
//   final String id;
//   final String itemId;
//   final String name;
//   final String sku;
//   final double purchasePrice;
//   final double sellingPrice;
//   final double weightGrams;
//   final double makingCharge;
//   final double defaultDiscountPercent;
//   final double incentivePerPiece;
//   final int stockQty;
//   final bool active;
//
//   const ItemVariant({
//     required this.id,
//     required this.itemId,
//     required this.name,
//     this.sku = '',
//     this.purchasePrice = 0,
//     required this.sellingPrice,
//     this.weightGrams = 0,
//     this.makingCharge = 0,
//     this.defaultDiscountPercent = 0,
//     this.incentivePerPiece = 0,
//     this.stockQty = 0,
//     this.active = true,
//   });
//
//   ItemVariant copyWith({
//     String? id,
//     String? itemId,
//     String? name,
//     String? sku,
//     double? purchasePrice,
//     double? sellingPrice,
//     double? weightGrams,
//     double? makingCharge,
//     double? defaultDiscountPercent,
//     double? incentivePerPiece,
//     int? stockQty,
//     bool? active,
//   }) {
//     return ItemVariant(
//       id: id ?? this.id,
//       itemId: itemId ?? this.itemId,
//       name: name ?? this.name,
//       sku: sku ?? this.sku,
//       purchasePrice: purchasePrice ?? this.purchasePrice,
//       sellingPrice: sellingPrice ?? this.sellingPrice,
//       weightGrams: weightGrams ?? this.weightGrams,
//       makingCharge: makingCharge ?? this.makingCharge,
//       defaultDiscountPercent:
//           defaultDiscountPercent ?? this.defaultDiscountPercent,
//       incentivePerPiece: incentivePerPiece ?? this.incentivePerPiece,
//       stockQty: stockQty ?? this.stockQty,
//       active: active ?? this.active,
//     );
//   }
//
//   Map<String, dynamic> toJson() => {
//         'id': id,
//         'itemId': itemId,
//         'name': name,
//         'sku': sku,
//         'purchasePrice': purchasePrice,
//         'sellingPrice': sellingPrice,
//         'weightGrams': weightGrams,
//         'makingCharge': makingCharge,
//         'defaultDiscountPercent': defaultDiscountPercent,
//         'incentivePerPiece': incentivePerPiece,
//         'stockQty': stockQty,
//         'active': active,
//       };
//
//   factory ItemVariant.fromJson(Map<String, dynamic> json) => ItemVariant(
//         id: json['id'] as String,
//         itemId: json['itemId'] as String,
//         name: json['name'] as String,
//         sku: json['sku'] as String? ?? '',
//         purchasePrice: (json['purchasePrice'] as num?)?.toDouble() ?? 0,
//         sellingPrice: (json['sellingPrice'] as num?)?.toDouble() ?? 0,
//         weightGrams: (json['weightGrams'] as num?)?.toDouble() ?? 0,
//         makingCharge: (json['makingCharge'] as num?)?.toDouble() ?? 0,
//         defaultDiscountPercent:
//             (json['defaultDiscountPercent'] as num?)?.toDouble() ?? 0,
//         incentivePerPiece: (json['incentivePerPiece'] as num?)?.toDouble() ?? 0,
//         stockQty: json['stockQty'] as int? ?? 0,
//         active: json['active'] as bool? ?? true,
//       );
// }
//
// class BillItem {
//   final String id;
//   final String categoryId;
//   final String categoryName;
//   final String itemId;
//   final String itemName;
//   final String variantId;
//   final String variantName;
//   final String hsnCode;
//   final String unit;
//   final int qty;
//   final double weightGrams;
//   final double unitPrice;
//   final double makingChargePerUnit;
//   final double discountAmount;
//   final double gstRate;
//   final double taxableValue;
//   final double gstAmount;
//   final double lineTotal;
//   final double variantIncentivePerPiece;
//
//   const BillItem({
//     required this.id,
//     required this.categoryId,
//     required this.categoryName,
//     required this.itemId,
//     required this.itemName,
//     required this.variantId,
//     required this.variantName,
//     required this.hsnCode,
//     this.unit = 'PC',
//     required this.qty,
//     this.weightGrams = 0,
//     required this.unitPrice,
//     this.makingChargePerUnit = 0,
//     this.discountAmount = 0,
//     required this.gstRate,
//     required this.taxableValue,
//     required this.gstAmount,
//     required this.lineTotal,
//     this.variantIncentivePerPiece = 0,
//   });
//
//   double get grossAmount => (unitPrice + makingChargePerUnit) * qty;
//
//   double get totalWeightGrams => weightGrams * qty;
//
//   BillItem copyWith({
//     int? qty,
//     double? weightGrams,
//     double? unitPrice,
//     double? makingChargePerUnit,
//     double? discountAmount,
//     double? gstRate,
//     double? taxableValue,
//     double? gstAmount,
//     double? lineTotal,
//   }) {
//     return BillItem(
//       id: id,
//       categoryId: categoryId,
//       categoryName: categoryName,
//       itemId: itemId,
//       itemName: itemName,
//       variantId: variantId,
//       variantName: variantName,
//       hsnCode: hsnCode,
//       unit: unit,
//       qty: qty ?? this.qty,
//       weightGrams: weightGrams ?? this.weightGrams,
//       unitPrice: unitPrice ?? this.unitPrice,
//       makingChargePerUnit: makingChargePerUnit ?? this.makingChargePerUnit,
//       discountAmount: discountAmount ?? this.discountAmount,
//       gstRate: gstRate ?? this.gstRate,
//       taxableValue: taxableValue ?? this.taxableValue,
//       gstAmount: gstAmount ?? this.gstAmount,
//       lineTotal: lineTotal ?? this.lineTotal,
//       variantIncentivePerPiece: variantIncentivePerPiece,
//     );
//   }
//
//   Map<String, dynamic> toJson() => {
//         'id': id,
//         'categoryId': categoryId,
//         'categoryName': categoryName,
//         'itemId': itemId,
//         'itemName': itemName,
//         'variantId': variantId,
//         'variantName': variantName,
//         'hsnCode': hsnCode,
//         'unit': unit,
//         'qty': qty,
//         'weightGrams': weightGrams,
//         'unitPrice': unitPrice,
//         'makingChargePerUnit': makingChargePerUnit,
//         'discountAmount': discountAmount,
//         'gstRate': gstRate,
//         'taxableValue': taxableValue,
//         'gstAmount': gstAmount,
//         'lineTotal': lineTotal,
//         'variantIncentivePerPiece': variantIncentivePerPiece,
//       };
//
//   factory BillItem.fromJson(Map<String, dynamic> json) => BillItem(
//         id: json['id'] as String,
//         categoryId: json['categoryId'] as String? ?? '',
//         categoryName: json['categoryName'] as String? ?? '',
//         itemId: json['itemId'] as String? ?? '',
//         itemName: json['itemName'] as String? ?? '',
//         variantId: json['variantId'] as String? ?? '',
//         variantName: json['variantName'] as String? ?? '',
//         hsnCode: json['hsnCode'] as String? ?? '7113',
//         unit: json['unit'] as String? ?? 'PC',
//         qty: json['qty'] as int? ?? 1,
//         weightGrams: (json['weightGrams'] as num?)?.toDouble() ?? 0,
//         unitPrice: (json['unitPrice'] as num?)?.toDouble() ?? 0,
//         makingChargePerUnit:
//             (json['makingChargePerUnit'] as num?)?.toDouble() ?? 0,
//         discountAmount: (json['discountAmount'] as num?)?.toDouble() ?? 0,
//         gstRate: (json['gstRate'] as num?)?.toDouble() ?? 3.0,
//         taxableValue: (json['taxableValue'] as num?)?.toDouble() ?? 0,
//         gstAmount: (json['gstAmount'] as num?)?.toDouble() ?? 0,
//         lineTotal: (json['lineTotal'] as num?)?.toDouble() ?? 0,
//         variantIncentivePerPiece:
//             (json['variantIncentivePerPiece'] as num?)?.toDouble() ?? 0,
//       );
// }
//
// class BillPayment {
//   final String id;
//   final PaymentMode mode;
//   final double amount;
//   final String reference;
//   final DateTime paidAt;
//
//   const BillPayment({
//     required this.id,
//     required this.mode,
//     required this.amount,
//     this.reference = '',
//     required this.paidAt,
//   });
//
//   Map<String, dynamic> toJson() => {
//         'id': id,
//         'mode': mode.key,
//         'amount': amount,
//         'reference': reference,
//         'paidAt': paidAt.toIso8601String(),
//       };
//
//   factory BillPayment.fromJson(Map<String, dynamic> json) => BillPayment(
//         id: json['id'] as String,
//         mode: PaymentMode.fromKey(json['mode'] as String? ?? 'cash'),
//         amount: (json['amount'] as num?)?.toDouble() ?? 0,
//         reference: json['reference'] as String? ?? '',
//         paidAt: DateTime.tryParse(json['paidAt'] as String? ?? '') ??
//             DateTime.now(),
//       );
// }
//
// class Bill {
//   final String id;
//   final String invoiceNo;
//   final String? leadId;
//   final String? leadNo;
//   final String customerId;
//   final String customerName;
//   final String customerPhone;
//   final String customerAddress;
//   final List<BillItem> items;
//   final double subtotal;
//   final double billDiscount;
//   final double taxableTotal;
//   final double gstTotal;
//   final double grandTotal;
//   final TaxMode taxMode;
//   final bool splitCgstSgst;
//   final List<BillPayment> payments;
//   final RoleAssignmentSnapshot assignment;
//   final BillStatus status;
//   final String notes;
//   final DateTime createdAt;
//   final DateTime? cancelledAt;
//   final String? cancelReason;
//
//   const Bill({
//     required this.id,
//     required this.invoiceNo,
//     this.leadId,
//     this.leadNo,
//     required this.customerId,
//     required this.customerName,
//     required this.customerPhone,
//     this.customerAddress = '',
//     required this.items,
//     required this.subtotal,
//     this.billDiscount = 0,
//     required this.taxableTotal,
//     required this.gstTotal,
//     required this.grandTotal,
//     this.taxMode = TaxMode.exclusive,
//     this.splitCgstSgst = true,
//     this.payments = const [],
//     required this.assignment,
//     this.status = BillStatus.confirmed,
//     this.notes = '',
//     required this.createdAt,
//     this.cancelledAt,
//     this.cancelReason,
//   });
//
//   double get amountPaid => payments.fold(0.0, (sum, p) => sum + p.amount);
//
//   double get amountDue {
//     if (status != BillStatus.confirmed) return 0;
//     final due = grandTotal - amountPaid;
//     return due > 0.01 ? due : 0;
//   }
//
//   int get totalQty => items.fold(0, (sum, i) => sum + i.qty);
//
//   double get totalWeightGrams =>
//       items.fold(0.0, (sum, i) => sum + i.totalWeightGrams);
//
//   Bill copyWith({
//     List<BillPayment>? payments,
//     BillStatus? status,
//     DateTime? cancelledAt,
//     String? cancelReason,
//     String? notes,
//   }) {
//     return Bill(
//       id: id,
//       invoiceNo: invoiceNo,
//       leadId: leadId,
//       leadNo: leadNo,
//       customerId: customerId,
//       customerName: customerName,
//       customerPhone: customerPhone,
//       customerAddress: customerAddress,
//       items: items,
//       subtotal: subtotal,
//       billDiscount: billDiscount,
//       taxableTotal: taxableTotal,
//       gstTotal: gstTotal,
//       grandTotal: grandTotal,
//       taxMode: taxMode,
//       splitCgstSgst: splitCgstSgst,
//       payments: payments ?? this.payments,
//       assignment: assignment,
//       status: status ?? this.status,
//       notes: notes ?? this.notes,
//       createdAt: createdAt,
//       cancelledAt: cancelledAt ?? this.cancelledAt,
//       cancelReason: cancelReason ?? this.cancelReason,
//     );
//   }
//
//   Map<String, dynamic> toJson() => {
//         'id': id,
//         'invoiceNo': invoiceNo,
//         'leadId': leadId,
//         'leadNo': leadNo,
//         'customerId': customerId,
//         'customerName': customerName,
//         'customerPhone': customerPhone,
//         'customerAddress': customerAddress,
//         'items': items.map((i) => i.toJson()).toList(),
//         'subtotal': subtotal,
//         'billDiscount': billDiscount,
//         'taxableTotal': taxableTotal,
//         'gstTotal': gstTotal,
//         'grandTotal': grandTotal,
//         'taxMode': taxMode.key,
//         'splitCgstSgst': splitCgstSgst,
//         'payments': payments.map((p) => p.toJson()).toList(),
//         'assignment': assignment.toJson(),
//         'status': status.key,
//         'notes': notes,
//         'createdAt': createdAt.toIso8601String(),
//         'cancelledAt': cancelledAt?.toIso8601String(),
//         'cancelReason': cancelReason,
//       };
//
//   factory Bill.fromJson(Map<String, dynamic> json) => Bill(
//         id: json['id'] as String,
//         invoiceNo: json['invoiceNo'] as String? ?? '',
//         leadId: json['leadId'] as String?,
//         leadNo: json['leadNo'] as String?,
//         customerId: json['customerId'] as String? ?? '',
//         customerName: json['customerName'] as String? ?? '',
//         customerPhone: json['customerPhone'] as String? ?? '',
//         customerAddress: json['customerAddress'] as String? ?? '',
//         items: (json['items'] as List<dynamic>? ?? [])
//             .map((e) => BillItem.fromJson(e as Map<String, dynamic>))
//             .toList(),
//         subtotal: (json['subtotal'] as num?)?.toDouble() ?? 0,
//         billDiscount: (json['billDiscount'] as num?)?.toDouble() ?? 0,
//         taxableTotal: (json['taxableTotal'] as num?)?.toDouble() ?? 0,
//         gstTotal: (json['gstTotal'] as num?)?.toDouble() ?? 0,
//         grandTotal: (json['grandTotal'] as num?)?.toDouble() ?? 0,
//         taxMode: TaxMode.fromKey(json['taxMode'] as String? ?? 'exclusive'),
//         splitCgstSgst: json['splitCgstSgst'] as bool? ?? true,
//         payments: (json['payments'] as List<dynamic>? ?? [])
//             .map((e) => BillPayment.fromJson(e as Map<String, dynamic>))
//             .toList(),
//         assignment: RoleAssignmentSnapshot.fromJson(
//           (json['assignment'] as Map<String, dynamic>?) ?? {},
//         ),
//         status: BillStatus.fromKey(json['status'] as String? ?? 'confirmed'),
//         notes: json['notes'] as String? ?? '',
//         createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
//             DateTime.now(),
//         cancelledAt: json['cancelledAt'] != null
//             ? DateTime.tryParse(json['cancelledAt'] as String)
//             : null,
//         cancelReason: json['cancelReason'] as String?,
//       );
// }
//
// class IncentiveRule {
//   final String id;
//   final StaffRole role;
//   final String? categoryId; // optional category override
//   final String? itemId; // optional item override
//   final IncentiveCalcType calcType;
//   final double value; // percentage (e.g. 2.5) or fixed INR amount
//   final bool active;
//
//   const IncentiveRule({
//     required this.id,
//     required this.role,
//     this.categoryId,
//     this.itemId,
//     required this.calcType,
//     required this.value,
//     this.active = true,
//   });
//
//   IncentiveRule copyWith({
//     String? id,
//     StaffRole? role,
//     String? categoryId,
//     bool clearCategory = false,
//     String? itemId,
//     bool clearItem = false,
//     IncentiveCalcType? calcType,
//     double? value,
//     bool? active,
//   }) {
//     return IncentiveRule(
//       id: id ?? this.id,
//       role: role ?? this.role,
//       categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
//       itemId: clearItem ? null : (itemId ?? this.itemId),
//       calcType: calcType ?? this.calcType,
//       value: value ?? this.value,
//       active: active ?? this.active,
//     );
//   }
//
//   Map<String, dynamic> toJson() => {
//         'id': id,
//         'role': role.key,
//         'categoryId': categoryId,
//         'itemId': itemId,
//         'calcType': calcType.key,
//         'value': value,
//         'active': active,
//       };
//
//   factory IncentiveRule.fromJson(Map<String, dynamic> json) => IncentiveRule(
//         id: json['id'] as String,
//         role: StaffRole.fromKey(json['role'] as String? ?? 'salesman'),
//         categoryId: json['categoryId'] as String?,
//         itemId: json['itemId'] as String?,
//         calcType: IncentiveCalcType.fromKey(
//           json['calcType'] as String? ?? 'percentage',
//         ),
//         value: (json['value'] as num?)?.toDouble() ?? 0,
//         active: json['active'] as bool? ?? true,
//       );
// }
//
// class IncentiveTransaction {
//   final String id;
//   final String billId;
//   final String invoiceNo;
//   final String? itemId;
//   final String itemName;
//   final String? categoryId;
//   final String categoryName;
//   final String? teamId;
//   final String teamName;
//   final String employeeId;
//   final String employeeName;
//   final StaffRole role;
//   final int qty;
//   final double salesAmount;
//   final IncentiveCalcType calcType;
//   final double rateApplied;
//   final double amount;
//   final bool isReversal;
//   final DateTime createdAt;
//
//   const IncentiveTransaction({
//     required this.id,
//     required this.billId,
//     required this.invoiceNo,
//     this.itemId,
//     required this.itemName,
//     this.categoryId,
//     required this.categoryName,
//     this.teamId,
//     required this.teamName,
//     required this.employeeId,
//     required this.employeeName,
//     required this.role,
//     required this.qty,
//     required this.salesAmount,
//     required this.calcType,
//     required this.rateApplied,
//     required this.amount,
//     this.isReversal = false,
//     required this.createdAt,
//   });
//
//   Map<String, dynamic> toJson() => {
//         'id': id,
//         'billId': billId,
//         'invoiceNo': invoiceNo,
//         'itemId': itemId,
//         'itemName': itemName,
//         'categoryId': categoryId,
//         'categoryName': categoryName,
//         'teamId': teamId,
//         'teamName': teamName,
//         'employeeId': employeeId,
//         'employeeName': employeeName,
//         'role': role.key,
//         'qty': qty,
//         'salesAmount': salesAmount,
//         'calcType': calcType.key,
//         'rateApplied': rateApplied,
//         'amount': amount,
//         'isReversal': isReversal,
//         'createdAt': createdAt.toIso8601String(),
//       };
//
//   factory IncentiveTransaction.fromJson(Map<String, dynamic> json) =>
//       IncentiveTransaction(
//         id: json['id'] as String,
//         billId: json['billId'] as String? ?? '',
//         invoiceNo: json['invoiceNo'] as String? ?? '',
//         itemId: json['itemId'] as String?,
//         itemName: json['itemName'] as String? ?? '',
//         categoryId: json['categoryId'] as String?,
//         categoryName: json['categoryName'] as String? ?? '',
//         teamId: json['teamId'] as String?,
//         teamName: json['teamName'] as String? ?? '',
//         employeeId: json['employeeId'] as String? ?? '',
//         employeeName: json['employeeName'] as String? ?? '',
//         role: StaffRole.fromKey(json['role'] as String? ?? 'salesman'),
//         qty: json['qty'] as int? ?? 0,
//         salesAmount: (json['salesAmount'] as num?)?.toDouble() ?? 0,
//         calcType: IncentiveCalcType.fromKey(
//           json['calcType'] as String? ?? 'percentage',
//         ),
//         rateApplied: (json['rateApplied'] as num?)?.toDouble() ?? 0,
//         amount: (json['amount'] as num?)?.toDouble() ?? 0,
//         isReversal: json['isReversal'] as bool? ?? false,
//         createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
//             DateTime.now(),
//       );
// }
//
// class StockMovement {
//   final String id;
//   final String variantId;
//   final String itemName;
//   final String variantName;
//   final int deltaQty; // + for stock in, - for stock out
//   final String reason;
//   final String actorName;
//   final DateTime createdAt;
//
//   const StockMovement({
//     required this.id,
//     required this.variantId,
//     required this.itemName,
//     required this.variantName,
//     required this.deltaQty,
//     required this.reason,
//     required this.actorName,
//     required this.createdAt,
//   });
//
//   Map<String, dynamic> toJson() => {
//         'id': id,
//         'variantId': variantId,
//         'itemName': itemName,
//         'variantName': variantName,
//         'deltaQty': deltaQty,
//         'reason': reason,
//         'actorName': actorName,
//         'createdAt': createdAt.toIso8601String(),
//       };
//
//   factory StockMovement.fromJson(Map<String, dynamic> json) => StockMovement(
//         id: json['id'] as String,
//         variantId: json['variantId'] as String? ?? '',
//         itemName: json['itemName'] as String? ?? '',
//         variantName: json['variantName'] as String? ?? '',
//         deltaQty: json['deltaQty'] as int? ?? 0,
//         reason: json['reason'] as String? ?? '',
//         actorName: json['actorName'] as String? ?? 'System',
//         createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
//             DateTime.now(),
//       );
// }
//
// class AuditLog {
//   final String id;
//   final String action;
//   final String details;
//   final String actorName;
//   final DateTime createdAt;
//
//   const AuditLog({
//     required this.id,
//     required this.action,
//     required this.details,
//     required this.actorName,
//     required this.createdAt,
//   });
//
//   Map<String, dynamic> toJson() => {
//         'id': id,
//         'action': action,
//         'details': details,
//         'actorName': actorName,
//         'createdAt': createdAt.toIso8601String(),
//       };
//
//   factory AuditLog.fromJson(Map<String, dynamic> json) => AuditLog(
//         id: json['id'] as String,
//         action: json['action'] as String? ?? '',
//         details: json['details'] as String? ?? '',
//         actorName: json['actorName'] as String? ?? 'System',
//         createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
//             DateTime.now(),
//       );
// }
//
// class RolePermissionConfig {
//   final Map<StaffRole, Set<AppPermission>> permissionsByRole;
//
//   const RolePermissionConfig(this.permissionsByRole);
//
//   bool hasPermission(StaffRole role, AppPermission permission) {
//     if (role == StaffRole.admin) return true;
//     return permissionsByRole[role]?.contains(permission) ?? false;
//   }
//
//   RolePermissionConfig toggle(StaffRole role, AppPermission permission) {
//     final copy = Map<StaffRole, Set<AppPermission>>.fromEntries(
//       permissionsByRole.entries.map(
//         (e) => MapEntry(e.key, Set<AppPermission>.from(e.value)),
//       ),
//     );
//     final set = copy.putIfAbsent(role, () => <AppPermission>{});
//     if (set.contains(permission)) {
//       set.remove(permission);
//     } else {
//       set.add(permission);
//     }
//     return RolePermissionConfig(copy);
//   }
//
//   Map<String, dynamic> toJson() => permissionsByRole.map(
//         (role, perms) => MapEntry(role.key, perms.map((p) => p.key).toList()),
//       );
//
//   factory RolePermissionConfig.fromJson(Map<String, dynamic> json) {
//     final map = <StaffRole, Set<AppPermission>>{};
//     json.forEach((key, value) {
//       final role = StaffRole.fromKey(key);
//       final perms = (value as List<dynamic>? ?? [])
//           .map((e) => AppPermission.fromKey(e.toString()))
//           .toSet();
//       map[role] = perms;
//     });
//     return RolePermissionConfig(map);
//   }
// }
