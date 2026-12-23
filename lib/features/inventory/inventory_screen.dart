import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/admin_static_store.dart';
import '../../core/services/supabase_service.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/admin_widgets.dart';
import '../items/items_repository.dart';

class InventoryRepository {
  const InventoryRepository();

  Future<List<Map<String, dynamic>>> fetchInventory() async {
    final store = AdminStaticStore.instance;
    return store.inventory.map((inv) {
      final v = store.findById(store.variants, inv['variant_id'] as String?);
      final item = store.findById(store.items, v?['item_id'] as String?);
      final cat = store.findById(store.categories, v?['category_id'] as String?);
      return {
        ...inv,
        'item_variants': v == null
            ? null
            : {
                'id': v['id'],
                'variant_name': v['variant_name'],
                'rate': v['rate'],
                'unit': v['unit'],
                'items': item == null ? null : {'name': item['name']},
                'categories': cat == null ? null : {'name': cat['name']},
              },
      };
    }).toList();
  }

  Future<List<Map<String, dynamic>>> fetchTransactions() async {
    final store = AdminStaticStore.instance;
    return store.inventoryTransactions.map((tx) {
      final v = store.findById(store.variants, tx['variant_id'] as String?);
      final item = store.findById(store.items, v?['item_id'] as String?);
      return {
        ...tx,
        'item_variants': v == null
            ? null
            : {
                'variant_name': v['variant_name'],
                'items': item == null ? null : {'name': item['name']},
              },
      };
    }).toList();
  }

  Future<void> adjustStock({
    required String variantId,
    required String txType,
    required double deltaQty,
    required double currentQty,
    String notes = '',
  }) async {
    final store = AdminStaticStore.instance;
    final nextQty = (currentQty + deltaQty).clamp(0.0, 9999999.0);
    final v = store.findById(store.variants, variantId);
    if (v != null) v['available_qty'] = nextQty;
    final inv =
        store.inventory.where((x) => x['variant_id'] == variantId).firstOrNull;
    if (inv != null) inv['quantity'] = nextQty;
    store.inventoryTransactions.insert(0, {
      'id': store.nextId(),
      'variant_id': variantId,
      'tx_type': txType,
      'quantity_change': deltaQty,
      'balance_after': nextQty,
      'reference_type': 'manual',
      'notes': notes.trim(),
      'created_at': DateTime.now().toIso8601String(),
    });
  }
}

final inventoryRepositoryProvider = Provider<InventoryRepository>(
  (ref) => const InventoryRepository(),
);

final inventoryListProvider = FutureProvider<List<Map<String, dynamic>>>((ref) {
  return ref.read(inventoryRepositoryProvider).fetchInventory();
});

final inventoryTxProvider = FutureProvider<List<Map<String, dynamic>>>((ref) {
  return ref.read(inventoryRepositoryProvider).fetchTransactions();
});

class InventoryAdminScreen extends ConsumerStatefulWidget {
  const InventoryAdminScreen({super.key});

  @override
  ConsumerState<InventoryAdminScreen> createState() =>
      _InventoryAdminScreenState();
}

class _InventoryAdminScreenState extends ConsumerState<InventoryAdminScreen> {
  final _searchCtrl = TextEditingController();
  bool _lowStockOnly = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final invAsync = ref.watch(inventoryListProvider);
    final txAsync = ref.watch(inventoryTxProvider);
    final q = _searchCtrl.text.trim().toLowerCase();

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Inventory Management'),
          bottom: const TabBar(
            indicatorColor: AdminColors.goldDark,
            labelColor: AdminColors.charcoal,
            unselectedLabelColor: AdminColors.muted,
            labelStyle: TextStyle(fontWeight: FontWeight.w700),
            tabs: [
              Tab(text: 'Available Stock'),
              Tab(text: 'Stock History'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _searchCtrl,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            hintText: 'Search item or variant...',
                            prefixIcon: Icon(Icons.search),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: const Text('Low Stock'),
                        selected: _lowStockOnly,
                        selectedColor: AdminColors.warningSoft,
                        onSelected: (v) => setState(() => _lowStockOnly = v),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: invAsync.when(
                    loading: () => const AdminLoadingView(),
                    error: (e, _) => AdminErrorView(
                      error: e.toString(),
                      onRetry: () => ref.invalidate(inventoryListProvider),
                    ),
                    data: (rows) {
                      final filtered = rows.where((r) {
                        final qty = (r['quantity'] as num?)?.toDouble() ?? 0;
                        final thr =
                            (r['low_stock_threshold'] as num?)?.toDouble() ?? 5;
                        if (_lowStockOnly && qty > thr) return false;
                        final v = r['item_variants'] as Map<String, dynamic>?;
                        final vName =
                            (v?['variant_name'] as String? ?? '').toLowerCase();
                        final iName = ((v?['items']
                                    as Map<String, dynamic>?)?['name']
                                as String? ??
                            '')
                            .toLowerCase();
                        return q.isEmpty ||
                            vName.contains(q) ||
                            iName.contains(q);
                      }).toList();

                      if (filtered.isEmpty) {
                        return const AdminEmptyView(
                          icon: Icons.inventory_2_outlined,
                          title: 'No inventory records',
                          subtitle:
                              'Create item variants to track stock in/out history and low-stock alerts.',
                        );
                      }

                      return RefreshIndicator(
                        onRefresh: () async {
                          ref.invalidate(inventoryListProvider);
                          ref.invalidate(inventoryTxProvider);
                        },
                        child: ListView.separated(
                          padding: const EdgeInsets.all(14),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (_, idx) {
                            final r = filtered[idx];
                            final v =
                                r['item_variants'] as Map<String, dynamic>?;
                            final itemName = (v?['items']
                                    as Map<String, dynamic>?)?['name'] ??
                                '';
                            final catName = (v?['categories']
                                    as Map<String, dynamic>?)?['name'] ??
                                '';
                            final vName = v?['variant_name'] ?? '';
                            final qty =
                                (r['quantity'] as num?)?.toDouble() ?? 0;
                            final thr = (r['low_stock_threshold'] as num?)
                                    ?.toDouble() ??
                                5;
                            final isLow = qty <= thr;
                            final variantId = r['variant_id'] as String;

                            return Card(
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: isLow
                                      ? AdminColors.warningSoft
                                      : AdminColors.successSoft,
                                  child: Icon(
                                    isLow
                                        ? Icons.warning_amber_rounded
                                        : Icons.inventory_2_outlined,
                                    color: isLow
                                        ? AdminColors.warning
                                        : AdminColors.success,
                                  ),
                                ),
                                title: Text(
                                  '$itemName — $vName',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                subtitle: Text(
                                  '$catName • Unit: ${v?['unit'] ?? "PC"} • Alert ≤ $thr',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      qty.toStringAsFixed(
                                          qty % 1 == 0 ? 0 : 2),
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                        color: isLow
                                            ? AdminColors.warning
                                            : AdminColors.charcoal,
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.swap_vert_rounded),
                                      onPressed: () => _showAdjustDialog(
                                        context,
                                        variantId,
                                        '$itemName - $vName',
                                        qty,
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
                  ),
                ),
              ],
            ),
            txAsync.when(
              loading: () => const AdminLoadingView(),
              error: (e, _) => AdminErrorView(
                error: e.toString(),
                onRetry: () => ref.invalidate(inventoryTxProvider),
              ),
              data: (rows) {
                if (rows.isEmpty) {
                  return const AdminEmptyView(
                    icon: Icons.history_rounded,
                    title: 'No stock movements yet',
                    subtitle: 'Every stock in, out, sale and adjustment appears here.',
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(14),
                  itemCount: rows.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, idx) {
                    final m = rows[idx];
                    final v = m['item_variants'] as Map<String, dynamic>?;
                    final delta =
                        (m['quantity_change'] as num?)?.toDouble() ?? 0;
                    final bal = (m['balance_after'] as num?)?.toDouble() ?? 0;
                    final pos = delta >= 0;
                    return Card(
                      child: ListTile(
                        leading: Icon(
                          pos ? Icons.arrow_downward : Icons.arrow_upward,
                          color:
                              pos ? AdminColors.success : AdminColors.danger,
                        ),
                        title: Text(
                          v?['variant_name'] as String? ?? 'Variant',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${m['tx_type']} • ${m['notes'] ?? ""}\nBal: $bal • ${AppFormat.dateTime(DateTime.tryParse(m['created_at'] as String? ?? '') ?? DateTime.now())}',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        isThreeLine: true,
                        trailing: Text(
                          pos ? '+$delta' : '$delta',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color:
                                pos ? AdminColors.success : AdminColors.danger,
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showAdjustDialog(
    BuildContext context,
    String variantId,
    String title,
    double currentQty,
  ) {
    String mode = 'stock_in';
    final qtyCtrl = TextEditingController(text: '1');
    final noteCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('Adjust Stock\n$title',
              style: const TextStyle(fontSize: 16)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: mode,
                decoration: const InputDecoration(labelText: 'Action'),
                items: const [
                  DropdownMenuItem(value: 'stock_in', child: Text('Stock In (+)')),
                  DropdownMenuItem(value: 'stock_out', child: Text('Stock Out (-)')),
                  DropdownMenuItem(value: 'adjustment', child: Text('Adjustment (+/-)')),
                ],
                onChanged: (v) {
                  if (v != null) setLocal(() => mode = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: qtyCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                decoration: const InputDecoration(labelText: 'Quantity'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(labelText: 'Notes / Reason'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final q = double.tryParse(qtyCtrl.text.trim()) ?? 0;
                if (q == 0) return;
                final delta = mode == 'stock_out' ? -q.abs() : q;
                try {
                  await ref.read(inventoryRepositoryProvider).adjustStock(
                        variantId: variantId,
                        txType: mode,
                        deltaQty: delta,
                        currentQty: currentQty,
                        notes: noteCtrl.text,
                      );
                  ref.invalidate(inventoryListProvider);
                  ref.invalidate(inventoryTxProvider);
                  ref.invalidate(variantsListProvider);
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
              child: const Text('Apply'),
            ),
          ],
        ),
      ),
    );
  }
}
