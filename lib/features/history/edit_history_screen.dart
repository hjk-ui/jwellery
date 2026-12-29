import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/services/edit_history_store.dart';
import '../../core/services/trash_store.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/widgets/admin_widgets.dart';
import '../../shared/admin_shell.dart';
import '../billing/billing_admin_screen.dart';
import '../leads/leads_screen.dart';
import '../rates/rates_screen.dart';
import '../users/employees_repository.dart';

class EditHistoryScreen extends ConsumerStatefulWidget {
  const EditHistoryScreen({super.key});

  @override
  ConsumerState<EditHistoryScreen> createState() => _EditHistoryScreenState();
}

class _EditHistoryScreenState extends ConsumerState<EditHistoryScreen> {
  final _searchCtrl = TextEditingController();
  String _filter = 'all';
  bool _loading = true;

  static const _filters = <({String key, String label})>[
    (key: 'all', label: 'All'),
    (key: 'leads', label: 'Leads'),
    (key: 'estimate', label: 'Estimate'),
    (key: 'sales', label: 'Sales'),
    (key: 'inventory', label: 'Inventory'),
    (key: 'staff', label: 'Staff'),
    (key: 'account', label: 'Account'),
    (key: 'other', label: 'Other'),
  ];

  @override
  void initState() {
    super.initState();
    _load(force: false);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load({bool force = true}) async {
    if (mounted) setState(() => _loading = true);
    await Future.wait([
      EditHistoryStore.ensureLoaded(force: force),
      TrashStore.ensureLoaded(force: force),
      BillVersionStore.ensureLoaded(),
    ]);
    if (force) {
      ref.invalidate(leadsListProvider);
      ref.invalidate(billsListProvider);
      ref.invalidate(ratesListProvider);
      ref.invalidate(employeesListProvider);
    }
    if (mounted) setState(() => _loading = false);
  }

  List<EditHistoryEntry> _collectAllHistory() {
    final out = <EditHistoryEntry>[];

    // 1. Live logged entries from EditHistoryStore
    out.addAll(EditHistoryStore.entries);

    // 2. Existing Lead history events
    final leads = ref.watch(leadsListProvider).value ?? const <LeadModel>[];
    for (final lead in leads) {
      for (var i = 0; i < lead.history.length; i++) {
        final h = lead.history[i];
        final st = (h['status'] as String? ?? 'updated').trim();
        final note = (h['note'] as String? ?? '').trim();
        final reason = (h['reason'] as String? ?? '').trim();
        final by =
            (h['updated_by'] as String? ??
                    h['requested_by'] as String? ??
                    h['by'] as String? ??
                    '')
                .trim();
        final ts =
            DateTime.tryParse(
              (h['at'] as String? ??
                      h['timestamp'] as String? ??
                      h['created_at'] as String? ??
                      '')
                  .trim(),
            ) ??
            lead.leadDate;
        final parts = <String>[
          'Status: $st',
          if (reason.isNotEmpty) 'Reason: $reason',
          if (note.isNotEmpty) note,
        ];
        final label = lead.customerName.trim().isNotEmpty
            ? 'Lead ${lead.leadNumber} • ${lead.customerName.trim()}'
            : 'Lead ${lead.leadNumber}';
        out.add(
          EditHistoryEntry(
            id: 'lead_${lead.id}_$i',
            category: 'leads',
            action: st == 'new'
                ? 'Created'
                : (st == 'lost_pending'
                      ? 'Lost Request'
                      : (st == 'lost_rejected' ? 'Lost Rejected' : 'Updated')),
            title: label,
            changes: parts.join(' • '),
            changedBy: by,
            changedAt: ts,
          ),
        );
      }
    }

    // 3. Existing Bills / Sales versions
    final employees = ref.watch(employeesListProvider).value ?? const [];
    final empNames = {for (final e in employees) e.id: e.fullName};
    final bills = ref.watch(billsListProvider).value ?? const [];
    for (final bill in bills) {
      final billNo = (bill['bill_number'] as String? ?? '-').trim();
      final custName = (bill['customer_name'] as String? ?? '').trim();
      final biller =
          (bill['biller_name'] as String? ?? '').trim().isNotEmpty
          ? (bill['biller_name'] as String).trim()
          : (empNames[bill['biller_id'] as String? ?? ''] ?? '');
      final cashier =
          (bill['cashier_name'] as String? ?? '').trim().isNotEmpty
          ? (bill['cashier_name'] as String).trim()
          : (empNames[bill['cashier_id'] as String? ?? ''] ?? '');
      final items = (bill['bill_items'] as List? ?? const []);
      final totalQty = items.fold<double>(0, (sum, raw) {
        final item = raw as Map;
        final pieces = (item['piece_count'] as num?)?.toDouble() ?? 0;
        if (pieces > 0) return sum + pieces;
        return sum + ((item['quantity'] as num?)?.toDouble() ?? 0);
      });
      final versions = BillVersionStore.versionsFor(
        bill,
        fallbackBiller: biller,
        fallbackCashier: cashier,
        fallbackQty: totalQty,
      );
      for (final v in versions) {
        final title = custName.isNotEmpty
            ? 'Bill $billNo • $custName'
            : 'Bill $billNo';
        final detailParts = <String>[
          'v${v.version}',
          '₹${v.amount.round()}',
          'Qty: ${v.qty.toStringAsFixed(v.qty == v.qty.roundToDouble() ? 0 : 2)}',
          if (v.billerName.isNotEmpty) 'Biller: ${v.billerName}',
          if (v.cashierName.isNotEmpty) 'Cashier: ${v.cashierName}',
        ];
        out.add(
          EditHistoryEntry(
            id: 'bill_${bill['id'] ?? billNo}_v${v.version}',
            category: 'sales',
            action: v.version > 1 ? 'Edited' : 'Saved',
            title: title,
            changes: detailParts.join(' • '),
            changedBy: v.userName.isNotEmpty ? v.userName : v.billerName,
            changedAt: v.timestamp,
          ),
        );
      }
    }

    // 4. Trash items (deleted bills, estimates, leads, categories, items, variants)
    for (final t in TrashStore.items) {
      final cat = switch (t.entityType) {
        'lead' => 'leads',
        'estimate' => 'estimate',
        'bill' => 'sales',
        'category' || 'item' || 'variant' => 'inventory',
        'employee' || 'role' || 'team' => 'staff',
        'rate' || 'account' => 'account',
        _ => 'other',
      };
      out.add(
        EditHistoryEntry(
          id: 'trash_${t.id}',
          category: cat,
          action: 'Deleted',
          title: '${_capitalize(t.entityType)}: ${t.label}',
          changes: t.subtitle.isNotEmpty
              ? 'Moved to Trash • ${t.subtitle}'
              : 'Moved to Trash',
          changedBy: t.deletedBy,
          changedAt: t.deletedAt,
        ),
      );
    }

    // 5. Rate updates (Account / Rates)
    final rates = ref.watch(ratesListProvider).value ?? const <RateEntry>[];
    for (final r in rates) {
      out.add(
        EditHistoryEntry(
          id: 'rate_${r.id}_${r.todayUpdatedAt.millisecondsSinceEpoch}',
          category: 'account',
          action: 'Rate Updated',
          title: '${r.category} • ${r.commodity}',
          changes: 'Rate: ₹${_fmtNum(r.todayRate)} ${r.unit}',
          changedBy: r.todayUpdatedBy,
          changedAt: r.todayUpdatedAt,
        ),
      );
      for (var i = 0; i < r.historyLog.length && i < 3; i++) {
        final p = r.historyLog[i];
        out.add(
          EditHistoryEntry(
            id: 'rate_hist_${r.id}_$i',
            category: 'account',
            action: 'Rate History',
            title: '${r.category} • ${r.commodity}',
            changes: 'Previous Rate: ₹${_fmtNum(p.rate)} ${r.unit}',
            changedBy: p.updatedBy,
            changedAt: p.updatedAt,
          ),
        );
      }
    }

    out.sort((a, b) => b.changedAt.compareTo(a.changedAt));
    return out;
  }

  String _capitalize(String s) {
    if (s.isEmpty) return s;
    return '${s[0].toUpperCase()}${s.substring(1)}';
  }

  String _fmtNum(double v) =>
      (v - v.roundToDouble()).abs() < 0.005
          ? v.round().toString()
          : v.toStringAsFixed(2);

  ({Color color, Color bg, IconData icon, String label}) _metaFor(
    String category,
  ) {
    return switch (category) {
      'leads' => (
        color: AdminColors.info,
        bg: AdminColors.infoSoft,
        icon: Icons.people_outline_rounded,
        label: 'Leads',
      ),
      'estimate' => (
        color: AdminColors.goldDark,
        bg: AdminColors.goldSoft,
        icon: Icons.description_outlined,
        label: 'Estimate',
      ),
      'sales' => (
        color: AdminColors.success,
        bg: AdminColors.successSoft,
        icon: Icons.receipt_long_rounded,
        label: 'Sales',
      ),
      'inventory' => (
        color: const Color(0xFF6A1B9A),
        bg: const Color(0xFFF3E5F5),
        icon: Icons.inventory_2_outlined,
        label: 'Inventory',
      ),
      'staff' => (
        color: const Color(0xFF00695C),
        bg: const Color(0xFFE0F2F1),
        icon: Icons.badge_outlined,
        label: 'Staff',
      ),
      'account' => (
        color: const Color(0xFFAD1457),
        bg: const Color(0xFFFCE4EC),
        icon: Icons.account_balance_wallet_outlined,
        label: 'Account',
      ),
      _ => (
        color: AdminColors.charcoalSoft,
        bg: AdminColors.surfaceAlt,
        icon: Icons.history_rounded,
        label: 'Other',
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final all = _collectAllHistory();
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = all.where((e) {
      if (_filter != 'all' && e.category != _filter) return false;
      if (q.isEmpty) return true;
      return e.title.toLowerCase().contains(q) ||
          e.changes.toLowerCase().contains(q) ||
          e.action.toLowerCase().contains(q) ||
          e.changedBy.toLowerCase().contains(q) ||
          e.category.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      drawer: const AdminDrawer(),
      appBar: AppBar(
        leading: const AdminDrawerMenuButton(),
        title: const Text('Edit History'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _load,
          ),
          IconButton(
            tooltip: 'Back',
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () {
              if (Navigator.of(context).canPop()) {
                Navigator.of(context).pop();
              } else {
                ref.read(adminShellTabProvider.notifier).setTab(0);
              }
            },
          ),
        ],
      ),
      body: _loading
          ? const AdminLoadingView(message: 'Loading edit history...')
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      hintText: 'Search history, changes, user...',
                      prefixIcon: Icon(Icons.search),
                      isDense: true,
                    ),
                  ),
                ),
                SizedBox(
                  height: 38,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: _filters.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 6),
                    itemBuilder: (_, idx) {
                      final f = _filters[idx];
                      final count = f.key == 'all'
                          ? all.length
                          : all.where((e) => e.category == f.key).length;
                      final selected = _filter == f.key;
                      return ChoiceChip(
                        label: Text(
                          '${f.label} ($count)',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        showCheckmark: false,
                        visualDensity: const VisualDensity(
                          horizontal: -3,
                          vertical: -3,
                        ),
                        selected: selected,
                        onSelected: (_) => setState(() => _filter = f.key),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 6),
                Expanded(
                  child: filtered.isEmpty
                      ? const AdminEmptyView(
                          icon: Icons.history_rounded,
                          title: 'No history found',
                          subtitle:
                              'Recent edits across leads, estimates, sales, inventory, staff, and accounts will appear here.',
                        )
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView.separated(
                            padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, idx) {
                              final entry = filtered[idx];
                              final meta = _metaFor(entry.category);
                              final dtStr = DateFormat('dd MMM yy, hh:mm a')
                                  .format(entry.changedAt.toLocal());
                              final isDelete = entry.action
                                  .toLowerCase()
                                  .contains('delet');
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: AdminColors.surface,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: isDelete
                                        ? AdminColors.danger.withValues(
                                            alpha: 0.35,
                                          )
                                        : AdminColors.border,
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    CircleAvatar(
                                      radius: 17,
                                      backgroundColor: isDelete
                                          ? AdminColors.dangerSoft
                                          : meta.bg,
                                      child: Icon(
                                        isDelete
                                            ? Icons.delete_outline_rounded
                                            : meta.icon,
                                        size: 17,
                                        color: isDelete
                                            ? AdminColors.danger
                                            : meta.color,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 2,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: meta.bg,
                                                  borderRadius:
                                                      BorderRadius.circular(5),
                                                ),
                                                child: Text(
                                                  meta.label,
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w800,
                                                    color: meta.color,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 2,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: isDelete
                                                      ? AdminColors.dangerSoft
                                                      : AdminColors.surfaceAlt,
                                                  borderRadius:
                                                      BorderRadius.circular(5),
                                                ),
                                                child: Text(
                                                  entry.action,
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w700,
                                                    color: isDelete
                                                        ? AdminColors.danger
                                                        : AdminColors
                                                              .charcoalSoft,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 5),
                                          Text(
                                            entry.title,
                                            style: const TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w800,
                                              color: AdminColors.charcoal,
                                            ),
                                          ),
                                          if (entry.changes.isNotEmpty) ...[
                                            const SizedBox(height: 3),
                                            Text(
                                              entry.changes,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: AdminColors.charcoalSoft,
                                              ),
                                            ),
                                          ],
                                          const SizedBox(height: 5),
                                          Row(
                                            children: [
                                              if (entry
                                                  .changedBy
                                                  .isNotEmpty) ...[
                                                const Icon(
                                                  Icons.person_outline_rounded,
                                                  size: 12,
                                                  color: AdminColors.muted,
                                                ),
                                                const SizedBox(width: 3),
                                                Flexible(
                                                  child: Text(
                                                    entry.changedBy,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: AdminColors.muted,
                                                    ),
                                                  ),
                                                ),
                                                const Text(
                                                  '  •  ',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    color: AdminColors.muted,
                                                  ),
                                                ),
                                              ],
                                              const Icon(
                                                Icons.schedule_rounded,
                                                size: 12,
                                                color: AdminColors.muted,
                                              ),
                                              const SizedBox(width: 3),
                                              Text(
                                                dtStr,
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  color: AdminColors.muted,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                ),
              ],
            ),
    );
  }
}
