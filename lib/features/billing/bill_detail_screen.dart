// [LEGACY - COMMENTED OUT FOR PHASE 1 ADMIN PANEL]
// Kept for reference only; active Phase 1 Admin code lives in the new modular structure.
// import 'package:flutter/material.dart';
// import 'package:flutter_riverpod/flutter_riverpod.dart';
//
// import '../../core/services/pdf_service.dart';
// import '../../core/theme/app_theme.dart';
// import '../../core/utils/formatters.dart';
// import '../../models/enums.dart';
// import '../../providers/app_provider.dart';
// import '../../shared/widgets/common_widgets.dart';
//
// class BillDetailScreen extends ConsumerWidget {
//   final String billId;
//   const BillDetailScreen({super.key, required this.billId});
//
//   @override
//   Widget build(BuildContext context, WidgetRef ref) {
//     final state = ref.watch(appStateProvider);
//     final bill = state.findBill(billId);
//     if (bill == null) {
//       return Scaffold(
//         appBar: AppBar(title: const Text('Invoice')),
//         body: const Center(child: Text('Invoice not found.')),
//       );
//     }
//
//     final incentives = state.incentiveTransactions
//         .where((t) => t.billId == bill.id)
//         .toList();
//     final canCancel =
//         ref.read(appStateProvider.notifier).can(AppPermission.cancelBills);
//
//     return Scaffold(
//       appBar: AppBar(
//         title: Text(bill.invoiceNo),
//         actions: [
//           IconButton(
//             tooltip: 'Print / PDF',
//             icon: const Icon(Icons.print_rounded),
//             onPressed: () => PdfService.printOrShareInvoice(
//               bill: bill,
//               settings: state.settings,
//             ),
//           ),
//           IconButton(
//             tooltip: 'Share PDF',
//             icon: const Icon(Icons.share_rounded),
//             onPressed: () => PdfService.shareInvoicePdf(
//               bill: bill,
//               settings: state.settings,
//             ),
//           ),
//         ],
//       ),
//       body: ListView(
//         padding: const EdgeInsets.all(14),
//         children: [
//           // Branded Invoice Header Card
//           Container(
//             padding: const EdgeInsets.all(16),
//             decoration: BoxDecoration(
//               color: AppColors.emeraldDark,
//               borderRadius: BorderRadius.circular(14),
//             ),
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 Row(
//                   children: [
//                     Expanded(
//                       child: Column(
//                         crossAxisAlignment: CrossAxisAlignment.start,
//                         children: [
//                           Text(
//                             state.settings.businessName.toUpperCase(),
//                             style: const TextStyle(
//                               color: Colors.white,
//                               fontSize: 17,
//                               fontWeight: FontWeight.w800,
//                             ),
//                           ),
//                           Text(
//                             state.settings.fullAddress,
//                             style: const TextStyle(
//                               color: AppColors.goldSoft,
//                               fontSize: 12,
//                             ),
//                           ),
//                           Text(
//                             'GSTIN: ${state.settings.gstin}',
//                             style: const TextStyle(
//                               color: Colors.white70,
//                               fontSize: 11.5,
//                             ),
//                           ),
//                         ],
//                       ),
//                     ),
//                     StatusBadge.forBill(bill.status),
//                   ],
//                 ),
//                 const SizedBox(height: 12),
//                 const Divider(color: Colors.white24),
//                 const SizedBox(height: 8),
//                 Row(
//                   mainAxisAlignment: MainAxisAlignment.spaceBetween,
//                   children: [
//                     Column(
//                       crossAxisAlignment: CrossAxisAlignment.start,
//                       children: [
//                         Text(
//                           bill.customerName,
//                           style: const TextStyle(
//                             color: Colors.white,
//                             fontWeight: FontWeight.w700,
//                             fontSize: 15,
//                           ),
//                         ),
//                         Text(
//                           bill.customerPhone,
//                           style: const TextStyle(
//                             color: Colors.white70,
//                             fontSize: 12.5,
//                           ),
//                         ),
//                       ],
//                     ),
//                     Column(
//                       crossAxisAlignment: CrossAxisAlignment.end,
//                       children: [
//                         Text(
//                           bill.invoiceNo,
//                           style: const TextStyle(
//                             color: AppColors.goldBright,
//                             fontWeight: FontWeight.w800,
//                             fontSize: 15,
//                           ),
//                         ),
//                         Text(
//                           AppFormat.dateTime(bill.createdAt),
//                           style: const TextStyle(
//                             color: Colors.white70,
//                             fontSize: 11.5,
//                           ),
//                         ),
//                       ],
//                     ),
//                   ],
//                 ),
//               ],
//             ),
//           ),
//           const SizedBox(height: 12),
//
//           // Share / Print Actions
//           Row(
//             children: [
//               Expanded(
//                 child: OutlinedButton.icon(
//                   onPressed: () => PdfService.printOrShareInvoice(
//                     bill: bill,
//                     settings: state.settings,
//                   ),
//                   icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
//                   label: const Text('PDF / Print'),
//                 ),
//               ),
//               const SizedBox(width: 10),
//               Expanded(
//                 child: FilledButton.icon(
//                   onPressed: () async {
//                     final ok = await PdfService.openWhatsAppSummary(
//                       bill: bill,
//                       settings: state.settings,
//                     );
//                     if (!ok && context.mounted) {
//                       ScaffoldMessenger.of(context).showSnackBar(
//                         const SnackBar(
//                           content: Text(
//                             'WhatsApp not available; sharing PDF instead.',
//                           ),
//                         ),
//                       );
//                       await PdfService.shareInvoicePdf(
//                         bill: bill,
//                         settings: state.settings,
//                       );
//                     }
//                   },
//                   style: FilledButton.styleFrom(
//                     backgroundColor: const Color(0xFF15803D),
//                   ),
//                   icon: const Icon(Icons.chat_rounded, size: 18),
//                   label: const Text('WhatsApp'),
//                 ),
//               ),
//             ],
//           ),
//           const SizedBox(height: 12),
//
//           // Line Items
//           Card(
//             child: Padding(
//               padding: const EdgeInsets.all(14),
//               child: Column(
//                 crossAxisAlignment: CrossAxisAlignment.start,
//                 children: [
//                   Text(
//                     'Items (${bill.totalQty})',
//                     style: const TextStyle(
//                       fontWeight: FontWeight.w700,
//                       fontSize: 15,
//                     ),
//                   ),
//                   const SizedBox(height: 8),
//                   ...bill.items.map(
//                     (i) => Padding(
//                       padding: const EdgeInsets.symmetric(vertical: 6),
//                       child: Row(
//                         crossAxisAlignment: CrossAxisAlignment.start,
//                         children: [
//                           Expanded(
//                             child: Column(
//                               crossAxisAlignment: CrossAxisAlignment.start,
//                               children: [
//                                 Text(
//                                   '${i.itemName} â€” ${i.variantName}',
//                                   style: const TextStyle(
//                                     fontWeight: FontWeight.w700,
//                                   ),
//                                 ),
//                                 Text(
//                                   '${i.qty} ${i.unit} Ã— ${AppFormat.inrWhole(i.unitPrice + i.makingChargePerUnit)} â€¢ HSN ${i.hsnCode} â€¢ ${AppFormat.weight(i.totalWeightGrams)}',
//                                   style: const TextStyle(
//                                     fontSize: 12,
//                                     color: AppColors.textSecondary,
//                                   ),
//                                 ),
//                               ],
//                             ),
//                           ),
//                           Text(
//                             AppFormat.inrExact(i.lineTotal),
//                             style: const TextStyle(
//                               fontWeight: FontWeight.w800,
//                               color: AppColors.emeraldDark,
//                             ),
//                           ),
//                         ],
//                       ),
//                     ),
//                   ),
//                   const Divider(height: 18),
//                   _Line('Subtotal', AppFormat.inrExact(bill.subtotal)),
//                   if (bill.billDiscount > 0)
//                     _Line('Bill Discount',
//                         '-${AppFormat.inrExact(bill.billDiscount)}'),
//                   _Line('Taxable Value', AppFormat.inrExact(bill.taxableTotal)),
//                   if (bill.splitCgstSgst) ...[
//                     _Line('CGST', AppFormat.inrExact(bill.gstTotal / 2)),
//                     _Line('SGST', AppFormat.inrExact(bill.gstTotal / 2)),
//                   ] else
//                     _Line('GST', AppFormat.inrExact(bill.gstTotal)),
//                   const Divider(height: 14),
//                   _Line(
//                     'Grand Total',
//                     AppFormat.inrExact(bill.grandTotal),
//                     bold: true,
//                   ),
//                 ],
//               ),
//             ),
//           ),
//           const SizedBox(height: 12),
//
//           // Payments Card
//           Card(
//             child: Padding(
//               padding: const EdgeInsets.all(14),
//               child: Column(
//                 crossAxisAlignment: CrossAxisAlignment.start,
//                 children: [
//                   Row(
//                     mainAxisAlignment: MainAxisAlignment.spaceBetween,
//                     children: [
//                       const Text(
//                         'Payments',
//                         style: TextStyle(
//                           fontWeight: FontWeight.w700,
//                           fontSize: 15,
//                         ),
//                       ),
//                       if (bill.amountDue > 0 &&
//                           bill.status == BillStatus.confirmed)
//                         FilledButton.tonal(
//                           onPressed: () =>
//                               _showAddPaymentDialog(context, ref, bill.id, bill.amountDue),
//                           style: FilledButton.styleFrom(
//                             minimumSize: const Size(0, 34),
//                             padding: const EdgeInsets.symmetric(horizontal: 12),
//                           ),
//                           child: const Text('Collect Due'),
//                         ),
//                     ],
//                   ),
//                   const SizedBox(height: 8),
//                   if (bill.payments.isEmpty)
//                     const Text(
//                       'No payments recorded yet.',
//                       style: TextStyle(color: AppColors.textMuted),
//                     )
//                   else
//                     ...bill.payments.map(
//                       (p) => ListTile(
//                         contentPadding: EdgeInsets.zero,
//                         dense: true,
//                         leading: const Icon(
//                           Icons.payments_outlined,
//                           color: AppColors.emeraldDark,
//                         ),
//                         title: Text(
//                           p.mode.label,
//                           style: const TextStyle(fontWeight: FontWeight.w600),
//                         ),
//                         subtitle: Text(AppFormat.dateTime(p.paidAt)),
//                         trailing: Text(
//                           AppFormat.inrExact(p.amount),
//                           style: const TextStyle(fontWeight: FontWeight.w700),
//                         ),
//                       ),
//                     ),
//                   const Divider(),
//                   _Line('Total Paid', AppFormat.inrExact(bill.amountPaid)),
//                   _Line(
//                     'Balance Due',
//                     AppFormat.inrExact(bill.amountDue),
//                     bold: bill.amountDue > 0,
//                   ),
//                 ],
//               ),
//             ),
//           ),
//           const SizedBox(height: 12),
//
//           // Incentives Ledger for this bill
//           Card(
//             child: Padding(
//               padding: const EdgeInsets.all(14),
//               child: Column(
//                 crossAxisAlignment: CrossAxisAlignment.start,
//                 children: [
//                   Text(
//                     'Incentive Transactions (${bill.assignment.teamName ?? "-"})',
//                     style: const TextStyle(
//                       fontWeight: FontWeight.w700,
//                       fontSize: 15,
//                     ),
//                   ),
//                   const SizedBox(height: 8),
//                   if (incentives.isEmpty)
//                     const Text(
//                       'No incentive entries generated for this bill.',
//                       style: TextStyle(color: AppColors.textMuted),
//                     )
//                   else
//                     ...incentives.map(
//                       (tx) => Padding(
//                         padding: const EdgeInsets.symmetric(vertical: 4),
//                         child: Row(
//                           children: [
//                             Expanded(
//                               child: Column(
//                                 crossAxisAlignment: CrossAxisAlignment.start,
//                                 children: [
//                                   Text(
//                                     '${tx.employeeName} (${tx.role.label})',
//                                     style: const TextStyle(
//                                       fontWeight: FontWeight.w700,
//                                       fontSize: 13.5,
//                                     ),
//                                   ),
//                                   Text(
//                                     '${tx.itemName} â€¢ ${tx.calcType == IncentiveCalcType.percentageOfSales ? "${tx.rateApplied}%" : "â‚¹${tx.rateApplied.toStringAsFixed(0)}"}',
//                                     style: const TextStyle(
//                                       fontSize: 11.5,
//                                       color: AppColors.textSecondary,
//                                     ),
//                                   ),
//                                 ],
//                               ),
//                             ),
//                             Text(
//                               '${tx.amount >= 0 ? "+" : ""}${AppFormat.inrExact(tx.amount)}',
//                               style: TextStyle(
//                                 fontWeight: FontWeight.w800,
//                                 color: tx.isReversal
//                                     ? AppColors.danger
//                                     : AppColors.goldDark,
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
//
//           if (bill.status == BillStatus.confirmed && canCancel) ...[
//             const SizedBox(height: 16),
//             OutlinedButton.icon(
//               onPressed: () => _showCancelDialog(context, ref, bill.id),
//               style: OutlinedButton.styleFrom(
//                 foregroundColor: AppColors.danger,
//                 side: const BorderSide(color: AppColors.danger),
//               ),
//               icon: const Icon(Icons.cancel_outlined),
//               label: const Text('Cancel / Return Bill'),
//             ),
//           ],
//           const SizedBox(height: 24),
//         ],
//       ),
//     );
//   }
//
//   void _showAddPaymentDialog(
//     BuildContext context,
//     WidgetRef ref,
//     String billId,
//     double due,
//   ) {
//     final amtCtrl = TextEditingController(text: due.toStringAsFixed(2));
//     final refCtrl = TextEditingController();
//     PaymentMode mode = PaymentMode.upi;
//
//     showDialog(
//       context: context,
//       builder: (ctx) => StatefulBuilder(
//         builder: (ctx, setLocal) => AlertDialog(
//           title: const Text('Record Payment'),
//           content: Column(
//             mainAxisSize: MainAxisSize.min,
//             children: [
//               DropdownButtonFormField<PaymentMode>(
//                 initialValue: mode,
//                 decoration: const InputDecoration(labelText: 'Mode'),
//                 items: PaymentMode.values
//                     .map((m) => DropdownMenuItem(value: m, child: Text(m.label)))
//                     .toList(),
//                 onChanged: (v) {
//                   if (v != null) setLocal(() => mode = v);
//                 },
//               ),
//               const SizedBox(height: 10),
//               TextField(
//                 controller: amtCtrl,
//                 keyboardType: TextInputType.number,
//                 decoration: const InputDecoration(labelText: 'Amount (â‚¹)'),
//               ),
//               const SizedBox(height: 10),
//               TextField(
//                 controller: refCtrl,
//                 decoration:
//                     const InputDecoration(labelText: 'Reference (Optional)'),
//               ),
//             ],
//           ),
//           actions: [
//             TextButton(
//               onPressed: () => Navigator.of(ctx).pop(),
//               child: const Text('Cancel'),
//             ),
//             FilledButton(
//               onPressed: () {
//                 final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
//                 if (amt > 0) {
//                   ref.read(appStateProvider.notifier).addBillPayment(
//                         billId: billId,
//                         mode: mode,
//                         amount: amt,
//                         reference: refCtrl.text.trim(),
//                       );
//                 }
//                 Navigator.of(ctx).pop();
//               },
//               child: const Text('Save'),
//             ),
//           ],
//         ),
//       ),
//     );
//   }
//
//   void _showCancelDialog(BuildContext context, WidgetRef ref, String billId) {
//     final reasonCtrl = TextEditingController();
//     BillStatus target = BillStatus.cancelled;
//
//     showDialog(
//       context: context,
//       builder: (ctx) => StatefulBuilder(
//         builder: (ctx, setLocal) => AlertDialog(
//           title: const Text('Cancel / Return Bill'),
//           content: Column(
//             mainAxisSize: MainAxisSize.min,
//             crossAxisAlignment: CrossAxisAlignment.start,
//             children: [
//               const Text(
//                 'Stock will be restored and incentive entries will be automatically reversed.',
//                 style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
//               ),
//               const SizedBox(height: 12),
//               DropdownButtonFormField<BillStatus>(
//                 initialValue: target,
//                 decoration: const InputDecoration(labelText: 'Action'),
//                 items: const [
//                   DropdownMenuItem(
//                     value: BillStatus.cancelled,
//                     child: Text('Cancel Invoice'),
//                   ),
//                   DropdownMenuItem(
//                     value: BillStatus.returned,
//                     child: Text('Mark as Returned'),
//                   ),
//                 ],
//                 onChanged: (v) {
//                   if (v != null) setLocal(() => target = v);
//                 },
//               ),
//               const SizedBox(height: 10),
//               TextField(
//                 controller: reasonCtrl,
//                 decoration: const InputDecoration(labelText: 'Reason *'),
//               ),
//             ],
//           ),
//           actions: [
//             TextButton(
//               onPressed: () => Navigator.of(ctx).pop(),
//               child: const Text('Back'),
//             ),
//             FilledButton(
//               style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
//               onPressed: () {
//                 ref.read(appStateProvider.notifier).cancelBill(
//                       billId: billId,
//                       status: target,
//                       reason: reasonCtrl.text.trim().isEmpty
//                           ? 'Cancelled by staff'
//                           : reasonCtrl.text.trim(),
//                     );
//                 Navigator.of(ctx).pop();
//               },
//               child: const Text('Confirm'),
//             ),
//           ],
//         ),
//       ),
//     );
//   }
// }
//
// class _Line extends StatelessWidget {
//   final String label;
//   final String value;
//   final bool bold;
//   const _Line(this.label, this.value, {this.bold = false});
//
//   @override
//   Widget build(BuildContext context) {
//     return Padding(
//       padding: const EdgeInsets.symmetric(vertical: 2),
//       child: Row(
//         mainAxisAlignment: MainAxisAlignment.spaceBetween,
//         children: [
//           Text(
//             label,
//             style: TextStyle(
//               fontSize: bold ? 15.5 : 13.5,
//               fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
//               color: bold ? AppColors.emeraldDark : AppColors.textSecondary,
//             ),
//           ),
//           Text(
//             value,
//             style: TextStyle(
//               fontSize: bold ? 16.5 : 13.5,
//               fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
//               color: bold ? AppColors.emeraldDark : AppColors.textPrimary,
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }
