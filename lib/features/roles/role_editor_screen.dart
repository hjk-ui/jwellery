import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/supabase_service.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/utils/responsive.dart';
import '../../shared/admin_shell.dart';
import '../auth/auth_models.dart';
import '../notifications/notifications_screen.dart';
import 'role_model.dart';
import 'roles_screen.dart';

/// Mobile-first vertical Access Type / Role creator & permission editor.
/// Permission controls wrap inside each module card, so narrow screens never
/// need to scroll sideways and each action remains readable and tappable.
class RoleEditorScreen extends ConsumerStatefulWidget {
  final RoleModel? existing;
  const RoleEditorScreen({super.key, this.existing});

  @override
  ConsumerState<RoleEditorScreen> createState() => _RoleEditorScreenState();
}

class _RoleEditorScreenState extends ConsumerState<RoleEditorScreen> {
  static const List<String> _cols = ['add', 'edit', 'delete', 'cancel', 'view'];
  static const List<String> _colLabels = [
    'ADD',
    'EDIT',
    'DEL',
    'CANCEL',
    'VIEW',
  ];

  static const List<({String key, String label})> _matrixRows = [
    (key: 'leads', label: 'LEADS'),
    (key: 'billing', label: 'BILLING'),
    (key: 'cashier', label: 'CASHIER'),
    (key: 'reports_stock', label: 'STOCK'),
    (key: 'users', label: 'USERS'),
    (key: 'roles', label: 'ROLES'),
    (key: 'incentive', label: 'INCENTIVE'),
    (key: 'current_rate', label: 'CURRENT RATE'),
    (key: 'inventory', label: 'INVENTORY'),
  ];

  late final TextEditingController _nameCtrl;
  bool _isActive = true;
  bool _saving = false;

  late Map<String, Map<String, bool>> _matrix;
  bool _reportsView = false;
  bool _salesTodayOnly = false;
  bool _salesAll = false;
  bool _incentiveSelfOnly = false;
  bool _incentiveAll = false;
  bool _notificationView = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _isActive = e?.isActive ?? true;

    _matrix = {
      for (final r in _matrixRows) r.key: {for (final c in _cols) c: false},
    };

    if (e != null && e.description.trim().isNotEmpty) {
      _loadMatrixFromJson(e.description);
    }
  }

  void _loadMatrixFromJson(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;
      final m = decoded['matrix'];
      if (m is Map<String, dynamic>) {
        for (final r in _matrixRows) {
          final rowMap = m[r.key];
          if (rowMap is Map<String, dynamic>) {
            for (final c in _cols) {
              _matrix[r.key]![c] = rowMap[c] as bool? ?? false;
            }
          }
        }
      }
      _reportsView = decoded['reports_view'] as bool? ?? false;
      _salesTodayOnly = decoded['sales_today_only'] as bool? ?? false;
      _salesAll = decoded['sales_all'] as bool? ?? false;
      _incentiveSelfOnly = decoded['incentive_self_only'] as bool? ?? false;
      _incentiveAll = decoded['incentive_all'] as bool? ?? false;
      _notificationView = decoded['notification_view'] as bool? ?? false;
    } catch (_) {}
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  bool _isColumnAllChecked(String col) {
    for (final r in _matrixRows) {
      if (!(_matrix[r.key]![col] ?? false)) return false;
    }
    if (col == 'view' && (!_reportsView || !_notificationView)) return false;
    return true;
  }

  void _toggleColumnAll(String col, bool value) {
    setState(() {
      for (final r in _matrixRows) {
        _matrix[r.key]![col] = value;
      }
      if (col == 'view') {
        _reportsView = value;
        _notificationView = value;
        _salesAll = value;
        _incentiveAll = value;
        if (value) {
          _salesTodayOnly = false;
          _incentiveSelfOnly = false;
        }
      }
    });
  }

  String _slugCode(String name) {
    final slug = name
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return slug.isEmpty
        ? 'access_${DateTime.now().millisecondsSinceEpoch}'
        : slug;
  }

  String _describeChanges(RolePermissions prev) {
    final changes = <String>[];
    for (final mod in _matrix.keys) {
      final added = <String>[];
      final removed = <String>[];
      for (final col in _cols) {
        final before = prev.can(mod, col);
        final after = _matrix[mod]?[col] ?? false;
        if (!before && after) added.add(col.toUpperCase());
        if (before && !after) removed.add(col.toUpperCase());
      }
      final label = mod.toUpperCase().replaceAll('_', ' ');
      if (added.isNotEmpty) changes.add('$label: +${added.join(", ")}');
      if (removed.isNotEmpty) changes.add('$label: -${removed.join(", ")}');
    }
    if (prev.notificationView != _notificationView) {
      changes.add(
        'NOTIFICATION: ${_notificationView ? "VIEW ON" : "VIEW OFF"}',
      );
    }
    if (prev.reportsView != _reportsView) {
      changes.add('REPORTS: ${_reportsView ? "VIEW ON" : "VIEW OFF"}');
    }
    if (changes.isEmpty) return 'Permissions updated for your Access Type.';
    return changes.take(4).join(' • ');
  }

  Future<void> _notifyRoleUsers({
    required String roleId,
    required String roleName,
    required String roleCode,
    required String summary,
  }) async {
    try {
      final rows = await SupabaseService.client
          .from('employees')
          .select('auth_user_id')
          .eq('role_id', roleId)
          .eq('is_active', true);

      final authIds = List<Map<String, dynamic>>.from(rows as List)
          .map((r) => r['auth_user_id'] as String?)
          .whereType<String>()
          .toSet()
          .toList();

      final repo = ref.read(notificationsRepositoryProvider);
      if (authIds.isEmpty) {
        await repo.createNotification(
          title: '$roleName Permissions Updated',
          body: summary,
          eventType: 'role',
          targetRole: roleCode,
        );
      } else {
        for (final uid in authIds) {
          await repo.createNotification(
            title: '$roleName Permissions Updated',
            body: summary,
            eventType: 'role',
            targetRole: roleCode,
            targetUserId: uid,
          );
        }
      }
    } catch (_) {
      // Non-blocking
    }
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter an Access Name.')),
      );
      return;
    }

    final payloadJson = jsonEncode({
      'matrix': _matrix,
      'reports_view': _reportsView,
      'sales_today_only': _salesTodayOnly,
      'sales_all': _salesAll,
      'incentive_self_only': _incentiveSelfOnly,
      'incentive_all': _incentiveAll,
      'notification_view': _notificationView,
    });

    final prevPerms = widget.existing != null
        ? RolePermissions.fromRoleDescription(widget.existing!.description)
        : null;
    final roleCode = widget.existing?.code ?? _slugCode(name);

    setState(() => _saving = true);
    try {
      await ref
          .read(rolesRepositoryProvider)
          .saveRole(
            id: widget.existing?.id,
            role: RoleModel(
              id: widget.existing?.id ?? '',
              name: name,
              code: roleCode,
              accessType: widget.existing?.accessType ?? 'staff',
              description: payloadJson,
              isActive: _isActive,
            ),
          );
      if (widget.existing != null && prevPerms != null) {
        await _notifyRoleUsers(
          roleId: widget.existing!.id,
          roleName: name,
          roleCode: roleCode,
          summary: _describeChanges(prevPerms),
        );
      }
      ref.invalidate(rolesListProvider);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Access Type "$name" saved!')));
        Navigator.of(context).pop();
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
    return Scaffold(
      drawer: const AdminDrawer(),
      appBar: AppBar(
        leading: const AdminDrawerMenuButton(),
        title: Text(
          widget.existing == null
              ? 'Add Role / Access Type'
              : 'Edit Access Type',
        ),
        actions: const [BackButton()],
      ),
      body: ResponsiveContainer(
        maxWidth: 760,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
        children: [
          // 1. ACCESS NAME card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        'ACCESS NAME =',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: AdminColors.charcoal,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _nameCtrl,
                          textCapitalization: TextCapitalization.characters,
                          decoration: const InputDecoration(
                            hintText: 'e.g. STAFF, CASHIER',
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Active',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    value: _isActive,
                    onChanged: (v) => setState(() => _isActive = v),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          _permissionsSheet(),
        ],
      ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          decoration: const BoxDecoration(
            color: AdminColors.surface,
            border: Border(top: BorderSide(color: AdminColors.border)),
          ),
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: const Icon(Icons.check_circle_outline_rounded),
                    label: Text(_saving ? 'Saving...' : 'Save Access Type'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _permissionsSheet() {
    return Container(
      decoration: BoxDecoration(
        color: AdminColors.surface,
        border: Border.all(color: AdminColors.border),
        borderRadius: BorderRadius.circular(8),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 7),
            color: AdminColors.goldSoft,
            child: const Text(
              'PERMISSIONS',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AdminColors.goldDark,
                letterSpacing: 0.5,
              ),
            ),
          ),
          _gridRow([
            _sheetCell(''),
            for (final col in _cols)
              _sheetCell('ALL', child: _allToggle(col), bold: true),
          ], color: AdminColors.background),
          _gridRow([
            _sheetCell(''),
            for (final label in _colLabels) _sheetCell(label, bold: true),
          ], color: AdminColors.goldSoft),
          _gridPermissionRow('LEADS', 'leads'),
          _gridPermissionRow('BILLING', 'billing'),
          _gridPermissionRow('USERS', 'users'),
          _gridPermissionRow('ROLES', 'roles'),
          _gridPermissionRow('INCENTIVE', 'incentive'),
          _gridPermissionRow('CURRENT RATE', 'current_rate'),
          _gridPermissionRow('INVENTORY', 'inventory'),
          _gridRow([
            _sheetCell('NOTIFICATION'),
            for (var i = 0; i < 4; i++) _sheetCell(''),
            _valueCell(
              _notificationView,
              () => setState(() => _notificationView = !_notificationView),
            ),
          ]),
          _gridRow([
            _sheetCell('REPORTS', bold: true),
            for (var i = 0; i < 4; i++) _sheetCell(''),
            _valueCell(
              _reportsView,
              () => setState(() => _reportsView = !_reportsView),
            ),
          ], color: AdminColors.background),
          _gridPermissionRow('   STOCK', 'reports_stock'),
          _wideDetailGridRow(
            '   SALES',
            'TODAY SALES ONLY',
            _salesTodayOnly,
            () => setState(() {
              _salesTodayOnly = !_salesTodayOnly;
              if (_salesTodayOnly) _salesAll = false;
            }),
            _salesAll,
            () => setState(() {
              _salesAll = !_salesAll;
              if (_salesAll) _salesTodayOnly = false;
            }),
          ),
          _wideDetailGridRow(
            '   INCENTIVE',
            'SELF DATA',
            _incentiveSelfOnly,
            () => setState(() {
              _incentiveSelfOnly = !_incentiveSelfOnly;
              if (_incentiveSelfOnly) _incentiveAll = false;
            }),
            _incentiveAll,
            () => setState(() {
              _incentiveAll = !_incentiveAll;
              if (_incentiveAll) _incentiveSelfOnly = false;
            }),
          ),
        ],
      ),
    );
  }

  Widget _gridPermissionRow(String label, String key) => _gridRow([
    _sheetCell(label),
    for (final col in _cols)
      _valueCell(
        _matrix[key]![col] ?? false,
        () =>
            setState(() => _matrix[key]![col] = !(_matrix[key]![col] ?? false)),
      ),
  ]);

  Widget _gridRow(List<Widget> cells, {Color? color}) => Row(
    children: [
      Expanded(flex: 31, child: _gridCell(cells[0], color)),
      for (var i = 1; i < cells.length; i++)
        Expanded(flex: 20, child: _gridCell(cells[i], color)),
    ],
  );

  Widget _gridCell(Widget child, Color? color) => Container(
    constraints: const BoxConstraints(minHeight: 32),
    decoration: BoxDecoration(
      color: color,
      border: Border(
        right: BorderSide(color: AdminColors.border, width: 0.7),
        bottom: BorderSide(color: AdminColors.border, width: 0.7),
      ),
    ),
    alignment: Alignment.center,
    child: child,
  );

  Widget _wideDetailGridRow(
    String label,
    String detailLabel,
    bool detailValue,
    VoidCallback onDetailTap,
    bool allValue,
    VoidCallback onAllTap,
  ) => Row(
    children: [
      Expanded(flex: 31, child: _gridCell(_sheetCell(label), null)),
      Expanded(
        flex: 80,
        child: _gridCell(
          _wideToggleCell(detailLabel, detailValue, onDetailTap),
          null,
        ),
      ),
      Expanded(
        flex: 20,
        child: _gridCell(
          _valueCell(
            allValue,
            onAllTap,
            trueLabel: 'ALL',
            falseLabel: 'NO',
          ),
          null,
        ),
      ),
    ],
  );

  Widget _wideToggleCell(String label, bool value, VoidCallback onTap) =>
      InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 34),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
          color: value ? AdminColors.successSoft : null,
          child: Row(
            children: [
              SizedBox(
                width: 22,
                height: 22,
                child: Checkbox(
                  value: value,
                  activeColor: AdminColors.success,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                  onChanged: (_) => onTap(),
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  '$label = ${value ? "YES" : "NO"}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: value ? AdminColors.success : AdminColors.charcoal,
                  ),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _allToggle(String col) {
    final value = _isColumnAllChecked(col);
    return InkWell(
      onTap: () => _toggleColumnAll(col, !value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Text(
          value ? '✓' : 'ALL',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: value ? 16 : 10,
            fontWeight: FontWeight.w800,
            color: AdminColors.goldDark,
          ),
        ),
      ),
    );
  }

  Widget _valueCell(
    bool value,
    VoidCallback onTap, {
    String trueLabel = 'YES',
    String falseLabel = 'NO',
  }) =>
      InkWell(
        onTap: onTap,
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 31),
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
          color: value ? AdminColors.successSoft : null,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 20,
                height: 20,
                child: Checkbox(
                  value: value,
                  activeColor: AdminColors.success,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                  onChanged: (_) => onTap(),
                ),
              ),
              const SizedBox(width: 2),
              Flexible(
                child: Text(
                  value ? trueLabel : falseLabel,
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: value ? AdminColors.success : AdminColors.charcoal,
                  ),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _sheetCell(
    String text, {
    Widget? child,
    VoidCallback? onTap,
    TextAlign align = TextAlign.center,
    Color? color,
    bool bold = false,
  }) => InkWell(
    onTap: onTap,
    child: Container(
      constraints: const BoxConstraints(minHeight: 31),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 5),
      color: color,
      child:
          child ??
          Text(
            text,
            textAlign: align,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              height: 1.1,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              color: AdminColors.charcoal,
            ),
          ),
    ),
  );
}
