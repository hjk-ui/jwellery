import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/edit_history_store.dart';
import '../../core/services/supabase_service.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/admin_widgets.dart';
import '../../shared/admin_shell.dart';
import '../auth/auth_provider.dart';
import '../users/employees_repository.dart';
import 'role_editor_screen.dart';
import 'role_model.dart';
import 'roles_repository.dart';

final rolesRepositoryProvider = Provider<RolesRepository>(
  (ref) => const RolesRepository(),
);

final rolesListProvider = FutureProvider<List<RoleModel>>((ref) {
  return ref.read(rolesRepositoryProvider).fetchRoles();
});

final permissionsListProvider = FutureProvider<List<PermissionModel>>((ref) {
  return ref.read(rolesRepositoryProvider).fetchPermissions();
});

class RolesScreen extends ConsumerStatefulWidget {
  final String? breadcrumb;
  const RolesScreen({super.key, this.breadcrumb});

  @override
  ConsumerState<RolesScreen> createState() => _RolesScreenState();
}

class _RolesScreenState extends ConsumerState<RolesScreen> {
  static const double _minScale = 0.65;
  static const double _maxScale = 1.9;

  final Map<int, Offset> _activePointers = {};
  double? _pinchStartDistance;
  double _pinchStartScale = 1.0;
  double _scale = 1.0;
  bool _isPinching = false;

  void _onPointerDown(PointerDownEvent event) {
    _activePointers[event.pointer] = event.position;
    if (_activePointers.length == 2) {
      final pts = _activePointers.values.toList();
      _pinchStartDistance = (pts[0] - pts[1]).distance;
      _pinchStartScale = _scale;
      if (!_isPinching) {
        setState(() => _isPinching = true);
      }
    }
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (!_activePointers.containsKey(event.pointer)) return;
    _activePointers[event.pointer] = event.position;

    if (_activePointers.length == 2 &&
        _pinchStartDistance != null &&
        _pinchStartDistance! > 10) {
      final pts = _activePointers.values.toList();
      final currentDistance = (pts[0] - pts[1]).distance;
      final nextScale =
          (_pinchStartScale * (currentDistance / _pinchStartDistance!)).clamp(
            _minScale,
            _maxScale,
          );
      if ((nextScale - _scale).abs() > 0.005) {
        setState(() => _scale = nextScale);
      }
    }
  }

  void _onPointerUpOrCancel(PointerEvent event) {
    _activePointers.remove(event.pointer);
    if (_activePointers.length < 2) {
      _pinchStartDistance = null;
      if (_isPinching) {
        setState(() => _isPinching = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final rolesAsync = ref.watch(rolesListProvider);
    final admin = ref.watch(adminAuthProvider).admin;
    final canAdd = admin == null || admin.permissions.canAdd('roles');
    final canEdit = admin == null || admin.permissions.canEdit('roles');
    final canDelete = admin == null || admin.permissions.canDelete('roles');
    final isZoomed = (_scale - 1.0).abs() > 0.03;

    return Scaffold(
      drawer: const AdminDrawer(),
      appBar: AppBar(
        leading: const AdminDrawerMenuButton(),
        title: Text(widget.breadcrumb ?? 'Role Management'),
        actions: [
          if (canDelete)
            IconButton(
              tooltip: 'Delete All Roles',
              icon: const Icon(
                Icons.delete_sweep_outlined,
                color: AdminColors.danger,
              ),
              onPressed: () {
                confirmDeleteWithSnackBar(
                  context,
                  label: 'all roles',
                  onConfirm: () async {
                    try {
                      await ref.read(rolesRepositoryProvider).deleteAllRoles();
                      await EditHistoryStore.log(
                        category: 'staff',
                        action: 'Deleted',
                        title: 'All Roles',
                        changes: 'Deleted all roles',
                        changedBy:
                            ref.read(adminAuthProvider).admin?.fullName ?? '',
                      );
                      ref.invalidate(rolesListProvider);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('All roles deleted.')),
                        );
                      }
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
                );
              },
            ),
          const BackButton(),
        ],
      ),
      floatingActionButton: canAdd
          ? FloatingActionButton.extended(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const RoleEditorScreen()),
              ),
              icon: const Icon(Icons.add),
              label: const Text('Add Role'),
            )
          : null,
      body: rolesAsync.when(
        loading: () => const AdminLoadingView(),
        error: (e, _) => AdminErrorView(
          error: e.toString(),
          onRetry: () => ref.invalidate(rolesListProvider),
        ),
        data: (roles) {
          if (roles.isEmpty) {
            return AdminEmptyView(
              icon: Icons.admin_panel_settings_outlined,
              title: 'No roles configured',
              subtitle: 'Add roles like Salesman, Consultant, Helper, Cashier.',
              actionLabel: canAdd ? 'Add Role' : null,
              onAction: canAdd
                  ? () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const RoleEditorScreen(),
                      ),
                    )
                  : null,
            );
          }

          return Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: _onPointerDown,
            onPointerMove: _onPointerMove,
            onPointerUp: _onPointerUpOrCancel,
            onPointerCancel: _onPointerUpOrCancel,
            child: Stack(
              children: [
                Column(
                  children: [
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.fromLTRB(14, 12, 14, 4),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: AdminColors.goldSoft,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AdminColors.gold.withValues(alpha: 0.45),
                        ),
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.pinch_outlined,
                            size: 18,
                            color: AdminColors.goldDark,
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Long-press any role to drag & drop. Use 2 fingers to zoom in/out.',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AdminColors.goldDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: RefreshIndicator(
                        color: AdminColors.goldDark,
                        onRefresh: () async =>
                            ref.invalidate(rolesListProvider),
                        child: ReorderableListView.builder(
                          physics: _isPinching
                              ? const NeverScrollableScrollPhysics()
                              : const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(14, 8, 14, 90),
                          buildDefaultDragHandles: false,
                          itemCount: roles.length,
                          onReorderStart: (_) => HapticFeedback.mediumImpact(),
                          onReorderItem: (oldIndex, newIndex) async {
                            await ref
                                .read(rolesRepositoryProvider)
                                .reorderRoles(oldIndex, newIndex);
                            ref.invalidate(rolesListProvider);
                          },
                          proxyDecorator: (child, index, animation) {
                            return AnimatedBuilder(
                              animation: animation,
                              builder: (context, child) {
                                final liftScale =
                                    1.0 +
                                    (0.03 *
                                        Curves.easeOut.transform(
                                          animation.value,
                                        ));
                                return Transform.scale(
                                  scale: liftScale,
                                  child: Material(
                                    elevation: 10,
                                    shadowColor: AdminColors.charcoal
                                        .withValues(alpha: 0.25),
                                    borderRadius: BorderRadius.circular(16),
                                    color: Colors.transparent,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: AdminColors.gold,
                                          width: 2,
                                        ),
                                      ),
                                      child: child,
                                    ),
                                  ),
                                );
                              },
                              child: child,
                            );
                          },
                          itemBuilder: (_, idx) {
                            final r = roles[idx];
                            final gap = (10 * _scale).clamp(5.0, 20.0);
                            final padH = (12 * _scale).clamp(7.0, 22.0);
                            final padV = (10 * _scale).clamp(5.0, 20.0);
                            final avatarRadius = (18 * _scale).clamp(
                              12.0,
                              30.0,
                            );
                            final titleSize = (15 * _scale).clamp(10.5, 25.0);
                            final subSize = (12 * _scale).clamp(8.5, 19.0);
                            final iconSize = (20 * _scale).clamp(14.0, 30.0);
                            final showDescription =
                                _scale >= 0.8 && r.description.isNotEmpty;

                            return ReorderableDelayedDragStartListener(
                              key: ValueKey(r.id),
                              index: idx,
                              enabled: !_isPinching,
                              child: Padding(
                                padding: EdgeInsets.only(bottom: gap),
                                child: Card(
                                  child: Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: padH,
                                      vertical: padV,
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.drag_indicator_rounded,
                                          color: AdminColors.muted,
                                          size: iconSize,
                                        ),
                                        SizedBox(
                                          width: (6 * _scale).clamp(3, 12),
                                        ),
                                        CircleAvatar(
                                          radius: avatarRadius,
                                          backgroundColor: r.isActive
                                              ? AdminColors.goldSoft
                                              : AdminColors.surfaceAlt,
                                          child: Text(
                                            '${idx + 1}',
                                            style: TextStyle(
                                              fontSize: titleSize * 0.9,
                                              fontWeight: FontWeight.w800,
                                              color: r.isActive
                                                  ? AdminColors.goldDark
                                                  : AdminColors.muted,
                                            ),
                                          ),
                                        ),
                                        SizedBox(
                                          width: (10 * _scale).clamp(6, 18),
                                        ),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Row(
                                                children: [
                                                  Expanded(
                                                    child: Text(
                                                      r.name,
                                                      style: TextStyle(
                                                        fontSize: titleSize,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: AdminColors
                                                            .charcoal,
                                                      ),
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                  if (_scale >= 0.78) ...[
                                                    const SizedBox(width: 6),
                                                    AdminStatusBadge.active(
                                                      r.isActive,
                                                    ),
                                                  ],
                                                ],
                                              ),
                                              SizedBox(
                                                height: (3 * _scale).clamp(
                                                  1.5,
                                                  6.0,
                                                ),
                                              ),
                                              Text(
                                                'Access: ${r.accessType}  •  Code: ${r.code}',
                                                style: TextStyle(
                                                  fontSize: subSize,
                                                  color: AdminColors.muted,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              if (showDescription) ...[
                                                SizedBox(
                                                  height: (2 * _scale).clamp(
                                                    1.0,
                                                    5.0,
                                                  ),
                                                ),
                                                Text(
                                                  _formatRoleSummary(
                                                    r.description,
                                                  ),
                                                  style: TextStyle(
                                                    fontSize: subSize,
                                                    color: AdminColors.muted,
                                                  ),
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                        PopupMenuButton<String>(
                                          iconSize: iconSize,
                                          onSelected: (act) async {
                                            if (act == 'users') {
                                              _showRoleUsersDialog(context, r);
                                            } else if (act == 'edit' ||
                                                act == 'perms') {
                                              Navigator.of(context).push(
                                                MaterialPageRoute(
                                                  builder: (_) =>
                                                      RoleEditorScreen(
                                                        existing: r,
                                                      ),
                                                ),
                                              );
                                            } else if (act == 'toggle') {
                                              await ref
                                                  .read(rolesRepositoryProvider)
                                                  .toggleActive(
                                                    r.id,
                                                    !r.isActive,
                                                  );
                                              ref.invalidate(rolesListProvider);
                                            } else if (act == 'delete') {
                                              confirmDeleteWithSnackBar(
                                                context,
                                                label: r.name,
                                                onConfirm: () async {
                                                  try {
                                                    await ref
                                                        .read(
                                                          rolesRepositoryProvider,
                                                        )
                                                        .deleteRole(r.id);
                                                    await EditHistoryStore.log(
                                                      category: 'staff',
                                                      action: 'Deleted',
                                                      title: 'Role: ${r.name}',
                                                      changes:
                                                          'Removed role from staff',
                                                      changedBy:
                                                          ref
                                                              .read(
                                                                adminAuthProvider,
                                                              )
                                                              .admin
                                                              ?.fullName ??
                                                          '',
                                                    );
                                                    ref.invalidate(
                                                      rolesListProvider,
                                                    );
                                                  } catch (e) {
                                                    if (context.mounted) {
                                                      ScaffoldMessenger.of(
                                                        context,
                                                      ).showSnackBar(
                                                        SnackBar(
                                                          content: Text(
                                                            SupabaseService.readableError(
                                                              e,
                                                            ),
                                                          ),
                                                        ),
                                                      );
                                                    }
                                                  }
                                                },
                                              );
                                            }
                                          },
                                          itemBuilder: (_) => [
                                            const PopupMenuItem(
                                              value: 'users',
                                              child: Text('Show Users'),
                                            ),
                                            if (canEdit)
                                              const PopupMenuItem(
                                                value: 'edit',
                                                child: Text(
                                                  'Edit & Permissions',
                                                ),
                                              ),
                                            if (canEdit)
                                              PopupMenuItem(
                                                value: 'toggle',
                                                child: Text(
                                                  r.isActive
                                                      ? 'Deactivate'
                                                      : 'Activate',
                                                ),
                                              ),
                                            if (canDelete)
                                              const PopupMenuItem(
                                                value: 'delete',
                                                child: Text(
                                                  'Delete',
                                                  style: TextStyle(
                                                    color: AdminColors.danger,
                                                  ),
                                                ),
                                              ),
                                          ],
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
                  ],
                ),

                // Subtle zoom indicator appears only when zoomed (tap to reset to 100%)
                if (_isPinching || isZoomed)
                  Positioned(
                    bottom: 84,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Material(
                        color: AdminColors.charcoal.withValues(alpha: 0.88),
                        borderRadius: BorderRadius.circular(20),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () => setState(() => _scale = 1.0),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            child: Text(
                              '${(_scale * 100).round()}%',
                              style: const TextStyle(
                                color: AdminColors.goldLight,
                                fontWeight: FontWeight.w800,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showRoleUsersDialog(BuildContext context, RoleModel role) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${role.name} • Users'),
        content: SizedBox(
          width: 420,
          child: Consumer(
            builder: (_, ref, _) {
              final empAsync = ref.watch(employeesListProvider);
              return empAsync.when(
                loading: () => const SizedBox(
                  height: 120,
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (e, _) => Text(SupabaseService.readableError(e)),
                data: (all) {
                  final matched = all
                      .where(
                        (e) =>
                            e.roleId == role.id ||
                            (e.roleName ?? '').trim().toLowerCase() ==
                                role.name.trim().toLowerCase(),
                      )
                      .toList();
                  if (matched.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        'No users have "${role.name}" access type yet.',
                        style: const TextStyle(color: AdminColors.muted),
                      ),
                    );
                  }
                  return ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 340),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: matched.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (_, idx) {
                        final emp = matched[idx];
                        return ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            radius: 16,
                            backgroundColor: AdminColors.goldSoft,
                            child: Text(
                              emp.fullName.isNotEmpty
                                  ? emp.fullName[0].toUpperCase()
                                  : 'U',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: AdminColors.goldDark,
                              ),
                            ),
                          ),
                          title: Text(
                            emp.fullName,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            emp.phone.isEmpty ? 'No phone' : emp.phone,
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          trailing: AdminStatusBadge.active(emp.isActive),
                        );
                      },
                    ),
                  );
                },
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showRoleDialog(
    BuildContext context,
    WidgetRef ref, {
    RoleModel? existing,
  }) {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final codeCtrl = TextEditingController(text: existing?.code ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    String access = existing?.accessType ?? 'staff';
    bool active = existing?.isActive ?? true;

    const accessTypes = [
      'admin',
      'management',
      'front_desk',
      'sales',
      'support',
      'billing',
      'staff',
    ];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(existing == null ? 'Create Role' : 'Edit Role'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Role Name *'),
                    validator: (v) => AppValidators.requiredField(v, 'Name'),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: codeCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Code * (e.g. salesman)',
                    ),
                    validator: (v) => AppValidators.requiredField(v, 'Code'),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: accessTypes.contains(access)
                        ? access
                        : 'staff',
                    decoration: const InputDecoration(labelText: 'Access Type'),
                    items: accessTypes
                        .map((a) => DropdownMenuItem(value: a, child: Text(a)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setLocal(() => access = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: descCtrl,
                    decoration: const InputDecoration(labelText: 'Description'),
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
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                try {
                  await ref
                      .read(rolesRepositoryProvider)
                      .saveRole(
                        id: existing?.id,
                        role: RoleModel(
                          id: existing?.id ?? '',
                          name: nameCtrl.text,
                          code: codeCtrl.text,
                          accessType: access,
                          description: descCtrl.text,
                          isActive: active,
                        ),
                      );
                  ref.invalidate(rolesListProvider);
                  if (ctx.mounted) Navigator.of(ctx).pop();
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(SupabaseService.readableError(e))),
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

  Future<void> _showPermissionsSheet(
    BuildContext context,
    WidgetRef ref,
    RoleModel role,
  ) async {
    final repo = ref.read(rolesRepositoryProvider);
    final perms = await repo.fetchPermissions();
    final enabled = await repo.fetchRolePermissionIds(role.id);
    if (!context.mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AdminColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => StatefulBuilder(
        builder: (ctx, setLocal) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.72,
          builder: (_, scrollCtrl) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  '${role.name} — Permissions',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView(
                  controller: scrollCtrl,
                  children: perms.map((p) {
                    final checked = enabled.contains(p.id);
                    return CheckboxListTile(
                      title: Text(p.label),
                      subtitle: Text('Module: ${p.module}'),
                      value: checked,
                      onChanged: (val) async {
                        final next = val ?? false;
                        await repo.toggleRolePermission(
                          roleId: role.id,
                          permissionId: p.id,
                          enabled: next,
                        );
                        setLocal(() {
                          if (next) {
                            enabled.add(p.id);
                          } else {
                            enabled.remove(p.id);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _formatRoleSummary(String raw) {
  if (raw.trim().isEmpty) return '';
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) return raw;
    final enabled = <String>[];
    final m = decoded['matrix'];
    if (m is Map<String, dynamic>) {
      for (final entry in m.entries) {
        if (entry.value is Map<String, dynamic>) {
          final anyTrue = (entry.value as Map<String, dynamic>).values.any(
            (v) => v == true,
          );
          if (anyTrue) {
            enabled.add(entry.key.replaceAll('_', ' ').toUpperCase());
          }
        }
      }
    }
    if (decoded['notification_view'] == true) enabled.add('NOTIFICATION');
    if (decoded['reports_view'] == true) enabled.add('REPORTS');
    return enabled.isEmpty ? 'No permissions granted yet' : enabled.join(' · ');
  } catch (_) {
    return raw;
  }
}
