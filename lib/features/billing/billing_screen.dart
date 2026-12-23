// [LEGACY - COMMENTED OUT FOR PHASE 1 ADMIN PANEL]
// Kept for reference only; active Phase 1 Admin code lives in the new modular structure.
// import 'package:flutter/material.dart';
// import 'package:flutter_riverpod/flutter_riverpod.dart';
// import 'package:uuid/uuid.dart';
//
// import '../../core/services/billing_engine.dart';
// import '../../core/theme/app_theme.dart';
// import '../../core/utils/formatters.dart';
// import '../../models/commerce_models.dart';
// import '../../models/core_models.dart';
// import '../../models/enums.dart';
// import '../../providers/app_provider.dart';
// import '../../shared/widgets/common_widgets.dart';
// import 'bill_detail_screen.dart';
//
// const _uuid = Uuid();
//
// class BillingScreen extends ConsumerStatefulWidget {
//   const BillingScreen({super.key});
//
//   @override
//   ConsumerState<BillingScreen> createState() => _BillingScreenState();
// }
//
// class _BillingScreenState extends ConsumerState<BillingScreen>
//     with SingleTickerProviderStateMixin {
//   late final TabController _tabCtrl;
//
//   @override
//   void initState() {
//     super.initState();
//     _tabCtrl = TabController(length: 2, vsync: this);
//   }
//
//   @override
//   void dispose() {
//     _tabCtrl.dispose();
//     super.dispose();
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     // When a lead is sent from Leads -> Convert to Bill, switch to Quick Bill tab
//     ref.listen<String?>(quickBillLeadIdProvider, (_, next) {
//       if (next != null && _tabCtrl.index != 0) {
//         _tabCtrl.animateTo(0);
//       }
//     });
//
//     return Scaffold(
//       appBar: AppBar(
//         title: const Text('Billing & Invoices'),
//         bottom: TabBar(
//           controller: _tabCtrl,
//           indicatorColor: AppColors.goldBright,
//           indicatorWeight: 3,
//           labelColor: Colors.white,
//           unselectedLabelColor: Colors.white70,
//           labelStyle: const TextStyle(fontWeight: FontWeight.w700),
//           tabs: const [
//             Tab(icon: Icon(Icons.add_shopping_cart_rounded, size: 19), text: 'Quick Bill'),
//             Tab(icon: Icon(Icons.receipt_long_rounded, size: 19), text: 'All Bills'),
//           ],
//         ),
//       ),
//       body: TabBarView(
//         controller: _tabCtrl,
//         children: [
//           _QuickBillTab(
//             onBillCreated: (billId) {
//               Navigator.of(context).push(
//                 MaterialPageRoute(
//                   builder: (_) => BillDetailScreen(billId: billId),
//                 ),
//               );
//             },
//           ),
//           const _AllBillsTab(),
//         ],
//       ),
//     );
//   }
// }
//
// class _QuickBillTab extends ConsumerStatefulWidget {
//   final ValueChanged<String> onBillCreated;
//   const _QuickBillTab({required this.onBillCreated});
//
//   @override
//   ConsumerState<_QuickBillTab> createState() => _QuickBillTabState();
// }
//
// class _QuickBillTabState extends ConsumerState<_QuickBillTab> {
//   final _nameCtrl = TextEditingController();
//   final _phoneCtrl = TextEditingController();
//   final _addressCtrl = TextEditingController();
//   final _billDiscountCtrl = TextEditingController(text: '0');
//   final _notesCtrl = TextEditingController();
//   final _paidNowCtrl = TextEditingController();
//
//   String? _selectedLeadId;
//   final List<BillItem> _cart = [];
//
//   String? _teamId;
//   String? _inchargeId;
//   String? _consultantId;
//   String? _salesmanId;
//   String? _helperId;
//   String? _assemblerId;
//   String? _billerId;
//   String? _cashierId;
//
//   PaymentMode _payMode = PaymentMode.upi;
//   bool _isSplitPayment = false;
//   final Map<PaymentMode, TextEditingController> _splitCtrls = {
//     for (final m in PaymentMode.values) m: TextEditingController(),
//   };
//
//   @override
//   void initState() {
//     super.initState();
//     WidgetsBinding.instance.addPostFrameCallback((_) {
//       _applyDefaultsFromState();
//       final pendingLeadId = ref.read(quickBillLeadIdProvider);
//       if (pendingLeadId != null) {
//         _loadLead(pendingLeadId);
//         ref.read(quickBillLeadIdProvider.notifier).clear();
//       }
//     });
//   }
//
//   void _applyDefaultsFromState() {
//     final state = ref.read(appStateProvider);
//     if (state.teams.isNotEmpty) {
//       final t = state.teams.first;
//       setState(() {
//         _teamId = t.id;
//         _inchargeId = t.defaultInchargeId;
//         _consultantId = t.defaultConsultantId;
//         _salesmanId = t.defaultSalesmanId;
//         _helperId = t.defaultHelperId;
//         _assemblerId = t.defaultAssemblerId;
//         _billerId = state.employees
//             .where((e) => e.active && e.role == StaffRole.biller)
//             .firstOrNull
//             ?.id;
//         _cashierId = state.employees
//             .where((e) => e.active && e.role == StaffRole.cashier)
//             .firstOrNull
//             ?.id;
//       });
//     }
//   }
//
//   void _loadLead(String leadId) {
//     final state = ref.read(appStateProvider);
//     final lead = state.findLead(leadId);
//     if (lead == null) return;
//     setState(() {
//       _selectedLeadId = lead.id;
//       _nameCtrl.text = lead.customerName;
//       _phoneCtrl.text = lead.customerPhone;
//       _addressCtrl.text = lead.customerAddress;
//       _teamId = lead.assignment.teamId ?? _teamId;
//       _inchargeId = lead.assignment.inchargeId ?? _inchargeId;
//       _consultantId = lead.assignment.consultantId ?? _consultantId;
//       _salesmanId = lead.assignment.salesmanId ?? _salesmanId;
//       _helperId = lead.assignment.helperId ?? _helperId;
//       _assemblerId = lead.assignment.assemblerId ?? _assemblerId;
//     });
//   }
//
//   @override
//   void dispose() {
//     _nameCtrl.dispose();
//     _phoneCtrl.dispose();
//     _addressCtrl.dispose();
//     _billDiscountCtrl.dispose();
//     _notesCtrl.dispose();
//     _paidNowCtrl.dispose();
//     for (final c in _splitCtrls.values) {
//       c.dispose();
//     }
//     super.dispose();
//   }
//
//   void _openItemPicker() {
//     showModalBottomSheet(
//       context: context,
//       isScrollControlled: true,
//       backgroundColor: AppColors.surface,
//       shape: const RoundedRectangleBorder(
//         borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
//       ),
//       builder: (_) => _ItemPickerSheet(
//         onPick: (category, item, variant, qty, discount) {
//           final taxMode = ref.read(appStateProvider).settings.taxMode;
//           final line = BillingEngine.calculateLineItem(
//             category: category,
//             item: item,
//             variant: variant,
//             qty: qty,
//             discountAmount: discount,
//             taxMode: taxMode,
//           );
//           setState(() => _cart.add(line));
//         },
//       ),
//     );
//   }
//
//   void _updateCartQty(int index, int newQty) {
//     if (newQty < 1) {
//       setState(() => _cart.removeAt(index));
//       return;
//     }
//     final state = ref.read(appStateProvider);
//     final old = _cart[index];
//     final cat = state.findCategory(old.categoryId);
//     final item = state.findItem(old.itemId);
//     final variant = state.findVariant(old.variantId);
//     if (cat == null || item == null || variant == null) return;
//
//     final updated = BillingEngine.calculateLineItem(
//       id: old.id,
//       category: cat,
//       item: item,
//       variant: variant,
//       qty: newQty,
//       unitPrice: old.unitPrice,
//       makingChargePerUnit: old.makingChargePerUnit,
//       weightGrams: old.weightGrams,
//       discountAmount: old.discountAmount,
//       gstRate: old.gstRate,
//       taxMode: state.settings.taxMode,
//     );
//     setState(() => _cart[index] = updated);
//   }
//
//   RoleAssignmentSnapshot _currentAssignment() {
//     final state = ref.read(appStateProvider);
//     final team = state.findTeam(_teamId);
//     return RoleAssignmentSnapshot(
//       teamId: team?.id,
//       teamName: team?.name,
//       inchargeId: _inchargeId,
//       inchargeName: state.findEmployee(_inchargeId)?.name,
//       consultantId: _consultantId,
//       consultantName: state.findEmployee(_consultantId)?.name,
//       salesmanId: _salesmanId,
//       salesmanName: state.findEmployee(_salesmanId)?.name,
//       helperId: _helperId,
//       helperName: state.findEmployee(_helperId)?.name,
//       assemblerId: _assemblerId,
//       assemblerName: state.findEmployee(_assemblerId)?.name,
//       billerId: _billerId,
//       billerName: state.findEmployee(_billerId)?.name,
//       cashierId: _cashierId,
//       cashierName: state.findEmployee(_cashierId)?.name,
//     );
//   }
//
//   void _confirmBill() {
//     if (_nameCtrl.text.trim().isEmpty) {
//       ScaffoldMessenger.of(context).showSnackBar(
//         const SnackBar(content: Text('Please enter buyer name.')),
//       );
//       return;
//     }
//     if (_cart.isEmpty) {
//       ScaffoldMessenger.of(context).showSnackBar(
//         const SnackBar(content: Text('Please add at least one jewellery item.')),
//       );
//       return;
//     }
//
//     final state = ref.read(appStateProvider);
//     final billDisc = double.tryParse(_billDiscountCtrl.text.trim()) ?? 0;
//     final totals = BillingEngine.calculateBillTotals(
//       items: _cart,
//       billDiscount: billDisc,
//       taxMode: state.settings.taxMode,
//     );
//
//     final now = DateTime.now();
//     final payments = <BillPayment>[];
//     if (_isSplitPayment) {
//       for (final m in PaymentMode.values) {
//         final amt = double.tryParse(_splitCtrls[m]!.text.trim()) ?? 0;
//         if (amt > 0) {
//           payments.add(
//             BillPayment(id: _uuid.v4(), mode: m, amount: amt, paidAt: now),
//           );
//         }
//       }
//     } else {
//       final rawPaid = _paidNowCtrl.text.trim();
//       final paidAmt =
//           rawPaid.isEmpty ? totals.grandTotal : (double.tryParse(rawPaid) ?? 0);
//       if (paidAmt > 0) {
//         payments.add(
//           BillPayment(
//             id: _uuid.v4(),
//             mode: _payMode,
//             amount: paidAmt,
//             paidAt: now,
//           ),
//         );
//       }
//     }
//
//     final bill = ref.read(appStateProvider.notifier).createBill(
//           customerName: _nameCtrl.text.trim(),
//           customerPhone: _phoneCtrl.text.trim(),
//           customerAddress: _addressCtrl.text.trim(),
//           leadId: _selectedLeadId,
//           items: List<BillItem>.from(_cart),
//           billDiscount: billDisc,
//           assignment: _currentAssignment(),
//           payments: payments,
//           notes: _notesCtrl.text.trim(),
//         );
//
//     // Reset form
//     setState(() {
//       _selectedLeadId = null;
//       _nameCtrl.clear();
//       _phoneCtrl.clear();
//       _addressCtrl.clear();
//       _billDiscountCtrl.text = '0';
//       _paidNowCtrl.clear();
//       _notesCtrl.clear();
//       _cart.clear();
//       for (final c in _splitCtrls.values) {
//         c.clear();
//       }
//     });
//
//     ScaffoldMessenger.of(context).showSnackBar(
//       SnackBar(
//         content: Text('Invoice ${bill.invoiceNo} created & incentives calculated!'),
//       ),
//     );
//     widget.onBillCreated(bill.id);
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     ref.listen<String?>(quickBillLeadIdProvider, (_, next) {
//       if (next != null) {
//         _loadLead(next);
//         ref.read(quickBillLeadIdProvider.notifier).clear();
//       }
//     });
//
//     final state = ref.watch(appStateProvider);
//     final nextInv = state.settings.formatInvoiceNo(state.settings.nextInvoiceSeq);
//     final billDisc = double.tryParse(_billDiscountCtrl.text.trim()) ?? 0;
//     final totals = BillingEngine.calculateBillTotals(
//       items: _cart,
//       billDiscount: billDisc,
//       taxMode: state.settings.taxMode,
//     );
//
//     final openLeads = state.leads
//         .where((l) => l.status != LeadStatus.lost)
//         .toList();
//     final activeStaff = state.employees.where((e) => e.active).toList();
//
//     // Live incentive preview
//     final previewBill = Bill(
//       id: 'preview',
//       invoiceNo: nextInv,
//       customerId: 'preview',
//       customerName: _nameCtrl.text,
//       customerPhone: _phoneCtrl.text,
//       items: _cart,
//       subtotal: totals.subtotal,
//       billDiscount: totals.billDiscount,
//       taxableTotal: totals.taxableTotal,
//       gstTotal: totals.gstTotal,
//       grandTotal: totals.grandTotal,
//       assignment: _currentAssignment(),
//       createdAt: DateTime.now(),
//     );
//     final previewTx = BillingEngine.generateIncentives(
//       bill: previewBill,
//       rules: state.incentiveRules,
//     );
//     final previewByEmp = <String, ({String role, double amount})>{};
//     for (final tx in previewTx) {
//       final prev =
//           previewByEmp[tx.employeeName] ?? (role: tx.role.label, amount: 0.0);
//       previewByEmp[tx.employeeName] = (
//         role: prev.role,
//         amount: prev.amount + tx.amount,
//       );
//     }
//
//     Widget roleSelect(String label, String? value, StaffRole role,
//         ValueChanged<String?> onChanged) {
//       final sorted = [...activeStaff]..sort((a, b) {
//           final am = a.role == role ? 0 : 1;
//           final bm = b.role == role ? 0 : 1;
//           if (am != bm) return am.compareTo(bm);
//           return a.name.compareTo(b.name);
//         });
//       return DropdownButtonFormField<String?>(
//         initialValue: sorted.any((e) => e.id == value) ? value : null,
//         isExpanded: true,
//         decoration: InputDecoration(
//           labelText: label,
//           contentPadding:
//               const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
//         ),
//         items: [
//           const DropdownMenuItem<String?>(value: null, child: Text('None')),
//           ...sorted.map(
//             (e) => DropdownMenuItem<String?>(
//               value: e.id,
//               child: Text(
//                 '${e.name} (${e.role.label})',
//                 overflow: TextOverflow.ellipsis,
//               ),
//             ),
//           ),
//         ],
//         onChanged: onChanged,
//       );
//     }
//
//     return ListView(
//       padding: const EdgeInsets.fromLTRB(14, 14, 14, 40),
//       children: [
//         // Draft invoice header
//         Container(
//           padding: const EdgeInsets.all(14),
//           decoration: BoxDecoration(
//             color: AppColors.emeraldSoft,
//             borderRadius: BorderRadius.circular(14),
//             border: Border.all(
//               color: AppColors.emeraldDark.withValues(alpha: 0.2),
//             ),
//           ),
//           child: Row(
//             children: [
//               const Icon(Icons.receipt_long_rounded, color: AppColors.emeraldDark),
//               const SizedBox(width: 10),
//               Expanded(
//                 child: Column(
//                   crossAxisAlignment: CrossAxisAlignment.start,
//                   children: [
//                     Text(
//                       'New Invoice: $nextInv',
//                       style: const TextStyle(
//                         fontWeight: FontWeight.w800,
//                         fontSize: 16,
//                         color: AppColors.emeraldDark,
//                       ),
//                     ),
//                     Text(
//                       'Tax Mode: ${state.settings.taxMode == TaxMode.exclusive ? "GST Exclusive" : "GST Inclusive"}',
//                       style: const TextStyle(
//                         fontSize: 12,
//                         color: AppColors.textSecondary,
//                       ),
//                     ),
//                   ],
//                 ),
//               ),
//               Container(
//                 padding:
//                     const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
//                 decoration: BoxDecoration(
//                   color: AppColors.goldSoft,
//                   borderRadius: BorderRadius.circular(8),
//                   border: Border.all(color: AppColors.gold),
//                 ),
//                 child: const Text(
//                   'DRAFT',
//                   style: TextStyle(
//                     fontSize: 11,
//                     fontWeight: FontWeight.w800,
//                     color: AppColors.goldDark,
//                   ),
//                 ),
//               ),
//             ],
//           ),
//         ),
//         const SizedBox(height: 12),
//
//         // Customer & Lead Selector
//         Card(
//           child: Padding(
//             padding: const EdgeInsets.all(14),
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 const Text(
//                   'Customer & Lead',
//                   style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
//                 ),
//                 const SizedBox(height: 10),
//                 if (openLeads.isNotEmpty) ...[
//                   DropdownButtonFormField<String?>(
//                     initialValue: openLeads.any((l) => l.id == _selectedLeadId)
//                         ? _selectedLeadId
//                         : null,
//                     isExpanded: true,
//                     decoration: const InputDecoration(
//                       labelText: 'Link Existing Lead (Optional)',
//                       prefixIcon: Icon(Icons.link_rounded),
//                     ),
//                     items: [
//                       const DropdownMenuItem<String?>(
//                         value: null,
//                         child: Text('Direct Walk-in / No Lead'),
//                       ),
//                       ...openLeads.map(
//                         (l) => DropdownMenuItem<String?>(
//                           value: l.id,
//                           child: Text(
//                             '${l.leadNo} â€¢ ${l.customerName} (${l.requirements.join(", ")})',
//                             overflow: TextOverflow.ellipsis,
//                           ),
//                         ),
//                       ),
//                     ],
//                     onChanged: (val) {
//                       if (val == null) {
//                         setState(() => _selectedLeadId = null);
//                       } else {
//                         _loadLead(val);
//                       }
//                     },
//                   ),
//                   const SizedBox(height: 10),
//                 ],
//                 TextField(
//                   controller: _nameCtrl,
//                   decoration: const InputDecoration(
//                     labelText: 'Buyer Name *',
//                     prefixIcon: Icon(Icons.person_outline),
//                   ),
//                 ),
//                 const SizedBox(height: 10),
//                 TextField(
//                   controller: _phoneCtrl,
//                   keyboardType: TextInputType.phone,
//                   decoration: const InputDecoration(
//                     labelText: 'Phone Number',
//                     prefixIcon: Icon(Icons.phone_outlined),
//                   ),
//                 ),
//               ],
//             ),
//           ),
//         ),
//         const SizedBox(height: 12),
//
//         // Cart Items
//         Card(
//           child: Padding(
//             padding: const EdgeInsets.all(14),
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 Row(
//                   mainAxisAlignment: MainAxisAlignment.spaceBetween,
//                   children: [
//                     Expanded(
//                       child: Text(
//                         'Jewellery Items (${_cart.length})',
//                         style: const TextStyle(
//                           fontWeight: FontWeight.w700,
//                           fontSize: 15,
//                         ),
//                         maxLines: 1,
//                         overflow: TextOverflow.ellipsis,
//                       ),
//                     ),
//                     const SizedBox(width: 8),
//                     FilledButton.icon(
//                       onPressed: _openItemPicker,
//                       style: FilledButton.styleFrom(
//                         minimumSize: const Size(0, 40),
//                         padding: const EdgeInsets.symmetric(horizontal: 14),
//                       ),
//                       icon: const Icon(Icons.add, size: 18),
//                       label: const Text('Add Jewellery'),
//                     ),
//                   ],
//                 ),
//                 const SizedBox(height: 10),
//                 if (_cart.isEmpty)
//                   Container(
//                     width: double.infinity,
//                     padding: const EdgeInsets.symmetric(vertical: 24),
//                     decoration: BoxDecoration(
//                       color: AppColors.surfaceAlt,
//                       borderRadius: BorderRadius.circular(12),
//                       border: Border.all(color: AppColors.border),
//                     ),
//                     child: const Column(
//                       children: [
//                         Icon(
//                           Icons.diamond_outlined,
//                           size: 32,
//                           color: AppColors.textMuted,
//                         ),
//                         SizedBox(height: 6),
//                         Text(
//                           'Tap "Add Jewellery" to add rings, earrings, payal...',
//                           style: TextStyle(color: AppColors.textSecondary),
//                         ),
//                       ],
//                     ),
//                   )
//                 else
//                   ..._cart.asMap().entries.map((entry) {
//                     final idx = entry.key;
//                     final line = entry.value;
//                     return Container(
//                       margin: const EdgeInsets.only(bottom: 8),
//                       padding: const EdgeInsets.all(10),
//                       decoration: BoxDecoration(
//                         color: AppColors.surfaceAlt,
//                         borderRadius: BorderRadius.circular(12),
//                         border: Border.all(color: AppColors.border),
//                       ),
//                       child: Row(
//                         children: [
//                           Container(
//                             width: 40,
//                             height: 40,
//                             decoration: BoxDecoration(
//                               color: AppColors.goldSoft,
//                               borderRadius: BorderRadius.circular(10),
//                             ),
//                             child: const Icon(
//                               Icons.diamond_rounded,
//                               color: AppColors.goldDark,
//                               size: 20,
//                             ),
//                           ),
//                           const SizedBox(width: 10),
//                           Expanded(
//                             child: Column(
//                               crossAxisAlignment: CrossAxisAlignment.start,
//                               children: [
//                                 Text(
//                                   line.itemName,
//                                   style: const TextStyle(
//                                     fontWeight: FontWeight.w700,
//                                     fontSize: 14,
//                                   ),
//                                 ),
//                                 Text(
//                                   '${line.variantName} â€¢ HSN ${line.hsnCode} â€¢ GST ${line.gstRate.toStringAsFixed(0)}%',
//                                   style: const TextStyle(
//                                     fontSize: 11.5,
//                                     color: AppColors.textSecondary,
//                                   ),
//                                 ),
//                                 if (line.discountAmount > 0 ||
//                                     line.makingChargePerUnit > 0)
//                                   Text(
//                                     '${line.makingChargePerUnit > 0 ? "Making ${AppFormat.inrWhole(line.makingChargePerUnit)}/u  " : ""}${line.discountAmount > 0 ? "Disc -${AppFormat.inrWhole(line.discountAmount)}" : ""}',
//                                     style: const TextStyle(
//                                       fontSize: 11,
//                                       color: AppColors.goldDark,
//                                       fontWeight: FontWeight.w600,
//                                     ),
//                                   ),
//                               ],
//                             ),
//                           ),
//                           Column(
//                             crossAxisAlignment: CrossAxisAlignment.end,
//                             children: [
//                               Text(
//                                 AppFormat.inrExact(line.lineTotal),
//                                 style: const TextStyle(
//                                   fontWeight: FontWeight.w800,
//                                   fontSize: 14,
//                                   color: AppColors.emeraldDark,
//                                 ),
//                               ),
//                               Row(
//                                 mainAxisSize: MainAxisSize.min,
//                                 children: [
//                                   IconButton(
//                                     visualDensity: VisualDensity.compact,
//                                     icon: const Icon(
//                                       Icons.remove_circle_outline,
//                                       size: 20,
//                                     ),
//                                     onPressed: () =>
//                                         _updateCartQty(idx, line.qty - 1),
//                                   ),
//                                   Text(
//                                     '${line.qty}',
//                                     style: const TextStyle(
//                                       fontWeight: FontWeight.w800,
//                                     ),
//                                   ),
//                                   IconButton(
//                                     visualDensity: VisualDensity.compact,
//                                     icon: const Icon(
//                                       Icons.add_circle_outline,
//                                       size: 20,
//                                     ),
//                                     onPressed: () =>
//                                         _updateCartQty(idx, line.qty + 1),
//                                   ),
//                                 ],
//                               ),
//                             ],
//                           ),
//                         ],
//                       ),
//                     );
//                   }),
//               ],
//             ),
//           ),
//         ),
//         const SizedBox(height: 12),
//
//         // Totals Card
//         Card(
//           child: Padding(
//             padding: const EdgeInsets.all(14),
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 const Text(
//                   'Bill Summary & GST',
//                   style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
//                 ),
//                 const SizedBox(height: 10),
//                 TextField(
//                   controller: _billDiscountCtrl,
//                   keyboardType: TextInputType.number,
//                   onChanged: (_) => setState(() {}),
//                   decoration: const InputDecoration(
//                     labelText: 'Extra Bill Discount (â‚¹)',
//                     prefixIcon: Icon(Icons.discount_outlined),
//                   ),
//                 ),
//                 const SizedBox(height: 12),
//                 _TotalRow('Subtotal', AppFormat.inrExact(totals.subtotal)),
//                 if (totals.billDiscount > 0)
//                   _TotalRow(
//                     'Bill Discount',
//                     '-${AppFormat.inrExact(totals.billDiscount)}',
//                   ),
//                 _TotalRow(
//                   'Taxable Amount',
//                   AppFormat.inrExact(totals.taxableTotal),
//                 ),
//                 if (state.settings.splitCgstSgst) ...[
//                   _TotalRow('CGST', AppFormat.inrExact(totals.gstTotal / 2)),
//                   _TotalRow('SGST', AppFormat.inrExact(totals.gstTotal / 2)),
//                 ] else
//                   _TotalRow('GST', AppFormat.inrExact(totals.gstTotal)),
//                 const Divider(height: 18),
//                 _TotalRow(
//                   'Grand Total',
//                   AppFormat.inrExact(totals.grandTotal),
//                   highlight: true,
//                 ),
//               ],
//             ),
//           ),
//         ),
//         const SizedBox(height: 12),
//
//         // Staff Assignment Card
//         Card(
//           child: Padding(
//             padding: const EdgeInsets.all(14),
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 const Text(
//                   'Staff Assignment (for Incentives)',
//                   style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
//                 ),
//                 const SizedBox(height: 10),
//                 DropdownButtonFormField<String?>(
//                   initialValue: _teamId,
//                   decoration: const InputDecoration(
//                     labelText: 'Team',
//                     prefixIcon: Icon(Icons.groups_outlined),
//                   ),
//                   items: state.teams
//                       .map(
//                         (t) => DropdownMenuItem<String?>(
//                           value: t.id,
//                           child: Text(t.name),
//                         ),
//                       )
//                       .toList(),
//                   onChanged: (val) {
//                     final t = state.findTeam(val);
//                     if (t == null) return;
//                     setState(() {
//                       _teamId = t.id;
//                       _inchargeId = t.defaultInchargeId;
//                       _consultantId = t.defaultConsultantId;
//                       _salesmanId = t.defaultSalesmanId;
//                       _helperId = t.defaultHelperId;
//                       _assemblerId = t.defaultAssemblerId;
//                     });
//                   },
//                 ),
//                 const SizedBox(height: 10),
//                 Row(
//                   children: [
//                     Expanded(
//                       child: roleSelect('Incharge', _inchargeId,
//                           StaffRole.incharge, (v) => setState(() => _inchargeId = v)),
//                     ),
//                     const SizedBox(width: 8),
//                     Expanded(
//                       child: roleSelect('Consultant', _consultantId,
//                           StaffRole.consultant, (v) => setState(() => _consultantId = v)),
//                     ),
//                   ],
//                 ),
//                 const SizedBox(height: 10),
//                 Row(
//                   children: [
//                     Expanded(
//                       child: roleSelect('Salesman', _salesmanId,
//                           StaffRole.salesman, (v) => setState(() => _salesmanId = v)),
//                     ),
//                     const SizedBox(width: 8),
//                     Expanded(
//                       child: roleSelect('Helper', _helperId,
//                           StaffRole.helper, (v) => setState(() => _helperId = v)),
//                     ),
//                   ],
//                 ),
//                 const SizedBox(height: 10),
//                 Row(
//                   children: [
//                     Expanded(
//                       child: roleSelect('Assembler', _assemblerId,
//                           StaffRole.assembler, (v) => setState(() => _assemblerId = v)),
//                     ),
//                     const SizedBox(width: 8),
//                     Expanded(
//                       child: roleSelect('Biller', _billerId,
//                           StaffRole.biller, (v) => setState(() => _billerId = v)),
//                     ),
//                   ],
//                 ),
//                 const SizedBox(height: 10),
//                 roleSelect('Cashier', _cashierId, StaffRole.cashier,
//                     (v) => setState(() => _cashierId = v)),
//
//                 if (previewByEmp.isNotEmpty) ...[
//                   const SizedBox(height: 12),
//                   Container(
//                     padding: const EdgeInsets.all(10),
//                     decoration: BoxDecoration(
//                       color: AppColors.goldSoft,
//                       borderRadius: BorderRadius.circular(10),
//                       border: Border.all(
//                         color: AppColors.gold.withValues(alpha: 0.45),
//                       ),
//                     ),
//                     child: Column(
//                       crossAxisAlignment: CrossAxisAlignment.start,
//                       children: [
//                         const Text(
//                           'Auto-Incentive Preview',
//                           style: TextStyle(
//                             fontSize: 12,
//                             fontWeight: FontWeight.w800,
//                             color: AppColors.goldDark,
//                           ),
//                         ),
//                         const SizedBox(height: 4),
//                         Wrap(
//                           spacing: 12,
//                           runSpacing: 4,
//                           children: previewByEmp.entries
//                               .map(
//                                 (e) => Text(
//                                   '${e.key} (${e.value.role}): ${AppFormat.inrExact(e.value.amount)}',
//                                   style: const TextStyle(
//                                     fontSize: 12,
//                                     fontWeight: FontWeight.w600,
//                                     color: AppColors.textPrimary,
//                                   ),
//                                 ),
//                               )
//                               .toList(),
//                         ),
//                       ],
//                     ),
//                   ),
//                 ],
//               ],
//             ),
//           ),
//         ),
//         const SizedBox(height: 12),
//
//         // Payment Mode Card
//         Card(
//           child: Padding(
//             padding: const EdgeInsets.all(14),
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 Row(
//                   mainAxisAlignment: MainAxisAlignment.spaceBetween,
//                   children: [
//                     const Expanded(
//                       child: Text(
//                         'Payment Mode',
//                         style: TextStyle(
//                           fontWeight: FontWeight.w700,
//                           fontSize: 15,
//                         ),
//                         maxLines: 1,
//                         overflow: TextOverflow.ellipsis,
//                       ),
//                     ),
//                     Row(
//                       mainAxisSize: MainAxisSize.min,
//                       children: [
//                         const Text(
//                           'Split',
//                           style: TextStyle(fontSize: 12.5),
//                         ),
//                         Switch(
//                           value: _isSplitPayment,
//                           onChanged: (v) => setState(() => _isSplitPayment = v),
//                         ),
//                       ],
//                     ),
//                   ],
//                 ),
//                 if (!_isSplitPayment) ...[
//                   Wrap(
//                     spacing: 8,
//                     runSpacing: 8,
//                     children: PaymentMode.values.map((m) {
//                       return ChoiceChip(
//                         label: Text(m.label),
//                         selected: _payMode == m,
//                         onSelected: (_) => setState(() => _payMode = m),
//                       );
//                     }).toList(),
//                   ),
//                   const SizedBox(height: 10),
//                   TextField(
//                     controller: _paidNowCtrl,
//                     keyboardType: TextInputType.number,
//                     decoration: InputDecoration(
//                       labelText:
//                           'Amount Paid Now (Leave blank for full ${AppFormat.inrExact(totals.grandTotal)})',
//                       prefixIcon: const Icon(Icons.currency_rupee_rounded),
//                     ),
//                   ),
//                 ] else ...[
//                   const SizedBox(height: 6),
//                   ...PaymentMode.values.map(
//                     (m) => Padding(
//                       padding: const EdgeInsets.only(bottom: 8),
//                       child: TextField(
//                         controller: _splitCtrls[m],
//                         keyboardType: TextInputType.number,
//                         decoration: InputDecoration(
//                           labelText: '${m.label} Amount (â‚¹)',
//                           contentPadding: const EdgeInsets.symmetric(
//                             horizontal: 12,
//                             vertical: 10,
//                           ),
//                         ),
//                       ),
//                     ),
//                   ),
//                 ],
//                 const SizedBox(height: 8),
//                 TextField(
//                   controller: _notesCtrl,
//                   decoration: const InputDecoration(
//                     labelText: 'Invoice Note (Optional)',
//                   ),
//                 ),
//               ],
//             ),
//           ),
//         ),
//         const SizedBox(height: 18),
//
//         // Create Bill CTA
//         SizedBox(
//           height: 54,
//           child: FilledButton.icon(
//             onPressed: _confirmBill,
//             style: FilledButton.styleFrom(
//               backgroundColor: AppColors.emeraldDark,
//               textStyle: const TextStyle(
//                 fontSize: 16.5,
//                 fontWeight: FontWeight.w800,
//               ),
//             ),
//             icon: const Icon(Icons.check_circle_rounded),
//             label: Text(
//               _cart.isEmpty
//                   ? 'Create Bill'
//                   : 'Create Bill  â€¢  ${AppFormat.inrExact(totals.grandTotal)}',
//             ),
//           ),
//         ),
//       ],
//     );
//   }
// }
//
// class _TotalRow extends StatelessWidget {
//   final String label;
//   final String value;
//   final bool highlight;
//   const _TotalRow(this.label, this.value, {this.highlight = false});
//
//   @override
//   Widget build(BuildContext context) {
//     return Padding(
//       padding: const EdgeInsets.symmetric(vertical: 3),
//       child: Row(
//         mainAxisAlignment: MainAxisAlignment.spaceBetween,
//         children: [
//           Text(
//             label,
//             style: TextStyle(
//               fontSize: highlight ? 16 : 13.5,
//               fontWeight: highlight ? FontWeight.w800 : FontWeight.w500,
//               color: highlight
//                   ? AppColors.emeraldDark
//                   : AppColors.textSecondary,
//             ),
//           ),
//           Text(
//             value,
//             style: TextStyle(
//               fontSize: highlight ? 18 : 14,
//               fontWeight: highlight ? FontWeight.w900 : FontWeight.w700,
//               color: highlight ? AppColors.emeraldDark : AppColors.textPrimary,
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }
//
// class _ItemPickerSheet extends ConsumerStatefulWidget {
//   final void Function(
//     JewelleryCategory category,
//     JewelleryItem item,
//     ItemVariant variant,
//     int qty,
//     double discount,
//   ) onPick;
//
//   const _ItemPickerSheet({required this.onPick});
//
//   @override
//   ConsumerState<_ItemPickerSheet> createState() => _ItemPickerSheetState();
// }
//
// class _ItemPickerSheetState extends ConsumerState<_ItemPickerSheet> {
//   String? _catId;
//   final _searchCtrl = TextEditingController();
//
//   @override
//   void dispose() {
//     _searchCtrl.dispose();
//     super.dispose();
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     final state = ref.watch(appStateProvider);
//     final q = _searchCtrl.text.trim().toLowerCase();
//
//     final variants = state.variants.where((v) {
//       if (!v.active) return false;
//       final item = state.findItem(v.itemId);
//       if (item == null || !item.active) return false;
//       if (_catId != null && item.categoryId != _catId) return false;
//       if (q.isNotEmpty) {
//         return item.name.toLowerCase().contains(q) ||
//             v.name.toLowerCase().contains(q) ||
//             v.sku.toLowerCase().contains(q);
//       }
//       return true;
//     }).toList();
//
//     return DraggableScrollableSheet(
//       expand: false,
//       initialChildSize: 0.82,
//       minChildSize: 0.5,
//       maxChildSize: 0.95,
//       builder: (_, scrollCtrl) => Column(
//         children: [
//           const SizedBox(height: 10),
//           Container(
//             width: 40,
//             height: 4,
//             decoration: BoxDecoration(
//               color: AppColors.border,
//               borderRadius: BorderRadius.circular(4),
//             ),
//           ),
//           Padding(
//             padding: const EdgeInsets.all(14),
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 const Text(
//                   'Select Jewellery Item',
//                   style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
//                 ),
//                 const SizedBox(height: 10),
//                 TextField(
//                   controller: _searchCtrl,
//                   onChanged: (_) => setState(() {}),
//                   decoration: const InputDecoration(
//                     hintText: 'Search Ring, Earrings, Payal, SKU...',
//                     prefixIcon: Icon(Icons.search),
//                   ),
//                 ),
//                 const SizedBox(height: 10),
//                 SizedBox(
//                   height: 36,
//                   child: ListView(
//                     scrollDirection: Axis.horizontal,
//                     children: [
//                       ChoiceChip(
//                         label: const Text('All'),
//                         selected: _catId == null,
//                         onSelected: (_) => setState(() => _catId = null),
//                       ),
//                       const SizedBox(width: 8),
//                       ...state.categories.map(
//                         (c) => Padding(
//                           padding: const EdgeInsets.only(right: 8),
//                           child: ChoiceChip(
//                             label: Text(c.name),
//                             selected: _catId == c.id,
//                             onSelected: (_) => setState(() => _catId = c.id),
//                           ),
//                         ),
//                       ),
//                     ],
//                   ),
//                 ),
//               ],
//             ),
//           ),
//           const Divider(height: 1),
//           Expanded(
//             child: ListView.separated(
//               controller: scrollCtrl,
//               padding: const EdgeInsets.all(14),
//               itemCount: variants.length,
//               separatorBuilder: (_, _) => const SizedBox(height: 8),
//               itemBuilder: (_, idx) {
//                 final v = variants[idx];
//                 final item = state.findItem(v.itemId)!;
//                 final cat = state.findCategory(item.categoryId)!;
//                 final defaultDisc =
//                     v.sellingPrice * (v.defaultDiscountPercent / 100.0);
//                 return Card(
//                   child: ListTile(
//                     leading: CircleAvatar(
//                       backgroundColor: AppColors.goldSoft,
//                       child: const Icon(
//                         Icons.diamond_rounded,
//                         color: AppColors.goldDark,
//                         size: 20,
//                       ),
//                     ),
//                     title: Text(
//                       '${item.name} â€” ${v.name}',
//                       style: const TextStyle(fontWeight: FontWeight.w700),
//                     ),
//                     subtitle: Text(
//                       '${cat.name} â€¢ ${AppFormat.weight(v.weightGrams)} â€¢ Stock: ${v.stockQty}${v.makingCharge > 0 ? " â€¢ Making ${AppFormat.inrWhole(v.makingCharge)}" : ""}',
//                       style: const TextStyle(fontSize: 12),
//                     ),
//                     trailing: Column(
//                       mainAxisAlignment: MainAxisAlignment.center,
//                       crossAxisAlignment: CrossAxisAlignment.end,
//                       children: [
//                         Text(
//                           AppFormat.inrWhole(v.sellingPrice),
//                           style: const TextStyle(
//                             fontWeight: FontWeight.w800,
//                             fontSize: 15,
//                             color: AppColors.emeraldDark,
//                           ),
//                         ),
//                         Text(
//                           'GST ${item.gstRate.toStringAsFixed(0)}%',
//                           style: const TextStyle(
//                             fontSize: 10.5,
//                             color: AppColors.textMuted,
//                           ),
//                         ),
//                       ],
//                     ),
//                     onTap: () {
//                       widget.onPick(cat, item, v, 1, defaultDisc);
//                       Navigator.of(context).pop();
//                     },
//                   ),
//                 );
//               },
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }
//
// class _AllBillsTab extends ConsumerStatefulWidget {
//   const _AllBillsTab();
//
//   @override
//   ConsumerState<_AllBillsTab> createState() => _AllBillsTabState();
// }
//
// class _AllBillsTabState extends ConsumerState<_AllBillsTab> {
//   final _searchCtrl = TextEditingController();
//   bool _onlyDue = false;
//
//   @override
//   void dispose() {
//     _searchCtrl.dispose();
//     super.dispose();
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     final state = ref.watch(appStateProvider);
//     final q = _searchCtrl.text.trim().toLowerCase();
//
//     final bills = state.bills.where((b) {
//       if (_onlyDue && b.amountDue <= 0) return false;
//       if (q.isNotEmpty) {
//         return b.invoiceNo.toLowerCase().contains(q) ||
//             b.customerName.toLowerCase().contains(q) ||
//             b.customerPhone.toLowerCase().contains(q);
//       }
//       return true;
//     }).toList();
//
//     return Column(
//       children: [
//         Container(
//           color: AppColors.surface,
//           padding: const EdgeInsets.all(14),
//           child: Row(
//             children: [
//               Expanded(
//                 child: TextField(
//                   controller: _searchCtrl,
//                   onChanged: (_) => setState(() {}),
//                   decoration: const InputDecoration(
//                     hintText: 'Search invoice #, customer or phone...',
//                     prefixIcon: Icon(Icons.search),
//                   ),
//                 ),
//               ),
//               const SizedBox(width: 8),
//               FilterChip(
//                 label: const Text('Due Only'),
//                 selected: _onlyDue,
//                 onSelected: (v) => setState(() => _onlyDue = v),
//               ),
//             ],
//           ),
//         ),
//         const Divider(height: 1),
//         Expanded(
//           child: bills.isEmpty
//               ? const Center(
//                   child: Text(
//                     'No invoices match your filter.',
//                     style: TextStyle(color: AppColors.textSecondary),
//                   ),
//                 )
//               : ListView.separated(
//                   padding: const EdgeInsets.all(14),
//                   itemCount: bills.length,
//                   separatorBuilder: (_, _) => const SizedBox(height: 8),
//                   itemBuilder: (_, idx) {
//                     final b = bills[idx];
//                     return Card(
//                       child: ListTile(
//                         leading: CircleAvatar(
//                           backgroundColor: AppColors.emeraldSoft,
//                           child: const Icon(
//                             Icons.receipt_long_rounded,
//                             color: AppColors.emeraldDark,
//                           ),
//                         ),
//                         title: Row(
//                           children: [
//                             Text(
//                               b.invoiceNo,
//                               style: const TextStyle(fontWeight: FontWeight.w800),
//                             ),
//                             const SizedBox(width: 8),
//                             StatusBadge.forBill(b.status),
//                           ],
//                         ),
//                         subtitle: Text(
//                           '${b.customerName} â€¢ ${b.assignment.teamName ?? "-"} â€¢ ${AppFormat.dateTime(b.createdAt)}',
//                           style: const TextStyle(fontSize: 12),
//                         ),
//                         trailing: Column(
//                           mainAxisAlignment: MainAxisAlignment.center,
//                           crossAxisAlignment: CrossAxisAlignment.end,
//                           children: [
//                             Text(
//                               AppFormat.inrExact(b.grandTotal),
//                               style: const TextStyle(
//                                 fontWeight: FontWeight.w800,
//                                 color: AppColors.emeraldDark,
//                               ),
//                             ),
//                             if (b.amountDue > 0)
//                               Text(
//                                 'Due: ${AppFormat.inrWhole(b.amountDue)}',
//                                 style: const TextStyle(
//                                   fontSize: 11,
//                                   fontWeight: FontWeight.w700,
//                                   color: AppColors.warning,
//                                 ),
//                               )
//                             else if (b.status == BillStatus.confirmed)
//                               const Text(
//                                 'PAID',
//                                 style: TextStyle(
//                                   fontSize: 10.5,
//                                   fontWeight: FontWeight.w700,
//                                   color: AppColors.success,
//                                 ),
//                               ),
//                           ],
//                         ),
//                         onTap: () => Navigator.of(context).push(
//                           MaterialPageRoute(
//                             builder: (_) => BillDetailScreen(billId: b.id),
//                           ),
//                         ),
//                       ),
//                     );
//                   },
//                 ),
//         ),
//       ],
//     );
//   }
// }
