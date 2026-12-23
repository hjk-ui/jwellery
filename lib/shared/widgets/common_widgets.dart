// [LEGACY - COMMENTED OUT FOR PHASE 1 ADMIN PANEL]
// Kept for reference only; active Phase 1 Admin code lives in the new modular structure.
// import 'package:flutter/material.dart';
//
// import '../../core/theme/app_theme.dart';
// import '../../core/utils/formatters.dart';
// import '../../models/enums.dart';
//
// class KpiCard extends StatelessWidget {
//   final String label;
//   final String value;
//   final IconData icon;
//   final Color? accentColor;
//   final Color? bgColor;
//   final String? subtitle;
//   final VoidCallback? onTap;
//
//   const KpiCard({
//     super.key,
//     required this.label,
//     required this.value,
//     required this.icon,
//     this.accentColor,
//     this.bgColor,
//     this.subtitle,
//     this.onTap,
//   });
//
//   @override
//   Widget build(BuildContext context) {
//     final accent = accentColor ?? AppColors.emeraldDark;
//     final bg = bgColor ?? AppColors.emeraldSoft;
//
//     return Card(
//       child: InkWell(
//         onTap: onTap,
//         borderRadius: BorderRadius.circular(14),
//         child: Padding(
//           padding: const EdgeInsets.all(12),
//           child: Column(
//             crossAxisAlignment: CrossAxisAlignment.start,
//             mainAxisAlignment: MainAxisAlignment.spaceBetween,
//             children: [
//               Row(
//                 mainAxisAlignment: MainAxisAlignment.spaceBetween,
//                 children: [
//                   Expanded(
//                     child: Text(
//                       label,
//                       style: const TextStyle(
//                         fontSize: 12,
//                         color: AppColors.textSecondary,
//                         fontWeight: FontWeight.w500,
//                       ),
//                       maxLines: 1,
//                       overflow: TextOverflow.ellipsis,
//                     ),
//                   ),
//                   const SizedBox(width: 4),
//                   Container(
//                     width: 30,
//                     height: 30,
//                     decoration: BoxDecoration(
//                       color: bg,
//                       borderRadius: BorderRadius.circular(8),
//                     ),
//                     child: Icon(icon, size: 16, color: accent),
//                   ),
//                 ],
//               ),
//               FittedBox(
//                 fit: BoxFit.scaleDown,
//                 alignment: Alignment.centerLeft,
//                 child: Text(
//                   value,
//                   style: TextStyle(
//                     fontSize: 19,
//                     fontWeight: FontWeight.w800,
//                     color: accent == AppColors.goldDark
//                         ? AppColors.goldDark
//                         : AppColors.textPrimary,
//                   ),
//                   maxLines: 1,
//                 ),
//               ),
//               if (subtitle != null)
//                 Text(
//                   subtitle!,
//                   style: const TextStyle(
//                     fontSize: 11,
//                     color: AppColors.textMuted,
//                   ),
//                   maxLines: 1,
//                   overflow: TextOverflow.ellipsis,
//                 ),
//             ],
//           ),
//         ),
//       ),
//     );
//   }
// }
//
// class SectionHeader extends StatelessWidget {
//   final String title;
//   final String? actionLabel;
//   final VoidCallback? onAction;
//
//   const SectionHeader({
//     super.key,
//     required this.title,
//     this.actionLabel,
//     this.onAction,
//   });
//
//   @override
//   Widget build(BuildContext context) {
//     return Row(
//       mainAxisAlignment: MainAxisAlignment.spaceBetween,
//       children: [
//         Expanded(
//           child: Text(
//             title,
//             style: const TextStyle(
//               fontSize: 16,
//               fontWeight: FontWeight.w700,
//               color: AppColors.textPrimary,
//             ),
//             maxLines: 1,
//             overflow: TextOverflow.ellipsis,
//           ),
//         ),
//         if (actionLabel != null && onAction != null) ...[
//           const SizedBox(width: 8),
//           TextButton(
//             onPressed: onAction,
//             style: TextButton.styleFrom(
//               foregroundColor: AppColors.emeraldDark,
//               visualDensity: VisualDensity.compact,
//             ),
//             child: Text(
//               actionLabel!,
//               style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
//             ),
//           ),
//         ],
//       ],
//     );
//   }
// }
//
// class StatusBadge extends StatelessWidget {
//   final String label;
//   final Color color;
//   final Color bgColor;
//
//   const StatusBadge({
//     super.key,
//     required this.label,
//     required this.color,
//     required this.bgColor,
//   });
//
//   factory StatusBadge.forLead(LeadStatus status) {
//     return switch (status) {
//       LeadStatus.newLead => const StatusBadge(
//           label: 'New',
//           color: AppColors.info,
//           bgColor: AppColors.infoSoft,
//         ),
//       LeadStatus.assigned => const StatusBadge(
//           label: 'Assigned',
//           color: AppColors.emeraldDark,
//           bgColor: AppColors.emeraldSoft,
//         ),
//       LeadStatus.inProgress => const StatusBadge(
//           label: 'In Progress',
//           color: AppColors.goldDark,
//           bgColor: AppColors.goldSoft,
//         ),
//       LeadStatus.followUp => const StatusBadge(
//           label: 'Follow-up',
//           color: AppColors.warning,
//           bgColor: AppColors.warningSoft,
//         ),
//       LeadStatus.converted => const StatusBadge(
//           label: 'Converted',
//           color: AppColors.success,
//           bgColor: AppColors.successSoft,
//         ),
//       LeadStatus.lost => const StatusBadge(
//           label: 'Lost',
//           color: AppColors.danger,
//           bgColor: AppColors.dangerSoft,
//         ),
//     };
//   }
//
//   factory StatusBadge.forBill(BillStatus status) {
//     return switch (status) {
//       BillStatus.confirmed => const StatusBadge(
//           label: 'Confirmed',
//           color: AppColors.success,
//           bgColor: AppColors.successSoft,
//         ),
//       BillStatus.cancelled => const StatusBadge(
//           label: 'Cancelled',
//           color: AppColors.danger,
//           bgColor: AppColors.dangerSoft,
//         ),
//       BillStatus.returned => const StatusBadge(
//           label: 'Returned',
//           color: AppColors.warning,
//           bgColor: AppColors.warningSoft,
//         ),
//     };
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return Container(
//       padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
//       decoration: BoxDecoration(
//         color: bgColor,
//         borderRadius: BorderRadius.circular(8),
//       ),
//       child: Text(
//         label,
//         style: TextStyle(
//           color: color,
//           fontSize: 11.5,
//           fontWeight: FontWeight.w700,
//         ),
//       ),
//     );
//   }
// }
//
// class EmptyStateCard extends StatelessWidget {
//   final IconData icon;
//   final String title;
//   final String subtitle;
//   final String? buttonLabel;
//   final VoidCallback? onPressed;
//
//   const EmptyStateCard({
//     super.key,
//     required this.icon,
//     required this.title,
//     required this.subtitle,
//     this.buttonLabel,
//     this.onPressed,
//   });
//
//   @override
//   Widget build(BuildContext context) {
//     return Card(
//       child: Padding(
//         padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
//         child: Column(
//           mainAxisSize: MainAxisSize.min,
//           children: [
//             Container(
//               width: 56,
//               height: 56,
//               decoration: BoxDecoration(
//                 color: AppColors.emeraldSoft,
//                 borderRadius: BorderRadius.circular(16),
//               ),
//               child: Icon(icon, size: 28, color: AppColors.emeraldDark),
//             ),
//             const SizedBox(height: 12),
//             Text(
//               title,
//               style: const TextStyle(
//                 fontSize: 16,
//                 fontWeight: FontWeight.w700,
//                 color: AppColors.textPrimary,
//               ),
//               textAlign: TextAlign.center,
//             ),
//             const SizedBox(height: 4),
//             Text(
//               subtitle,
//               style: const TextStyle(
//                 fontSize: 13,
//                 color: AppColors.textSecondary,
//               ),
//               textAlign: TextAlign.center,
//             ),
//             if (buttonLabel != null && onPressed != null) ...[
//               const SizedBox(height: 16),
//               FilledButton.icon(
//                 onPressed: onPressed,
//                 icon: const Icon(Icons.add, size: 18),
//                 label: Text(buttonLabel!),
//               ),
//             ],
//           ],
//         ),
//       ),
//     );
//   }
// }
//
// class SalesBarPoint {
//   final String label;
//   final double value;
//   const SalesBarPoint({required this.label, required this.value});
// }
//
// class MiniSalesChart extends StatelessWidget {
//   final List<SalesBarPoint> points;
//   const MiniSalesChart({super.key, required this.points});
//
//   @override
//   Widget build(BuildContext context) {
//     final maxVal = points.fold(0.0, (m, p) => p.value > m ? p.value : m);
//     final safeMax = maxVal <= 0 ? 1000.0 : maxVal;
//
//     return Card(
//       child: Padding(
//         padding: const EdgeInsets.all(16),
//         child: Column(
//           crossAxisAlignment: CrossAxisAlignment.start,
//           children: [
//             Row(
//               mainAxisAlignment: MainAxisAlignment.spaceBetween,
//               children: [
//                 const Expanded(
//                   child: Text(
//                     '7-Day Sales Overview',
//                     style: TextStyle(
//                       fontSize: 15,
//                       fontWeight: FontWeight.w700,
//                       color: AppColors.textPrimary,
//                     ),
//                     maxLines: 1,
//                     overflow: TextOverflow.ellipsis,
//                   ),
//                 ),
//                 const SizedBox(width: 8),
//                 Text(
//                   'Peak: ${AppFormat.inrWhole(maxVal)}',
//                   style: const TextStyle(
//                     fontSize: 12,
//                     fontWeight: FontWeight.w600,
//                     color: AppColors.goldDark,
//                   ),
//                 ),
//               ],
//             ),
//             const SizedBox(height: 16),
//             SizedBox(
//               height: 130,
//               child: Row(
//                 crossAxisAlignment: CrossAxisAlignment.end,
//                 children: points.map((p) {
//                   final frac = (p.value / safeMax).clamp(0.0, 1.0);
//                   final isToday = p == points.last;
//                   return Expanded(
//                     child: Padding(
//                       padding: const EdgeInsets.symmetric(horizontal: 4),
//                       child: Column(
//                         mainAxisAlignment: MainAxisAlignment.end,
//                         children: [
//                           if (p.value > 0)
//                             Text(
//                               p.value >= 1000
//                                   ? '${(p.value / 1000).toStringAsFixed(p.value >= 10000 ? 0 : 1)}k'
//                                   : p.value.toStringAsFixed(0),
//                               style: TextStyle(
//                                 fontSize: 9.5,
//                                 fontWeight: FontWeight.w600,
//                                 color: isToday
//                                     ? AppColors.emeraldDark
//                                     : AppColors.textMuted,
//                               ),
//                             ),
//                           const SizedBox(height: 4),
//                           AnimatedContainer(
//                             duration: const Duration(milliseconds: 300),
//                             height: (frac * 86).clamp(6.0, 86.0),
//                             decoration: BoxDecoration(
//                               color: isToday
//                                   ? AppColors.gold
//                                   : (p.value > 0
//                                       ? AppColors.emeraldDark
//                                       : AppColors.surfaceAlt),
//                               borderRadius: BorderRadius.circular(6),
//                             ),
//                           ),
//                           const SizedBox(height: 6),
//                           Text(
//                             p.label,
//                             style: TextStyle(
//                               fontSize: 10.5,
//                               fontWeight: isToday
//                                   ? FontWeight.w700
//                                   : FontWeight.w500,
//                               color: isToday
//                                   ? AppColors.emeraldDark
//                                   : AppColors.textSecondary,
//                             ),
//                           ),
//                         ],
//                       ),
//                     ),
//                   );
//                 }).toList(),
//               ),
//             ),
//           ],
//         ),
//       ),
//     );
//   }
// }
