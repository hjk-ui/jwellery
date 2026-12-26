import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/supabase_service.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/responsive.dart';
import '../../core/widgets/admin_widgets.dart';
import '../../shared/admin_shell.dart';
import '../auth/auth_provider.dart';
import '../users/employees_repository.dart';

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
    try {
      final rows = await SupabaseService.client
          .from('incentive_transactions')
          .select('*, bill_items(quantity, unit)')
          .order('created_at', ascending: false);
      return List<Map<String, dynamic>>.from(rows as List);
    } catch (_) {
      final rows = await SupabaseService.client
          .from('incentive_transactions')
          .select()
          .order('created_at', ascending: false);
      return List<Map<String, dynamic>>.from(rows as List);
    }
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
    await SupabaseService.client
        .from('incentive_transactions')
        .update({'status': 'paid', 'paid_at': DateTime.now().toIso8601String()})
        .eq('id', txId);
  }
}

final incentivesRepositoryProvider = Provider<IncentivesRepository>(
  (ref) => const IncentivesRepository(),
);

final incentiveSettingsProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) {
  return ref.read(incentivesRepositoryProvider).fetchSettings();
});

final incentiveTxListProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) {
  return ref.read(incentivesRepositoryProvider).fetchTransactions();
});

class IncentivesAdminScreen extends ConsumerWidget {
  final String? breadcrumb;
  const IncentivesAdminScreen({super.key, this.breadcrumb});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        drawer: const AdminDrawer(),
        appBar: AppBar(
          leading: const AdminDrawerMenuButton(),
          title: Text(breadcrumb ?? 'Incentive Management'),
          actions: [
            IconButton(
              tooltip: 'Refresh',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: () {
                ref.invalidate(incentiveTxListProvider);
                ref.invalidate(incentiveSettingsProvider);
              },
            ),
            const BackButton(),
          ],
          bottom: const TabBar(
            indicatorColor: AdminColors.goldDark,
            labelColor: AdminColors.charcoal,
            unselectedLabelColor: AdminColors.muted,
            labelStyle: TextStyle(fontWeight: FontWeight.w700),
            tabs: [
              Tab(text: 'Report'),
              Tab(text: 'Transactions'),
              Tab(text: 'Rules'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [_SummaryTab(), _TransactionsTab(), _RulesTab()],
        ),
      ),
    );
  }
}

class IncentiveRulesEditorScreen extends ConsumerWidget {
  final String? breadcrumb;
  const IncentiveRulesEditorScreen({super.key, this.breadcrumb});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      drawer: const AdminDrawer(),
      appBar: AppBar(
        leading: const AdminDrawerMenuButton(),
        title: Text(breadcrumb ?? 'Staff › Incentive Rules'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref.invalidate(incentiveSettingsProvider),
          ),
          const BackButton(),
        ],
      ),
      body: const _RulesTab(),
    );
  }
}

class _RulesTab extends ConsumerStatefulWidget {
  const _RulesTab();

  @override
  ConsumerState<_RulesTab> createState() => _RulesTabState();
}

class _RulesTabState extends ConsumerState<_RulesTab> {
  static const _roles = <({String code, String label})>[
    (code: 'rm', label: 'rm'),
    (code: 'receptionist', label: 'receptionist'),
    (code: 'team', label: 'team'),
    (code: 'incharge', label: 'incharge'),
    (code: 'consultant', label: 'consultant'),
    (code: 'salesman', label: 'salesman'),
    (code: 'helper', label: 'helper'),
    (code: 'assembler', label: 'assembler'),
    (code: 'biller', label: 'biller'),
    (code: 'cashier', label: 'cashier'),
    (code: 'all_team_members', label: 'all teams members'),
  ];

  final Map<String, TextEditingController> _pctCtrls = {};
  final Map<String, String?> _existingIds = {};
  bool _initializedFromDb = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    for (final r in _roles) {
      _pctCtrls[r.code] = TextEditingController(text: '0.00');
    }
  }

  @override
  void dispose() {
    for (final c in _pctCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _syncFromRows(List<Map<String, dynamic>> rows) {
    if (_initializedFromDb) return;
    _initializedFromDb = true;
    for (final r in _roles) {
      final match = rows.where((row) {
        final code = (row['role_code'] as String? ?? '').toLowerCase();
        return row['item_id'] == null && code == r.code;
      }).firstOrNull;
      if (match != null) {
        _existingIds[r.code] = match['id'] as String?;
        final pct = (match['percentage'] as num?)?.toDouble() ?? 0;
        _pctCtrls[r.code]!.text = pct.toStringAsFixed(2);
      }
    }
  }

  double _val(TextEditingController c) => double.tryParse(c.text.trim()) ?? 0.0;

  Future<void> _saveAll() async {
    setState(() => _saving = true);
    try {
      final repo = ref.read(incentivesRepositoryProvider);
      for (final r in _roles) {
        final pct = _val(_pctCtrls[r.code]!);
        await repo.saveSetting(
          id: _existingIds[r.code],
          roleCode: r.code,
          roleName: r.label,
          itemId: null,
          percentage: pct,
          perPieceAmount: 0,
          incentiveBase: 'variant_pool',
          isActive: pct > 0,
        );
      }
      _initializedFromDb = false;
      ref.invalidate(incentiveSettingsProvider);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Incentive rules saved!')));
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
    final async = ref.watch(incentiveSettingsProvider);
    final admin = ref.watch(adminAuthProvider).admin;
    final canEditRule =
        admin == null ||
        admin.permissions.canEdit('incentive') ||
        admin.permissions.canAdd('incentive');

    return async.when(
      loading: () => const AdminLoadingView(),
      error: (e, _) => AdminErrorView(
        error: e.toString(),
        onRetry: () {
          _initializedFromDb = false;
          ref.invalidate(incentiveSettingsProvider);
        },
      ),
      data: (rows) {
        _syncFromRows(rows);
        double totalPct = 0;
        for (final r in _roles) {
          totalPct += _val(_pctCtrls[r.code]!);
        }

        return RefreshIndicator(
          color: AdminColors.goldDark,
          onRefresh: () async {
            _initializedFromDb = false;
            ref.invalidate(incentiveSettingsProvider);
            await ref.read(incentiveSettingsProvider.future);
          },
          child: ResponsiveContainer(
            maxWidth: 640,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.all(Responsive.pagePadding(context)),
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: AdminColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AdminColors.border),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      // Header: roles | percentage | amt
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: const BoxDecoration(
                          color: AdminColors.background,
                          border: Border(
                            bottom: BorderSide(
                              color: AdminColors.charcoal,
                              width: 1.2,
                            ),
                          ),
                        ),
                        child: const Row(
                          children: [
                            Expanded(
                              flex: 4,
                              child: Text(
                                'roles',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: AdminColors.charcoal,
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: Text(
                                'percentage',
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: AdminColors.charcoal,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      for (final r in _roles)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: const BoxDecoration(
                            border: Border(
                              bottom: BorderSide(
                                color: AdminColors.border,
                                width: 0.6,
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 4,
                                child: Text(
                                  r.label,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AdminColors.charcoal,
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 3,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    SizedBox(
                                      width: 64,
                                      height: 32,
                                      child: TextField(
                                        controller: _pctCtrls[r.code],
                                        enabled: canEditRule,
                                        textAlign: TextAlign.right,
                                        keyboardType:
                                            const TextInputType.numberWithOptions(
                                              decimal: true,
                                            ),
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                        decoration: const InputDecoration(
                                          isDense: true,
                                          contentPadding: EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 6,
                                          ),
                                          border: OutlineInputBorder(),
                                        ),
                                        onChanged: (_) => setState(() {}),
                                      ),
                                    ),
                                    const SizedBox(width: 2),
                                    const Text(
                                      '%',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AdminColors.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      // Footer: total | <sum %>
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: const BoxDecoration(
                          color: AdminColors.surfaceAlt,
                          border: Border(
                            top: BorderSide(
                              color: AdminColors.charcoal,
                              width: 1.2,
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Expanded(
                              flex: 4,
                              child: Text(
                                'total',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: AdminColors.charcoal,
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: Text(
                                '${totalPct.toStringAsFixed(2)}%',
                                textAlign: TextAlign.right,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: AdminColors.charcoal,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (canEditRule) ...[
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 46,
                    child: FilledButton.icon(
                      onPressed: _saving ? null : _saveAll,
                      icon: _saving
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.save_rounded),
                      label: Text(
                        _saving ? 'Saving...' : 'Save Incentive Rules',
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TransactionsTab extends ConsumerWidget {
  const _TransactionsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(incentiveTxListProvider);
    final admin = ref.watch(adminAuthProvider).admin;
    final selfOnly =
        admin != null &&
        !admin.isAdmin &&
        !admin.permissions.incentiveAll &&
        admin.permissions.incentiveSelfOnly;
    final canEditIncentive =
        admin == null ||
        admin.isAdmin ||
        admin.permissions.canEdit('incentive');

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
          return RefreshIndicator(
            color: AdminColors.goldDark,
            onRefresh: () => ref.refresh(incentiveTxListProvider.future),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                SizedBox(height: 80),
                AdminEmptyView(
                  icon: Icons.workspace_premium_outlined,
                  title: 'No incentive transactions yet',
                  subtitle: 'Generated automatically whenever a bill is saved.',
                ),
              ],
            ),
          );
        }
        return RefreshIndicator(
          color: AdminColors.goldDark,
          onRefresh: () => ref.refresh(incentiveTxListProvider.future),
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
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
                      if (status == 'pending' && canEditIncentive)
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

class _SummaryTab extends ConsumerStatefulWidget {
  const _SummaryTab();

  @override
  ConsumerState<_SummaryTab> createState() => _SummaryTabState();
}

enum _IncentiveSheetView { allUsers, monthly, daily }

class _SummaryTabState extends ConsumerState<_SummaryTab> {
  static const _fyMonths = <({int month, String name})>[
    (month: 4, name: 'APRIL'),
    (month: 5, name: 'MAY'),
    (month: 6, name: 'JUNE'),
    (month: 7, name: 'JULY'),
    (month: 8, name: 'AUGUST'),
    (month: 9, name: 'SEPTEMBER'),
    (month: 10, name: 'OCTOBER'),
    (month: 11, name: 'NOVEMBER'),
    (month: 12, name: 'DECEMBER'),
    (month: 1, name: 'JANUARY'),
    (month: 2, name: 'FEBRUARY'),
    (month: 3, name: 'MARCH'),
  ];

  late int _fyStartYear;
  _IncentiveSheetView _view = _IncentiveSheetView.allUsers;
  String? _selectedUserName; // null = All Users
  int? _selectedMonth; // 1..12, null = All Months
  DateTime? _selectedDate; // exact date filter

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _fyStartYear = now.month >= 4 ? now.year : now.year - 1;
  }

  DateTime get _fyStart => DateTime(_fyStartYear, 4, 1);
  DateTime get _fyEnd => DateTime(_fyStartYear + 1, 3, 31, 23, 59, 59);

  DateTime _txDate(Map<String, dynamic> r) {
    return DateTime.tryParse(r['created_at'] as String? ?? '')?.toLocal() ??
        DateTime.now();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? now,
      firstDate: DateTime(2023),
      lastDate: DateTime(2032),
    );
    if (picked != null) {
      setState(() {
        _selectedDate = picked;
        _selectedMonth = picked.month;
        _fyStartYear = picked.month >= 4 ? picked.year : picked.year - 1;
        _view = _IncentiveSheetView.daily;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(incentiveTxListProvider);
    final employees = ref.watch(employeesListProvider).value ?? const [];
    final admin = ref.watch(adminAuthProvider).admin;
    final selfOnly =
        admin != null &&
        !admin.isAdmin &&
        !admin.permissions.incentiveAll &&
        admin.permissions.incentiveSelfOnly;

    return async.when(
      loading: () =>
          const AdminLoadingView(message: 'Loading incentive sheet...'),
      error: (e, _) => AdminErrorView(
        error: e.toString(),
        onRetry: () => ref.invalidate(incentiveTxListProvider),
      ),
      data: (allRows) {
        final visibleRows = selfOnly
            ? allRows
                  .where((r) => r['employee_id'] == admin.employeeId)
                  .where((r) => (r['status'] as String? ?? '') != 'reversed')
                  .toList()
            : allRows
                  .where((r) => (r['status'] as String? ?? '') != 'reversed')
                  .toList();

        // Collect all user names from employees + transactions
        final userNamesSet = <String>{
          for (final e in employees)
            if (e.fullName.trim().isNotEmpty) e.fullName.trim(),
          for (final r in visibleRows)
            if ((r['employee_name'] as String? ?? '').trim().isNotEmpty)
              (r['employee_name'] as String).trim(),
        };
        final userNames = userNamesSet.toList()..sort();

        // Filter by FY range
        final fyRows = visibleRows.where((r) {
          final dt = _txDate(r);
          return !dt.isBefore(_fyStart) && !dt.isAfter(_fyEnd);
        }).toList();

        // Filter by selected user
        final userFiltered = _selectedUserName == null
            ? fyRows
            : fyRows
                  .where(
                    (r) =>
                        (r['employee_name'] as String? ?? '')
                            .trim()
                            .toLowerCase() ==
                        _selectedUserName!.toLowerCase(),
                  )
                  .toList();

        // Filter by selected month & exact date
        final detailFiltered = userFiltered.where((r) {
          final dt = _txDate(r);
          if (_selectedDate != null) {
            return dt.year == _selectedDate!.year &&
                dt.month == _selectedDate!.month &&
                dt.day == _selectedDate!.day;
          }
          if (_selectedMonth != null) {
            return dt.month == _selectedMonth;
          }
          return true;
        }).toList();

        final pad = Responsive.pagePadding(context);

        return RefreshIndicator(
          color: AdminColors.goldDark,
          onRefresh: () => ref.refresh(incentiveTxListProvider.future),
          child: ResponsiveContainer(
            maxWidth: 960,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(pad, 10, pad, 24),
              children: [
                // 1. Filters Card (User Name, Month, Date, FY)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<String?>(
                                initialValue:
                                    _selectedUserName != null &&
                                        userNames.contains(_selectedUserName)
                                    ? _selectedUserName
                                    : null,
                                isExpanded: true,
                                isDense: true,
                                decoration: const InputDecoration(
                                  labelText: 'User Name',
                                  isDense: true,
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                ),
                                items: [
                                  const DropdownMenuItem<String?>(
                                    value: null,
                                    child: Text('All Users'),
                                  ),
                                  ...userNames.map(
                                    (u) => DropdownMenuItem<String?>(
                                      value: u,
                                      child: Text(
                                        u,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ),
                                ],
                                onChanged: selfOnly
                                    ? null
                                    : (v) {
                                        setState(() {
                                          _selectedUserName = v;
                                          if (v != null &&
                                              _view ==
                                                  _IncentiveSheetView
                                                      .allUsers) {
                                            _view = _IncentiveSheetView.monthly;
                                          }
                                        });
                                      },
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: DropdownButtonFormField<int?>(
                                initialValue: _selectedMonth,
                                isExpanded: true,
                                isDense: true,
                                decoration: const InputDecoration(
                                  labelText: 'Month',
                                  isDense: true,
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                ),
                                items: [
                                  const DropdownMenuItem<int?>(
                                    value: null,
                                    child: Text('All Months'),
                                  ),
                                  ..._fyMonths.map(
                                    (m) => DropdownMenuItem<int?>(
                                      value: m.month,
                                      child: Text(m.name),
                                    ),
                                  ),
                                ],
                                onChanged: (v) {
                                  setState(() {
                                    _selectedMonth = v;
                                    _selectedDate = null;
                                    if (v != null) {
                                      _view = _IncentiveSheetView.daily;
                                    }
                                  });
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 38),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                ),
                                onPressed: _pickDate,
                                icon: const Icon(
                                  Icons.calendar_today_outlined,
                                  size: 15,
                                ),
                                label: Text(
                                  _selectedDate == null
                                      ? 'Filter by Date'
                                      : AppFormat.dateShort(_selectedDate!),
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            ),
                            if (_selectedDate != null ||
                                _selectedMonth != null ||
                                _selectedUserName != null) ...[
                              const SizedBox(width: 6),
                              IconButton(
                                tooltip: 'Clear Filters',
                                icon: const Icon(Icons.clear_rounded, size: 19),
                                onPressed: () => setState(() {
                                  _selectedUserName = null;
                                  _selectedMonth = null;
                                  _selectedDate = null;
                                  _view = _IncentiveSheetView.allUsers;
                                }),
                              ),
                            ],
                            const SizedBox(width: 6),
                            DropdownButton<int>(
                              value: _fyStartYear,
                              underline: const SizedBox.shrink(),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AdminColors.goldDark,
                              ),
                              items: [
                                for (
                                  var y = 2024;
                                  y <= DateTime.now().year + 1;
                                  y++
                                )
                                  DropdownMenuItem(
                                    value: y,
                                    child: Text('FY $y-${(y + 1) % 100}'),
                                  ),
                              ],
                              onChanged: (y) {
                                if (y != null) setState(() => _fyStartYear = y);
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        // View Switcher matching the 3 spreadsheet tables
                        Row(
                          children: [
                            _viewChip(
                              'All Users',
                              _IncentiveSheetView.allUsers,
                            ),
                            const SizedBox(width: 6),
                            _viewChip('Monthly', _IncentiveSheetView.monthly),
                            const SizedBox(width: 6),
                            _viewChip('Daily', _IncentiveSheetView.daily),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                // 2. Active Spreadsheet Table
                if (_view == _IncentiveSheetView.allUsers)
                  _buildAllUsersSheet(fyRows, userNames)
                else if (_view == _IncentiveSheetView.monthly)
                  _buildMonthlySheet(userFiltered)
                else
                  _buildDailySheet(detailFiltered),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _viewChip(String label, _IncentiveSheetView mode) {
    final active = _view == mode;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => setState(() => _view = mode),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 7),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? AdminColors.charcoal : AdminColors.surfaceAlt,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: active ? AdminColors.charcoal : AdminColors.border,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: active ? AdminColors.goldLight : AdminColors.charcoal,
            ),
          ),
        ),
      ),
    );
  }

  // TABLE 1: INCENTIVE all users
  Widget _buildAllUsersSheet(
    List<Map<String, dynamic>> rows,
    List<String> userNames,
  ) {
    final byUser = <String, ({int count, double pending, double paid})>{};
    for (final name in userNames) {
      byUser[name] = (count: 0, pending: 0.0, paid: 0.0);
    }
    for (final r in rows) {
      final name = (r['employee_name'] as String? ?? 'Unknown').trim();
      final st = r['status'] as String? ?? 'pending';
      final amt = (r['amount'] as num?)?.toDouble() ?? 0;
      final cur = byUser[name] ?? (count: 0, pending: 0.0, paid: 0.0);
      byUser[name] = (
        count: cur.count + 1,
        pending: st == 'paid' ? cur.pending : cur.pending + amt,
        paid: st == 'paid' ? cur.paid + amt : cur.paid,
      );
    }

    final entries = byUser.entries.toList()
      ..sort((a, b) {
        final totB = b.value.pending + b.value.paid;
        final totA = a.value.pending + a.value.paid;
        final cmp = totB.compareTo(totA);
        return cmp != 0 ? cmp : a.key.compareTo(b.key);
      });

    final totalCount = entries.fold<int>(0, (s, e) => s + e.value.count);
    final totalPending = entries.fold<double>(0, (s, e) => s + e.value.pending);
    final totalPaid = entries.fold<double>(0, (s, e) => s + e.value.paid);

    return _sheetCard(
      headerTitle: 'INCENTIVE ALL USERS',
      dateRangeText:
          '${AppFormat.dateShort(_fyStart)} TO ${AppFormat.dateShort(_fyEnd)}',
      headers: const ['USER', 'ITEMS', 'PENDING', 'PAID / WON'],
      flexes: const [3, 1, 2, 2],
      rows: [
        for (final e in entries)
          _SheetRowData(
            cells: [
              e.key,
              '${e.value.count}',
              AppFormat.inrWhole(e.value.pending),
              AppFormat.inrWhole(e.value.paid),
            ],
            highlightFirst: e.value.count > 0,
            onTap: () => setState(() {
              _selectedUserName = e.key;
              _view = _IncentiveSheetView.monthly;
            }),
          ),
      ],
      totalCells: [
        'TOTAL',
        '$totalCount',
        AppFormat.inrWhole(totalPending),
        AppFormat.inrWhole(totalPaid),
      ],
    );
  }

  // TABLE 2: USER <NAME> MONTHLY (APRIL - MARCH)
  Widget _buildMonthlySheet(List<Map<String, dynamic>> rows) {
    final byMonth = <int, ({int count, double pending, double paid})>{};
    for (final m in _fyMonths) {
      byMonth[m.month] = (count: 0, pending: 0.0, paid: 0.0);
    }
    for (final r in rows) {
      final dt = _txDate(r);
      final st = r['status'] as String? ?? 'pending';
      final amt = (r['amount'] as num?)?.toDouble() ?? 0;
      final cur = byMonth[dt.month] ?? (count: 0, pending: 0.0, paid: 0.0);
      byMonth[dt.month] = (
        count: cur.count + 1,
        pending: st == 'paid' ? cur.pending : cur.pending + amt,
        paid: st == 'paid' ? cur.paid + amt : cur.paid,
      );
    }

    final totalCount = rows.length;
    final totalPending = byMonth.values.fold<double>(
      0,
      (s, v) => s + v.pending,
    );
    final totalPaid = byMonth.values.fold<double>(0, (s, v) => s + v.paid);

    return _sheetCard(
      headerTitle:
          'USER: ${(_selectedUserName ?? 'ALL USERS').toUpperCase()} • MONTHLY',
      dateRangeText:
          '${AppFormat.dateShort(_fyStart)} TO ${AppFormat.dateShort(_fyEnd)}',
      headers: const ['MONTH', 'ITEMS', 'PENDING', 'PAID / WON'],
      flexes: const [3, 1, 2, 2],
      rows: [
        for (final m in _fyMonths)
          () {
            final v = byMonth[m.month]!;
            return _SheetRowData(
              cells: [
                m.name,
                '${v.count}',
                AppFormat.inrWhole(v.pending),
                AppFormat.inrWhole(v.paid),
              ],
              highlightFirst: v.count > 0,
              onTap: () => setState(() {
                _selectedMonth = m.month;
                _selectedDate = null;
                _view = _IncentiveSheetView.daily;
              }),
            );
          }(),
      ],
      totalCells: [
        'TOTAL',
        '$totalCount',
        AppFormat.inrWhole(totalPending),
        AppFormat.inrWhole(totalPaid),
      ],
    );
  }

  // TABLE 3: DAILY MONTHWISE DETAIL
  Widget _buildDailySheet(List<Map<String, dynamic>> rows) {
    final monthLabel = _selectedMonth == null
        ? 'ALL MONTHS'
        : _fyMonths.firstWhere((m) => m.month == _selectedMonth).name;
    final totalAmt = rows.fold<double>(
      0,
      (s, r) => s + ((r['amount'] as num?)?.toDouble() ?? 0),
    );

    return _sheetCard(
      headerTitle:
          'USER: ${(_selectedUserName ?? 'ALL USERS').toUpperCase()} • $monthLabel',
      dateRangeText: _selectedDate != null
          ? 'DATE: ${AppFormat.dateShort(_selectedDate!)}'
          : '${AppFormat.dateShort(_fyStart)} TO ${AppFormat.dateShort(_fyEnd)}',
      headers: const ['dd/mm/yy', 'ITEM / USER', 'NOTE / BILL', 'AMOUNT'],
      flexes: const [2, 3, 3, 2],
      rows: [
        for (final r in rows)
          _SheetRowData(
            cells: [
              AppFormat.dateShort(_txDate(r)),
              '${r['item_name'] ?? '-'}\n${r['employee_name'] ?? ''}',
              '${r['bill_number'] ?? '-'}\n${r['role_name'] ?? ''} · ${r['percentage_applied'] ?? 0}% (${(r['status'] as String? ?? 'pending').toUpperCase()})',
              AppFormat.inrExact((r['amount'] as num?)?.toDouble() ?? 0),
            ],
            onTap: (r['status'] as String? ?? 'pending') == 'pending'
                ? () async {
                    await ref
                        .read(incentivesRepositoryProvider)
                        .markPaid(r['id'] as String);
                    ref.invalidate(incentiveTxListProvider);
                  }
                : null,
          ),
      ],
      totalCells: [
        'TOTAL',
        '${rows.length} entries',
        '',
        AppFormat.inrExact(totalAmt),
      ],
      emptyMessage: 'No incentive entries found for selected filters.',
    );
  }

  Widget _sheetCard({
    required String headerTitle,
    required String dateRangeText,
    required List<String> headers,
    required List<int> flexes,
    required List<_SheetRowData> rows,
    required List<String> totalCells,
    String? emptyMessage,
  }) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Sheet Banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            color: AdminColors.charcoal,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    headerTitle,
                    style: const TextStyle(
                      color: AdminColors.goldLight,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  dateRangeText,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),

          // Column Headers
          Container(
            color: AdminColors.infoSoft.withValues(alpha: 0.7),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                for (var i = 0; i < headers.length; i++)
                  Expanded(
                    flex: flexes[i],
                    child: Text(
                      headers[i],
                      textAlign: i == headers.length - 1 || i == 1
                          ? TextAlign.right
                          : TextAlign.left,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AdminColors.charcoal,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),

          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                emptyMessage ?? 'No data available.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AdminColors.muted,
                ),
              ),
            )
          else
            for (var rIdx = 0; rIdx < rows.length; rIdx++) ...[
              InkWell(
                onTap: rows[rIdx].onTap,
                child: Container(
                  color: rIdx.isEven
                      ? AdminColors.surface
                      : AdminColors.background,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      for (var i = 0; i < rows[rIdx].cells.length; i++)
                        Expanded(
                          flex: flexes[i],
                          child: Container(
                            padding: i == 0 && rows[rIdx].highlightFirst
                                ? const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 2,
                                  )
                                : null,
                            decoration: i == 0 && rows[rIdx].highlightFirst
                                ? BoxDecoration(
                                    color: AdminColors.goldSoft,
                                    borderRadius: BorderRadius.circular(4),
                                  )
                                : null,
                            child: Text(
                              rows[rIdx].cells[i],
                              textAlign: i == headers.length - 1 || i == 1
                                  ? TextAlign.right
                                  : TextAlign.left,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: i == 0 || i == headers.length - 1
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: AdminColors.charcoal,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const Divider(height: 1),
            ],

          // TOTAL row
          Container(
            color: AdminColors.goldSoft,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            child: Row(
              children: [
                for (var i = 0; i < totalCells.length; i++)
                  Expanded(
                    flex: flexes[i],
                    child: Text(
                      totalCells[i],
                      textAlign: i == headers.length - 1 || i == 1
                          ? TextAlign.right
                          : TextAlign.left,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AdminColors.charcoal,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SheetRowData {
  final List<String> cells;
  final bool highlightFirst;
  final VoidCallback? onTap;

  const _SheetRowData({
    required this.cells,
    this.highlightFirst = false,
    this.onTap,
  });
}

class IncentiveByWorkerScreen extends ConsumerStatefulWidget {
  final String? breadcrumb;
  const IncentiveByWorkerScreen({super.key, this.breadcrumb});

  @override
  ConsumerState<IncentiveByWorkerScreen> createState() =>
      _IncentiveByWorkerScreenState();
}

class _IncentiveByWorkerScreenState
    extends ConsumerState<IncentiveByWorkerScreen> {
  final _searchCtrl = TextEditingController();
  DateTime? _filterDate;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  DateTime _txDate(Map<String, dynamic> r) {
    return DateTime.tryParse(r['created_at'] as String? ?? '')?.toLocal() ??
        DateTime.now();
  }

  double _txPieces(Map<String, dynamic> r) {
    final bi = r['bill_items'];
    if (bi is Map) {
      final q = (bi['quantity'] as num?)?.toDouble();
      if (q != null && q > 0) return q;
    }
    return 1;
  }

  String _fmtPc(double v) => (v - v.roundToDouble()).abs() < 0.01
      ? v.round().toString()
      : v.toStringAsFixed(2);

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _filterDate ?? now,
      firstDate: DateTime(2023),
      lastDate: DateTime(2032),
    );
    if (picked != null) {
      setState(() => _filterDate = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(incentiveTxListProvider);
    final pad = Responsive.pagePadding(context);

    return Scaffold(
      drawer: const AdminDrawer(),
      appBar: AppBar(
        leading: const AdminDrawerMenuButton(),
        title: Text(widget.breadcrumb ?? 'Staff › Incentive by Worker'),
        actions: [
          IconButton(
            tooltip: _filterDate == null ? 'Filter by date' : 'Change date',
            icon: Icon(
              Icons.calendar_today_rounded,
              color: _filterDate != null ? AdminColors.goldDark : null,
            ),
            onPressed: _pickDate,
          ),
          if (_filterDate != null)
            IconButton(
              tooltip: 'Clear date filter',
              icon: const Icon(Icons.close_rounded),
              onPressed: () => setState(() => _filterDate = null),
            ),
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref.invalidate(incentiveTxListProvider),
          ),
          const BackButton(),
        ],
      ),
      body: async.when(
        loading: () =>
            const AdminLoadingView(message: 'Loading worker incentives...'),
        error: (e, _) => AdminErrorView(
          error: e.toString(),
          onRetry: () => ref.invalidate(incentiveTxListProvider),
        ),
        data: (allRows) {
          final query = _searchCtrl.text.trim().toLowerCase();
          final rows = allRows.where((r) {
            if ((r['status'] as String? ?? '') == 'reversed') return false;
            if (_filterDate != null) {
              final d = _txDate(r);
              if (d.year != _filterDate!.year ||
                  d.month != _filterDate!.month ||
                  d.day != _filterDate!.day) {
                return false;
              }
            }
            if (query.isNotEmpty) {
              final name = (r['employee_name'] as String? ?? '').toLowerCase();
              final item = (r['item_name'] as String? ?? '').toLowerCase();
              final bill = (r['bill_number'] as String? ?? '').toLowerCase();
              if (!name.contains(query) &&
                  !item.contains(query) &&
                  !bill.contains(query)) {
                return false;
              }
            }
            return true;
          }).toList();

          // Group by worker (employee_id or employee_name)
          final byWorker = <String, List<Map<String, dynamic>>>{};
          for (final r in rows) {
            final empId = (r['employee_id'] as String? ?? '').trim();
            final empName = (r['employee_name'] as String? ?? 'Staff').trim();
            final key = empId.isNotEmpty ? empId : empName.toLowerCase();
            byWorker.putIfAbsent(key, () => []).add(r);
          }

          final workerGroups =
              byWorker.values.map((list) {
                final name =
                    (list.first['employee_name'] as String? ?? 'Staff').trim();
                final roles = <String>{};
                final seenBillItems = <String, double>{};
                double fallbackPieces = 0;
                double totalAmt = 0;
                double paidAmt = 0;
                double pendingAmt = 0;

                for (final r in list) {
                  final role = (r['role_name'] as String? ?? '').trim();
                  if (role.isNotEmpty) roles.add(role);
                  final amt = (r['amount'] as num?)?.toDouble() ?? 0;
                  totalAmt += amt;
                  if ((r['status'] as String? ?? 'pending') == 'paid') {
                    paidAmt += amt;
                  } else {
                    pendingAmt += amt;
                  }
                  final pc = _txPieces(r);
                  final biId = (r['bill_item_id'] as String? ?? '').trim();
                  if (biId.isNotEmpty) {
                    seenBillItems.putIfAbsent(biId, () => pc);
                  } else {
                    fallbackPieces += pc;
                  }
                }
                final totalPc =
                    seenBillItems.values.fold<double>(0, (s, v) => s + v) +
                    fallbackPieces;

                return (
                  name: name,
                  roles: roles,
                  entries: list,
                  totalPc: totalPc,
                  totalAmt: totalAmt,
                  paidAmt: paidAmt,
                  pendingAmt: pendingAmt,
                );
              }).toList()..sort((a, b) {
                final cmp = b.totalAmt.compareTo(a.totalAmt);
                return cmp != 0 ? cmp : a.name.compareTo(b.name);
              });

          final grandTotalAmt = workerGroups.fold<double>(
            0,
            (s, w) => s + w.totalAmt,
          );
          final grandTotalPc = workerGroups.fold<double>(
            0,
            (s, w) => s + w.totalPc,
          );

          return RefreshIndicator(
            color: AdminColors.goldDark,
            onRefresh: () => ref.refresh(incentiveTxListProvider.future),
            child: ResponsiveContainer(
              maxWidth: 960,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.all(pad),
                children: [
                  TextField(
                    controller: _searchCtrl,
                    decoration: InputDecoration(
                      hintText: 'Search worker, product, or bill no...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _searchCtrl.text.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.clear_rounded),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() {});
                              },
                            ),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 10),
                  // Overall summary strip
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AdminColors.charcoal,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _filterDate == null
                                    ? 'ALL WORKERS INCENTIVE'
                                    : 'DATE: ${AppFormat.dateShort(_filterDate!)}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: AdminColors.goldLight,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${workerGroups.length} Workers • ${_fmtPc(grandTotalPc)} pc',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: Colors.white70,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: AdminColors.goldDark,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            AppFormat.inrExact(grandTotalAmt),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (workerGroups.isEmpty)
                    const AdminEmptyView(
                      icon: Icons.payments_outlined,
                      title: 'No worker incentives found',
                      subtitle:
                          'Completed bills with assigned staff will appear here.',
                    )
                  else
                    for (final w in workerGroups)
                      Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        clipBehavior: Clip.antiAlias,
                        child: ExpansionTile(
                          initiallyExpanded: workerGroups.length <= 5,
                          tilePadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  w.name,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: AdminColors.charcoal,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AdminColors.goldSoft,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  '${_fmtPc(w.totalPc)} pc',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: AdminColors.goldDark,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AdminColors.successSoft,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  AppFormat.inrExact(w.totalAmt),
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: AdminColors.success,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              '${w.roles.join(', ')} • Paid: ${AppFormat.inrExact(w.paidAmt)} • Pending: ${AppFormat.inrExact(w.pendingAmt)}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AdminColors.muted,
                              ),
                            ),
                          ),
                          children: [
                            Container(
                              color: AdminColors.infoSoft.withValues(
                                alpha: 0.65,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              child: const Row(
                                children: [
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      'DATE',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: AdminColors.charcoal,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 4,
                                    child: Text(
                                      'PRODUCT',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: AdminColors.charcoal,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 1,
                                    child: Text(
                                      'PC',
                                      textAlign: TextAlign.right,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: AdminColors.charcoal,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      'EARNING',
                                      textAlign: TextAlign.right,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: AdminColors.charcoal,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            for (final e in w.entries)
                              Container(
                                decoration: const BoxDecoration(
                                  border: Border(
                                    top: BorderSide(color: AdminColors.border),
                                  ),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 7,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      flex: 2,
                                      child: Text(
                                        AppFormat.dateShort(_txDate(e)),
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: AdminColors.charcoal,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 4,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            (e['item_name'] as String? ?? '-')
                                                .trim(),
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: AdminColors.charcoal,
                                            ),
                                          ),
                                          Text(
                                            '${e['bill_number'] ?? '-'} • ${e['role_name'] ?? ''}',
                                            style: const TextStyle(
                                              fontSize: 10.5,
                                              color: AdminColors.muted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Expanded(
                                      flex: 1,
                                      child: Text(
                                        _fmtPc(_txPieces(e)),
                                        textAlign: TextAlign.right,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: AdminColors.charcoal,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 2,
                                      child: Text(
                                        AppFormat.inrExact(
                                          (e['amount'] as num?)?.toDouble() ??
                                              0,
                                        ),
                                        textAlign: TextAlign.right,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: AdminColors.success,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            Container(
                              color: AdminColors.goldSoft.withValues(
                                alpha: 0.45,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              child: Row(
                                children: [
                                  const Expanded(
                                    flex: 6,
                                    child: Text(
                                      'TOTAL',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        color: AdminColors.charcoal,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 1,
                                    child: Text(
                                      _fmtPc(w.totalPc),
                                      textAlign: TextAlign.right,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        color: AdminColors.goldDark,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      AppFormat.inrExact(w.totalAmt),
                                      textAlign: TextAlign.right,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                        color: AdminColors.charcoal,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
