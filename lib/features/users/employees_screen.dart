import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/supabase_service.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/widgets/admin_widgets.dart';
import '../../shared/admin_shell.dart';
import '../auth/auth_provider.dart';
import '../roles/roles_screen.dart';
import 'employee_form_screen.dart';
import 'employees_repository.dart';

class EmployeesScreen extends ConsumerStatefulWidget {
  final String? breadcrumb;
  const EmployeesScreen({super.key, this.breadcrumb});

  @override
  ConsumerState<EmployeesScreen> createState() => _EmployeesScreenState();
}

class _EmployeesScreenState extends ConsumerState<EmployeesScreen> {
  final _searchCtrl = TextEditingController();
  final Map<String, String?> _selectedRoleByEmpId = {};
  final Set<String> _busyIds = {};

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
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Employees'),
            if (widget.breadcrumb != null)
              Text(
                widget.breadcrumb!,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AdminColors.goldDark,
                ),
              ),
          ],
        ),
        actions: const [AdminDrawerMenuButton()],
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
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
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
                  // Show Pending / Inactive accounts at the top for quick approval
                  ..sort((a, b) {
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
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 90),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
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

                      return Card(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: isPending
                              ? const BorderSide(
                                  color: AdminColors.warning,
                                  width: 1.1,
                                )
                              : BorderSide.none,
                        ),
                        child: Column(
                          children: [
                            ListTile(
                              onTap: canEdit
                                  ? () => Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              EmployeeFormScreen(existing: e),
                                        ),
                                      )
                                  : null,
                              leading: CircleAvatar(
                                backgroundColor: e.isActive
                                    ? AdminColors.goldSoft
                                    : AdminColors.warningSoft,
                                child: Text(
                                  e.fullName.isNotEmpty
                                      ? e.fullName.characters.first
                                          .toUpperCase()
                                      : '?',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: e.isActive
                                        ? AdminColors.goldDark
                                        : AdminColors.warning,
                                  ),
                                ),
                              ),
                              title: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      e.fullName,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  e.isActive
                                      ? AdminStatusBadge.active(true)
                                      : Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AdminColors.warningSoft,
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          child: const Text(
                                            'Pending',
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                              color: AdminColors.warning,
                                            ),
                                          ),
                                        ),
                                ],
                              ),
                              subtitle: Text(
                                '${e.roleName ?? "No Access Type"}  •  ${e.phone}\n${e.aadhaarNumber.isNotEmpty ? "Aadhaar ✓" : "Aadhaar -"}  •  ${e.panNumber.isNotEmpty ? "PAN ✓" : "PAN -"}',
                                style: const TextStyle(fontSize: 12),
                              ),
                              isThreeLine: true,
                              trailing: canEdit
                                  ? IconButton(
                                      icon: const Icon(Icons.edit_outlined),
                                      onPressed: () =>
                                          Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              EmployeeFormScreen(existing: e),
                                        ),
                                      ),
                                    )
                                  : null,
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
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
