import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/supabase_service.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/admin_widgets.dart';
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

class RolesScreen extends ConsumerWidget {
  const RolesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rolesAsync = ref.watch(rolesListProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Role Management')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showRoleDialog(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Add Role'),
      ),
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
              actionLabel: 'Add Role',
              onAction: () => _showRoleDialog(context, ref),
            );
          }
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(rolesListProvider),
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
              itemCount: roles.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, idx) {
                final r = roles[idx];
                return Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: r.isActive
                          ? AdminColors.goldSoft
                          : AdminColors.surfaceAlt,
                      child: Icon(
                        Icons.shield_outlined,
                        color: r.isActive
                            ? AdminColors.goldDark
                            : AdminColors.muted,
                      ),
                    ),
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                            r.name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        AdminStatusBadge.active(r.isActive),
                      ],
                    ),
                    subtitle: Text(
                      'Access: ${r.accessType}  •  Code: ${r.code}\n${r.description}',
                      style: const TextStyle(fontSize: 12),
                    ),
                    isThreeLine: r.description.isNotEmpty,
                    trailing: PopupMenuButton<String>(
                      onSelected: (act) async {
                        if (act == 'edit') {
                          _showRoleDialog(context, ref, existing: r);
                        } else if (act == 'perms') {
                          _showPermissionsSheet(context, ref, r);
                        } else if (act == 'toggle') {
                          await ref
                              .read(rolesRepositoryProvider)
                              .toggleActive(r.id, !r.isActive);
                          ref.invalidate(rolesListProvider);
                        }
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(value: 'edit', child: Text('Edit')),
                        const PopupMenuItem(
                          value: 'perms',
                          child: Text('Permissions (Phase 2 ready)'),
                        ),
                        PopupMenuItem(
                          value: 'toggle',
                          child: Text(r.isActive ? 'Deactivate' : 'Activate'),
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
                    initialValue:
                        accessTypes.contains(access) ? access : 'staff',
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
                  await ref.read(rolesRepositoryProvider).saveRole(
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
