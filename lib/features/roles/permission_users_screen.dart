import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/app_sync_store.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/utils/responsive.dart';
import '../../core/widgets/admin_widgets.dart';
import '../../shared/admin_shell.dart';
import '../auth/auth_provider.dart';
import '../teams/teams_screen.dart';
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
  static const String _userOrderPrefsKey = 'permission_role_user_order_v1';

  final _userSearchCtrl = TextEditingController();
  String? _selectedRoleId;
  String? _teamFilter; // null = all teams, '__none__' = no team, else teamId
  String _statusFilter = 'all'; // 'all', 'active', 'pending'
  List<RoleModel>? _optimisticRoles;
  Map<String, List<String>> _userOrderByRole = {};

  @override
  void initState() {
    super.initState();
    _loadUserOrder();
  }

  @override
  void dispose() {
    _userSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadUserOrder() async {
    try {
      final raw = await AppSyncStore.getString(_userOrderPrefsKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      final parsed = <String, List<String>>{};
      decoded.forEach((k, v) {
        if (k is String && v is List) {
          parsed[k] = v.map((e) => e.toString()).toList();
        }
      });
      if (mounted) {
        setState(() => _userOrderByRole = parsed);
      }
    } catch (_) {}
  }

  Future<void> _saveUserOrder(String roleId, List<String> orderedUserIds) async {
    setState(() {
      _userOrderByRole = {
        ..._userOrderByRole,
        roleId: orderedUserIds,
      };
    });
    try {
      await AppSyncStore.setString(
        _userOrderPrefsKey,
        jsonEncode(_userOrderByRole),
      );
    } catch (_) {}
  }

  List<EmployeeModel> _sortUsersForRole(
    String? roleId,
    List<EmployeeModel> users,
  ) {
    if (roleId == null) return users;
    final order = _userOrderByRole[roleId];
    if (order == null || order.isEmpty) return users;
    final idxMap = <String, int>{
      for (var i = 0; i < order.length; i++) order[i]: i,
    };
    final copy = List<EmployeeModel>.from(users);
    copy.sort((a, b) {
      final ia = idxMap[a.id] ?? 999999;
      final ib = idxMap[b.id] ?? 999999;
      if (ia != ib) return ia.compareTo(ib);
      return a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase());
    });
    return copy;
  }

  @override
  Widget build(BuildContext context) {
    final rolesAsync = ref.watch(rolesListProvider);
    final empAsync = ref.watch(employeesListProvider);
    final teams = ref.watch(teamsListProvider).value ?? const <TeamModel>[];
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

    final teamNamesByEmp = <String, List<String>>{};
    final teamIdsByEmp = <String, Set<String>>{};
    for (final t in teams) {
      for (final m in t.members) {
        final list = teamNamesByEmp.putIfAbsent(m.id, () => <String>[]);
        if (!list.contains(t.name)) list.add(t.name);
        teamIdsByEmp.putIfAbsent(m.id, () => <String>{}).add(t.id);
      }
      final leaderId = t.leaderId;
      if (leaderId != null && leaderId.isNotEmpty) {
        final list = teamNamesByEmp.putIfAbsent(leaderId, () => <String>[]);
        if (!list.contains(t.name)) list.add(t.name);
        teamIdsByEmp.putIfAbsent(leaderId, () => <String>{}).add(t.id);
      }
    }

    final activeRoleId = roles.any((r) => r.id == _selectedRoleId)
        ? _selectedRoleId
        : (roles.isNotEmpty ? roles.first.id : null);
    final selectedRole = roles.where((r) => r.id == activeRoleId).firstOrNull;

    final baseRoleUsers = selectedRole == null
        ? const <EmployeeModel>[]
        : _sortUsersForRole(
            selectedRole.id,
            allEmps
                .where(
                  (e) =>
                      e.roleId == selectedRole.id ||
                      (e.roleName ?? '').trim().toLowerCase() ==
                          selectedRole.name.trim().toLowerCase(),
                )
                .toList(),
          );

    final q = _userSearchCtrl.text.trim().toLowerCase();
    final isFiltered =
        q.isNotEmpty || _teamFilter != null || _statusFilter != 'all';
    final roleUsers = baseRoleUsers.where((u) {
      if (_statusFilter == 'active' && !u.isActive) return false;
      if (_statusFilter == 'pending' && u.isActive) return false;
      final empTeamIds = teamIdsByEmp[u.id] ?? const <String>{};
      if (_teamFilter == '__none__' && empTeamIds.isNotEmpty) return false;
      if (_teamFilter != null &&
          _teamFilter != '__none__' &&
          !empTeamIds.contains(_teamFilter)) {
        return false;
      }
      if (q.isEmpty) return true;
      final teamText = (teamNamesByEmp[u.id] ?? const []).join(' ').toLowerCase();
      return u.fullName.toLowerCase().contains(q) ||
          u.phone.toLowerCase().contains(q) ||
          (u.roleName ?? '').toLowerCase().contains(q) ||
          teamText.contains(q);
    }).toList();

    final isLoading =
        (rolesAsync.isLoading && roles.isEmpty) ||
        (empAsync.isLoading && allEmps.isEmpty);

    Widget filterChip({
      required String label,
      required bool selected,
      required VoidCallback onTap,
    }) {
      return ChoiceChip(
        label: Text(
          label,
          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
        ),
        showCheckmark: false,
        visualDensity: VisualDensity.compact,
        selected: selected,
        onSelected: (_) => onTap(),
      );
    }

    return Scaffold(
      drawer: const AdminDrawer(),
      appBar: AppBar(
        leading: const AdminDrawerMenuButton(),
        title: Text(widget.breadcrumb ?? 'Staff › Permission'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () {
              ref.invalidate(rolesListProvider);
              ref.invalidate(employeesListProvider);
              ref.invalidate(teamsListProvider);
              _loadUserOrder();
            },
          ),
          const BackButton(),
        ],
      ),
      body: isLoading
          ? const AdminLoadingView(message: 'Loading permissions...')
          : RefreshIndicator(
              color: AdminColors.goldDark,
              onRefresh: () async {
                ref.invalidate(rolesListProvider);
                ref.invalidate(employeesListProvider);
                ref.invalidate(teamsListProvider);
                await _loadUserOrder();
              },
              child: ResponsiveContainer(
                maxWidth: 780,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.all(Responsive.pagePadding(context)),
                  children: [
                    TextField(
                      controller: _userSearchCtrl,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: 'Search users by name, phone, or team...',
                        prefixIcon: const Icon(Icons.search_rounded, size: 20),
                        isDense: true,
                        suffixIcon: _userSearchCtrl.text.isNotEmpty
                            ? IconButton(
                                tooltip: 'Clear',
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: () =>
                                    setState(() => _userSearchCtrl.clear()),
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 36,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          filterChip(
                            label: 'All (${baseRoleUsers.length})',
                            selected:
                                _teamFilter == null && _statusFilter == 'all',
                            onTap: () => setState(() {
                              _teamFilter = null;
                              _statusFilter = 'all';
                            }),
                          ),
                          const SizedBox(width: 6),
                          filterChip(
                            label:
                                'Active (${baseRoleUsers.where((u) => u.isActive).length})',
                            selected: _statusFilter == 'active',
                            onTap: () => setState(
                              () => _statusFilter =
                                  _statusFilter == 'active' ? 'all' : 'active',
                            ),
                          ),
                          const SizedBox(width: 6),
                          filterChip(
                            label:
                                'Pending (${baseRoleUsers.where((u) => !u.isActive).length})',
                            selected: _statusFilter == 'pending',
                            onTap: () => setState(
                              () => _statusFilter = _statusFilter == 'pending'
                                  ? 'all'
                                  : 'pending',
                            ),
                          ),
                          for (final t in teams) ...[
                            const SizedBox(width: 6),
                            filterChip(
                              label:
                                  '${t.name} (${baseRoleUsers.where((u) => (teamIdsByEmp[u.id] ?? const <String>{}).contains(t.id)).length})',
                              selected: _teamFilter == t.id,
                              onTap: () => setState(
                                () => _teamFilter =
                                    _teamFilter == t.id ? null : t.id,
                              ),
                            ),
                          ],
                          const SizedBox(width: 6),
                          filterChip(
                            label:
                                'No Team (${baseRoleUsers.where((u) => (teamIdsByEmp[u.id] ?? const <String>{}).isEmpty).length})',
                            selected: _teamFilter == '__none__',
                            onTap: () => setState(
                              () => _teamFilter = _teamFilter == '__none__'
                                  ? null
                                  : '__none__',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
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

                                // Right Column: Users for selected Role (with team name & drag & drop)
                                Expanded(
                                  child: Container(
                                    decoration: const BoxDecoration(
                                      border: Border(
                                        left: BorderSide(
                                          color: AdminColors.border,
                                        ),
                                      ),
                                    ),
                                    child: roleUsers.isEmpty
                                        ? const Padding(
                                            padding: EdgeInsets.all(14),
                                            child: Text(
                                              'No users',
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                color: AdminColors.muted,
                                              ),
                                            ),
                                          )
                                        : ReorderableListView.builder(
                                            shrinkWrap: true,
                                            physics:
                                                const NeverScrollableScrollPhysics(),
                                            buildDefaultDragHandles: false,
                                            itemCount: roleUsers.length,
                                            onReorderItem: (oldIndex, newIndex) async {
                                              if (isFiltered ||
                                                  activeRoleId == null) {
                                                return;
                                              }
                                              final updated =
                                                  List<EmployeeModel>.from(
                                                    roleUsers,
                                                  );
                                              final clamped = newIndex.clamp(
                                                0,
                                                updated.length - 1,
                                              );
                                              final moved = updated.removeAt(
                                                oldIndex,
                                              );
                                              updated.insert(clamped, moved);
                                              await _saveUserOrder(
                                                activeRoleId,
                                                updated
                                                    .map((e) => e.id)
                                                    .toList(),
                                              );
                                            },
                                            itemBuilder: (_, idx) {
                                              final u = roleUsers[idx];
                                              final uTeams =
                                                  teamNamesByEmp[u.id] ??
                                                  const <String>[];
                                              final teamLabel =
                                                  uTeams.isNotEmpty
                                                  ? uTeams.join(', ')
                                                  : 'No Team';
                                              final rowContent = Material(
                                                color: Colors.transparent,
                                                child: InkWell(
                                                  onTap: canEditUser
                                                      ? () => Navigator.of(
                                                          context,
                                                        ).push(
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
                                                          horizontal: 8,
                                                          vertical: 8,
                                                        ),
                                                    decoration:
                                                        const BoxDecoration(
                                                          border: Border(
                                                            bottom: BorderSide(
                                                              color: AdminColors
                                                                  .border,
                                                            ),
                                                          ),
                                                        ),
                                                    child: Row(
                                                      children: [
                                                        if (!isFiltered)
                                                          ReorderableDragStartListener(
                                                            index: idx,
                                                            child: const Padding(
                                                              padding:
                                                                  EdgeInsets.only(
                                                                    right: 6,
                                                                    top: 2,
                                                                    bottom: 2,
                                                                  ),
                                                              child: Icon(
                                                                Icons
                                                                    .drag_indicator_rounded,
                                                                size: 17,
                                                                color: AdminColors
                                                                    .muted,
                                                              ),
                                                            ),
                                                          ),
                                                        Expanded(
                                                          child: Column(
                                                            crossAxisAlignment:
                                                                CrossAxisAlignment
                                                                    .start,
                                                            children: [
                                                              Text(
                                                                u.fullName,
                                                                style: const TextStyle(
                                                                  fontSize: 13,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w700,
                                                                  color: AdminColors
                                                                      .charcoal,
                                                                ),
                                                                overflow:
                                                                    TextOverflow
                                                                        .ellipsis,
                                                              ),
                                                              const SizedBox(
                                                                height: 1,
                                                              ),
                                                              Row(
                                                                children: [
                                                                  Flexible(
                                                                    child: Text(
                                                                      teamLabel,
                                                                      maxLines:
                                                                          1,
                                                                      overflow:
                                                                          TextOverflow
                                                                              .ellipsis,
                                                                      style: TextStyle(
                                                                        fontSize:
                                                                            11,
                                                                        fontWeight: uTeams.isNotEmpty
                                                                            ? FontWeight.w600
                                                                            : FontWeight.w400,
                                                                        fontStyle: uTeams.isNotEmpty
                                                                            ? FontStyle.normal
                                                                            : FontStyle.italic,
                                                                        color: uTeams.isNotEmpty
                                                                            ? AdminColors.goldDark
                                                                            : AdminColors.muted,
                                                                      ),
                                                                    ),
                                                                  ),
                                                                  if (!u
                                                                      .isActive)
                                                                    const Text(
                                                                      ' • Pending',
                                                                      style: TextStyle(
                                                                        fontSize:
                                                                            10,
                                                                        color: AdminColors
                                                                            .warning,
                                                                        fontWeight:
                                                                            FontWeight.w700,
                                                                      ),
                                                                    ),
                                                                ],
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                        if ((u.photoUrl ?? '')
                                                            .trim()
                                                            .isNotEmpty) ...[
                                                          const SizedBox(
                                                            width: 6,
                                                          ),
                                                          ClipOval(
                                                            child: Image.network(
                                                              u.photoUrl!
                                                                  .trim(),
                                                              width: 24,
                                                              height: 24,
                                                              fit: BoxFit.cover,
                                                              errorBuilder:
                                                                  (_, _, _) =>
                                                                      const SizedBox.shrink(),
                                                            ),
                                                          ),
                                                        ],
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              );
                                              if (isFiltered) {
                                                return KeyedSubtree(
                                                  key: ValueKey(
                                                    'perm_user_${activeRoleId}_${u.id}',
                                                  ),
                                                  child: rowContent,
                                                );
                                              }
                                              return ReorderableDelayedDragStartListener(
                                                key: ValueKey(
                                                  'perm_user_${activeRoleId}_${u.id}',
                                                ),
                                                index: idx,
                                                child: rowContent,
                                              );
                                            },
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
                      'Tap a highlighted permission again to edit it. Drag handles to reorder permissions and users (clear search/filters to reorder users).',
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
