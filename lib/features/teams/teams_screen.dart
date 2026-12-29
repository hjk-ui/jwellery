import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/app_sync_store.dart';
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
    final members = memberRows
        .map((m) {
          final emp =
              (m as Map<String, dynamic>)['employees'] as Map<String, dynamic>?;
          return (
            id: emp?['id'] as String? ?? '',
            name: emp?['full_name'] as String? ?? '',
          );
        })
        .where((x) => x.id.isNotEmpty)
        .toList();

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
        .select(
          '*, leader:employees!teams_leader_id_fkey(full_name), team_members(employees(id, full_name))',
        )
        .order('name');
    return (rows as List)
        .map((r) => TeamModel.fromJson(r as Map<String, dynamic>))
        .toList();
  }

  Future<String> saveTeam({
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
      await c
          .from('teams')
          .update({
            'name': name.trim(),
            'leader_id': leaderId,
            'description': description.trim(),
            'is_active': isActive,
          })
          .eq('id', id);
      teamId = id;
    }

    await c.from('team_members').delete().eq('team_id', teamId);
    if (memberIds.isNotEmpty) {
      await c
          .from('team_members')
          .insert(
            memberIds
                .toSet()
                .map((eid) => {'team_id': teamId, 'employee_id': eid})
                .toList(),
          );
    }
    return teamId;
  }
}

final teamsRepositoryProvider = Provider<TeamsRepository>(
  (ref) => const TeamsRepository(),
);

final teamsListProvider = FutureProvider<List<TeamModel>>((ref) {
  return ref.read(teamsRepositoryProvider).fetchAll();
});

class TeamsAdminScreen extends ConsumerStatefulWidget {
  final String? breadcrumb;
  const TeamsAdminScreen({super.key, this.breadcrumb});

  @override
  ConsumerState<TeamsAdminScreen> createState() => _TeamsAdminScreenState();
}

class _TeamsAdminScreenState extends ConsumerState<TeamsAdminScreen> {
  static const String _orderPrefsKey = 'teams_order_v1';
  static const String _memberOrderPrefsKey = 'team_members_order_v1';
  static const String _leadersPrefsKey = 'team_leaders_v1';
  List<String> _customOrder = const [];
  Map<String, List<String>> _memberOrders = {};
  Map<String, List<String>> _teamLeadersMap = {};
  String? _selectedTeamId;

  @override
  void initState() {
    super.initState();
    _loadOrder();
  }

  Future<void> _loadOrder() async {
    try {
      final saved = await AppSyncStore.getStringList(_orderPrefsKey);
      final rawMembers = await AppSyncStore.getString(_memberOrderPrefsKey);
      final parsedMembers = <String, List<String>>{};
      if (rawMembers != null && rawMembers.isNotEmpty) {
        final decoded = jsonDecode(rawMembers) as Map<String, dynamic>;
        for (final entry in decoded.entries) {
          parsedMembers[entry.key] = List<String>.from(entry.value as List);
        }
      }
      final rawLeaders = await AppSyncStore.getString(_leadersPrefsKey);
      final parsedLeaders = <String, List<String>>{};
      if (rawLeaders != null && rawLeaders.isNotEmpty) {
        final decoded = jsonDecode(rawLeaders) as Map<String, dynamic>;
        for (final entry in decoded.entries) {
          parsedLeaders[entry.key] = List<String>.from(entry.value as List);
        }
      }
      if (mounted) {
        setState(() {
          if (saved != null) _customOrder = saved;
          _memberOrders = parsedMembers;
          _teamLeadersMap = parsedLeaders;
        });
      }
    } catch (_) {}
  }

  Future<void> _saveOrder(List<String> ids) async {
    setState(() => _customOrder = ids);
    try {
      await AppSyncStore.setStringList(_orderPrefsKey, ids);
    } catch (_) {}
  }

  Future<void> _saveTeamLeaders(String teamId, List<String> leaderIds) async {
    setState(() {
      _teamLeadersMap = {..._teamLeadersMap, teamId: leaderIds};
    });
    try {
      await AppSyncStore.setString(_leadersPrefsKey, jsonEncode(_teamLeadersMap));
    } catch (_) {}
  }

  Future<void> _saveMemberOrder(String teamId, List<String> memberIds) async {
    setState(() {
      _memberOrders = {..._memberOrders, teamId: memberIds};
    });
    try {
      await AppSyncStore.setString(
        _memberOrderPrefsKey,
        jsonEncode(_memberOrders),
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final teamsAsync = ref.watch(teamsListProvider);

    return Scaffold(
      drawer: const AdminDrawer(),
      appBar: AppBar(
        leading: const AdminDrawerMenuButton(),
        title: Text(widget.breadcrumb ?? 'Staff › Teams'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () {
              ref.invalidate(teamsListProvider);
              ref.invalidate(employeesListProvider);
            },
          ),
          const BackButton(),
        ],
      ),

      body: teamsAsync.when(
        loading: () => const AdminLoadingView(),
        error: (e, _) => AdminErrorView(
          error: e.toString(),
          onRetry: () => ref.invalidate(teamsListProvider),
        ),
        data: (rawTeams) {
          if (rawTeams.isEmpty) {
            return AdminEmptyView(
              icon: Icons.groups_outlined,
              title: 'No teams created yet',
              subtitle:
                  'Create Jewellery Team, Gifting Team, Upstairs Team and assign leaders & members.',
              actionLabel: 'Add Team',
              onAction: () => _showTeamDialog(context, ref),
            );
          }
          final teams = [...rawTeams]
            ..sort((a, b) {
              final idxA = _customOrder.indexOf(a.id);
              final idxB = _customOrder.indexOf(b.id);
              if (idxA >= 0 && idxB >= 0) return idxA.compareTo(idxB);
              if (idxA >= 0) return -1;
              if (idxB >= 0) return 1;
              return a.name.compareTo(b.name);
            });

          final selectedTeam = teams.any((t) => t.id == _selectedTeamId)
              ? teams.firstWhere((t) => t.id == _selectedTeamId)
              : teams.first;

          return RefreshIndicator(
            color: AdminColors.goldDark,
            onRefresh: () async {
              ref.invalidate(teamsListProvider);
              ref.invalidate(employeesListProvider);
            },
            child: ResponsiveContainer(
              maxWidth: 920,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.all(Responsive.pagePadding(context)),
                children: [
                  // 3-Column Index Grid: Team | Team Leader | Team Members
                  Container(
                    decoration: BoxDecoration(
                      color: AdminColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AdminColors.border),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        // Header Row
                        Container(
                          color: AdminColors.background,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 4,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  child: Text(
                                    'Team (${teams.length})',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: AdminColors.muted,
                                    ),
                                  ),
                                ),
                              ),
                              const Expanded(
                                flex: 3,
                                child: Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 10),
                                  child: Text(
                                    'Team Leader',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: AdminColors.muted,
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 3,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  child: Text(
                                    'Members (${selectedTeam.members.length})',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: AdminColors.muted,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Divider(height: 1),

                        // Top "+ Add" Row
                        Row(
                          children: [
                            Expanded(
                              flex: 4,
                              child: InkWell(
                                onTap: () => _showTeamDialog(
                                  context,
                                  ref,
                                  section: 'team',
                                ),
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(
                                    vertical: 10,
                                    horizontal: 10,
                                  ),
                                  child: Text(
                                    '+ Add',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: AdminColors.charcoal,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: InkWell(
                                onTap: () => _showTeamDialog(
                                  context,
                                  ref,
                                  existing: selectedTeam,
                                  section: 'leader',
                                ),
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(
                                    vertical: 10,
                                    horizontal: 10,
                                  ),
                                  child: Text(
                                    '+ Change',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: AdminColors.charcoal,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: InkWell(
                                onTap: () => _showTeamDialog(
                                  context,
                                  ref,
                                  existing: selectedTeam,
                                  section: 'members',
                                ),
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(
                                    vertical: 10,
                                    horizontal: 10,
                                  ),
                                  child: Text(
                                    '+ Add',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: AdminColors.charcoal,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 1),

                        // 3 Columns Body
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Column 1: Teams (long-press drag & drop to reorder)
                              Expanded(
                                flex: 4,
                                child: Container(
                                  decoration: const BoxDecoration(
                                    border: Border(
                                      right: BorderSide(
                                        color: AdminColors.border,
                                      ),
                                    ),
                                  ),
                                  child: Column(
                                    children: [
                                      for (
                                        var idx = 0;
                                        idx < teams.length;
                                        idx++
                                      )
                                        () {
                                          final t = teams[idx];
                                          final isSelected =
                                              t.id == selectedTeam.id;
                                          return DragTarget<int>(
                                            onWillAcceptWithDetails: (d) =>
                                                d.data != idx,
                                            onAcceptWithDetails: (d) {
                                              final oldIdx = d.data;
                                              final reordered = [...teams];
                                              final moved = reordered.removeAt(
                                                oldIdx,
                                              );
                                              reordered.insert(idx, moved);
                                              _saveOrder(
                                                reordered
                                                    .map((x) => x.id)
                                                    .toList(),
                                              );
                                            },
                                            builder: (_, cand, _) {
                                              final isTarget = cand.isNotEmpty;
                                              return LongPressDraggable<int>(
                                                data: idx,
                                                feedback: Material(
                                                  elevation: 4,
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                  child: Container(
                                                    width: 150,
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 10,
                                                          vertical: 10,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color:
                                                          AdminColors.goldSoft,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            8,
                                                          ),
                                                    ),
                                                    child: Text(
                                                      t.name,
                                                      style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: AdminColors
                                                            .charcoal,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                child: InkWell(
                                                  onTap: () {
                                                    if (isSelected) {
                                                      _showTeamDialog(
                                                        context,
                                                        ref,
                                                        existing: t,
                                                        viewFirst: true,
                                                        section: 'team',
                                                      );
                                                    } else {
                                                      setState(
                                                        () => _selectedTeamId =
                                                            t.id,
                                                      );
                                                    }
                                                  },
                                                  child: Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 8,
                                                          vertical: 10,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color: isTarget
                                                          ? AdminColors.goldSoft
                                                          : (isSelected
                                                                ? AdminColors
                                                                      .charcoal
                                                                : AdminColors
                                                                      .surface),
                                                      border: const Border(
                                                        bottom: BorderSide(
                                                          color: AdminColors
                                                              .border,
                                                          width: 0.6,
                                                        ),
                                                      ),
                                                    ),
                                                    child: Row(
                                                      children: [
                                                        Expanded(
                                                          child: Text(
                                                            t.name,
                                                            maxLines: 2,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style: TextStyle(
                                                              fontSize: 12.5,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                              color: isSelected
                                                                  ? Colors.white
                                                                  : AdminColors
                                                                        .charcoal,
                                                            ),
                                                          ),
                                                        ),
                                                        InkWell(
                                                          onTap: () =>
                                                              _showTeamDialog(
                                                                context,
                                                                ref,
                                                                existing: t,
                                                                viewFirst: true,
                                                                section: 'team',
                                                              ),
                                                          child: Icon(
                                                            Icons.edit_outlined,
                                                            size: 15,
                                                            color: isSelected
                                                                ? Colors.white70
                                                                : AdminColors
                                                                      .muted,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              );
                                            },
                                          );
                                        }(),
                                    ],
                                  ),
                                ),
                              ),

                              // Column 2: Selected Team's Leader(s)
                              Expanded(
                                flex: 3,
                                child: Container(
                                  decoration: const BoxDecoration(
                                    border: Border(
                                      right: BorderSide(
                                        color: AdminColors.border,
                                      ),
                                    ),
                                  ),
                                  child: Builder(
                                    builder: (_) {
                                      final emps =
                                          ref
                                              .watch(employeesListProvider)
                                              .value ??
                                          const [];
                                      final empNames = {
                                        for (final e in emps) e.id: e.fullName,
                                      };
                                      final savedLeaderIds =
                                          _teamLeadersMap[selectedTeam.id];
                                      final leaderIds =
                                          (savedLeaderIds != null &&
                                              savedLeaderIds.isNotEmpty)
                                          ? savedLeaderIds
                                          : (selectedTeam.leaderId != null
                                                ? [selectedTeam.leaderId!]
                                                : const <String>[]);
                                      final leaderLabels = leaderIds
                                          .map((id) {
                                            if (id == selectedTeam.leaderId &&
                                                selectedTeam.leaderName !=
                                                    null) {
                                              return selectedTeam.leaderName!;
                                            }
                                            return empNames[id] ?? '';
                                          })
                                          .where((s) => s.isNotEmpty)
                                          .toList();
                                      if (leaderLabels.isEmpty &&
                                          selectedTeam.leaderName != null) {
                                        leaderLabels.add(
                                          selectedTeam.leaderName!,
                                        );
                                      }
                                      return Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          if (leaderLabels.isEmpty)
                                            InkWell(
                                              onTap: () => _showTeamDialog(
                                                context,
                                                ref,
                                                existing: selectedTeam,
                                                viewFirst: true,
                                                section: 'leader',
                                              ),
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 12,
                                                    ),
                                                decoration: const BoxDecoration(
                                                  color: AdminColors.goldSoft,
                                                  border: Border(
                                                    bottom: BorderSide(
                                                      color: AdminColors.border,
                                                      width: 0.6,
                                                    ),
                                                  ),
                                                ),
                                                child: const Row(
                                                  children: [
                                                    Expanded(
                                                      child: Text(
                                                        'Not assigned',
                                                        style: TextStyle(
                                                          fontSize: 12.5,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color:
                                                              AdminColors.muted,
                                                        ),
                                                      ),
                                                    ),
                                                    Icon(
                                                      Icons.edit_outlined,
                                                      size: 15,
                                                      color:
                                                          AdminColors.goldDark,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            )
                                          else
                                            for (final lName in leaderLabels)
                                              InkWell(
                                                onTap: () => _showTeamDialog(
                                                  context,
                                                  ref,
                                                  existing: selectedTeam,
                                                  viewFirst: true,
                                                  section: 'leader',
                                                ),
                                                child: Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 10,
                                                        vertical: 11,
                                                      ),
                                                  decoration:
                                                      const BoxDecoration(
                                                        color: AdminColors
                                                            .goldSoft,
                                                        border: Border(
                                                          bottom: BorderSide(
                                                            color: AdminColors
                                                                .border,
                                                            width: 0.6,
                                                          ),
                                                        ),
                                                      ),
                                                  child: Row(
                                                    children: [
                                                      Expanded(
                                                        child: Text(
                                                          lName,
                                                          style: const TextStyle(
                                                            fontSize: 12.5,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            color: AdminColors
                                                                .charcoal,
                                                          ),
                                                        ),
                                                      ),
                                                      const Icon(
                                                        Icons.edit_outlined,
                                                        size: 14,
                                                        color: AdminColors
                                                            .goldDark,
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                        ],
                                      );
                                    },
                                  ),
                                ),
                              ),

                              // Column 3: Selected Team's Members (long-press drag & drop to reorder)
                              Expanded(
                                flex: 3,
                                child: Builder(
                                  builder: (_) {
                                    final mOrder =
                                        _memberOrders[selectedTeam.id] ??
                                        const <String>[];
                                    final sortedMembers =
                                        [...selectedTeam.members]..sort((a, b) {
                                          final iA = mOrder.indexOf(a.id);
                                          final iB = mOrder.indexOf(b.id);
                                          if (iA >= 0 && iB >= 0) {
                                            return iA.compareTo(iB);
                                          }
                                          if (iA >= 0) return -1;
                                          if (iB >= 0) return 1;
                                          return a.name.compareTo(b.name);
                                        });
                                    return Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        if (sortedMembers.isEmpty)
                                          const Padding(
                                            padding: EdgeInsets.all(12),
                                            child: Text(
                                              'No members',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: AdminColors.muted,
                                              ),
                                            ),
                                          )
                                        else
                                          for (
                                            var mIdx = 0;
                                            mIdx < sortedMembers.length;
                                            mIdx++
                                          )
                                            () {
                                              final m = sortedMembers[mIdx];
                                              return DragTarget<
                                                ({String teamId, int idx})
                                              >(
                                                onWillAcceptWithDetails: (d) =>
                                                    d.data.teamId ==
                                                        selectedTeam.id &&
                                                    d.data.idx != mIdx,
                                                onAcceptWithDetails: (d) {
                                                  final reordered = [
                                                    ...sortedMembers,
                                                  ];
                                                  final moved = reordered
                                                      .removeAt(d.data.idx);
                                                  reordered.insert(mIdx, moved);
                                                  _saveMemberOrder(
                                                    selectedTeam.id,
                                                    reordered
                                                        .map((x) => x.id)
                                                        .toList(),
                                                  );
                                                },
                                                builder: (_, cand, _) {
                                                  final isTarget =
                                                      cand.isNotEmpty;
                                                  return LongPressDraggable<
                                                    ({String teamId, int idx})
                                                  >(
                                                    data: (
                                                      teamId: selectedTeam.id,
                                                      idx: mIdx,
                                                    ),
                                                    feedback: Material(
                                                      elevation: 4,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            8,
                                                          ),
                                                      child: Container(
                                                        width: 130,
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              horizontal: 10,
                                                              vertical: 10,
                                                            ),
                                                        decoration: BoxDecoration(
                                                          color: AdminColors
                                                              .goldSoft,
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                8,
                                                              ),
                                                        ),
                                                        child: Text(
                                                          m.name,
                                                          style: const TextStyle(
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            color: AdminColors
                                                                .charcoal,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                    child: Container(
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 10,
                                                            vertical: 10,
                                                          ),
                                                      decoration: BoxDecoration(
                                                        color: isTarget
                                                            ? AdminColors
                                                                  .goldSoft
                                                            : AdminColors
                                                                  .surface,
                                                        border: const Border(
                                                          bottom: BorderSide(
                                                            color: AdminColors
                                                                .border,
                                                            width: 0.6,
                                                          ),
                                                        ),
                                                      ),
                                                      child: Text(
                                                        m.name,
                                                        style: const TextStyle(
                                                          fontSize: 12.5,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          color: AdminColors
                                                              .charcoal,
                                                        ),
                                                      ),
                                                    ),
                                                  );
                                                },
                                              );
                                            }(),
                                      ],
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Divider(height: 1),
                        // Footer Totals Row: total teams | selected team leaders | selected team members
                        Builder(
                          builder: (_) {
                            final savedLeaderIds =
                                _teamLeadersMap[selectedTeam.id];
                            final leaderIds =
                                (savedLeaderIds != null &&
                                    savedLeaderIds.isNotEmpty)
                                ? savedLeaderIds
                                : (selectedTeam.leaderId != null
                                      ? [selectedTeam.leaderId!]
                                      : const <String>[]);
                            final leaderCount = leaderIds.length;
                            final memberCount = selectedTeam.members.length;
                            return Container(
                              color: AdminColors.goldSoft,
                              child: Row(
                                children: [
                                  Expanded(
                                    flex: 4,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 9,
                                      ),
                                      child: Text(
                                        'total = ${teams.length}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w800,
                                          color: AdminColors.charcoal,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 3,
                                    child: Container(
                                      decoration: const BoxDecoration(
                                        border: Border(
                                          left: BorderSide(
                                            color: AdminColors.border,
                                          ),
                                        ),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 9,
                                      ),
                                      child: Text(
                                        'leaders = $leaderCount',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w800,
                                          color: AdminColors.charcoal,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 3,
                                    child: Container(
                                      decoration: const BoxDecoration(
                                        border: Border(
                                          left: BorderSide(
                                            color: AdminColors.border,
                                          ),
                                        ),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 9,
                                      ),
                                      child: Text(
                                        'members = $memberCount',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w800,
                                          color: AdminColors.charcoal,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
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

  void _showTeamDialog(
    BuildContext context,
    WidgetRef ref, {
    TeamModel? existing,
    bool viewFirst = false,
    String section = 'all',
  }) {
    final showTeamField = section == 'all' || section == 'team';
    final showLeaderField = section == 'all' || section == 'leader';
    final showMembersField = section == 'all' || section == 'members';
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final leaderSearchCtrl = TextEditingController();
    final memberSearchCtrl = TextEditingController();
    final selectedLeaders = <String>{
      if (existing != null &&
          (_teamLeadersMap[existing.id]?.isNotEmpty ?? false))
        ..._teamLeadersMap[existing.id]!
      else if (existing?.leaderId != null)
        existing!.leaderId!,
    };
    bool active = existing?.isActive ?? true;
    bool isEditing = existing == null || !viewFirst;
    final selectedMembers = {
      ...(existing?.members.map((m) => m.id) ?? const <String>[]),
    };
    final employees = ref.read(employeesListProvider).value ?? [];
    final empNames = {for (final e in employees) e.id: e.fullName};

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => Dialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 24,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: responsiveDialogMaxWidth(ctx, max: 460),
              maxHeight: MediaQuery.sizeOf(ctx).height * 0.8,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          switch (section) {
                            'leader' =>
                              existing == null
                                  ? 'Team Leaders'
                                  : '${isEditing ? 'Edit' : 'View'} Leaders • ${existing.name}',
                            'members' =>
                              existing == null
                                  ? 'Team Members'
                                  : '${isEditing ? 'Edit' : 'View'} Members • ${existing.name}',
                            'team' =>
                              existing == null
                                  ? 'Create Team'
                                  : (isEditing ? 'Edit Team' : 'View Team'),
                            _ =>
                              existing == null
                                  ? 'Create Team'
                                  : (isEditing ? 'Edit Team' : 'View Team'),
                          },
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AdminColors.charcoal,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Flexible(
                  child: Form(
                    key: formKey,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                      child: !isEditing
                          ? Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (showTeamField) ...[
                                  Text(
                                    nameCtrl.text.trim().isEmpty
                                        ? '-'
                                        : nameCtrl.text.trim(),
                                    style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                      color: AdminColors.charcoal,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    active
                                        ? 'Status: Active'
                                        : 'Status: Inactive',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: active
                                          ? const Color(0xFF2E7D32)
                                          : AdminColors.muted,
                                    ),
                                  ),
                                ],
                                if (showLeaderField) ...[
                                  if (showTeamField) const SizedBox(height: 14),
                                  const Text(
                                    'Team Leaders',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: AdminColors.charcoal,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  if (selectedLeaders.isEmpty)
                                    const Text(
                                      'Not assigned',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: AdminColors.muted,
                                      ),
                                    )
                                  else
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: selectedLeaders
                                          .map(
                                            (id) =>
                                                empNames[id] ??
                                                (id == existing?.leaderId
                                                    ? (existing?.leaderName ??
                                                          '')
                                                    : ''),
                                          )
                                          .where((s) => s.isNotEmpty)
                                          .map(
                                            (name) => Chip(
                                              label: Text(name),
                                              backgroundColor:
                                                  AdminColors.goldSoft,
                                              visualDensity:
                                                  VisualDensity.compact,
                                            ),
                                          )
                                          .toList(),
                                    ),
                                ],
                                if (showMembersField) ...[
                                  if (showTeamField || showLeaderField)
                                    const SizedBox(height: 14),
                                  Text(
                                    'Team Members (${selectedMembers.length})',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: AdminColors.charcoal,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  if (selectedMembers.isEmpty)
                                    const Text(
                                      'No members',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: AdminColors.muted,
                                      ),
                                    )
                                  else
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: selectedMembers
                                          .map(
                                            (id) =>
                                                empNames[id] ??
                                                existing?.members
                                                    .where((m) => m.id == id)
                                                    .firstOrNull
                                                    ?.name ??
                                                '',
                                          )
                                          .where((s) => s.isNotEmpty)
                                          .map(
                                            (name) => Chip(
                                              label: Text(name),
                                              backgroundColor:
                                                  AdminColors.surfaceAlt,
                                              visualDensity:
                                                  VisualDensity.compact,
                                            ),
                                          )
                                          .toList(),
                                    ),
                                ],
                              ],
                            )
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (showTeamField) ...[
                                  TextFormField(
                                    controller: nameCtrl,
                                    decoration: const InputDecoration(
                                      labelText: 'Team Name *',
                                    ),
                                    validator: (v) =>
                                        AppValidators.requiredField(
                                          v,
                                          'Team name',
                                        ),
                                  ),
                                  const SizedBox(height: 10),
                                ],
                                if (showLeaderField) ...[
                                  const Text(
                                    'Select Team Leaders',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  if (employees.isEmpty)
                                    const Text(
                                      'Add employees first to assign leaders.',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: AdminColors.muted,
                                      ),
                                    )
                                  else ...[
                                    TextField(
                                      controller: leaderSearchCtrl,
                                      onChanged: (_) => setLocal(() {}),
                                      decoration: InputDecoration(
                                        isDense: true,
                                        hintText: 'Search team leader...',
                                        prefixIcon: const Icon(
                                          Icons.search_rounded,
                                          size: 18,
                                        ),
                                        suffixIcon:
                                            leaderSearchCtrl.text.isNotEmpty
                                            ? IconButton(
                                                icon: const Icon(
                                                  Icons.clear,
                                                  size: 17,
                                                ),
                                                onPressed: () => setLocal(
                                                  () =>
                                                      leaderSearchCtrl.clear(),
                                                ),
                                              )
                                            : null,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Builder(
                                      builder: (_) {
                                        final lq = leaderSearchCtrl.text
                                            .trim()
                                            .toLowerCase();
                                        final matched =
                                            employees
                                                .where(
                                                  (e) =>
                                                      lq.isEmpty ||
                                                      e.fullName
                                                          .toLowerCase()
                                                          .contains(lq) ||
                                                      (e.roleName ?? '')
                                                          .toLowerCase()
                                                          .contains(lq),
                                                )
                                                .toList()
                                              ..sort((a, b) {
                                                final selA =
                                                    selectedLeaders.contains(
                                                      a.id,
                                                    )
                                                    ? 1
                                                    : 0;
                                                final selB =
                                                    selectedLeaders.contains(
                                                      b.id,
                                                    )
                                                    ? 1
                                                    : 0;
                                                if (selA != selB) {
                                                  return selB.compareTo(selA);
                                                }
                                                return a.fullName.compareTo(
                                                  b.fullName,
                                                );
                                              });
                                        if (matched.isEmpty) {
                                          return const Text(
                                            'No matching employees.',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: AdminColors.muted,
                                            ),
                                          );
                                        }
                                        return Wrap(
                                          spacing: 6,
                                          runSpacing: 6,
                                          children: matched.map((e) {
                                            final sel = selectedLeaders
                                                .contains(e.id);
                                            return FilterChip(
                                              label: Text(e.fullName),
                                              selected: sel,
                                              selectedColor:
                                                  AdminColors.goldSoft,
                                              onSelected: (v) => setLocal(() {
                                                if (v) {
                                                  selectedLeaders.add(e.id);
                                                } else {
                                                  selectedLeaders.remove(e.id);
                                                }
                                              }),
                                            );
                                          }).toList(),
                                        );
                                      },
                                    ),
                                  ],
                                  if (showMembersField)
                                    const SizedBox(height: 10),
                                ],

                                if (showMembersField) ...[
                                  const Text(
                                    'Select Team Members',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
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
                                  else ...[
                                    TextField(
                                      controller: memberSearchCtrl,
                                      onChanged: (_) => setLocal(() {}),
                                      decoration: InputDecoration(
                                        isDense: true,
                                        hintText: 'Search team member...',
                                        prefixIcon: const Icon(
                                          Icons.search_rounded,
                                          size: 18,
                                        ),
                                        suffixIcon:
                                            memberSearchCtrl.text.isNotEmpty
                                            ? IconButton(
                                                icon: const Icon(
                                                  Icons.clear,
                                                  size: 17,
                                                ),
                                                onPressed: () => setLocal(
                                                  () =>
                                                      memberSearchCtrl.clear(),
                                                ),
                                              )
                                            : null,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Builder(
                                      builder: (_) {
                                        final mq = memberSearchCtrl.text
                                            .trim()
                                            .toLowerCase();
                                        final matched =
                                            employees
                                                .where(
                                                  (e) =>
                                                      mq.isEmpty ||
                                                      e.fullName
                                                          .toLowerCase()
                                                          .contains(mq) ||
                                                      (e.roleName ?? '')
                                                          .toLowerCase()
                                                          .contains(mq),
                                                )
                                                .toList()
                                              ..sort((a, b) {
                                                final selA =
                                                    selectedMembers.contains(
                                                      a.id,
                                                    )
                                                    ? 1
                                                    : 0;
                                                final selB =
                                                    selectedMembers.contains(
                                                      b.id,
                                                    )
                                                    ? 1
                                                    : 0;
                                                if (selA != selB) {
                                                  return selB.compareTo(selA);
                                                }
                                                return a.fullName.compareTo(
                                                  b.fullName,
                                                );
                                              });
                                        if (matched.isEmpty) {
                                          return const Text(
                                            'No matching employees.',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: AdminColors.muted,
                                            ),
                                          );
                                        }
                                        return Wrap(
                                          spacing: 6,
                                          runSpacing: 6,
                                          children: matched.map((e) {
                                            final sel = selectedMembers
                                                .contains(e.id);
                                            return FilterChip(
                                              label: Text(e.fullName),
                                              selected: sel,
                                              selectedColor:
                                                  AdminColors.goldSoft,
                                              onSelected: (v) => setLocal(() {
                                                if (v) {
                                                  selectedMembers.add(e.id);
                                                } else {
                                                  selectedMembers.remove(e.id);
                                                }
                                              }),
                                            );
                                          }).toList(),
                                        );
                                      },
                                    ),
                                  ],
                                ],
                                if (showTeamField)
                                  SwitchListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: const Text('Active'),
                                    value: active,
                                    onChanged: (v) =>
                                        setLocal(() => active = v),
                                  ),
                              ],
                            ),
                    ),
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                  child: !isEditing
                      ? Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: () => Navigator.of(ctx).pop(),
                              child: const Text('Close'),
                            ),
                            const SizedBox(width: 8),
                            FilledButton.icon(
                              onPressed: () => setLocal(() => isEditing = true),
                              icon: const Icon(Icons.edit_outlined, size: 17),
                              label: const Text('Edit'),
                            ),
                          ],
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: () => Navigator.of(ctx).pop(),
                              child: const Text('Cancel'),
                            ),
                            const SizedBox(width: 8),
                            FilledButton(
                              onPressed: () async {
                                if (!formKey.currentState!.validate()) return;
                                try {
                                  final savedTeamId = await ref
                                      .read(teamsRepositoryProvider)
                                      .saveTeam(
                                        id: existing?.id,
                                        name: nameCtrl.text,
                                        leaderId: selectedLeaders.isNotEmpty
                                            ? selectedLeaders.first
                                            : null,
                                        description: descCtrl.text,
                                        isActive: active,
                                        memberIds: selectedMembers.toList(),
                                      );
                                  await _saveTeamLeaders(
                                    savedTeamId,
                                    selectedLeaders.toList(),
                                  );
                                  ref.invalidate(teamsListProvider);
                                  if (ctx.mounted) Navigator.of(ctx).pop();
                                } catch (e) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          SupabaseService.readableError(e),
                                        ),
                                      ),
                                    );
                                  }
                                }
                              },
                              child: Text(existing == null ? 'Save' : 'Update'),
                            ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
