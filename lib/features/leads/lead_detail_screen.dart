// [LEGACY - COMMENTED OUT FOR PHASE 1 ADMIN PANEL]
// Kept for reference only; active Phase 1 Admin code lives in the new modular structure.
// import 'package:flutter/material.dart';
// import 'package:flutter_riverpod/flutter_riverpod.dart';
//
// import '../../core/theme/app_theme.dart';
// import '../../core/utils/formatters.dart';
// import '../../models/enums.dart';
// import '../../providers/app_provider.dart';
// import '../../shared/widgets/common_widgets.dart';
// import '../billing/bill_detail_screen.dart';
// import 'lead_form_screen.dart';
//
// class LeadDetailScreen extends ConsumerStatefulWidget {
//   final String leadId;
//   const LeadDetailScreen({super.key, required this.leadId});
//
//   @override
//   ConsumerState<LeadDetailScreen> createState() => _LeadDetailScreenState();
// }
//
// class _LeadDetailScreenState extends ConsumerState<LeadDetailScreen> {
//   final _noteCtrl = TextEditingController();
//
//   @override
//   void dispose() {
//     _noteCtrl.dispose();
//     super.dispose();
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     final state = ref.watch(appStateProvider);
//     final lead = state.findLead(widget.leadId);
//     if (lead == null) {
//       return Scaffold(
//         appBar: AppBar(title: const Text('Lead Detail')),
//         body: const Center(child: Text('Lead not found.')),
//       );
//     }
//
//     final linkedBills =
//         state.bills.where((b) => lead.billIds.contains(b.id)).toList();
//
//     return Scaffold(
//       appBar: AppBar(
//         title: Text('${lead.leadNo} â€¢ ${lead.customerName}'),
//         actions: [
//           IconButton(
//             icon: const Icon(Icons.edit_outlined),
//             onPressed: () => Navigator.of(context).push(
//               MaterialPageRoute(
//                 builder: (_) => LeadFormScreen(existingLead: lead),
//               ),
//             ),
//           ),
//         ],
//       ),
//       body: ListView(
//         padding: const EdgeInsets.all(14),
//         children: [
//           Card(
//             child: Padding(
//               padding: const EdgeInsets.all(14),
//               child: Column(
//                 crossAxisAlignment: CrossAxisAlignment.start,
//                 children: [
//                   Row(
//                     children: [
//                       StatusBadge.forLead(lead.status),
//                       const Spacer(),
//                       Text(
//                         AppFormat.dateTime(lead.createdAt),
//                         style: const TextStyle(
//                           fontSize: 11.5,
//                           color: AppColors.textMuted,
//                         ),
//                       ),
//                     ],
//                   ),
//                   const SizedBox(height: 10),
//                   Text(
//                     lead.customerName,
//                     style: const TextStyle(
//                       fontSize: 19,
//                       fontWeight: FontWeight.w800,
//                     ),
//                   ),
//                   Text(
//                     lead.customerPhone,
//                     style: const TextStyle(
//                       fontSize: 14,
//                       color: AppColors.textSecondary,
//                     ),
//                   ),
//                   if (lead.customerAddress.isNotEmpty)
//                     Text(
//                       lead.customerAddress,
//                       style: const TextStyle(
//                         fontSize: 13,
//                         color: AppColors.textSecondary,
//                       ),
//                     ),
//                   const SizedBox(height: 10),
//                   Wrap(
//                     spacing: 8,
//                     runSpacing: 6,
//                     children: lead.requirements
//                         .map(
//                           (r) => Chip(
//                             label: Text(r),
//                             backgroundColor: AppColors.goldSoft,
//                             side: BorderSide(
//                               color: AppColors.gold.withValues(alpha: 0.4),
//                             ),
//                           ),
//                         )
//                         .toList(),
//                   ),
//                   const SizedBox(height: 12),
//                   Row(
//                     children: [
//                       Expanded(
//                         child: FilledButton.icon(
//                           onPressed: () {
//                             ref
//                                 .read(quickBillLeadIdProvider.notifier)
//                                 .selectLead(lead.id);
//                             ref.read(navIndexProvider.notifier).setIndex(2);
//                             Navigator.of(context).pop();
//                           },
//                           icon: const Icon(Icons.receipt_long_rounded),
//                           label: Text(
//                             lead.status == LeadStatus.converted
//                                 ? 'Create Another Bill'
//                                 : 'Convert to Bill',
//                           ),
//                         ),
//                       ),
//                     ],
//                   ),
//                 ],
//               ),
//             ),
//           ),
//           const SizedBox(height: 12),
//
//           // Status Quick Switch
//           Card(
//             child: Padding(
//               padding: const EdgeInsets.all(14),
//               child: Column(
//                 crossAxisAlignment: CrossAxisAlignment.start,
//                 children: [
//                   const Text(
//                     'Update Lead Status',
//                     style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
//                   ),
//                   const SizedBox(height: 8),
//                   Wrap(
//                     spacing: 8,
//                     runSpacing: 8,
//                     children: LeadStatus.values.map((s) {
//                       final active = lead.status == s;
//                       return ChoiceChip(
//                         label: Text(s.label),
//                         selected: active,
//                         onSelected: (_) => ref
//                             .read(appStateProvider.notifier)
//                             .updateLeadStatus(lead.id, s),
//                       );
//                     }).toList(),
//                   ),
//                 ],
//               ),
//             ),
//           ),
//           const SizedBox(height: 12),
//
//           // Team Assignment Snapshot
//           Card(
//             child: Padding(
//               padding: const EdgeInsets.all(14),
//               child: Column(
//                 crossAxisAlignment: CrossAxisAlignment.start,
//                 children: [
//                   Text(
//                     'Assigned Team: ${lead.assignment.teamName ?? "Unassigned"}',
//                     style: const TextStyle(
//                       fontWeight: FontWeight.w700,
//                       fontSize: 14.5,
//                       color: AppColors.emeraldDark,
//                     ),
//                   ),
//                   const SizedBox(height: 10),
//                   _RoleRow('Incharge', lead.assignment.inchargeName),
//                   _RoleRow('Consultant', lead.assignment.consultantName),
//                   _RoleRow('Salesman', lead.assignment.salesmanName),
//                   _RoleRow('Helper', lead.assignment.helperName),
//                   _RoleRow('Assembler', lead.assignment.assemblerName),
//                   if (lead.assignment.receptionistName != null)
//                     _RoleRow('Receptionist', lead.assignment.receptionistName),
//                 ],
//               ),
//             ),
//           ),
//
//           if (linkedBills.isNotEmpty) ...[
//             const SizedBox(height: 12),
//             Card(
//               child: Padding(
//                 padding: const EdgeInsets.all(14),
//                 child: Column(
//                   crossAxisAlignment: CrossAxisAlignment.start,
//                   children: [
//                     const Text(
//                       'Linked Invoices',
//                       style: TextStyle(
//                         fontWeight: FontWeight.w700,
//                         fontSize: 14.5,
//                       ),
//                     ),
//                     const SizedBox(height: 6),
//                     ...linkedBills.map(
//                       (b) => ListTile(
//                         contentPadding: EdgeInsets.zero,
//                         leading: const Icon(
//                           Icons.receipt_long_rounded,
//                           color: AppColors.emeraldDark,
//                         ),
//                         title: Text(
//                           '${b.invoiceNo} â€” ${AppFormat.inrWhole(b.grandTotal)}',
//                           style: const TextStyle(fontWeight: FontWeight.w700),
//                         ),
//                         subtitle: Text(AppFormat.dateTime(b.createdAt)),
//                         trailing: StatusBadge.forBill(b.status),
//                         onTap: () => Navigator.of(context).push(
//                           MaterialPageRoute(
//                             builder: (_) => BillDetailScreen(billId: b.id),
//                           ),
//                         ),
//                       ),
//                     ),
//                   ],
//                 ),
//               ),
//             ),
//           ],
//
//           const SizedBox(height: 12),
//           Card(
//             child: Padding(
//               padding: const EdgeInsets.all(14),
//               child: Column(
//                 crossAxisAlignment: CrossAxisAlignment.start,
//                 children: [
//                   const Text(
//                     'Follow-up Notes',
//                     style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
//                   ),
//                   const SizedBox(height: 10),
//                   Row(
//                     children: [
//                       Expanded(
//                         child: TextField(
//                           controller: _noteCtrl,
//                           decoration: const InputDecoration(
//                             hintText: 'Add follow-up note...',
//                           ),
//                         ),
//                       ),
//                       const SizedBox(width: 8),
//                       FilledButton(
//                         onPressed: () {
//                           final text = _noteCtrl.text.trim();
//                           if (text.isEmpty) return;
//                           ref
//                               .read(appStateProvider.notifier)
//                               .addLeadNote(lead.id, text);
//                           _noteCtrl.clear();
//                         },
//                         child: const Text('Add'),
//                       ),
//                     ],
//                   ),
//                   const SizedBox(height: 12),
//                   if (lead.notes.isEmpty)
//                     const Text(
//                       'No follow-up notes yet.',
//                       style: TextStyle(color: AppColors.textMuted),
//                     )
//                   else
//                     ...lead.notes.map(
//                       (n) => Container(
//                         width: double.infinity,
//                         margin: const EdgeInsets.only(bottom: 8),
//                         padding: const EdgeInsets.all(10),
//                         decoration: BoxDecoration(
//                           color: AppColors.surfaceAlt,
//                           borderRadius: BorderRadius.circular(10),
//                         ),
//                         child: Column(
//                           crossAxisAlignment: CrossAxisAlignment.start,
//                           children: [
//                             Text(n.note),
//                             const SizedBox(height: 4),
//                             Text(
//                               '${n.addedBy} â€¢ ${AppFormat.dateTime(n.createdAt)}',
//                               style: const TextStyle(
//                                 fontSize: 11,
//                                 color: AppColors.textMuted,
//                               ),
//                             ),
//                           ],
//                         ),
//                       ),
//                     ),
//                 ],
//               ),
//             ),
//           ),
//           const SizedBox(height: 24),
//         ],
//       ),
//     );
//   }
// }
//
// class _RoleRow extends StatelessWidget {
//   final String role;
//   final String? name;
//   const _RoleRow(this.role, this.name);
//
//   @override
//   Widget build(BuildContext context) {
//     return Padding(
//       padding: const EdgeInsets.symmetric(vertical: 4),
//       child: Row(
//         children: [
//           SizedBox(
//             width: 110,
//             child: Text(
//               role,
//               style: const TextStyle(
//                 color: AppColors.textSecondary,
//                 fontWeight: FontWeight.w500,
//               ),
//             ),
//           ),
//           Text(
//             name ?? 'Not Assigned',
//             style: TextStyle(
//               fontWeight: FontWeight.w700,
//               color:
//                   name != null ? AppColors.textPrimary : AppColors.textMuted,
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }
