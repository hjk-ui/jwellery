import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/admin_calculators.dart';
import '../../core/services/supabase_service.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/admin_widgets.dart';
import '../incentives/incentives_screen.dart';
import '../inventory/inventory_screen.dart';
import '../items/item_models.dart';
import '../items/items_repository.dart';
import '../leads/leads_screen.dart';
import '../payments/payments_screen.dart';
import '../teams/teams_screen.dart';
import '../users/employees_repository.dart';

class DraftBillLine {
  final VariantModel variant;
  final double quantity;
  final double weightGrams;
  final double discountPercent;
  final double valueAdditionPercent;
  final String? salesmanId;
  final String? helperId;
  final String? assemblerId;
  final String? teamId;

  const DraftBillLine({
    required this.variant,
    required this.quantity,
    required this.weightGrams,
    required this.discountPercent,
    required this.valueAdditionPercent,
    this.salesmanId,
    this.helperId,
    this.assemblerId,
    this.teamId,
  });

  CalculatedBillLine get calc => AdminBillingCalculator.calculateLine(
        pricingMode: variant.pricingMode,
        quantity: quantity,
        weightGrams: weightGrams,
        unitPrice: variant.rate,
        discountPercent: discountPercent,
        valueAdditionPercent: valueAdditionPercent,
        gstPercent: variant.gstPercent,
        incentivePerPiece: variant.incentivePerPiece,
      );
}

class BillingRepository {
  const BillingRepository();

  Future<List<Map<String, dynamic>>> fetchBills() async {
    final rows = await SupabaseService.client
        .from('bills')
        .select('*, bill_items(*), payments(*)')
        .order('bill_date', ascending: false);
    return List<Map<String, dynamic>>.from(rows as List);
  }

  Future<Map<String, dynamic>> createBill({
    required String customerName,
    required String customerPhone,
    String? leadId,
    String? rmId,
    String? receptionistId,
    String? consultantId,
    String? cashierId,
    required List<DraftBillLine> lines,
    required bool roundToNearestRupee,
    required List<({String method, double amount, String ref})> payments,
    String notes = '',
  }) async {
    final c = SupabaseService.client;
    final calcs = lines.map((l) => l.calc).toList();
    final summary = AdminBillingCalculator.summarize(
      calcs,
      roundToNearestRupee: roundToNearestRupee,
    );

    // Upsert customer by phone
    final existingCust = await c
        .from('customers')
        .select('id')
        .eq('phone', customerPhone.trim())
        .maybeSingle();
    String custId;
    if (existingCust != null) {
      custId = existingCust['id'] as String;
    } else {
      final created = await c
          .from('customers')
          .insert({
            'name': customerName.trim(),
            'phone': customerPhone.trim(),
          })
          .select('id')
          .single();
      custId = created['id'] as String;
    }

    final paidTotal = payments.fold(0.0, (s, p) => s + p.amount);
    final payStatus = paidTotal >= summary.finalAmount - 0.01
        ? 'paid'
        : paidTotal > 0
            ? 'partial'
            : 'unpaid';

    final billRow = await c
        .from('bills')
        .insert({
          'lead_id': leadId,
          'customer_id': custId,
          'customer_name': customerName.trim(),
          'customer_phone': customerPhone.trim(),
          'rm_id': rmId,
          'receptionist_id': receptionistId,
          'consultant_id': consultantId,
          'cashier_id': cashierId,
          'subtotal': summary.subtotal,
          'total_discount': summary.totalDiscount,
          'total_value_addition': summary.totalValueAddition,
          'taxable_amount': summary.taxableAmount,
          'gst_amount': summary.gstAmount,
          'round_off': summary.roundOff,
          'final_amount': summary.finalAmount,
          'paid_amount': paidTotal,
          'payment_status': payStatus,
          'status': 'confirmed',
          'notes': notes.trim(),
        })
        .select()
        .single();

    final billId = billRow['id'] as String;
    final billNo = billRow['bill_number'] as String;

    // Fetch live incentive rules & employees map
    final rulesRows = await c.from('incentive_settings').select().eq('is_active', true);
    final rules = (rulesRows as List)
        .map((r) => IncentiveRuleInput(
              roleCode: r['role_code'] as String,
              roleName: r['role_name'] as String,
              itemId: r['item_id'] as String?,
              percentage: (r['percentage'] as num?)?.toDouble() ?? 0,
              perPieceAmount: (r['per_piece_amount'] as num?)?.toDouble() ?? 0,
              incentiveBase: r['incentive_base'] as String? ?? 'variant_pool',
              isActive: r['is_active'] as bool? ?? true,
            ))
        .toList();

    final empRows = await c.from('employees').select('id, full_name');
    final empNames = {
      for (final e in (empRows as List))
        e['id'] as String: e['full_name'] as String,
    };
    final teamRows = await c.from('teams').select('id, name');
    final teamNames = {
      for (final t in (teamRows as List))
        t['id'] as String: t['name'] as String,
    };

    // Insert bill_items, deduct inventory, generate incentive_transactions
    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      final calc = calcs[i];
      final itemRow = await c
          .from('bill_items')
          .insert({
            'bill_id': billId,
            'category_id': line.variant.categoryId,
            'item_id': line.variant.itemId,
            'variant_id': line.variant.id,
            'category_name': line.variant.categoryName,
            'item_name': line.variant.itemName,
            'variant_name': line.variant.variantName,
            'hsn_code': line.variant.hsnCode,
            'unit': line.variant.unit,
            'pricing_mode': line.variant.pricingMode,
            'quantity': line.quantity,
            'weight_grams': line.weightGrams,
            'unit_price': line.variant.rate,
            'gross_amount': calc.grossAmount,
            'discount_percent': line.discountPercent,
            'discount_amount': calc.discountAmount,
            'value_addition_percent': line.valueAdditionPercent,
            'value_addition_amount': calc.valueAdditionAmount,
            'taxable_amount': calc.taxableAmount,
            'gst_percent': line.variant.gstPercent,
            'gst_amount': calc.gstAmount,
            'final_amount': calc.finalAmount,
            'incentive_pool': calc.incentivePool,
            'salesman_id': line.salesmanId,
            'helper_id': line.helperId,
            'assembler_id': line.assemblerId,
            'team_id': line.teamId,
          })
          .select('id')
          .single();

      // Deduct stock
      final nextQty =
          (line.variant.availableQty - line.quantity).clamp(0.0, 9999999.0);
      await c
          .from('item_variants')
          .update({'available_qty': nextQty}).eq('id', line.variant.id);
      await c.from('inventory').upsert({
        'variant_id': line.variant.id,
        'quantity': nextQty,
      }, onConflict: 'variant_id');
      await c.from('inventory_transactions').insert({
        'variant_id': line.variant.id,
        'tx_type': 'sale',
        'quantity_change': -line.quantity,
        'balance_after': nextQty,
        'reference_type': 'bill',
        'reference_id': billId,
        'notes': 'Sold on $billNo',
      });

      // Distribute configurable incentives per bill item
      final assigned = <String, ({String id, String name})>{};
      void addRole(String code, String? id) {
        if (id != null && empNames.containsKey(id)) {
          assigned[code] = (id: id, name: empNames[id]!);
        }
      }

      addRole('rm', rmId);
      addRole('receptionist', receptionistId);
      addRole('consultant', consultantId);
      addRole('cashier', cashierId);
      addRole('salesman', line.salesmanId);
      addRole('helper', line.helperId);
      addRole('assembler', line.assemblerId);

      final shares = AdminIncentiveCalculator.distributeForBillItem(
        rules: rules,
        assignedByRole: assigned,
        itemId: line.variant.itemId,
        quantity: line.quantity,
        incentivePool: calc.incentivePool,
        taxableAmount: calc.taxableAmount,
        finalAmount: calc.finalAmount,
      );

      if (shares.isNotEmpty) {
        await c.from('incentive_transactions').insert(
              shares
                  .map((s) => {
                        'bill_id': billId,
                        'bill_item_id': itemRow['id'],
                        'bill_number': billNo,
                        'employee_id': s.employeeId,
                        'employee_name': s.employeeName,
                        'role_code': s.roleCode,
                        'role_name': s.roleName,
                        'team_id': line.teamId,
                        'team_name': teamNames[line.teamId] ?? '',
                        'item_id': line.variant.itemId,
                        'item_name': line.variant.itemName,
                        'category_id': line.variant.categoryId,
                        'category_name': line.variant.categoryName,
                        'base_amount': s.baseAmount,
                        'percentage_applied': s.percentageApplied,
                        'amount': s.amount,
                        'status': 'pending',
                      })
                  .toList(),
            );
      }
    }

    // Insert payments
    for (final p in payments) {
      if (p.amount <= 0) continue;
      await c.from('payments').insert({
        'bill_id': billId,
        'method': p.method,
        'amount': p.amount,
        'reference_no': p.ref,
      });
    }

    // Mark linked lead as Won
    if (leadId != null) {
      await c.from('leads').update({'status': 'won'}).eq('id', leadId);
    }

    return billRow;
  }

  Future<void> printBillPdf(Map<String, dynamic> bill) async {
    final doc = pw.Document();
    final items = List<Map<String, dynamic>>.from(bill['bill_items'] as List? ?? []);
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (_) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    AppConstants.shopName.toUpperCase(),
                    style: pw.TextStyle(
                      fontSize: 20,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Text(AppConstants.shopAddress,
                      style: const pw.TextStyle(fontSize: 10)),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    'TAX INVOICE',
                    style: pw.TextStyle(
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Text('${bill['bill_number']}'),
                  pw.Text(
                    AppFormat.dateTime(
                      DateTime.tryParse(bill['bill_date'] as String? ?? '') ??
                          DateTime.now(),
                    ),
                    style: const pw.TextStyle(fontSize: 9),
                  ),
                ],
              ),
            ],
          ),
          pw.Divider(),
          pw.Text(
            'Customer: ${bill['customer_name']}   |   Phone: ${bill['customer_phone']}',
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10.5),
          ),
          pw.SizedBox(height: 12),
          pw.TableHelper.fromTextArray(
            headers: ['Item / Variant', 'HSN', 'Qty', 'Rate', 'Disc', 'VA', 'GST', 'Total'],
            data: items
                .map((i) => [
                      '${i['item_name']} - ${i['variant_name']}',
                      '${i['hsn_code'] ?? ''}',
                      '${i['quantity']} ${i['unit']}',
                      'Rs.${i['unit_price']}',
                      'Rs.${i['discount_amount']}',
                      'Rs.${i['value_addition_amount']}',
                      'Rs.${i['gst_amount']}',
                      'Rs.${i['final_amount']}',
                    ])
                .toList(),
          ),
          pw.SizedBox(height: 14),
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text(
              'Grand Total: Rs. ${bill['final_amount']}   (Paid: Rs. ${bill['paid_amount']})',
              style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
            ),
          ),
        ],
      ),
    );
    await Printing.layoutPdf(
      onLayout: (_) async => doc.save(),
      name: '${bill['bill_number']}.pdf',
    );
  }
}

final billingRepositoryProvider = Provider<BillingRepository>(
  (ref) => const BillingRepository(),
);

final billsListProvider = FutureProvider<List<Map<String, dynamic>>>((ref) {
  return ref.read(billingRepositoryProvider).fetchBills();
});

class BillingAdminScreen extends ConsumerWidget {
  const BillingAdminScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Quick Billing & Bills'),
          bottom: const TabBar(
            indicatorColor: AdminColors.goldDark,
            labelColor: AdminColors.charcoal,
            unselectedLabelColor: AdminColors.muted,
            labelStyle: TextStyle(fontWeight: FontWeight.w700),
            tabs: [
              Tab(text: 'Quick Bill'),
              Tab(text: 'All Bills'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _QuickBillTab(),
            _BillsListTab(),
          ],
        ),
      ),
    );
  }
}

class _QuickBillTab extends ConsumerStatefulWidget {
  const _QuickBillTab();

  @override
  ConsumerState<_QuickBillTab> createState() => _QuickBillTabState();
}

class _QuickBillTabState extends ConsumerState<_QuickBillTab> {
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _payAmtCtrl = TextEditingController();
  final _payRefCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  String? _leadId;
  String? _rmId;
  String? _recId;
  String? _consId;
  String? _cashierId;
  String _payMethod = 'cash';
  bool _roundOff = true;
  bool _saving = false;
  final List<DraftBillLine> _lines = [];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _payAmtCtrl.dispose();
    _payRefCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _addVariantLine() {
    final variants = ref.read(variantsListProvider).value ?? [];
    final employees = ref.read(employeesListProvider).value ?? [];
    final teams = ref.read(teamsListProvider).value ?? [];
    if (variants.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add item variants first.')),
      );
      return;
    }

    VariantModel chosen = variants.first;
    final qtyCtrl = TextEditingController(text: '1');
    final wtCtrl = TextEditingController(text: chosen.weightGrams.toString());
    final discCtrl =
        TextEditingController(text: chosen.discountPercent.toString());
    final vaCtrl =
        TextEditingController(text: chosen.valueAdditionPercent.toString());
    String? salesId;
    String? helpId;
    String? asmId;
    String? teamId;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AdminColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => StatefulBuilder(
        builder: (ctx, setLocal) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Add Bill Item',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: chosen.id,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Item Variant'),
                  items: variants
                      .map((v) => DropdownMenuItem(
                            value: v.id,
                            child: Text(
                              '${v.itemName} • ${v.variantName} (${AppFormat.inrWhole(v.rate)})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ))
                      .toList(),
                  onChanged: (vid) {
                    if (vid == null) return;
                    final next = variants.firstWhere((v) => v.id == vid);
                    setLocal(() {
                      chosen = next;
                      wtCtrl.text = next.weightGrams.toString();
                      discCtrl.text = next.discountPercent.toString();
                      vaCtrl.text = next.valueAdditionPercent.toString();
                    });
                  },
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: qtyCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Qty'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: wtCtrl,
                        keyboardType: TextInputType.number,
                        decoration:
                            const InputDecoration(labelText: 'Weight (g)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: discCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Disc %'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: vaCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'VA %'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String?>(
                  initialValue: teamId,
                  decoration: const InputDecoration(labelText: 'Team'),
                  items: [
                    const DropdownMenuItem<String?>(
                        value: null, child: Text('None')),
                    ...teams.map((t) => DropdownMenuItem<String?>(
                        value: t.id, child: Text(t.name))),
                  ],
                  onChanged: (v) => setLocal(() => teamId = v),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String?>(
                        initialValue: salesId,
                        isExpanded: true,
                        decoration:
                            const InputDecoration(labelText: 'Salesman'),
                        items: [
                          const DropdownMenuItem<String?>(
                              value: null, child: Text('None')),
                          ...employees.map((e) => DropdownMenuItem<String?>(
                              value: e.id,
                              child: Text(e.fullName,
                                  overflow: TextOverflow.ellipsis))),
                        ],
                        onChanged: (v) => setLocal(() => salesId = v),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String?>(
                        initialValue: helpId,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Helper'),
                        items: [
                          const DropdownMenuItem<String?>(
                              value: null, child: Text('None')),
                          ...employees.map((e) => DropdownMenuItem<String?>(
                              value: e.id,
                              child: Text(e.fullName,
                                  overflow: TextOverflow.ellipsis))),
                        ],
                        onChanged: (v) => setLocal(() => helpId = v),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String?>(
                  initialValue: asmId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Assembler'),
                  items: [
                    const DropdownMenuItem<String?>(
                        value: null, child: Text('None')),
                    ...employees.map((e) => DropdownMenuItem<String?>(
                        value: e.id,
                        child: Text(e.fullName,
                            overflow: TextOverflow.ellipsis))),
                  ],
                  onChanged: (v) => setLocal(() => asmId = v),
                ),
                const SizedBox(height: 14),
                ElevatedButton(
                  onPressed: () {
                    setState(() {
                      _lines.add(DraftBillLine(
                        variant: chosen,
                        quantity: double.tryParse(qtyCtrl.text.trim()) ?? 1,
                        weightGrams: double.tryParse(wtCtrl.text.trim()) ?? 0,
                        discountPercent:
                            double.tryParse(discCtrl.text.trim()) ?? 0,
                        valueAdditionPercent:
                            double.tryParse(vaCtrl.text.trim()) ?? 0,
                        salesmanId: salesId,
                        helperId: helpId,
                        assemblerId: asmId,
                        teamId: teamId,
                      ));
                    });
                    Navigator.of(ctx).pop();
                  },
                  child: const Text('Add to Bill'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _saveBill() async {
    if (_nameCtrl.text.trim().isEmpty || _phoneCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Customer name and phone are required.')),
      );
      return;
    }
    if (_lines.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add at least one bill item.')),
      );
      return;
    }

    final summary = AdminBillingCalculator.summarize(
      _lines.map((l) => l.calc).toList(),
      roundToNearestRupee: _roundOff,
    );
    final rawAmt = _payAmtCtrl.text.trim();
    final paidAmt =
        rawAmt.isEmpty ? summary.finalAmount : (double.tryParse(rawAmt) ?? 0);

    setState(() => _saving = true);
    try {
      await ref.read(billingRepositoryProvider).createBill(
            customerName: _nameCtrl.text,
            customerPhone: _phoneCtrl.text,
            leadId: _leadId,
            rmId: _rmId,
            receptionistId: _recId,
            consultantId: _consId,
            cashierId: _cashierId,
            lines: _lines,
            roundToNearestRupee: _roundOff,
            payments: paidAmt > 0
                ? [(method: _payMethod, amount: paidAmt, ref: _payRefCtrl.text)]
                : [],
            notes: _notesCtrl.text,
          );
      setState(() {
        _nameCtrl.clear();
        _phoneCtrl.clear();
        _payAmtCtrl.clear();
        _payRefCtrl.clear();
        _notesCtrl.clear();
        _leadId = null;
        _lines.clear();
      });
      ref.invalidate(billsListProvider);
      ref.invalidate(inventoryListProvider);
      ref.invalidate(inventoryTxProvider);
      ref.invalidate(variantsListProvider);
      ref.invalidate(incentiveTxListProvider);
      ref.invalidate(paymentsListProvider);
      ref.invalidate(leadsListProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Bill saved, stock updated & incentives calculated!'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(SupabaseService.readableError(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final leads = ref.watch(leadsListProvider).value ?? [];
    final employees = ref.watch(employeesListProvider).value ?? [];
    final summary = AdminBillingCalculator.summarize(
      _lines.map((l) => l.calc).toList(),
      roundToNearestRupee: _roundOff,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 40),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Customer & Lead',
                    style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                if (leads.isNotEmpty) ...[
                  DropdownButtonFormField<String?>(
                    initialValue: _leadId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Link Lead (Optional)',
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('Direct Walk-in'),
                      ),
                      ...leads.map((l) => DropdownMenuItem<String?>(
                            value: l.id,
                            child: Text(
                              '${l.leadNumber} • ${l.customerName}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          )),
                    ],
                    onChanged: (id) {
                      final l = leads.where((x) => x.id == id).firstOrNull;
                      setState(() {
                        _leadId = id;
                        if (l != null) {
                          _nameCtrl.text = l.customerName;
                          _phoneCtrl.text = l.customerPhone;
                          _rmId = l.rmId;
                          _recId = l.receptionistId;
                          _consId = l.consultantId;
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 10),
                ],
                TextField(
                  controller: _nameCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Customer Name *'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration:
                      const InputDecoration(labelText: 'Customer Phone *'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Bill Items (${_lines.length})',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: _addVariantLine,
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(0, 40),
                      ),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Add Item'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (_lines.isEmpty)
                  const Text(
                    'No items added yet.',
                    style: TextStyle(color: AdminColors.muted),
                  )
                else
                  ..._lines.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final l = entry.value;
                    final c = l.calc;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AdminColors.surfaceAlt,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${l.variant.itemName} — ${l.variant.variantName}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  'Qty ${l.quantity} • Disc ${l.discountPercent}% • VA ${l.valueAdditionPercent}% • GST ${l.variant.gstPercent}%',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: AdminColors.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            AppFormat.inrExact(c.finalAmount),
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              color: AdminColors.danger,
                            ),
                            onPressed: () =>
                                setState(() => _lines.removeAt(idx)),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Bill-Level Staff (Incentive Split)',
                    style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String?>(
                        initialValue: _rmId,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'RM'),
                        items: [
                          const DropdownMenuItem<String?>(
                              value: null, child: Text('None')),
                          ...employees.map((e) => DropdownMenuItem<String?>(
                              value: e.id,
                              child: Text(e.fullName,
                                  overflow: TextOverflow.ellipsis))),
                        ],
                        onChanged: (v) => setState(() => _rmId = v),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String?>(
                        initialValue: _recId,
                        isExpanded: true,
                        decoration:
                            const InputDecoration(labelText: 'Receptionist'),
                        items: [
                          const DropdownMenuItem<String?>(
                              value: null, child: Text('None')),
                          ...employees.map((e) => DropdownMenuItem<String?>(
                              value: e.id,
                              child: Text(e.fullName,
                                  overflow: TextOverflow.ellipsis))),
                        ],
                        onChanged: (v) => setState(() => _recId = v),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String?>(
                        initialValue: _consId,
                        isExpanded: true,
                        decoration:
                            const InputDecoration(labelText: 'Consultant'),
                        items: [
                          const DropdownMenuItem<String?>(
                              value: null, child: Text('None')),
                          ...employees.map((e) => DropdownMenuItem<String?>(
                              value: e.id,
                              child: Text(e.fullName,
                                  overflow: TextOverflow.ellipsis))),
                        ],
                        onChanged: (v) => setState(() => _consId = v),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String?>(
                        initialValue: _cashierId,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Cashier'),
                        items: [
                          const DropdownMenuItem<String?>(
                              value: null, child: Text('None')),
                          ...employees.map((e) => DropdownMenuItem<String?>(
                              value: e.id,
                              child: Text(e.fullName,
                                  overflow: TextOverflow.ellipsis))),
                        ],
                        onChanged: (v) => setState(() => _cashierId = v),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text('Totals & Payment',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                    const Text('Round-off', style: TextStyle(fontSize: 12)),
                    Switch(
                      value: _roundOff,
                      onChanged: (v) => setState(() => _roundOff = v),
                    ),
                  ],
                ),
                _Row('Subtotal', AppFormat.inrExact(summary.subtotal)),
                _Row('Value Addition',
                    AppFormat.inrExact(summary.totalValueAddition)),
                _Row('Discount', '-${AppFormat.inrExact(summary.totalDiscount)}'),
                _Row('Taxable', AppFormat.inrExact(summary.taxableAmount)),
                _Row('GST', AppFormat.inrExact(summary.gstAmount)),
                _Row('Round-off', AppFormat.inrExact(summary.roundOff)),
                const Divider(height: 16),
                _Row('Final Payable', AppFormat.inrExact(summary.finalAmount),
                    bold: true),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _payMethod,
                  decoration: const InputDecoration(labelText: 'Payment Method'),
                  items: const [
                    DropdownMenuItem(value: 'cash', child: Text('Cash')),
                    DropdownMenuItem(value: 'upi', child: Text('UPI')),
                    DropdownMenuItem(
                        value: 'bank_transfer', child: Text('Bank Transfer')),
                    DropdownMenuItem(value: 'card', child: Text('Card')),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _payMethod = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _payAmtCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText:
                        'Paid Now (blank = full ${AppFormat.inrExact(summary.finalAmount)})',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _payRefCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Payment Ref (Optional)',
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 52,
          child: FilledButton.icon(
            onPressed: _saving ? null : _saveBill,
            icon: const Icon(Icons.check_circle_outline),
            label: Text(
              _saving
                  ? 'Saving Bill...'
                  : 'Save Bill  •  ${AppFormat.inrExact(summary.finalAmount)}',
            ),
          ),
        ),
      ],
    );
  }
}

class _BillsListTab extends ConsumerWidget {
  const _BillsListTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final billsAsync = ref.watch(billsListProvider);

    return billsAsync.when(
      loading: () => const AdminLoadingView(),
      error: (e, _) => AdminErrorView(
        error: e.toString(),
        onRetry: () => ref.invalidate(billsListProvider),
      ),
      data: (bills) {
        if (bills.isEmpty) {
          return const AdminEmptyView(
            icon: Icons.receipt_long_outlined,
            title: 'No bills yet',
            subtitle: 'Create a bill from the Quick Bill tab.',
          );
        }
        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(billsListProvider),
          child: ListView.separated(
            padding: const EdgeInsets.all(14),
            itemCount: bills.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, idx) {
              final b = bills[idx];
              return Card(
                child: ListTile(
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${b['bill_number']} • ${b['customer_name']}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      AdminStatusBadge.payment(
                        b['payment_status'] as String? ?? 'unpaid',
                      ),
                    ],
                  ),
                  subtitle: Text(
                    'Total: ${AppFormat.inrExact((b['final_amount'] as num?)?.toDouble() ?? 0)}  •  Paid: ${AppFormat.inrExact((b['paid_amount'] as num?)?.toDouble() ?? 0)}',
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: IconButton(
                    tooltip: 'Print PDF Invoice',
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    onPressed: () =>
                        ref.read(billingRepositoryProvider).printBillPdf(b),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _Row extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;
  const _Row(this.label, this.value, {this.bold = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: TextStyle(
                fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
                color: bold ? AdminColors.charcoal : AdminColors.muted,
              )),
          Text(value,
              style: TextStyle(
                fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
                fontSize: bold ? 16 : 13.5,
                color: bold ? AdminColors.goldDark : AdminColors.charcoal,
              )),
        ],
      ),
    );
  }
}
