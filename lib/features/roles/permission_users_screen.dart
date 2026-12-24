import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/admin_theme.dart';
import '../../core/utils/responsive.dart';
import '../../core/widgets/admin_widgets.dart';
import '../../shared/admin_shell.dart';
import '../auth/auth_provider.dart';
import '../users/employee_form_screen.dart';
import '../users/employee_model.dart';
import '../users/employees_repository.dart';
import 'role_editor_screen.dart';
import 'role_model.dart';
import 'roles_screen.dart';

class PermissionUsersScreen extends ConsumerStatefulWidget {
  final String? breadcrumb;
  const PermissionUsersScreen({super.key, this.breadcrumb});

  @override
  ConsumerState<PermissionUsersScreen> createState() =>
      _PermissionUsersScreenState();
}

class _PermissionUsersScreenState extends ConsumerState<PermissionUsersScreen> {
  String? _selectedRoleId;
  List<RoleModel>? _optimisticRoles;

  @override
  Widget build(BuildContext context) {
    final rolesAsync = ref.watch(rolesListProvider);
    final empAsync = ref.watch(employeesListProvider);
    final admin = ref.watch(adminAuthProvider).admin;
    final canAddRole = admin == null || admin.permissions.canAdd('roles');
    final canEditRole = admin == null || admin.permissions.canEdit('roles');
    final canAddUser = admin == null || admin.permissions.canAdd('users');
    final canEditUser = admin == null || admin.permissions.canEdit('users');

    final fetchedRoles = rolesAsync.value ?? const <RoleModel>[];
    final roles = (_optimisticRoles != null &&
            _optimisticRoles!.length == fetchedRoles.length)
        ? _optimisticRoles!
        : fetchedRoles;
    final allEmps = empAsync.value ?? const <EmployeeModel>[];

    final activeRoleId = roles.any((r) => r.id == _selectedRoleId)
        ? _selectedRoleId
        : (roles.isNotEmpty ? roles.first.id : null);
    final selectedRole = roles.where((r) => r.id == activeRoleId).firstOrNull;

    final roleUsers = selectedRole == null
        ? const <EmployeeModel>[]
        : allEmps
              .where(
                (e) =>
                    e.roleId == selectedRole.id ||
                    (e.roleName ?? '').trim().toLowerCase() ==
                        selectedRole.name.trim().toLowerCase(),
              )
              .toList();

    final isLoading =
        (rolesAsync.isLoading && roles.isEmpty) ||
        (empAsync.isLoading && allEmps.isEmpty);

    return Scaffold(
      drawer: const AdminDrawer(),
      appBar: AppBar(
        leading: const BackButton(),
        title: Text(widget.breadcrumb ?? 'Staff › Permission'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () {
              ref.invalidate(rolesListProvider);
              ref.invalidate(employeesListProvider);
            },
          ),
          const AdminDrawerMenuButton(),
        ],
      ),
      body: isLoading
          ? const AdminLoadingView(message: 'Loading permissions...')
          : RefreshIndicator(
              color: AdminColors.goldDark,
              onRefresh: () async {
                ref.invalidate(rolesListProvider);
                ref.invalidate(employeesListProvider);
              },
              child: ResponsiveContainer(
                maxWidth: 780,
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
                          // 1. Header Row: permission | user <count>
                          Container(
                            color: AdminColors.background,
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Row(
                              children: [
                                const Expanded(
                                  child: Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    child: Text(
                                      'permission',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: AdminColors.charcoal,
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Container(
                                    decoration: const BoxDecoration(
                                      border: Border(
                                        left: BorderSide(
                                          color: AdminColors.border,
                                        ),
                                      ),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    child: Text(
                                      'user ${roleUsers.length}',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: AdminColors.charcoal,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Divider(height: 1),

                          // 2. Top "add | add" Row
                          Container(
                            color: AdminColors.surfaceAlt,
                            child: Row(
                              children: [
                                Expanded(
                                  child: InkWell(
                                    onTap: canAddRole
                                        ? () => Navigator.of(context).push(
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  const RoleEditorScreen(),
                                            ),
                                          )
                                        : null,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 9,
                                      ),
                                      child: Text(
                                        '+ add',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: canAddRole
                                              ? AdminColors.charcoal
                                              : AdminColors.hint,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Container(
                                    decoration: const BoxDecoration(
                                      border: Border(
                                        left: BorderSide(
                                          color: AdminColors.border,
                                        ),
                                      ),
                                    ),
                                    child: InkWell(
                                      onTap: canAddUser
                                          ? () => Navigator.of(context).push(
                                              MaterialPageRoute(
                                                builder: (_) =>
                                                    const EmployeeFormScreen(),
                                              ),
                                            )
                                          : null,
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 9,
                                        ),
                                        child: Text(
                                          '+ add',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: canAddUser
                                                ? AdminColors.charcoal
                                                : AdminColors.hint,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Divider(height: 1),

                          // 3. Two Columns: Permissions | Users
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                                // Left Column: Roles / Permissions (drag & drop reorderable)
                                Expanded(
                                  child: Container(
                                    decoration: const BoxDecoration(
                                      border: Border(
                                        right: BorderSide(
                                          color: AdminColors.border,
                                        ),
                                      ),
                                    ),
                                    child: ReorderableListView.builder(
                                      shrinkWrap: true,
                                      physics:
                                          const NeverScrollableScrollPhysics(),
                                      buildDefaultDragHandles: false,
                                      itemCount: roles.length,
                                      onReorder: (oldIndex, newIndex) async {
                                        final updated = List<RoleModel>.from(
                                          roles,
                                        );
                                        if (newIndex > oldIndex) {
                                          newIndex -= 1;
                                        }
                                        final clamped = newIndex.clamp(
                                          0,
                                          updated.length - 1,
                                        );
                                        final moved = updated.removeAt(
                                          oldIndex,
                                        );
                                        updated.insert(clamped, moved);
                                        setState(
                                          () => _optimisticRoles = updated,
                                        );
                                        await ref
                                            .read(rolesRepositoryProvider)
                                            .saveRoleOrder(
                                              updated
                                                  .map((r) => r.id)
                                                  .toList(),
                                            );
                                        ref.invalidate(rolesListProvider);
                                      },
                                      itemBuilder: (_, idx) {
                                        final r = roles[idx];
                                        final isSel = r.id == activeRoleId;
                                        return ReorderableDelayedDragStartListener(
                                          key: ValueKey('perm_role_${r.id}'),
                                          index: idx,
                                          child: Material(
                                            color: isSel
                                                ? const Color(0xFFFFEA00)
                                                : Colors.transparent,
                                            child: InkWell(
                                              onTap: () {
                                                if (isSel && canEditRole) {
                                                  Navigator.of(context).push(
                                                    MaterialPageRoute(
                                                      builder: (_) =>
                                                          RoleEditorScreen(
                                                        existing: r,
                                                      ),
                                                    ),
                                                  );
                                                } else {
                                                  setState(
                                                    () =>
                                                        _selectedRoleId = r.id,
                                                  );
                                                }
                                              },
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 10,
                                                    ),
                                                decoration: const BoxDecoration(
                                                  border: Border(
                                                    bottom: BorderSide(
                                                      color: AdminColors.border,
                                                    ),
                                                  ),
                                                ),
                                                child: Row(
                                                  children: [
                                                    ReorderableDragStartListener(
                                                      index: idx,
                                                      child: const Padding(
                                                        padding:
                                                            EdgeInsets.only(
                                                          right: 8,
                                                          top: 2,
                                                          bottom: 2,
                                                        ),
                                                        child: Icon(
                                                          Icons
                                                              .drag_indicator_rounded,
                                                          size: 18,
                                                          color:
                                                              AdminColors.muted,
                                                        ),
                                                      ),
                                                    ),
                                                    Expanded(
                                                      child: Text(
                                                        r.name,
                                                        style: TextStyle(
                                                          fontSize: 13.5,
                                                          fontWeight: isSel
                                                              ? FontWeight.w800
                                                              : FontWeight.w600,
                                                          color: AdminColors
                                                              .charcoal,
                                                        ),
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ),

                                // Right Column: Users for selected Role
                                Expanded(
                                  child: Container(
                                    decoration: const BoxDecoration(
                                      border: Border(
                                        left: BorderSide(
                                          color: AdminColors.border,
                                        ),
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        if (roleUsers.isEmpty)
                                          const Padding(
                                            padding: EdgeInsets.all(14),
                                            child: Text(
                                              'No users',
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                color: AdminColors.muted,
                                              ),
                                            ),
                                          )
                                        else
                                          for (final u in roleUsers)
                                            InkWell(
                                              onTap: canEditUser
                                                  ? () =>
                                                      Navigator.of(context)
                                                          .push(
                                                        MaterialPageRoute(
                                                          builder: (_) =>
                                                              EmployeeFormScreen(
                                                            existing: u,
                                                          ),
                                                        ),
                                                      )
                                                  : null,
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 12,
                                                      vertical: 10,
                                                    ),
                                                decoration: const BoxDecoration(
                                                  border: Border(
                                                    bottom: BorderSide(
                                                      color: AdminColors.border,
                                                    ),
                                                  ),
                                                ),
                                                child: Row(
                                                  children: [
                                                    Expanded(
                                                      child: Text(
                                                        u.fullName,
                                                        style: const TextStyle(
                                                          fontSize: 13.5,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          color: AdminColors
                                                              .charcoal,
                                                        ),
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                      ),
                                                    ),
                                                    if (!u.isActive)
                                                      const Text(
                                                        ' (Pending)',
                                                        style: TextStyle(
                                                          fontSize: 10.5,
                                                          color: AdminColors
                                                              .warning,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                      ),
                                                    if ((u.photoUrl ?? '')
                                                        .trim()
                                                        .isNotEmpty) ...[
                                                      const SizedBox(width: 8),
                                                      ClipOval(
                                                        child: Image.network(
                                                          u.photoUrl!.trim(),
                                                          width: 26,
                                                          height: 26,
                                                          fit: BoxFit.cover,
                                                          errorBuilder:
                                                              (_, _, _) =>
                                                                  const SizedBox
                                                                      .shrink(),
                                                        ),
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                              ),
                                            ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),

                          const Divider(height: 1),

                          // 4. Bottom Totals Row: total = X | <total users>
                          Container(
                            color: AdminColors.goldSoft,
                            child: Row(
                              children: [
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 9,
                                    ),
                                    child: Text(
                                      'total = ${roles.length}',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: AdminColors.charcoal,
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Container(
                                    decoration: const BoxDecoration(
                                      border: Border(
                                        left: BorderSide(
                                          color: AdminColors.border,
                                        ),
                                      ),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 9,
                                    ),
                                    child: Text(
                                      '${allEmps.length}',
                                      textAlign: TextAlign.right,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: AdminColors.charcoal,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Tap a highlighted permission again to edit it.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AdminColors.muted,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
