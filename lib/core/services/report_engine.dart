// [LEGACY - COMMENTED OUT FOR PHASE 1 ADMIN PANEL]
// Kept for reference only; active Phase 1 Admin code lives in the new modular structure.
// import '../../models/commerce_models.dart';
// import '../../models/enums.dart';
// import '../utils/formatters.dart';
//
// class DateRangeValue {
//   final DateTime start;
//   final DateTime end;
//
//   const DateRangeValue({required this.start, required this.end});
//
//   bool contains(DateTime dt) => !dt.isBefore(start) && !dt.isAfter(end);
//
//   static DateRangeValue forPreset(
//     DateFilterPreset preset, {
//     DateTime? now,
//     DateRangeValue? custom,
//   }) {
//     final ref = now ?? DateTime.now();
//     final todayStart = DateTime(ref.year, ref.month, ref.day);
//     final todayEnd = DateTime(ref.year, ref.month, ref.day, 23, 59, 59, 999);
//
//     switch (preset) {
//       case DateFilterPreset.today:
//         return DateRangeValue(start: todayStart, end: todayEnd);
//       case DateFilterPreset.yesterday:
//         final y = todayStart.subtract(const Duration(days: 1));
//         return DateRangeValue(
//           start: y,
//           end: DateTime(y.year, y.month, y.day, 23, 59, 59, 999),
//         );
//       case DateFilterPreset.thisWeek:
//         final weekdayOffset = ref.weekday - 1;
//         final wStart = todayStart.subtract(Duration(days: weekdayOffset));
//         return DateRangeValue(start: wStart, end: todayEnd);
//       case DateFilterPreset.thisMonth:
//         return DateRangeValue(
//           start: DateTime(ref.year, ref.month, 1),
//           end: todayEnd,
//         );
//       case DateFilterPreset.previousMonth:
//         final prevMonthEnd =
//             DateTime(ref.year, ref.month, 0, 23, 59, 59, 999);
//         final prevMonthStart =
//             DateTime(prevMonthEnd.year, prevMonthEnd.month, 1);
//         return DateRangeValue(start: prevMonthStart, end: prevMonthEnd);
//       case DateFilterPreset.allTime:
//         return DateRangeValue(
//           start: DateTime(2020, 1, 1),
//           end: todayEnd.add(const Duration(days: 3650)),
//         );
//       case DateFilterPreset.custom:
//         return custom ?? DateRangeValue(start: todayStart, end: todayEnd);
//     }
//   }
// }
//
// class IncentiveReportRow {
//   final String key;
//   final String title;
//   final String subtitle;
//   final int billCount;
//   final int qtySold;
//   final double salesAmount;
//   final double incentiveEarned;
//   final String rateSummary;
//
//   const IncentiveReportRow({
//     required this.key,
//     required this.title,
//     required this.subtitle,
//     required this.billCount,
//     required this.qtySold,
//     required this.salesAmount,
//     required this.incentiveEarned,
//     required this.rateSummary,
//   });
// }
//
// class SalesSummary {
//   final int billCount;
//   final int cancelledCount;
//   final int qtySold;
//   final double taxableSales;
//   final double gstCollected;
//   final double grossSales;
//   final double totalPaid;
//   final double totalDue;
//   final double totalIncentives;
//
//   const SalesSummary({
//     required this.billCount,
//     required this.cancelledCount,
//     required this.qtySold,
//     required this.taxableSales,
//     required this.gstCollected,
//     required this.grossSales,
//     required this.totalPaid,
//     required this.totalDue,
//     required this.totalIncentives,
//   });
// }
//
// class ReportEngine {
//   ReportEngine._();
//
//   static SalesSummary computeSalesSummary({
//     required List<Bill> bills,
//     required List<IncentiveTransaction> transactions,
//     required DateRangeValue range,
//   }) {
//     final inRangeBills =
//         bills.where((b) => range.contains(b.createdAt)).toList();
//     final confirmed =
//         inRangeBills.where((b) => b.status == BillStatus.confirmed).toList();
//     final cancelled =
//         inRangeBills.where((b) => b.status != BillStatus.confirmed).length;
//
//     final inRangeTx =
//         transactions.where((t) => range.contains(t.createdAt)).toList();
//
//     return SalesSummary(
//       billCount: confirmed.length,
//       cancelledCount: cancelled,
//       qtySold: confirmed.fold(0, (s, b) => s + b.totalQty),
//       taxableSales: confirmed.fold(0.0, (s, b) => s + b.taxableTotal),
//       gstCollected: confirmed.fold(0.0, (s, b) => s + b.gstTotal),
//       grossSales: confirmed.fold(0.0, (s, b) => s + b.grandTotal),
//       totalPaid: confirmed.fold(0.0, (s, b) => s + b.amountPaid),
//       totalDue: confirmed.fold(0.0, (s, b) => s + b.amountDue),
//       totalIncentives: inRangeTx.fold(0.0, (s, t) => s + t.amount),
//     );
//   }
//
//   /// Generates any of the 10 client-requested incentive reports.
//   static List<IncentiveReportRow> buildReport({
//     required ReportType type,
//     required List<IncentiveTransaction> transactions,
//     required DateRangeValue range,
//     String? employeeIdFilter,
//     String? teamIdFilter,
//     String? categoryIdFilter,
//     String? itemIdFilter,
//   }) {
//     final filtered = transactions.where((t) {
//       if (!range.contains(t.createdAt)) return false;
//       if (employeeIdFilter != null && t.employeeId != employeeIdFilter) {
//         return false;
//       }
//       if (teamIdFilter != null && t.teamId != teamIdFilter) return false;
//       if (categoryIdFilter != null && t.categoryId != categoryIdFilter) {
//         return false;
//       }
//       if (itemIdFilter != null && t.itemId != itemIdFilter) return false;
//       return true;
//     }).toList();
//
//     // Filter to specific role when a role-wise report is selected
//     final roleFilter = _roleForReport(type);
//     final scoped = roleFilter == null
//         ? filtered
//         : filtered.where((t) => t.role == roleFilter).toList();
//
//     final buckets = <String, _RowAccumulator>{};
//
//     for (final tx in scoped) {
//       final (key, title, subtitle) = _groupKey(type, tx);
//       final acc = buckets.putIfAbsent(
//         key,
//         () => _RowAccumulator(key: key, title: title, subtitle: subtitle),
//       );
//       acc.add(tx);
//     }
//
//     final rows = buckets.values
//         .map((a) => a.toRow(dedupeBillSales: type == ReportType.teamWise))
//         .toList()
//       ..sort((a, b) => b.incentiveEarned.compareTo(a.incentiveEarned));
//
//     return rows;
//   }
//
//   static StaffRole? _roleForReport(ReportType type) => switch (type) {
//         ReportType.inchargeWise => StaffRole.incharge,
//         ReportType.salesmanWise => StaffRole.salesman,
//         ReportType.helperWise => StaffRole.helper,
//         ReportType.assemblerWise => StaffRole.assembler,
//         ReportType.billerWise => StaffRole.biller,
//         ReportType.cashierWise => StaffRole.cashier,
//         _ => null,
//       };
//
//   static (String, String, String) _groupKey(
//     ReportType type,
//     IncentiveTransaction tx,
//   ) {
//     return switch (type) {
//       ReportType.itemWise => (
//           tx.itemId ?? tx.itemName,
//           tx.itemName,
//           tx.categoryName,
//         ),
//       ReportType.categoryWise => (
//           tx.categoryId ?? tx.categoryName,
//           tx.categoryName,
//           'Jewellery Category',
//         ),
//       ReportType.teamWise => (
//           tx.teamId ?? tx.teamName,
//           tx.teamName,
//           'Showroom Team',
//         ),
//       ReportType.inchargeWise ||
//       ReportType.salesmanWise ||
//       ReportType.helperWise ||
//       ReportType.assemblerWise ||
//       ReportType.billerWise ||
//       ReportType.cashierWise =>
//         (
//           tx.employeeId,
//           tx.employeeName,
//           tx.role.label,
//         ),
//       ReportType.allEmployeesWise => (
//           '${tx.employeeId}_${tx.role.key}',
//           tx.employeeName,
//           '${tx.role.label} â€¢ ${tx.teamName}',
//         ),
//     };
//   }
//
//   static String toCsv({
//     required ReportType reportType,
//     required List<IncentiveReportRow> rows,
//     required String dateLabel,
//   }) {
//     final buffer = StringBuffer();
//     buffer.writeln(
//       'Subhash Jewellers - ${reportType.label} Incentive Report ($dateLabel)',
//     );
//     buffer.writeln(
//       'Name,Group/Role,Bills,Qty Sold,Sales Amount (INR),Rate Summary,Incentive Earned (INR)',
//     );
//     for (final r in rows) {
//       buffer.writeln([
//         AppFormat.csvCell(r.title),
//         AppFormat.csvCell(r.subtitle),
//         r.billCount,
//         r.qtySold,
//         r.salesAmount.toStringAsFixed(2),
//         AppFormat.csvCell(r.rateSummary),
//         r.incentiveEarned.toStringAsFixed(2),
//       ].join(','));
//     }
//     final totalIncentive =
//         rows.fold(0.0, (s, r) => s + r.incentiveEarned);
//     final totalSales = rows.fold(0.0, (s, r) => s + r.salesAmount);
//     buffer.writeln([
//       'TOTAL',
//       '',
//       '',
//       rows.fold(0, (s, r) => s + r.qtySold),
//       totalSales.toStringAsFixed(2),
//       '',
//       totalIncentive.toStringAsFixed(2),
//     ].join(','));
//     return buffer.toString();
//   }
// }
//
// class _RowAccumulator {
//   final String key;
//   final String title;
//   final String subtitle;
//   final Set<String> billIds = {};
//   final Set<String> seenItemBillKeys = {};
//   final Set<String> rateLabels = {};
//   int qtySold = 0;
//   double salesAmount = 0;
//   double incentiveEarned = 0;
//
//   _RowAccumulator({
//     required this.key,
//     required this.title,
//     required this.subtitle,
//   });
//
//   void add(IncentiveTransaction tx) {
//     billIds.add(tx.billId);
//     incentiveEarned += tx.amount;
//
//     final itemBillKey = '${tx.billId}_${tx.itemId ?? "bill"}_${tx.isReversal}';
//     if (!seenItemBillKeys.contains(itemBillKey)) {
//       seenItemBillKeys.add(itemBillKey);
//       if (tx.itemId != null) {
//         qtySold += tx.qty;
//         salesAmount += tx.salesAmount;
//       }
//     }
//
//     if (tx.rateApplied > 0) {
//       final label = tx.calcType == IncentiveCalcType.percentageOfSales
//           ? '${tx.rateApplied.toStringAsFixed(tx.rateApplied % 1 == 0 ? 0 : 1)}%'
//           : tx.calcType == IncentiveCalcType.fixedPerPiece
//               ? 'â‚¹${tx.rateApplied.toStringAsFixed(0)}/pc'
//               : 'â‚¹${tx.rateApplied.toStringAsFixed(0)}/bill';
//       rateLabels.add(label);
//     }
//   }
//
//   IncentiveReportRow toRow({required bool dedupeBillSales}) {
//     return IncentiveReportRow(
//       key: key,
//       title: title,
//       subtitle: subtitle,
//       billCount: billIds.length,
//       qtySold: qtySold,
//       salesAmount: salesAmount,
//       incentiveEarned: incentiveEarned,
//       rateSummary: rateLabels.isEmpty ? 'Mixed' : rateLabels.take(2).join(', '),
//     );
//   }
// }
