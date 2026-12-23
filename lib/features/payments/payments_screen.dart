import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/admin_static_store.dart';
import '../../core/services/supabase_service.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/admin_widgets.dart';
import '../billing/billing_admin_screen.dart';

class PaymentsRepository {
  const PaymentsRepository();

  Future<List<Map<String, dynamic>>> fetchPayments() async {
    final store = AdminStaticStore.instance;
    return store.payments.map((p) {
      final b = store.findById(store.bills, p['bill_id'] as String?);
      return {
        ...p,
        'bills': b == null
            ? null
            : {
                'bill_number': b['bill_number'],
                'customer_name': b['customer_name'],
                'final_amount': b['final_amount'],
                'paid_amount': b['paid_amount'],
                'payment_status': b['payment_status'],
              },
      };
    }).toList();
  }

  Future<void> addPayment({
    required String billId,
    required String method,
    required double amount,
    required double billFinal,
    required double billPaidSoFar,
    String refNo = '',
  }) async {
    final store = AdminStaticStore.instance;
    final pm = {
      'id': store.nextId(),
      'bill_id': billId,
      'method': method,
      'amount': amount,
      'reference_no': refNo.trim(),
      'paid_at': DateTime.now().toIso8601String(),
    };
    store.payments.insert(0, pm);
    final b = store.findById(store.bills, billId);
    if (b != null) {
      final newPaid = billPaidSoFar + amount;
      b['paid_amount'] = newPaid;
      b['payment_status'] = newPaid >= billFinal - 0.01 ? 'paid' : 'partial';
    }
  }
}

final paymentsRepositoryProvider = Provider<PaymentsRepository>(
  (ref) => const PaymentsRepository(),
);

final paymentsListProvider = FutureProvider<List<Map<String, dynamic>>>((ref) {
  return ref.read(paymentsRepositoryProvider).fetchPayments();
});

class PaymentsAdminScreen extends ConsumerWidget {
  const PaymentsAdminScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final payAsync = ref.watch(paymentsListProvider);
    final billsAsync = ref.watch(billsListProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Payment Management')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showCollectDialog(context, ref),
        icon: const Icon(Icons.add_card_rounded),
        label: const Text('Record Payment'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(paymentsListProvider);
          ref.invalidate(billsListProvider);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
          children: [
            const AdminSectionHeader(title: 'Pending / Partial Balances'),
            billsAsync.when(
              loading: () => const AdminLoadingView(message: 'Loading dues...'),
              error: (e, _) => Text(e.toString()),
              data: (bills) {
                final dueBills = bills
                    .where((b) =>
                        b['status'] != 'cancelled' &&
                        b['payment_status'] != 'paid')
                    .toList();
                if (dueBills.isEmpty) {
                  return const Card(
                    child: Padding(
                      padding: EdgeInsets.all(14),
                      child: Text(
                        'All confirmed bills are fully paid.',
                        style: TextStyle(color: AdminColors.muted),
                      ),
                    ),
                  );
                }
                return Column(
                  children: dueBills.map((b) {
                    final finalAmt =
                        (b['final_amount'] as num?)?.toDouble() ?? 0;
                    final paidAmt = (b['paid_amount'] as num?)?.toDouble() ?? 0;
                    final due = (finalAmt - paidAmt).clamp(0.0, finalAmt);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Card(
                        child: ListTile(
                          title: Text(
                            '${b['bill_number']} • ${b['customer_name']}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            'Due: ${AppFormat.inrExact(due)} of ${AppFormat.inrExact(finalAmt)}',
                          ),
                          trailing: ElevatedButton(
                            onPressed: () => _showCollectDialog(
                              context,
                              ref,
                              preselectBillId: b['id'] as String,
                            ),
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size(0, 36),
                            ),
                            child: const Text('Collect'),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
            const SizedBox(height: 16),
            const AdminSectionHeader(title: 'Payment History'),
            payAsync.when(
              loading: () => const AdminLoadingView(),
              error: (e, _) => AdminErrorView(
                error: e.toString(),
                onRetry: () => ref.invalidate(paymentsListProvider),
              ),
              data: (rows) {
                if (rows.isEmpty) {
                  return const AdminEmptyView(
                    icon: Icons.payments_outlined,
                    title: 'No payments recorded yet',
                    subtitle: 'Supports Cash, UPI, Bank Transfer & Card.',
                  );
                }
                return Column(
                  children: rows.map((p) {
                    final bill = p['bills'] as Map<String, dynamic>?;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Card(
                        child: ListTile(
                          leading: const CircleAvatar(
                            backgroundColor: AdminColors.successSoft,
                            child: Icon(
                              Icons.payments_outlined,
                              color: AdminColors.success,
                            ),
                          ),
                          title: Text(
                            '${bill?['bill_number'] ?? '-'} • ${p['method'].toString().toUpperCase()}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${bill?['customer_name'] ?? ''} • ${AppFormat.dateTime(DateTime.tryParse(p['paid_at'] as String? ?? '') ?? DateTime.now())}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          trailing: Text(
                            AppFormat.inrExact(
                              (p['amount'] as num?)?.toDouble() ?? 0,
                            ),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: AdminColors.success,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showCollectDialog(
    BuildContext context,
    WidgetRef ref, {
    String? preselectBillId,
  }) {
    final bills = (ref.read(billsListProvider).value ?? [])
        .where((b) => b['status'] != 'cancelled' && b['payment_status'] != 'paid')
        .toList();
    if (bills.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No unpaid/partial bills available.')),
      );
      return;
    }

    String billId = preselectBillId ?? bills.first['id'] as String;
    String method = 'upi';
    final selected = bills.firstWhere((b) => b['id'] == billId,
        orElse: () => bills.first);
    final due = (((selected['final_amount'] as num?)?.toDouble() ?? 0) -
            ((selected['paid_amount'] as num?)?.toDouble() ?? 0))
        .clamp(0.0, double.infinity);
    final amtCtrl = TextEditingController(text: due.toStringAsFixed(2));
    final refCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Collect Payment'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: billId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Bill'),
                  items: bills
                      .map((b) => DropdownMenuItem<String>(
                            value: b['id'] as String,
                            child: Text(
                              '${b['bill_number']} • ${b['customer_name']}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setLocal(() => billId = v);
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: method,
                  decoration: const InputDecoration(labelText: 'Method'),
                  items: const [
                    DropdownMenuItem(value: 'cash', child: Text('Cash')),
                    DropdownMenuItem(value: 'upi', child: Text('UPI')),
                    DropdownMenuItem(
                        value: 'bank_transfer', child: Text('Bank Transfer')),
                    DropdownMenuItem(value: 'card', child: Text('Card')),
                  ],
                  onChanged: (v) {
                    if (v != null) setLocal(() => method = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: amtCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Amount (₹)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: refCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Reference (Optional)'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final b = bills.firstWhere((x) => x['id'] == billId);
                final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
                if (amt <= 0) return;
                try {
                  await ref.read(paymentsRepositoryProvider).addPayment(
                        billId: billId,
                        method: method,
                        amount: amt,
                        billFinal:
                            (b['final_amount'] as num?)?.toDouble() ?? 0,
                        billPaidSoFar:
                            (b['paid_amount'] as num?)?.toDouble() ?? 0,
                        refNo: refCtrl.text,
                      );
                  ref.invalidate(paymentsListProvider);
                  ref.invalidate(billsListProvider);
                  if (ctx.mounted) Navigator.of(ctx).pop();
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(SupabaseService.readableError(e)),
                      ),
                    );
                  }
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
