// [LEGACY - COMMENTED OUT FOR PHASE 1 ADMIN PANEL]
// Kept for reference only; active Phase 1 Admin code lives in the new modular structure.
// import 'package:uuid/uuid.dart';
//
// import '../../models/commerce_models.dart';
// import '../../models/enums.dart';
//
// class BillTotals {
//   final double subtotal;
//   final double billDiscount;
//   final double taxableTotal;
//   final double gstTotal;
//   final double grandTotal;
//
//   const BillTotals({
//     required this.subtotal,
//     required this.billDiscount,
//     required this.taxableTotal,
//     required this.gstTotal,
//     required this.grandTotal,
//   });
// }
//
// class BillingEngine {
//   BillingEngine._();
//
//   static const _uuid = Uuid();
//
//   /// Computes a single bill line item with accurate tax handling (inclusive or exclusive).
//   static BillItem calculateLineItem({
//     String? id,
//     required JewelleryCategory category,
//     required JewelleryItem item,
//     required ItemVariant variant,
//     required int qty,
//     double? unitPrice,
//     double? makingChargePerUnit,
//     double? weightGrams,
//     double discountAmount = 0,
//     double? gstRate,
//     required TaxMode taxMode,
//   }) {
//     final safeQty = qty < 1 ? 1 : qty;
//     final price = unitPrice ?? variant.sellingPrice;
//     final making = makingChargePerUnit ?? variant.makingCharge;
//     final weight = weightGrams ?? variant.weightGrams;
//     final rate = gstRate ?? item.gstRate;
//
//     final gross = (price + making) * safeQty;
//     final safeDiscount = discountAmount.clamp(0.0, gross).toDouble();
//     final netAfterDiscount = gross - safeDiscount;
//
//     final double taxable;
//     final double gst;
//     final double total;
//
//     if (taxMode == TaxMode.inclusive) {
//       taxable = rate > 0 ? netAfterDiscount / (1 + rate / 100.0) : netAfterDiscount;
//       gst = netAfterDiscount - taxable;
//       total = netAfterDiscount;
//     } else {
//       taxable = netAfterDiscount;
//       gst = taxable * (rate / 100.0);
//       total = taxable + gst;
//     }
//
//     return BillItem(
//       id: id ?? _uuid.v4(),
//       categoryId: category.id,
//       categoryName: category.name,
//       itemId: item.id,
//       itemName: item.name,
//       variantId: variant.id,
//       variantName: variant.name,
//       hsnCode: item.hsnCode,
//       unit: item.unit,
//       qty: safeQty,
//       weightGrams: weight,
//       unitPrice: price,
//       makingChargePerUnit: making,
//       discountAmount: safeDiscount,
//       gstRate: rate,
//       taxableValue: _round2(taxable),
//       gstAmount: _round2(gst),
//       lineTotal: _round2(total),
//       variantIncentivePerPiece: variant.incentivePerPiece,
//     );
//   }
//
//   /// Calculates bill totals applying an optional bill-level discount proportionally.
//   static BillTotals calculateBillTotals({
//     required List<BillItem> items,
//     required double billDiscount,
//     required TaxMode taxMode,
//   }) {
//     if (items.isEmpty) {
//       return const BillTotals(
//         subtotal: 0,
//         billDiscount: 0,
//         taxableTotal: 0,
//         gstTotal: 0,
//         grandTotal: 0,
//       );
//     }
//
//     final rawGross = items.fold(0.0, (sum, i) => sum + i.grossAmount);
//     final rawItemDiscounts =
//         items.fold(0.0, (sum, i) => sum + i.discountAmount);
//     final netBeforeBillDiscount = rawGross - rawItemDiscounts;
//     final safeBillDiscount =
//         billDiscount.clamp(0.0, netBeforeBillDiscount).toDouble();
//
//     final discountRatio = netBeforeBillDiscount > 0
//         ? (netBeforeBillDiscount - safeBillDiscount) / netBeforeBillDiscount
//         : 1.0;
//
//     double taxableSum = 0;
//     double gstSum = 0;
//     double grandSum = 0;
//
//     for (final item in items) {
//       final adjustedTaxable = item.taxableValue * discountRatio;
//       final adjustedGst = item.gstAmount * discountRatio;
//       final adjustedTotal = item.lineTotal * discountRatio;
//       taxableSum += adjustedTaxable;
//       gstSum += adjustedGst;
//       grandSum += adjustedTotal;
//     }
//
//     // Round grand total to nearest rupee for clean jewellery cash billing if close
//     return BillTotals(
//       subtotal: _round2(netBeforeBillDiscount),
//       billDiscount: _round2(safeBillDiscount),
//       taxableTotal: _round2(taxableSum),
//       gstTotal: _round2(gstSum),
//       grandTotal: _round2(grandSum),
//     );
//   }
//
//   /// Finds the most specific matching incentive rule for a given role, item, and category.
//   /// Precedence: Item override -> Category override -> Global role rule.
//   static IncentiveRule? resolveRule({
//     required List<IncentiveRule> rules,
//     required StaffRole role,
//     required String itemId,
//     required String categoryId,
//   }) {
//     final active = rules.where((r) => r.active && r.role == role).toList();
//     if (active.isEmpty) return null;
//
//     // 1. Exact item + role match
//     for (final r in active) {
//       if (r.itemId == itemId) return r;
//     }
//     // 2. Category + role match
//     for (final r in active) {
//       if (r.itemId == null && r.categoryId == categoryId) return r;
//     }
//     // 3. Global role default
//     for (final r in active) {
//       if (r.itemId == null && r.categoryId == null) return r;
//     }
//     return null;
//   }
//
//   /// Generates immutable incentive transaction entries for a confirmed bill.
//   static List<IncentiveTransaction> generateIncentives({
//     required Bill bill,
//     required List<IncentiveRule> rules,
//   }) {
//     final entries = bill.assignment.incentiveEntries;
//     if (entries.isEmpty || bill.items.isEmpty) return const [];
//
//     final transactions = <IncentiveTransaction>[];
//     final teamId = bill.assignment.teamId;
//     final teamName = bill.assignment.teamName ?? 'Unassigned Team';
//
//     final grossTaxable =
//         bill.items.fold(0.0, (sum, i) => sum + i.taxableValue);
//     final discountFactor =
//         grossTaxable > 0 ? bill.taxableTotal / grossTaxable : 1.0;
//
//     // Track roles that already received a fixedPerBill incentive
//     final billFixedPaidRoles = <StaffRole>{};
//
//     for (final entry in entries) {
//       for (final item in bill.items) {
//         final rule = resolveRule(
//           rules: rules,
//           role: entry.role,
//           itemId: item.itemId,
//           categoryId: item.categoryId,
//         );
//
//         final effectiveSales = _round2(item.taxableValue * discountFactor);
//
//         if (rule == null) continue;
//
//         double amount = 0;
//         if (rule.calcType == IncentiveCalcType.percentageOfSales) {
//           amount = effectiveSales * (rule.value / 100.0);
//         } else if (rule.calcType == IncentiveCalcType.fixedPerPiece) {
//           // If variant specifies incentivePerPiece and role is salesman, use whichever is higher?
//           // Keep strictly deterministic: rule.value per piece (or variant bonus if rule is 0).
//           final perPiece =
//               rule.value > 0 ? rule.value : item.variantIncentivePerPiece;
//           amount = perPiece * item.qty;
//         } else if (rule.calcType == IncentiveCalcType.fixedPerBill) {
//           if (billFixedPaidRoles.contains(entry.role)) {
//             continue;
//           }
//           billFixedPaidRoles.add(entry.role);
//           amount = rule.value;
//         }
//
//         final roundedAmount = _round2(amount);
//         if (roundedAmount <= 0 &&
//             rule.calcType != IncentiveCalcType.fixedPerBill) {
//           continue;
//         }
//
//         transactions.add(
//           IncentiveTransaction(
//             id: _uuid.v4(),
//             billId: bill.id,
//             invoiceNo: bill.invoiceNo,
//             itemId: rule.calcType == IncentiveCalcType.fixedPerBill
//                 ? null
//                 : item.itemId,
//             itemName: rule.calcType == IncentiveCalcType.fixedPerBill
//                 ? 'Bill Incentive (${bill.invoiceNo})'
//                 : item.itemName,
//             categoryId: rule.calcType == IncentiveCalcType.fixedPerBill
//                 ? null
//                 : item.categoryId,
//             categoryName: rule.calcType == IncentiveCalcType.fixedPerBill
//                 ? 'All Categories'
//                 : item.categoryName,
//             teamId: teamId,
//             teamName: teamName,
//             employeeId: entry.employeeId,
//             employeeName: entry.employeeName,
//             role: entry.role,
//             qty: rule.calcType == IncentiveCalcType.fixedPerBill
//                 ? bill.totalQty
//                 : item.qty,
//             salesAmount: rule.calcType == IncentiveCalcType.fixedPerBill
//                 ? bill.taxableTotal
//                 : effectiveSales,
//             calcType: rule.calcType,
//             rateApplied: rule.value,
//             amount: roundedAmount,
//             isReversal: false,
//             createdAt: bill.createdAt,
//           ),
//         );
//       }
//     }
//
//     return transactions;
//   }
//
//   /// Creates negative reversal transactions when a bill is cancelled or returned.
//   static List<IncentiveTransaction> reverseIncentives({
//     required List<IncentiveTransaction> existing,
//     required String billId,
//     required DateTime reversedAt,
//   }) {
//     final originals =
//         existing.where((t) => t.billId == billId && !t.isReversal).toList();
//     return originals
//         .map(
//           (t) => IncentiveTransaction(
//             id: _uuid.v4(),
//             billId: t.billId,
//             invoiceNo: t.invoiceNo,
//             itemId: t.itemId,
//             itemName: '${t.itemName} (Reversed)',
//             categoryId: t.categoryId,
//             categoryName: t.categoryName,
//             teamId: t.teamId,
//             teamName: t.teamName,
//             employeeId: t.employeeId,
//             employeeName: t.employeeName,
//             role: t.role,
//             qty: -t.qty,
//             salesAmount: -t.salesAmount,
//             calcType: t.calcType,
//             rateApplied: t.rateApplied,
//             amount: -t.amount,
//             isReversal: true,
//             createdAt: reversedAt,
//           ),
//         )
//         .toList();
//   }
//
//   static double _round2(double value) =>
//       (value * 100).roundToDouble() / 100.0;
// }
