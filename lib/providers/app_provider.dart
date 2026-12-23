// [LEGACY - COMMENTED OUT FOR PHASE 1 ADMIN PANEL]
// Kept for reference only; active Phase 1 Admin code lives in the new modular structure.
// import 'package:flutter_riverpod/flutter_riverpod.dart';
// import 'package:uuid/uuid.dart';
//
// import '../core/data/seed_data.dart';
// import '../core/services/billing_engine.dart';
// import '../core/services/storage_service.dart';
// import '../models/app_state.dart';
// import '../models/commerce_models.dart';
// import '../models/core_models.dart';
// import '../models/enums.dart';
//
// const _uuid = Uuid();
//
// final storageServiceProvider = Provider<StorageService>((ref) {
//   return StorageService();
// });
//
// final appStateProvider =
//     NotifierProvider<AppStateNotifier, AppStateData>(AppStateNotifier.new);
//
// /// Controls the active bottom navigation tab (0=Home, 1=Leads, 2=Billing, 3=Reports, 4=More).
// final navIndexProvider = NotifierProvider<NavIndexNotifier, int>(
//   NavIndexNotifier.new,
// );
//
// class NavIndexNotifier extends Notifier<int> {
//   @override
//   int build() => 0;
//
//   void setIndex(int index) => state = index;
// }
//
// /// Optional pending lead ID to prefill when jumping from Leads -> Quick Bill.
// final quickBillLeadIdProvider =
//     NotifierProvider<QuickBillLeadNotifier, String?>(
//   QuickBillLeadNotifier.new,
// );
//
// class QuickBillLeadNotifier extends Notifier<String?> {
//   @override
//   String? build() => null;
//
//   void selectLead(String? leadId) => state = leadId;
//   void clear() => state = null;
// }
//
// /// Controls selected report tab when jumping from Dashboard shortcut.
// final selectedReportTypeProvider =
//     NotifierProvider<SelectedReportTypeNotifier, ReportType>(
//   SelectedReportTypeNotifier.new,
// );
//
// class SelectedReportTypeNotifier extends Notifier<ReportType> {
//   @override
//   ReportType build() => ReportType.allEmployeesWise;
//
//   void setType(ReportType type) => state = type;
// }
//
// class AppStateNotifier extends Notifier<AppStateData> {
//   late final StorageService _storage;
//
//   @override
//   AppStateData build() {
//     _storage = ref.read(storageServiceProvider);
//     _hydrate();
//     return SeedData.create();
//   }
//
//   Future<void> _hydrate() async {
//     final loaded = await _storage.load();
//     if (loaded != null) {
//       state = loaded;
//     }
//   }
//
//   void _commit(AppStateData next) {
//     state = next;
//     _storage.save(next);
//   }
//
//   String get _actorName => state.activeEmployee?.name ?? 'Admin';
//
//   List<AuditLog> _appendLog(String action, String details) {
//     final entry = AuditLog(
//       id: _uuid.v4(),
//       action: action,
//       details: details,
//       actorName: _actorName,
//       createdAt: DateTime.now(),
//     );
//     return [entry, ...state.auditLogs.take(199)];
//   }
//
//   bool can(AppPermission permission) {
//     final user = state.activeEmployee;
//     if (user == null) return false;
//     return state.rolePermissions.hasPermission(user.role, permission);
//   }
//
//   // ---------- AUTH ----------
//   void switchUser(String employeeId) {
//     final emp = state.findEmployee(employeeId);
//     if (emp == null || !emp.active) return;
//     _commit(
//       state.copyWith(
//         activeEmployeeId: employeeId,
//         auditLogs: _appendLog('USER_LOGIN', '${emp.name} (${emp.role.label}) logged in.'),
//       ),
//     );
//   }
//
//   bool loginWithPhoneAndPin(String phone, String pin) {
//     final cleaned = phone.replaceAll(RegExp(r'\D'), '');
//     for (final e in state.employees) {
//       final empPhone = e.phone.replaceAll(RegExp(r'\D'), '');
//       if (e.active && empPhone == cleaned && e.pin == pin.trim()) {
//         switchUser(e.id);
//         return true;
//       }
//     }
//     return false;
//   }
//
//   void logout() {
//     _commit(state.copyWith(clearActiveEmployee: true));
//   }
//
//   // ---------- CUSTOMERS ----------
//   Customer upsertCustomer({
//     required String name,
//     required String phone,
//     String address = '',
//   }) {
//     final cleaned = phone.replaceAll(RegExp(r'\D'), '');
//     for (final c in state.customers) {
//       if (cleaned.isNotEmpty &&
//           c.phone.replaceAll(RegExp(r'\D'), '') == cleaned) {
//         final updated = c.copyWith(
//           name: name.trim().isNotEmpty ? name.trim() : c.name,
//           address: address.trim().isNotEmpty ? address.trim() : c.address,
//         );
//         _commit(
//           state.copyWith(
//             customers: state.customers
//                 .map((x) => x.id == c.id ? updated : x)
//                 .toList(),
//           ),
//         );
//         return updated;
//       }
//     }
//     final created = Customer(
//       id: _uuid.v4(),
//       name: name.trim(),
//       phone: phone.trim(),
//       address: address.trim(),
//       createdAt: DateTime.now(),
//     );
//     _commit(state.copyWith(customers: [created, ...state.customers]));
//     return created;
//   }
//
//   // ---------- LEADS ----------
//   Lead createLead({
//     required String customerName,
//     required String customerPhone,
//     String customerAddress = '',
//     required List<String> requirements,
//     required RoleAssignmentSnapshot assignment,
//     LeadStatus status = LeadStatus.assigned,
//     DateTime? followUpDate,
//     String initialNote = '',
//   }) {
//     final customer = upsertCustomer(
//       name: customerName,
//       phone: customerPhone,
//       address: customerAddress,
//     );
//     final now = DateTime.now();
//     final seq = state.settings.nextLeadSeq;
//     final leadNo = state.settings.formatLeadNo(seq);
//     final notes = initialNote.trim().isEmpty
//         ? <FollowUpNote>[]
//         : [
//             FollowUpNote(
//               id: _uuid.v4(),
//               note: initialNote.trim(),
//               addedBy: _actorName,
//               createdAt: now,
//             ),
//           ];
//
//     final lead = Lead(
//       id: _uuid.v4(),
//       leadNo: leadNo,
//       customerId: customer.id,
//       customerName: customer.name,
//       customerPhone: customer.phone,
//       customerAddress: customer.address,
//       requirements: requirements,
//       assignment: assignment,
//       status: status,
//       notes: notes,
//       followUpDate: followUpDate,
//       createdAt: now,
//       updatedAt: now,
//     );
//
//     _commit(
//       state.copyWith(
//         settings: state.settings.copyWith(nextLeadSeq: seq + 1),
//         leads: [lead, ...state.leads],
//         auditLogs: _appendLog(
//           'LEAD_CREATED',
//           '$leadNo created for ${lead.customerName} (${requirements.join(", ")}).',
//         ),
//       ),
//     );
//     return lead;
//   }
//
//   void updateLead(Lead updated) {
//     final stamped = updated.copyWith(updatedAt: DateTime.now());
//     _commit(
//       state.copyWith(
//         leads: state.leads.map((l) => l.id == updated.id ? stamped : l).toList(),
//         auditLogs: _appendLog(
//           'LEAD_UPDATED',
//           '${updated.leadNo} updated (${updated.status.label}).',
//         ),
//       ),
//     );
//   }
//
//   void updateLeadStatus(String leadId, LeadStatus status) {
//     final lead = state.findLead(leadId);
//     if (lead == null) return;
//     updateLead(lead.copyWith(status: status));
//   }
//
//   void addLeadNote(String leadId, String noteText) {
//     final lead = state.findLead(leadId);
//     if (lead == null || noteText.trim().isEmpty) return;
//     final note = FollowUpNote(
//       id: _uuid.v4(),
//       note: noteText.trim(),
//       addedBy: _actorName,
//       createdAt: DateTime.now(),
//     );
//     updateLead(lead.copyWith(notes: [note, ...lead.notes]));
//   }
//
//   // ---------- BILLING (ATOMIC: STOCK + INCENTIVES + LEAD + AUDIT) ----------
//   Bill createBill({
//     required String customerName,
//     required String customerPhone,
//     String customerAddress = '',
//     String? leadId,
//     required List<BillItem> items,
//     double billDiscount = 0,
//     required RoleAssignmentSnapshot assignment,
//     required List<BillPayment> payments,
//     String notes = '',
//   }) {
//     final now = DateTime.now();
//     final customer = upsertCustomer(
//       name: customerName,
//       phone: customerPhone,
//       address: customerAddress,
//     );
//     final seq = state.settings.nextInvoiceSeq;
//     final invoiceNo = state.settings.formatInvoiceNo(seq);
//     final linkedLead = state.findLead(leadId);
//
//     final totals = BillingEngine.calculateBillTotals(
//       items: items,
//       billDiscount: billDiscount,
//       taxMode: state.settings.taxMode,
//     );
//
//     final bill = Bill(
//       id: _uuid.v4(),
//       invoiceNo: invoiceNo,
//       leadId: linkedLead?.id,
//       leadNo: linkedLead?.leadNo,
//       customerId: customer.id,
//       customerName: customer.name,
//       customerPhone: customer.phone,
//       customerAddress: customer.address,
//       items: items,
//       subtotal: totals.subtotal,
//       billDiscount: totals.billDiscount,
//       taxableTotal: totals.taxableTotal,
//       gstTotal: totals.gstTotal,
//       grandTotal: totals.grandTotal,
//       taxMode: state.settings.taxMode,
//       splitCgstSgst: state.settings.splitCgstSgst,
//       payments: payments,
//       assignment: assignment,
//       status: BillStatus.confirmed,
//       notes: notes.trim(),
//       createdAt: now,
//     );
//
//     // 1. Decrement inventory stock & record movements
//     final updatedVariants = List<ItemVariant>.from(state.variants);
//     final newMovements = <StockMovement>[];
//     for (final line in items) {
//       final idx = updatedVariants.indexWhere((v) => v.id == line.variantId);
//       if (idx >= 0) {
//         final v = updatedVariants[idx];
//         final nextQty = (v.stockQty - line.qty).clamp(0, 999999);
//         updatedVariants[idx] = v.copyWith(stockQty: nextQty);
//         newMovements.add(
//           StockMovement(
//             id: _uuid.v4(),
//             variantId: v.id,
//             itemName: line.itemName,
//             variantName: line.variantName,
//             deltaQty: -line.qty,
//             reason: 'Sold on $invoiceNo',
//             actorName: _actorName,
//             createdAt: now,
//           ),
//         );
//       }
//     }
//
//     // 2. Generate incentive transactions from live rules
//     final newIncentives = BillingEngine.generateIncentives(
//       bill: bill,
//       rules: state.incentiveRules,
//     );
//
//     // 3. Update linked lead to Converted
//     final updatedLeads = state.leads.map((l) {
//       if (linkedLead != null && l.id == linkedLead.id) {
//         return l.copyWith(
//           status: LeadStatus.converted,
//           billIds: [...l.billIds, bill.id],
//           updatedAt: now,
//         );
//       }
//       return l;
//     }).toList();
//
//     _commit(
//       state.copyWith(
//         settings: state.settings.copyWith(nextInvoiceSeq: seq + 1),
//         bills: [bill, ...state.bills],
//         variants: updatedVariants,
//         stockMovements: [...newMovements, ...state.stockMovements],
//         incentiveTransactions: [
//           ...newIncentives,
//           ...state.incentiveTransactions,
//         ],
//         leads: updatedLeads,
//         auditLogs: _appendLog(
//           'BILL_CREATED',
//           '$invoiceNo created for ${bill.customerName} â€” â‚¹${bill.grandTotal.toStringAsFixed(0)} (${newIncentives.length} incentive entries).',
//         ),
//       ),
//     );
//     return bill;
//   }
//
//   void addBillPayment({
//     required String billId,
//     required PaymentMode mode,
//     required double amount,
//     String reference = '',
//   }) {
//     final bill = state.findBill(billId);
//     if (bill == null || amount <= 0) return;
//     final payment = BillPayment(
//       id: _uuid.v4(),
//       mode: mode,
//       amount: amount,
//       reference: reference.trim(),
//       paidAt: DateTime.now(),
//     );
//     final updated = bill.copyWith(payments: [...bill.payments, payment]);
//     _commit(
//       state.copyWith(
//         bills: state.bills.map((b) => b.id == billId ? updated : b).toList(),
//         auditLogs: _appendLog(
//           'PAYMENT_RECORDED',
//           'â‚¹${amount.toStringAsFixed(0)} via ${mode.label} received for ${bill.invoiceNo}.',
//         ),
//       ),
//     );
//   }
//
//   void cancelBill({
//     required String billId,
//     required BillStatus status,
//     required String reason,
//   }) {
//     final bill = state.findBill(billId);
//     if (bill == null || bill.status != BillStatus.confirmed) return;
//     final now = DateTime.now();
//
//     // Restore stock
//     final updatedVariants = List<ItemVariant>.from(state.variants);
//     final newMovements = <StockMovement>[];
//     for (final line in bill.items) {
//       final idx = updatedVariants.indexWhere((v) => v.id == line.variantId);
//       if (idx >= 0) {
//         final v = updatedVariants[idx];
//         updatedVariants[idx] = v.copyWith(stockQty: v.stockQty + line.qty);
//         newMovements.add(
//           StockMovement(
//             id: _uuid.v4(),
//             variantId: v.id,
//             itemName: line.itemName,
//             variantName: line.variantName,
//             deltaQty: line.qty,
//             reason: '${status.label}: ${bill.invoiceNo}',
//             actorName: _actorName,
//             createdAt: now,
//           ),
//         );
//       }
//     }
//
//     // Reverse incentive transactions if configured
//     final reversals = state.settings.reverseIncentiveOnCancel
//         ? BillingEngine.reverseIncentives(
//             existing: state.incentiveTransactions,
//             billId: billId,
//             reversedAt: now,
//           )
//         : <IncentiveTransaction>[];
//
//     final updatedBill = bill.copyWith(
//       status: status,
//       cancelledAt: now,
//       cancelReason: reason.trim(),
//     );
//
//     _commit(
//       state.copyWith(
//         bills: state.bills.map((b) => b.id == billId ? updatedBill : b).toList(),
//         variants: updatedVariants,
//         stockMovements: [...newMovements, ...state.stockMovements],
//         incentiveTransactions: [
//           ...reversals,
//           ...state.incentiveTransactions,
//         ],
//         auditLogs: _appendLog(
//           'BILL_${status.key.toUpperCase()}',
//           '${bill.invoiceNo} marked ${status.label}. Reason: $reason (${reversals.length} incentive reversals).',
//         ),
//       ),
//     );
//   }
//
//   // ---------- EMPLOYEES & TEAMS ----------
//   void upsertEmployee(Employee emp) {
//     final exists = state.employees.any((e) => e.id == emp.id);
//     final next = exists
//         ? state.employees.map((e) => e.id == emp.id ? emp : e).toList()
//         : [...state.employees, emp];
//     _commit(
//       state.copyWith(
//         employees: next,
//         auditLogs: _appendLog(
//           exists ? 'EMPLOYEE_UPDATED' : 'EMPLOYEE_CREATED',
//           '${emp.name} (${emp.role.label})',
//         ),
//       ),
//     );
//   }
//
//   void upsertTeam(Team team) {
//     final exists = state.teams.any((t) => t.id == team.id);
//     final next = exists
//         ? state.teams.map((t) => t.id == team.id ? team : t).toList()
//         : [...state.teams, team];
//     _commit(
//       state.copyWith(
//         teams: next,
//         auditLogs: _appendLog(
//           exists ? 'TEAM_UPDATED' : 'TEAM_CREATED',
//           'Team: ${team.name}',
//         ),
//       ),
//     );
//   }
//
//   // ---------- CATALOG & INVENTORY ----------
//   void upsertCategory(JewelleryCategory category) {
//     final exists = state.categories.any((c) => c.id == category.id);
//     final next = exists
//         ? state.categories.map((c) => c.id == category.id ? category : c).toList()
//         : [...state.categories, category];
//     _commit(
//       state.copyWith(
//         categories: next,
//         auditLogs: _appendLog('CATEGORY_SAVED', category.name),
//       ),
//     );
//   }
//
//   void upsertItem(JewelleryItem item) {
//     final exists = state.items.any((i) => i.id == item.id);
//     final next = exists
//         ? state.items.map((i) => i.id == item.id ? item : i).toList()
//         : [...state.items, item];
//     _commit(
//       state.copyWith(
//         items: next,
//         auditLogs: _appendLog('ITEM_SAVED', item.name),
//       ),
//     );
//   }
//
//   void upsertVariant(ItemVariant variant) {
//     final exists = state.variants.any((v) => v.id == variant.id);
//     final next = exists
//         ? state.variants.map((v) => v.id == variant.id ? variant : v).toList()
//         : [...state.variants, variant];
//     _commit(
//       state.copyWith(
//         variants: next,
//         auditLogs: _appendLog('VARIANT_SAVED', variant.name),
//       ),
//     );
//   }
//
//   void adjustStock({
//     required String variantId,
//     required int deltaQty,
//     required String reason,
//   }) {
//     final variant = state.findVariant(variantId);
//     if (variant == null || deltaQty == 0) return;
//     final item = state.findItem(variant.itemId);
//     final nextQty = (variant.stockQty + deltaQty).clamp(0, 999999);
//     final movement = StockMovement(
//       id: _uuid.v4(),
//       variantId: variantId,
//       itemName: item?.name ?? 'Item',
//       variantName: variant.name,
//       deltaQty: deltaQty,
//       reason: reason.trim().isEmpty
//           ? (deltaQty > 0 ? 'Stock In' : 'Stock Out')
//           : reason.trim(),
//       actorName: _actorName,
//       createdAt: DateTime.now(),
//     );
//     _commit(
//       state.copyWith(
//         variants: state.variants
//             .map((v) => v.id == variantId ? v.copyWith(stockQty: nextQty) : v)
//             .toList(),
//         stockMovements: [movement, ...state.stockMovements],
//         auditLogs: _appendLog(
//           'STOCK_ADJUSTED',
//           '${item?.name ?? ""} (${variant.name}): ${deltaQty > 0 ? "+$deltaQty" : deltaQty} â€” ${movement.reason}',
//         ),
//       ),
//     );
//   }
//
//   // ---------- INCENTIVE RULES ----------
//   void upsertIncentiveRule(IncentiveRule rule) {
//     final exists = state.incentiveRules.any((r) => r.id == rule.id);
//     final next = exists
//         ? state.incentiveRules.map((r) => r.id == rule.id ? rule : r).toList()
//         : [...state.incentiveRules, rule];
//     _commit(
//       state.copyWith(
//         incentiveRules: next,
//         auditLogs: _appendLog(
//           'INCENTIVE_RULE_SAVED',
//           '${rule.role.label}: ${rule.value} (${rule.calcType.label})',
//         ),
//       ),
//     );
//   }
//
//   void deleteIncentiveRule(String ruleId) {
//     _commit(
//       state.copyWith(
//         incentiveRules:
//             state.incentiveRules.where((r) => r.id != ruleId).toList(),
//         auditLogs: _appendLog('INCENTIVE_RULE_DELETED', 'Rule removed'),
//       ),
//     );
//   }
//
//   // ---------- SETTINGS & PERMISSIONS ----------
//   void updateSettings(BusinessSettings settings) {
//     _commit(
//       state.copyWith(
//         settings: settings,
//         auditLogs: _appendLog('SETTINGS_UPDATED', 'Business & GST settings updated.'),
//       ),
//     );
//   }
//
//   void toggleRolePermission(StaffRole role, AppPermission permission) {
//     if (role == StaffRole.admin) return;
//     _commit(
//       state.copyWith(
//         rolePermissions: state.rolePermissions.toggle(role, permission),
//         auditLogs: _appendLog(
//           'PERMISSION_UPDATED',
//           '${role.label} â†’ ${permission.label}',
//         ),
//       ),
//     );
//   }
//
//   // ---------- RESET ----------
//   Future<void> resetDemoData() async {
//     await _storage.clear();
//     final fresh = SeedData.create();
//     _commit(fresh);
//   }
// }
