// [LEGACY - COMMENTED OUT FOR PHASE 1 ADMIN PANEL]
// Kept for reference only; active Phase 1 Admin code lives in the new modular structure.
// import 'package:flutter/material.dart';
// import 'package:flutter_riverpod/flutter_riverpod.dart';
//
// import '../../core/services/report_engine.dart';
// import '../../core/theme/app_theme.dart';
// import '../../core/utils/formatters.dart';
// import '../../models/enums.dart';
// import '../../providers/app_provider.dart';
// import '../../shared/widgets/common_widgets.dart';
// import '../billing/bill_detail_screen.dart';
// import '../leads/lead_form_screen.dart';
// import '../masters/inventory_screen.dart';
// import '../masters/teams_screen.dart';
//
// class DashboardScreen extends ConsumerWidget {
//   const DashboardScreen({super.key});
//
//   @override
//   Widget build(BuildContext context, WidgetRef ref) {
//     final state = ref.watch(appStateProvider);
//     final user = state.activeEmployee;
//     final now = DateTime.now();
//
//     final todayRange = DateRangeValue.forPreset(DateFilterPreset.today, now: now);
//     final todaySummary = ReportEngine.computeSalesSummary(
//       bills: state.bills,
//       transactions: state.incentiveTransactions,
//       range: todayRange,
//     );
//
//     final pendingTotal = state.bills
//         .where((b) => b.status == BillStatus.confirmed)
//         .fold(0.0, (s, b) => s + b.amountDue);
//
//     final activeLeads = state.leads
//         .where((l) =>
//             l.status != LeadStatus.converted && l.status != LeadStatus.lost)
//         .length;
//     final convertedLeads =
//         state.leads.where((l) => l.status == LeadStatus.converted).length;
//
//     final lowStockVariants = state.variants
//         .where((v) => v.active && v.stockQty <= state.settings.lowStockThreshold)
//         .toList();
//
//     // 7-day sales chart points
//     final chartPoints = List.generate(7, (idx) {
//       final day = now.subtract(Duration(days: 6 - idx));
//       final daySales = state.bills
//           .where((b) =>
//               b.status == BillStatus.confirmed &&
//               AppFormat.isSameDay(b.createdAt, day))
//           .fold(0.0, (s, b) => s + b.grandTotal);
//       return SalesBarPoint(
//         label: idx == 6 ? 'Today' : AppFormat.dateShort(day).split(' ').first,
//         value: daySales,
//       );
//     });
//
//     // Team-wise sales (all confirmed bills)
//     final teamTotals = <String, ({double sales, int bills, double incentive})>{};
//     for (final b in state.bills.where((b) => b.status == BillStatus.confirmed)) {
//       final tName = b.assignment.teamName ?? 'Unassigned';
//       final prev = teamTotals[tName] ?? (sales: 0.0, bills: 0, incentive: 0.0);
//       teamTotals[tName] = (
//         sales: prev.sales + b.grandTotal,
//         bills: prev.bills + 1,
//         incentive: prev.incentive,
//       );
//     }
//     for (final tx in state.incentiveTransactions) {
//       final tName = tx.teamName;
//       final prev = teamTotals[tName] ?? (sales: 0.0, bills: 0, incentive: 0.0);
//       teamTotals[tName] = (
//         sales: prev.sales,
//         bills: prev.bills,
//         incentive: prev.incentive + tx.amount,
//       );
//     }
//
//     final recentBills = state.bills.take(5).toList();
//
//     return Scaffold(
//       body: CustomScrollView(
//         slivers: [
//           // Brand Header
//           SliverAppBar(
//             expandedHeight: 112,
//             floating: false,
//             pinned: true,
//             backgroundColor: AppColors.emeraldDark,
//             flexibleSpace: FlexibleSpaceBar(
//               background: Container(
//                 decoration: const BoxDecoration(
//                   gradient: LinearGradient(
//                     colors: [AppColors.emeraldDark, AppColors.emerald],
//                     begin: Alignment.topLeft,
//                     end: Alignment.bottomRight,
//                   ),
//                 ),
//                 child: SafeArea(
//                   bottom: false,
//                   child: Padding(
//                     padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
//                     child: Column(
//                       crossAxisAlignment: CrossAxisAlignment.start,
//                       mainAxisAlignment: MainAxisAlignment.end,
//                       children: [
//                     Row(
//                       children: [
//                         Container(
//                           width: 38,
//                           height: 38,
//                           decoration: BoxDecoration(
//                             color: AppColors.gold,
//                             borderRadius: BorderRadius.circular(10),
//                           ),
//                           child: const Icon(
//                             Icons.diamond_rounded,
//                             color: AppColors.emeraldDark,
//                             size: 22,
//                           ),
//                         ),
//                         const SizedBox(width: 10),
//                         Expanded(
//                           child: Column(
//                             crossAxisAlignment: CrossAxisAlignment.start,
//                             children: [
//                               Text(
//                                 state.settings.businessName.toUpperCase(),
//                                 style: const TextStyle(
//                                   color: Colors.white,
//                                   fontSize: 17,
//                                   fontWeight: FontWeight.w800,
//                                   letterSpacing: 0.6,
//                                 ),
//                                 maxLines: 1,
//                                 overflow: TextOverflow.ellipsis,
//                               ),
//                               Text(
//                                 '${state.settings.fullAddress}  â€¢  Asli Bill',
//                                 style: const TextStyle(
//                                   color: AppColors.goldSoft,
//                                   fontSize: 11.5,
//                                 ),
//                                 maxLines: 1,
//                                 overflow: TextOverflow.ellipsis,
//                               ),
//                             ],
//                           ),
//                         ),
//                         if (user != null)
//                           InkWell(
//                             onTap: () => ref
//                                 .read(appStateProvider.notifier)
//                                 .logout(),
//                             borderRadius: BorderRadius.circular(20),
//                             child: Container(
//                               padding: const EdgeInsets.symmetric(
//                                 horizontal: 10,
//                                 vertical: 6,
//                               ),
//                               decoration: BoxDecoration(
//                                 color: Colors.white.withValues(alpha: 0.14),
//                                 borderRadius: BorderRadius.circular(20),
//                                 border: Border.all(
//                                   color: AppColors.gold.withValues(alpha: 0.5),
//                                 ),
//                               ),
//                               child: Row(
//                                 mainAxisSize: MainAxisSize.min,
//                                 children: [
//                                   Text(
//                                     user.name.split(' ').first,
//                                     style: const TextStyle(
//                                       color: Colors.white,
//                                       fontSize: 12,
//                                       fontWeight: FontWeight.w600,
//                                     ),
//                                   ),
//                                   const SizedBox(width: 4),
//                                   const Icon(
//                                     Icons.logout,
//                                     size: 14,
//                                     color: AppColors.goldSoft,
//                                   ),
//                                 ],
//                               ),
//                             ),
//                           ),
//                       ],
//                     ),
//                   ],
//                 ),
//                   ),
//                 ),
//               ),
//             ),
//           ),
//
//           SliverPadding(
//             padding: const EdgeInsets.all(14),
//             sliver: SliverList(
//               delegate: SliverChildListDelegate([
//                 // Quick Action Bar
//                 Wrap(
//                   spacing: 10,
//                   runSpacing: 10,
//                   children: [
//                     _QuickActionChip(
//                       icon: Icons.person_add_alt_1_rounded,
//                       label: 'New Walk-in',
//                       primary: true,
//                       onTap: () => Navigator.of(context).push(
//                         MaterialPageRoute(
//                           builder: (_) => const LeadFormScreen(),
//                         ),
//                       ),
//                     ),
//                     _QuickActionChip(
//                       icon: Icons.receipt_long_rounded,
//                       label: 'Quick Bill',
//                       gold: true,
//                       onTap: () =>
//                           ref.read(navIndexProvider.notifier).setIndex(2),
//                     ),
//                     _QuickActionChip(
//                       icon: Icons.bar_chart_rounded,
//                       label: 'Incentives',
//                       onTap: () {
//                         ref
//                             .read(selectedReportTypeProvider.notifier)
//                             .setType(ReportType.allEmployeesWise);
//                         ref.read(navIndexProvider.notifier).setIndex(3);
//                       },
//                     ),
//                     _QuickActionChip(
//                       icon: Icons.inventory_2_outlined,
//                       label: 'Inventory',
//                       onTap: () => Navigator.of(context).push(
//                         MaterialPageRoute(
//                           builder: (_) => const InventoryScreen(),
//                         ),
//                       ),
//                     ),
//                   ],
//                 ),
//                 const SizedBox(height: 16),
//
//                 // KPI Grid
//                 LayoutBuilder(
//                   builder: (context, constraints) {
//                     final cols = constraints.maxWidth >= 680 ? 4 : 2;
//                     return GridView.count(
//                       crossAxisCount: cols,
//                       shrinkWrap: true,
//                       physics: const NeverScrollableScrollPhysics(),
//                       crossAxisSpacing: 10,
//                       mainAxisSpacing: 10,
//                       childAspectRatio: cols == 4 ? 1.25 : 1.38,
//                       children: [
//                         KpiCard(
//                           label: "Today's Sales",
//                           value: AppFormat.inrWhole(todaySummary.grossSales),
//                           subtitle: '${todaySummary.billCount} bills today',
//                           icon: Icons.currency_rupee_rounded,
//                           accentColor: AppColors.emeraldDark,
//                           bgColor: AppColors.emeraldSoft,
//                           onTap: () =>
//                               ref.read(navIndexProvider.notifier).setIndex(2),
//                         ),
//                         KpiCard(
//                           label: "Today's Incentives",
//                           value:
//                               AppFormat.inrExact(todaySummary.totalIncentives),
//                           subtitle: 'Auto-calculated',
//                           icon: Icons.workspace_premium_rounded,
//                           accentColor: AppColors.goldDark,
//                           bgColor: AppColors.goldSoft,
//                           onTap: () =>
//                               ref.read(navIndexProvider.notifier).setIndex(3),
//                         ),
//                         KpiCard(
//                           label: 'Open Leads',
//                           value: '$activeLeads',
//                           subtitle: '$convertedLeads converted total',
//                           icon: Icons.people_outline_rounded,
//                           accentColor: AppColors.info,
//                           bgColor: AppColors.infoSoft,
//                           onTap: () =>
//                               ref.read(navIndexProvider.notifier).setIndex(1),
//                         ),
//                         KpiCard(
//                           label: 'Pending Payments',
//                           value: AppFormat.inrWhole(pendingTotal),
//                           subtitle: 'Due on active bills',
//                           icon: Icons.pending_actions_rounded,
//                           accentColor: pendingTotal > 0
//                               ? AppColors.warning
//                               : AppColors.success,
//                           bgColor: pendingTotal > 0
//                               ? AppColors.warningSoft
//                               : AppColors.successSoft,
//                           onTap: () =>
//                               ref.read(navIndexProvider.notifier).setIndex(2),
//                         ),
//                       ],
//                     );
//                   },
//                 ),
//                 const SizedBox(height: 16),
//
//                 // 7-Day Sales Chart
//                 MiniSalesChart(points: chartPoints),
//                 const SizedBox(height: 16),
//
//                 // Low Stock Alert
//                 if (lowStockVariants.isNotEmpty) ...[
//                   SectionHeader(
//                     title: 'Low Stock Alerts (${lowStockVariants.length})',
//                     actionLabel: 'Manage',
//                     onAction: () => Navigator.of(context).push(
//                       MaterialPageRoute(
//                         builder: (_) => const InventoryScreen(),
//                       ),
//                     ),
//                   ),
//                   const SizedBox(height: 6),
//                   SizedBox(
//                     height: 82,
//                     child: ListView.separated(
//                       scrollDirection: Axis.horizontal,
//                       itemCount: lowStockVariants.length,
//                       separatorBuilder: (_, _) => const SizedBox(width: 10),
//                       itemBuilder: (context, idx) {
//                         final v = lowStockVariants[idx];
//                         final item = state.findItem(v.itemId);
//                         return Container(
//                           width: 210,
//                           padding: const EdgeInsets.all(12),
//                           decoration: BoxDecoration(
//                             color: AppColors.warningSoft,
//                             borderRadius: BorderRadius.circular(12),
//                             border: Border.all(
//                               color: AppColors.warning.withValues(alpha: 0.35),
//                             ),
//                           ),
//                           child: Row(
//                             children: [
//                               const Icon(
//                                 Icons.warning_amber_rounded,
//                                 color: AppColors.warning,
//                               ),
//                               const SizedBox(width: 10),
//                               Expanded(
//                                 child: Column(
//                                   crossAxisAlignment: CrossAxisAlignment.start,
//                                   mainAxisAlignment: MainAxisAlignment.center,
//                                   children: [
//                                     Text(
//                                       item?.name ?? 'Item',
//                                       style: const TextStyle(
//                                         fontWeight: FontWeight.w700,
//                                         fontSize: 13.5,
//                                         color: AppColors.textPrimary,
//                                       ),
//                                       overflow: TextOverflow.ellipsis,
//                                     ),
//                                     Text(
//                                       v.name,
//                                       style: const TextStyle(
//                                         fontSize: 11.5,
//                                         color: AppColors.textSecondary,
//                                       ),
//                                       overflow: TextOverflow.ellipsis,
//                                     ),
//                                     Text(
//                                       'Only ${v.stockQty} left',
//                                       style: const TextStyle(
//                                         fontSize: 11.5,
//                                         fontWeight: FontWeight.w700,
//                                         color: AppColors.warning,
//                                       ),
//                                     ),
//                                   ],
//                                 ),
//                               ),
//                             ],
//                           ),
//                         );
//                       },
//                     ),
//                   ),
//                   const SizedBox(height: 16),
//                 ],
//
//                 // Team-wise Summary
//                 SectionHeader(
//                   title: 'Team-wise Sales Summary',
//                   actionLabel: 'Teams',
//                   onAction: () => Navigator.of(context).push(
//                     MaterialPageRoute(builder: (_) => const TeamsScreen()),
//                   ),
//                 ),
//                 const SizedBox(height: 6),
//                 ...teamTotals.entries.map((entry) {
//                   return Padding(
//                     padding: const EdgeInsets.only(bottom: 8),
//                     child: Card(
//                       child: ListTile(
//                         leading: CircleAvatar(
//                           backgroundColor: AppColors.emeraldSoft,
//                           child: const Icon(
//                             Icons.groups_rounded,
//                             color: AppColors.emeraldDark,
//                           ),
//                         ),
//                         title: Text(
//                           entry.key,
//                           style: const TextStyle(fontWeight: FontWeight.w700),
//                         ),
//                         subtitle: Text(
//                           '${entry.value.bills} bills  â€¢  Incentives: ${AppFormat.inrExact(entry.value.incentive)}',
//                           style: const TextStyle(fontSize: 12.5),
//                         ),
//                         trailing: Text(
//                           AppFormat.inrWhole(entry.value.sales),
//                           style: const TextStyle(
//                             fontWeight: FontWeight.w800,
//                             fontSize: 15,
//                             color: AppColors.emeraldDark,
//                           ),
//                         ),
//                         onTap: () {
//                           ref
//                               .read(selectedReportTypeProvider.notifier)
//                               .setType(ReportType.teamWise);
//                           ref.read(navIndexProvider.notifier).setIndex(3);
//                         },
//                       ),
//                     ),
//                   );
//                 }),
//                 const SizedBox(height: 10),
//
//                 // Recent Bills
//                 SectionHeader(
//                   title: 'Recent Bills',
//                   actionLabel: 'View All',
//                   onAction: () =>
//                       ref.read(navIndexProvider.notifier).setIndex(2),
//                 ),
//                 const SizedBox(height: 6),
//                 ...recentBills.map((bill) {
//                   return Padding(
//                     padding: const EdgeInsets.only(bottom: 8),
//                     child: Card(
//                       child: ListTile(
//                         leading: CircleAvatar(
//                           backgroundColor: AppColors.goldSoft,
//                           child: const Icon(
//                             Icons.receipt_outlined,
//                             color: AppColors.goldDark,
//                             size: 20,
//                           ),
//                         ),
//                         title: Row(
//                           children: [
//                             Text(
//                               bill.invoiceNo,
//                               style: const TextStyle(
//                                 fontWeight: FontWeight.w700,
//                                 fontSize: 14,
//                               ),
//                             ),
//                             const SizedBox(width: 8),
//                             StatusBadge.forBill(bill.status),
//                           ],
//                         ),
//                         subtitle: Text(
//                           '${bill.customerName}  â€¢  ${bill.totalQty} items  â€¢  ${AppFormat.dateShort(bill.createdAt)}',
//                           style: const TextStyle(fontSize: 12.5),
//                         ),
//                         trailing: Column(
//                           mainAxisAlignment: MainAxisAlignment.center,
//                           crossAxisAlignment: CrossAxisAlignment.end,
//                           children: [
//                             Text(
//                               AppFormat.inrWhole(bill.grandTotal),
//                               style: const TextStyle(
//                                 fontWeight: FontWeight.w800,
//                                 fontSize: 14.5,
//                                 color: AppColors.textPrimary,
//                               ),
//                             ),
//                             if (bill.amountDue > 0)
//                               Text(
//                                 'Due ${AppFormat.inrWhole(bill.amountDue)}',
//                                 style: const TextStyle(
//                                   fontSize: 11,
//                                   fontWeight: FontWeight.w700,
//                                   color: AppColors.warning,
//                                 ),
//                               ),
//                           ],
//                         ),
//                         onTap: () => Navigator.of(context).push(
//                           MaterialPageRoute(
//                             builder: (_) => BillDetailScreen(billId: bill.id),
//                           ),
//                         ),
//                       ),
//                     ),
//                   );
//                 }),
//                 const SizedBox(height: 24),
//               ]),
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }
//
// class _QuickActionChip extends StatelessWidget {
//   final IconData icon;
//   final String label;
//   final VoidCallback onTap;
//   final bool primary;
//   final bool gold;
//
//   const _QuickActionChip({
//     required this.icon,
//     required this.label,
//     required this.onTap,
//     this.primary = false,
//     this.gold = false,
//   });
//
//   @override
//   Widget build(BuildContext context) {
//     final bg = primary
//         ? AppColors.emeraldDark
//         : gold
//             ? AppColors.goldSoft
//             : AppColors.surface;
//     final fg = primary
//         ? Colors.white
//         : gold
//             ? AppColors.goldDark
//             : AppColors.emeraldDark;
//     final border = primary
//         ? AppColors.emeraldDark
//         : gold
//             ? AppColors.gold
//             : AppColors.border;
//
//     return Material(
//       color: bg,
//       borderRadius: BorderRadius.circular(12),
//       child: InkWell(
//         onTap: onTap,
//         borderRadius: BorderRadius.circular(12),
//         child: Container(
//           padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
//           decoration: BoxDecoration(
//             borderRadius: BorderRadius.circular(12),
//             border: Border.all(color: border),
//           ),
//           child: Row(
//             mainAxisSize: MainAxisSize.min,
//             children: [
//               Icon(icon, size: 18, color: fg),
//               const SizedBox(width: 7),
//               Text(
//                 label,
//                 style: TextStyle(
//                   color: fg,
//                   fontWeight: FontWeight.w700,
//                   fontSize: 13.5,
//                 ),
//               ),
//             ],
//           ),
//         ),
//       ),
//     );
//   }
// }
