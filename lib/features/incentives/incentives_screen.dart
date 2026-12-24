import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/supabase_service.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/admin_widgets.dart';
import '../auth/auth_provider.dart';
import '../items/items_repository.dart';

class IncentivesRepository {
  const IncentivesRepository();

  Future<List<Map<String, dynamic>>> fetchSettings() async {
    final rows = await SupabaseService.client
        .from('incentive_settings')
        .select('*, items(name)')
        .order('role_name');
    return List<Map<String, dynamic>>.from(rows as List);
  }

  Future<List<Map<String, dynamic>>> fetchTransactions() async {
    final rows = await SupabaseService.client
        .from('incentive_transactions')
        .select()
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows as List);
  }

  Future<void> saveSetting({
    String? id,
    required String roleCode,
    required String roleName,
    String? itemId,
    required double percentage,
    required double perPieceAmount,
    required String incentiveBase,
    required bool isActive,
  }) async {
    final payload = {
      'role_code': roleCode,
      'role_name': roleName,
      'item_id': itemId,
      'percentage': percentage,
      'per_piece_amount': perPieceAmount,
      'incentive_base': incentiveBase,
      'is_active': isActive,
    };
    if (id == null) {
      await SupabaseService.client.from('incentive_settings').insert(payload);
    } else {
      await SupabaseService.client
          .from('incentive_settings')
          .update(payload)
          .eq('id', id);
    }
  }

  Future<void> markPaid(String txId) async {
    await SupabaseService.client.from('incentive_transactions').update({
      'status': 'paid',
      'paid_at': DateTime.now().toIso8601String(),
    }).eq('id', txId);
  }
}

final incentivesRepositoryProvider = Provider<IncentivesRepository>(
  (ref) => const IncentivesRepository(),
);

final incentiveSettingsProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) {
  return ref.read(incentivesRepositoryProvider).fetchSettings();
});

final incentiveTxListProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) {
  return ref.read(incentivesRepositoryProvider).fetchTransactions();
});

class IncentivesAdminScreen extends ConsumerWidget {
  const IncentivesAdminScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Incentive Management'),
          bottom: const TabBar(
            indicatorColor: AdminColors.goldDark,
            labelColor: AdminColors.charcoal,
            unselectedLabelColor: AdminColors.muted,
            labelStyle: TextStyle(fontWeight: FontWeight.w700),
            tabs: [
              Tab(text: 'Rules'),
              Tab(text: 'Transactions'),
              Tab(text: 'Summary'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _RulesTab(),
            _TransactionsTab(),
            _SummaryTab(),
          ],
        ),
      ),
    );
  }
}

class _RulesTab extends ConsumerWidget {
  const _RulesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(incentiveSettingsProvider);
    final admin = ref.watch(adminAuthProvider).admin;
    final canAddRule = admin == null || admin.permissions.canAdd('incentive');

    return Scaffold(
      floatingActionButton: canAddRule
          ? FloatingActionButton.extended(
              onPressed: () => _showRuleDialog(context, ref),
              icon: const Icon(Icons.add),
              label: const Text('Add Rule'),
            )
          : null,
      body: async.when(
        loading: () => const AdminLoadingView(),
        error: (e, _) => AdminErrorView(
          error: e.toString(),
          onRetry: () => ref.invalidate(incentiveSettingsProvider),
        ),
        data: (rows) {
          final globalPctSum = rows
              .where((r) => r['item_id'] == null && r['is_active'] == true)
              .fold(0.0, (s, r) => s + ((r['percentage'] as num?)?.toDouble() ?? 0));

          return ListView(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AdminColors.goldSoft,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AdminColors.gold.withValues(alpha: 0.5),
                  ),
                ),
                child: Text(
                  'Active Global Distribution Total: ${globalPctSum.toStringAsFixed(1)}% (Configurable from Supabase — never hardcoded).',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                    color: AdminColors.goldDark,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              ...rows.map((r) {
                final item = r['items'] as Map<String, dynamic>?;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    child: ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: AdminColors.goldSoft,
                        child: Icon(
                          Icons.percent_rounded,
                          color: AdminColors.goldDark,
                        ),
                      ),
                      title: Text(
                        '${r['role_name']}  •  ${r['percentage']}%',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: Text(
                        'Base: ${r['incentive_base']} • ${item != null ? "Item: ${item['name']}" : "All Items"} • Per pc: ₹${r['per_piece_amount']}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () =>
                            _showRuleDialog(context, ref, existing: r),
                      ),
                    ),
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }

  void _showRuleDialog(
    BuildContext context,
    WidgetRef ref, {
    Map<String, dynamic>? existing,
  }) {
    final items = ref.read(itemsListProvider).value ?? [];
    const roleOptions = [
      ('rm', 'RM – Admin'),
      ('receptionist', 'Receptionist'),
      ('consultant', 'Consultant'),
      ('salesman', 'Salesman'),
      ('helper', 'Helper'),
      ('assembler', 'Assembler'),
      ('cashier', 'Cashier'),
    ];
    String roleCode = existing?['role_code'] as String? ?? 'salesman';
    String base = existing?['incentive_base'] as String? ?? 'variant_pool';
    String? itemId = existing?['item_id'] as String?;
    final pctCtrl = TextEditingController(
      text: ((existing?['percentage'] as num?)?.toDouble() ?? 0).toString(),
    );
    final perPcCtrl = TextEditingController(
      text:
          ((existing?['per_piece_amount'] as num?)?.toDouble() ?? 0).toString(),
    );
    bool active = existing?['is_active'] as bool? ?? true;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(existing == null ? 'Add Rule' : 'Edit Rule'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: roleCode,
                  decoration: const InputDecoration(labelText: 'Role'),
                  items: roleOptions
                      .map((r) =>
                          DropdownMenuItem(value: r.$1, child: Text(r.$2)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setLocal(() => roleCode = v);
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: base,
                  decoration:
                      const InputDecoration(labelText: 'Incentive Base'),
                  items: const [
                    DropdownMenuItem(
                        value: 'variant_pool',
                        child: Text('Variant Incentive Pool')),
                    DropdownMenuItem(
                        value: 'taxable_amount',
                        child: Text('Taxable Bill Amount')),
                    DropdownMenuItem(
                        value: 'final_amount', child: Text('Final Amount')),
                    DropdownMenuItem(
                        value: 'per_piece', child: Text('Fixed Per Piece')),
                  ],
                  onChanged: (v) {
                    if (v != null) setLocal(() => base = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: pctCtrl,
                  keyboardType: TextInputType.number,
                  decoration:
                      const InputDecoration(labelText: 'Percentage (%)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: perPcCtrl,
                  keyboardType: TextInputType.number,
                  decoration:
                      const InputDecoration(labelText: 'Per Piece Amount (₹)'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String?>(
                  initialValue: itemId,
                  decoration: const InputDecoration(
                    labelText: 'Item Override (Optional)',
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                        value: null, child: Text('All Items')),
                    ...items.map((i) => DropdownMenuItem<String?>(
                        value: i.id, child: Text(i.name))),
                  ],
                  onChanged: (v) => setLocal(() => itemId = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Active'),
                  value: active,
                  onChanged: (v) => setLocal(() => active = v),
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
                final roleName =
                    roleOptions.firstWhere((r) => r.$1 == roleCode).$2;
                try {
                  await ref.read(incentivesRepositoryProvider).saveSetting(
                        id: existing?['id'] as String?,
                        roleCode: roleCode,
                        roleName: roleName,
                        itemId: itemId,
                        percentage:
                            double.tryParse(pctCtrl.text.trim()) ?? 0,
                        perPieceAmount:
                            double.tryParse(perPcCtrl.text.trim()) ?? 0,
                        incentiveBase: base,
                        isActive: active,
                      );
                  ref.invalidate(incentiveSettingsProvider);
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

class _TransactionsTab extends ConsumerWidget {
  const _TransactionsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(incentiveTxListProvider);
    final admin = ref.watch(adminAuthProvider).admin;
    final selfOnly = admin != null &&
        !admin.isAdmin &&
        !admin.permissions.incentiveAll &&
        admin.permissions.incentiveSelfOnly;

    return async.when(
      loading: () => const AdminLoadingView(),
      error: (e, _) => AdminErrorView(
        error: e.toString(),
        onRetry: () => ref.invalidate(incentiveTxListProvider),
      ),
      data: (allRows) {
        final rows = selfOnly
            ? allRows
                .where((r) => r['employee_id'] == admin.employeeId)
                .toList()
            : allRows;
        if (rows.isEmpty) {
          return const AdminEmptyView(
            icon: Icons.workspace_premium_outlined,
            title: 'No incentive transactions yet',
            subtitle: 'Generated automatically whenever a bill is saved.',
          );
        }
        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(incentiveTxListProvider),
          child: ListView.separated(
            padding: const EdgeInsets.all(14),
            itemCount: rows.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (_, idx) {
              final t = rows[idx];
              final status = t['status'] as String? ?? 'pending';
              return Card(
                child: ListTile(
                  title: Text(
                    '${t['employee_name']} (${t['role_name']})',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${t['bill_number']} • ${t['item_name']} • ${t['percentage_applied']}%',
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        AppFormat.inrExact(
                          (t['amount'] as num?)?.toDouble() ?? 0,
                        ),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AdminColors.goldDark,
                        ),
                      ),
                      if (status == 'pending')
                        InkWell(
                          onTap: () async {
                            await ref
                                .read(incentivesRepositoryProvider)
                                .markPaid(t['id'] as String);
                            ref.invalidate(incentiveTxListProvider);
                          },
                          child: const Text(
                            'Mark Paid',
                            style: TextStyle(
                              fontSize: 11,
                              color: AdminColors.success,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        )
                      else
                        Text(
                          status.toUpperCase(),
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: AdminColors.muted,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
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

class _SummaryTab extends ConsumerWidget {
  const _SummaryTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(incentiveTxListProvider);
    final admin = ref.watch(adminAuthProvider).admin;
    final selfOnly = admin != null &&
        !admin.isAdmin &&
        !admin.permissions.incentiveAll &&
        admin.permissions.incentiveSelfOnly;

    return async.when(
      loading: () => const AdminLoadingView(),
      error: (e, _) => AdminErrorView(error: e.toString()),
      data: (allRows) {
        final rows = selfOnly
            ? allRows
                .where((r) => r['employee_id'] == admin.employeeId)
                .toList()
            : allRows;
        final byEmp = <String, ({double pending, double paid})>{};
        final byTeam = <String, double>{};
        for (final r in rows) {
          final st = r['status'] as String? ?? 'pending';
          if (st == 'reversed') continue;
          final amt = (r['amount'] as num?)?.toDouble() ?? 0;
          final emp = '${r['employee_name']} (${r['role_name']})';
          final cur = byEmp[emp] ?? (pending: 0.0, paid: 0.0);
          byEmp[emp] = st == 'paid'
              ? (pending: cur.pending, paid: cur.paid + amt)
              : (pending: cur.pending + amt, paid: cur.paid);
          final team = (r['team_name'] as String? ?? '').isEmpty
              ? 'Unassigned'
              : r['team_name'] as String;
          byTeam[team] = (byTeam[team] ?? 0) + amt;
        }
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            const AdminSectionHeader(title: 'Employee-wise Incentives'),
            if (byEmp.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(14),
                  child: Text('No incentives yet.'),
                ),
              )
            else
              ...byEmp.entries.map((e) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Card(
                      child: ListTile(
                        title: Text(e.key,
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(
                          'Pending: ${AppFormat.inrExact(e.value.pending)}  •  Paid: ${AppFormat.inrExact(e.value.paid)}',
                        ),
                        trailing: Text(
                          AppFormat.inrExact(e.value.pending + e.value.paid),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: AdminColors.goldDark,
                          ),
                        ),
                      ),
                    ),
                  )),
            const SizedBox(height: 16),
            const AdminSectionHeader(title: 'Team-wise Incentives'),
            ...byTeam.entries.map((e) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    child: ListTile(
                      title: Text(e.key,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      trailing: Text(
                        AppFormat.inrExact(e.value),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AdminColors.goldDark,
                        ),
                      ),
                    ),
                  ),
                )),
          ],
        );
      },
    );
  }
}
