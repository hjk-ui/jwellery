import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/services/supabase_service.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/widgets/admin_widgets.dart';
import '../../shared/admin_shell.dart';
import '../auth/auth_provider.dart';
import '../auth/auth_repository.dart';
import '../roles/roles_screen.dart';
import 'employee_form_screen.dart';
import 'employee_model.dart';
import 'employees_repository.dart';

class EmployeesScreen extends ConsumerStatefulWidget {
  final String? breadcrumb;
  const EmployeesScreen({super.key, this.breadcrumb});

  @override
  ConsumerState<EmployeesScreen> createState() => _EmployeesScreenState();
}

class _EmployeesScreenState extends ConsumerState<EmployeesScreen> {
  static const String _orderPrefsKey = 'staff_order_v1';
  final _searchCtrl = TextEditingController();
  final Map<String, String?> _selectedRoleByEmpId = {};
  final Set<String> _busyIds = {};
  List<String> _customOrder = const [];

  @override
  void initState() {
    super.initState();
    _loadOrder();
  }

  Future<void> _loadOrder() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(_orderPrefsKey);
      if (saved != null && mounted) {
        setState(() => _customOrder = saved);
      }
    } catch (_) {}
  }

  Future<void> _saveOrder(List<String> ids) async {
    setState(() => _customOrder = ids);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_orderPrefsKey, ids);
    } catch (_) {}
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _approve(String empId, String empName, String? roleId) async {
    if (roleId == null || roleId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select an Access Type before approving.'),
        ),
      );
      return;
    }
    setState(() => _busyIds.add(empId));
    try {
      await ref
          .read(employeesRepositoryProvider)
          .approveEmployee(id: empId, roleId: roleId);
      ref.invalidate(employeesListProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$empName approved & activated!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(SupabaseService.readableError(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _busyIds.remove(empId));
    }
  }

  bool _syncingAuth = false;

  Future<void> _syncAllExistingLogins(List<EmployeeModel> list) async {
    if (_syncingAuth) return;
    setState(() => _syncingAuth = true);
    int synced = 0;
    try {
      for (final e in list) {
        final pass = (e.futurePasswordNote ?? '').trim();
        if (pass.length < 6) continue;
        final cleanPhone = e.phone.replaceAll(RegExp(r'\D'), '');
        if (cleanPhone.length == 10) {
          await SupabaseService.client.rpc(
            'sync_staff_auth_login',
            params: {
              'p_employee_id': e.id,
              'p_phone': cleanPhone,
              'p_password': pass,
            },
          );
          await StaffLoginDirectory.put(
            e.fullName,
            AuthRepository.staffEmailFromPhone(cleanPhone),
          );
          synced++;
        } else {
          final authKey = e.id.hashCode
              .abs()
              .toString()
              .padLeft(10, '9')
              .substring(0, 10);
          final authEmail = AuthRepository.staffEmailFromPhone(authKey);
          await SupabaseService.client.rpc(
            'sync_staff_auth_login',
            params: {
              'p_employee_id': e.id,
              'p_phone': authKey,
              'p_password': pass,
            },
          );
          await SupabaseService.client
              .from('employees')
              .update({
                'phone': e.phone,
                'future_username': authEmail,
              })
              .eq('id', e.id);
          await StaffLoginDirectory.put(e.fullName, authEmail);
          synced++;
        }
      }
      ref.invalidate(employeesListProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Synced $synced user login(s) to Supabase Auth!'),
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
      if (mounted) setState(() => _syncingAuth = false);
    }
  }

  Future<void> _reject(String empId, String empName) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reject & Delete Account?'),
        content: Text(
          'This will remove "$empName" from Employees. Are you sure?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AdminColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Reject'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _busyIds.add(empId));
    try {
      await ref.read(employeesRepositoryProvider).deleteEmployee(empId);
      ref.invalidate(employeesListProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$empName rejected and removed.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(SupabaseService.readableError(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _busyIds.remove(empId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final empAsync = ref.watch(employeesListProvider);
    final roles = ref.watch(rolesListProvider).value ?? [];
    final admin = ref.watch(adminAuthProvider).admin;
    final canAdd = admin == null || admin.permissions.canAdd('users');
    final canEdit = admin == null || admin.permissions.canEdit('users');
    final q = _searchCtrl.text.trim().toLowerCase();

    return Scaffold(
      drawer: const AdminDrawer(),
      appBar: AppBar(
        leading: const AdminDrawerMenuButton(),
        title: Text(widget.breadcrumb ?? 'Employees'),
        actions: [
          if (canEdit)
            IconButton(
              tooltip: 'Sync All Logins to Auth',
              icon: _syncingAuth
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.sync_rounded),
              onPressed: _syncingAuth
                  ? null
                  : () {
                      final list = empAsync.value ?? const <EmployeeModel>[];
                      _syncAllExistingLogins(list);
                    },
            ),
          const BackButton(),
        ],
      ),
      floatingActionButton: canAdd
          ? FloatingActionButton.extended(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const EmployeeFormScreen()),
              ),
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: const Text('Add Employee'),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                isDense: true,
                hintText: 'Search employee name, phone or role...',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
          Expanded(
            child: empAsync.when(
              loading: () => const AdminLoadingView(),
              error: (e, _) => AdminErrorView(
                error: e.toString(),
                onRetry: () => ref.invalidate(employeesListProvider),
              ),
              data: (list) {
                final filtered = list.where((e) {
                  if (q.isEmpty) return true;
                  return e.fullName.toLowerCase().contains(q) ||
                      e.phone.toLowerCase().contains(q) ||
                      (e.roleName ?? '').toLowerCase().contains(q);
                }).toList()
                  ..sort((a, b) {
                    final idxA = _customOrder.indexOf(a.id);
                    final idxB = _customOrder.indexOf(b.id);
                    if (idxA >= 0 && idxB >= 0) return idxA.compareTo(idxB);
                    if (idxA >= 0) return -1;
                    if (idxB >= 0) return 1;
                    if (a.isActive == b.isActive) {
                      return a.fullName.compareTo(b.fullName);
                    }
                    return a.isActive ? 1 : -1;
                  });

                if (filtered.isEmpty) {
                  return AdminEmptyView(
                    icon: Icons.badge_outlined,
                    title: 'No employees found',
                    subtitle:
                        'Add staff records with KYC docs (Aadhaar, PAN) for teams, leads, and incentives.',
                    actionLabel: canAdd ? 'Add Employee' : null,
                    onAction: canAdd
                        ? () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const EmployeeFormScreen(),
                              ),
                            )
                        : null,
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async {
                    ref.invalidate(employeesListProvider);
                    ref.invalidate(rolesListProvider);
                  },
                  child: Column(
                    children: [
                      // Index Table Header
                      Container(
                        margin: const EdgeInsets.fromLTRB(10, 4, 10, 0),
                        decoration: BoxDecoration(
                          color: AdminColors.surfaceAlt,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(10),
                          ),
                          border: Border.all(color: AdminColors.border),
                        ),
                        child: IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _indexHeaderCell('Sr.No', flex: 1, center: true),
                              _indexHeaderCell('Img', flex: 1, center: true),
                              _indexHeaderCell('Name', flex: 3),
                              _indexHeaderCell('Type', flex: 2),
                              _indexHeaderCell(
                                'Edit',
                                flex: 1,
                                center: true,
                                last: true,
                              ),
                            ],
                          ),
                        ),
                      ),
                      Expanded(
                        child: Container(
                          margin: const EdgeInsets.fromLTRB(10, 0, 10, 84),
                          decoration: const BoxDecoration(
                            color: AdminColors.surface,
                            borderRadius: BorderRadius.vertical(
                              bottom: Radius.circular(10),
                            ),
                            border: Border(
                              left: BorderSide(color: AdminColors.border),
                              right: BorderSide(color: AdminColors.border),
                              bottom: BorderSide(color: AdminColors.border),
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: ReorderableListView.builder(
                            buildDefaultDragHandles: false,
                            padding: EdgeInsets.zero,
                            itemCount: filtered.length,
                            onReorderItem: (oldIndex, newIndex) {
                              final reordered = [...filtered];
                              final moved = reordered.removeAt(oldIndex);
                              reordered.insert(newIndex, moved);
                              if (q.isEmpty) {
                                _saveOrder(
                                  reordered.map((e) => e.id).toList(),
                                );
                              } else {
                                final fullIds = list.map((e) => e.id).toList();
                                final existingOrder = _customOrder.isNotEmpty
                                    ? [..._customOrder]
                                    : fullIds;
                                for (final id in fullIds) {
                                  if (!existingOrder.contains(id)) {
                                    existingOrder.add(id);
                                  }
                                }
                                existingOrder.remove(moved.id);
                                final anchorIdx =
                                    newIndex < reordered.length - 1
                                        ? existingOrder.indexOf(
                                            reordered[newIndex + 1].id,
                                          )
                                        : existingOrder.length;
                                existingOrder.insert(
                                  anchorIdx < 0
                                      ? existingOrder.length
                                      : anchorIdx,
                                  moved.id,
                                );
                                _saveOrder(existingOrder);
                              }
                            },
                            itemBuilder: (_, idx) {
                              final e = filtered[idx];
                              final isPending = !e.isActive;
                              final isBusy = _busyIds.contains(e.id);
                              final chosenRoleId =
                                  _selectedRoleByEmpId.containsKey(e.id)
                                      ? _selectedRoleByEmpId[e.id]
                                      : e.roleId;
                              final safeRoleId =
                                  roles.any((r) => r.id == chosenRoleId)
                                      ? chosenRoleId
                                      : null;

                              return ReorderableDelayedDragStartListener(
                                key: ValueKey(e.id),
                                index: idx,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: isPending
                                        ? AdminColors.warningSoft.withValues(
                                            alpha: 0.25,
                                          )
                                        : AdminColors.surface,
                                    border: const Border(
                                      bottom: BorderSide(
                                        color: AdminColors.border,
                                        width: 0.7,
                                      ),
                                    ),
                                  ),
                                  child: Column(
                                    children: [
                                      InkWell(
                                        onTap: canEdit
                                            ? () => Navigator.of(context).push(
                                                  MaterialPageRoute(
                                                    builder: (_) =>
                                                        EmployeeFormScreen(
                                                          existing: e,
                                                        ),
                                                  ),
                                                )
                                            : null,
                                        child: IntrinsicHeight(
                                          child: Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.stretch,
                                            children: [
                                              // 1. Sr.No
                                              Expanded(
                                                flex: 1,
                                                child: Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 4,
                                                    vertical: 8,
                                                  ),
                                                  decoration:
                                                      const BoxDecoration(
                                                    border: Border(
                                                      right: BorderSide(
                                                        color:
                                                            AdminColors.border,
                                                        width: 0.7,
                                                      ),
                                                    ),
                                                  ),
                                                  alignment: Alignment.center,
                                                  child: Text(
                                                    '${idx + 1}',
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: AdminColors.muted,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              // 2. Image
                                              Expanded(
                                                flex: 1,
                                                child: Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 4,
                                                    vertical: 5,
                                                  ),
                                                  decoration:
                                                      const BoxDecoration(
                                                    border: Border(
                                                      right: BorderSide(
                                                        color:
                                                            AdminColors.border,
                                                        width: 0.7,
                                                      ),
                                                    ),
                                                  ),
                                                  alignment: Alignment.center,
                                                  child: CircleAvatar(
                                                    radius: 15,
                                                    backgroundColor: e.isActive
                                                        ? AdminColors.goldSoft
                                                        : AdminColors
                                                            .warningSoft,
                                                    child: (e.photoUrl !=
                                                                null &&
                                                            e.photoUrl!
                                                                .trim()
                                                                .isNotEmpty)
                                                        ? ClipOval(
                                                            child:
                                                                Image.network(
                                                              e.photoUrl!
                                                                  .trim(),
                                                              width: 30,
                                                              height: 30,
                                                              fit: BoxFit.cover,
                                                              errorBuilder:
                                                                  (_, _, _) =>
                                                                      Text(
                                                                e.fullName
                                                                        .isNotEmpty
                                                                    ? e.fullName
                                                                        .characters
                                                                        .first
                                                                        .toUpperCase()
                                                                    : '?',
                                                                style: TextStyle(
                                                                  fontSize: 11,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w800,
                                                                  color: e.isActive
                                                                      ? AdminColors
                                                                          .goldDark
                                                                      : AdminColors
                                                                          .warning,
                                                                ),
                                                              ),
                                                            ),
                                                          )
                                                        : Text(
                                                            e.fullName
                                                                    .isNotEmpty
                                                                ? e.fullName
                                                                    .characters
                                                                    .first
                                                                    .toUpperCase()
                                                                : '?',
                                                            style: TextStyle(
                                                              fontSize: 11,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w800,
                                                              color: e.isActive
                                                                  ? AdminColors
                                                                      .goldDark
                                                                  : AdminColors
                                                                      .warning,
                                                            ),
                                                          ),
                                                  ),
                                                ),
                                              ),
                                              // 3. Name
                                              Expanded(
                                                flex: 3,
                                                child: Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 8,
                                                    vertical: 8,
                                                  ),
                                                  decoration:
                                                      const BoxDecoration(
                                                    border: Border(
                                                      right: BorderSide(
                                                        color:
                                                            AdminColors.border,
                                                        width: 0.7,
                                                      ),
                                                    ),
                                                  ),
                                                  alignment:
                                                      Alignment.centerLeft,
                                                  child: Row(
                                                    children: [
                                                      Expanded(
                                                        child: Text(
                                                          e.fullName,
                                                          maxLines: 1,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style:
                                                              const TextStyle(
                                                            fontSize: 12.5,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            color: AdminColors
                                                                .charcoal,
                                                          ),
                                                        ),
                                                      ),
                                                      if (!e.isActive)
                                                        Container(
                                                          margin:
                                                              const EdgeInsets
                                                                  .only(
                                                            left: 4,
                                                          ),
                                                          padding:
                                                              const EdgeInsets
                                                                  .symmetric(
                                                            horizontal: 5,
                                                            vertical: 1,
                                                          ),
                                                          decoration:
                                                              BoxDecoration(
                                                            color: AdminColors
                                                                .warningSoft,
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                              6,
                                                            ),
                                                          ),
                                                          child: const Text(
                                                            'Pending',
                                                            style: TextStyle(
                                                              fontSize: 9,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                              color: AdminColors
                                                                  .warning,
                                                            ),
                                                          ),
                                                        ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                              // 4. Type
                                              Expanded(
                                                flex: 2,
                                                child: Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 6,
                                                    vertical: 8,
                                                  ),
                                                  decoration:
                                                      const BoxDecoration(
                                                    border: Border(
                                                      right: BorderSide(
                                                        color:
                                                            AdminColors.border,
                                                        width: 0.7,
                                                      ),
                                                    ),
                                                  ),
                                                  alignment:
                                                      Alignment.centerLeft,
                                                  child: Text(
                                                    e.roleName ?? 'No Access',
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontSize: 11.5,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: AdminColors.muted,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              // 5. Edit
                                              Expanded(
                                                flex: 1,
                                                child: Center(
                                                  child: canEdit
                                                      ? IconButton(
                                                          tooltip: 'Edit',
                                                          padding:
                                                              EdgeInsets.zero,
                                                          constraints:
                                                              const BoxConstraints(),
                                                          icon: const Icon(
                                                            Icons.edit_outlined,
                                                            size: 18,
                                                            color: AdminColors
                                                                .charcoal,
                                                          ),
                                                          onPressed: () =>
                                                              confirmEditWithSnackBar(
                                                                context,
                                                                label:
                                                                    e.fullName,
                                                                onConfirm: () =>
                                                                    Navigator.of(
                                                                      context,
                                                                    ).push(
                                                                      MaterialPageRoute(
                                                                        builder: (_) =>
                                                                            EmployeeFormScreen(
                                                                              existing: e,
                                                                            ),
                                                                      ),
                                                                    ),
                                                              ),
                                                        )
                                                      : const SizedBox.shrink(),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),

                            // Inline Approval Bar: Access Type dropdown + Tick (Approve) + Cancel (Reject)
                            if (isPending && canEdit)
                              Container(
                                padding: const EdgeInsets.fromLTRB(
                                  12,
                                  8,
                                  8,
                                  10,
                                ),
                                decoration: const BoxDecoration(
                                  color: AdminColors.background,
                                  borderRadius: BorderRadius.vertical(
                                    bottom: Radius.circular(14),
                                  ),
                                  border: Border(
                                    top: BorderSide(color: AdminColors.border),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: SizedBox(
                                        height: 40,
                                        child: DropdownButtonFormField<String?>(
                                          initialValue: safeRoleId,
                                          isExpanded: true,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            color: AdminColors.charcoal,
                                          ),
                                          decoration: const InputDecoration(
                                            hintText: 'Grant Access Type',
                                            filled: true,
                                            fillColor: AdminColors.surface,
                                            contentPadding:
                                                EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 6,
                                            ),
                                          ),
                                          items: [
                                            const DropdownMenuItem<String?>(
                                              value: null,
                                              child: Text('Select Access Type'),
                                            ),
                                            ...roles.map(
                                              (r) => DropdownMenuItem<String?>(
                                                value: r.id,
                                                child: Text(
                                                  r.name,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ),
                                          ],
                                          onChanged: isBusy
                                              ? null
                                              : (v) => setState(
                                                    () => _selectedRoleByEmpId[
                                                        e.id] = v,
                                                  ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    if (isBusy)
                                      const Padding(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 12,
                                        ),
                                        child: SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        ),
                                      )
                                    else ...[
                                      IconButton(
                                        tooltip: 'Approve & Activate',
                                        icon: const Icon(
                                          Icons.check_circle_rounded,
                                          color: AdminColors.success,
                                          size: 30,
                                        ),
                                        onPressed: () => _approve(
                                          e.id,
                                          e.fullName,
                                          safeRoleId,
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Reject / Cancel',
                                        icon: const Icon(
                                          Icons.cancel_rounded,
                                          color: AdminColors.danger,
                                          size: 30,
                                        ),
                                        onPressed: () =>
                                            _reject(e.id, e.fullName),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _indexHeaderCell(
    String label, {
    required int flex,
    bool center = false,
    bool last = false,
  }) {
    return Expanded(
      flex: flex,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        decoration: last
            ? null
            : const BoxDecoration(
                border: Border(
                  right: BorderSide(color: AdminColors.border, width: 0.7),
                ),
              ),
        alignment: center ? Alignment.center : Alignment.centerLeft,
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: AdminColors.muted,
          ),
        ),
      ),
    );
  }
}
