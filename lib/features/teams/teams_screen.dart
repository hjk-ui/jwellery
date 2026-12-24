import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/supabase_service.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/utils/responsive.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/admin_widgets.dart';
import '../../shared/admin_shell.dart';
import '../users/employees_repository.dart';

class TeamModel {
  final String id;
  final String name;
  final String? leaderId;
  final String? leaderName;
  final String description;
  final bool isActive;
  final List<({String id, String name})> members;

  const TeamModel({
    required this.id,
    required this.name,
    this.leaderId,
    this.leaderName,
    this.description = '',
    this.isActive = true,
    this.members = const [],
  });

  factory TeamModel.fromJson(Map<String, dynamic> json) {
    final leader = json['leader'] as Map<String, dynamic>?;
    final memberRows = (json['team_members'] as List? ?? []);
    final members = memberRows.map((m) {
      final emp = (m as Map<String, dynamic>)['employees'] as Map<String, dynamic>?;
      return (
        id: emp?['id'] as String? ?? '',
        name: emp?['full_name'] as String? ?? '',
      );
    }).where((x) => x.id.isNotEmpty).toList();

    return TeamModel(
      id: json['id'] as String,
      name: json['name'] as String? ?? '',
      leaderId: json['leader_id'] as String?,
      leaderName: leader?['full_name'] as String?,
      description: json['description'] as String? ?? '',
      isActive: json['is_active'] as bool? ?? true,
      members: members,
    );
  }
}

class TeamsRepository {
  const TeamsRepository();

  Future<List<TeamModel>> fetchAll() async {
    final rows = await SupabaseService.client
        .from('teams')
        .select('*, leader:employees!teams_leader_id_fkey(full_name), team_members(employees(id, full_name))')
        .order('name');
    return (rows as List)
        .map((r) => TeamModel.fromJson(r as Map<String, dynamic>))
        .toList();
  }

  Future<void> saveTeam({
    String? id,
    required String name,
    String? leaderId,
    String description = '',
    bool isActive = true,
    required List<String> memberIds,
  }) async {
    final c = SupabaseService.client;
    String teamId;
    if (id == null) {
      final inserted = await c
          .from('teams')
          .insert({
            'name': name.trim(),
            'leader_id': leaderId,
            'description': description.trim(),
            'is_active': isActive,
          })
          .select('id')
          .single();
      teamId = inserted['id'] as String;
    } else {
      await c.from('teams').update({
        'name': name.trim(),
        'leader_id': leaderId,
        'description': description.trim(),
        'is_active': isActive,
      }).eq('id', id);
      teamId = id;
    }

    await c.from('team_members').delete().eq('team_id', teamId);
    if (memberIds.isNotEmpty) {
      await c.from('team_members').insert(
            memberIds
                .toSet()
                .map((eid) => {'team_id': teamId, 'employee_id': eid})
                .toList(),
          );
    }
  }
}

final teamsRepositoryProvider = Provider<TeamsRepository>(
  (ref) => const TeamsRepository(),
);

final teamsListProvider = FutureProvider<List<TeamModel>>((ref) {
  return ref.read(teamsRepositoryProvider).fetchAll();
});

class TeamsAdminScreen extends ConsumerWidget {
  final String? breadcrumb;
  const TeamsAdminScreen({super.key, this.breadcrumb});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final teamsAsync = ref.watch(teamsListProvider);

    return Scaffold(
      drawer: const AdminDrawer(),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Team Management'),
            if (breadcrumb != null)
              Text(
                breadcrumb!,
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
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showTeamDialog(context, ref),
        icon: const Icon(Icons.group_add_outlined),
        label: const Text('Add Team'),
      ),
      body: teamsAsync.when(
        loading: () => const AdminLoadingView(),
        error: (e, _) => AdminErrorView(
          error: e.toString(),
          onRetry: () => ref.invalidate(teamsListProvider),
        ),
        data: (teams) {
          if (teams.isEmpty) {
            return AdminEmptyView(
              icon: Icons.groups_outlined,
              title: 'No teams created yet',
              subtitle:
                  'Create Jewellery Team, Gifting Team, Upstairs Team and assign leaders & members.',
              actionLabel: 'Add Team',
              onAction: () => _showTeamDialog(context, ref),
            );
          }
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(teamsListProvider),
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
              itemCount: teams.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, idx) {
                final t = teams[idx];
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const CircleAvatar(
                              backgroundColor: AdminColors.goldSoft,
                              child: Icon(
                                Icons.groups_rounded,
                                color: AdminColors.goldDark,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          t.name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 15.5,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      AdminStatusBadge.active(t.isActive),
                                    ],
                                  ),
                                  Text(
                                    'Leader: ${t.leaderName ?? "Not assigned"}',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: AdminColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: () =>
                                  _showTeamDialog(context, ref, existing: t),
                            ),
                          ],
                        ),
                        if (t.members.isNotEmpty) ...[
                          const Divider(height: 18),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: t.members
                                .map(
                                  (m) => Chip(
                                    label: Text(
                                      m.name,
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                    backgroundColor: AdminColors.surfaceAlt,
                                    side: const BorderSide(
                                      color: AdminColors.border,
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                        ],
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

  void _showTeamDialog(
    BuildContext context,
    WidgetRef ref, {
    TeamModel? existing,
  }) {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    String? leaderId = existing?.leaderId;
    bool active = existing?.isActive ?? true;
    final selectedMembers = {
      ...(existing?.members.map((m) => m.id) ?? const <String>[]),
    };
    final employees = ref.read(employeesListProvider).value ?? [];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(existing == null ? 'Create Team' : 'Edit Team'),
          content: SizedBox(
            width: responsiveDialogMaxWidth(ctx, max: 460),
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      controller: nameCtrl,
                      decoration:
                          const InputDecoration(labelText: 'Team Name *'),
                      validator: (v) =>
                          AppValidators.requiredField(v, 'Team name'),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String?>(
                      initialValue: employees.any((e) => e.id == leaderId)
                          ? leaderId
                          : null,
                      decoration:
                          const InputDecoration(labelText: 'Team Leader'),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('Not Assigned'),
                        ),
                        ...employees.map(
                          (e) => DropdownMenuItem<String?>(
                            value: e.id,
                            child: Text(
                              '${e.fullName} (${e.roleName ?? "Staff"})',
                            ),
                          ),
                        ),
                      ],
                      onChanged: (v) => setLocal(() => leaderId = v),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: descCtrl,
                      decoration:
                          const InputDecoration(labelText: 'Description'),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Select Team Members',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    if (employees.isEmpty)
                      const Text(
                        'Add employees first to assign members.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AdminColors.muted,
                        ),
                      )
                    else
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: employees.map((e) {
                          final sel = selectedMembers.contains(e.id);
                          return FilterChip(
                            label: Text(e.fullName),
                            selected: sel,
                            selectedColor: AdminColors.goldSoft,
                            onSelected: (v) => setLocal(() {
                              if (v) {
                                selectedMembers.add(e.id);
                              } else {
                                selectedMembers.remove(e.id);
                              }
                            }),
                          );
                        }).toList(),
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
                  await ref.read(teamsRepositoryProvider).saveTeam(
                        id: existing?.id,
                        name: nameCtrl.text,
                        leaderId: leaderId,
                        description: descCtrl.text,
                        isActive: active,
                        memberIds: selectedMembers.toList(),
                      );
                  ref.invalidate(teamsListProvider);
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
}
