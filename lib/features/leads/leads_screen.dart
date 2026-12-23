import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/supabase_service.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/admin_widgets.dart';
import '../teams/teams_screen.dart';
import '../users/employees_repository.dart';

class LeadModel {
  final String id;
  final String leadNumber;
  final DateTime leadDate;
  final String customerName;
  final String customerPhone;
  final String requirement;
  final String? teamId;
  final String? teamName;
  final String? teamLeaderId;
  final String? teamLeaderName;
  final String? rmId;
  final String? receptionistId;
  final String? consultantId;
  final String? salesmanId;
  final String? helperId;
  final String? assemblerId;
  final String notes;
  final String status; // 'new' | 'in_progress' | 'won' | 'lost'
  final List<Map<String, dynamic>> history;

  const LeadModel({
    required this.id,
    required this.leadNumber,
    required this.leadDate,
    required this.customerName,
    required this.customerPhone,
    required this.requirement,
    this.teamId,
    this.teamName,
    this.teamLeaderId,
    this.teamLeaderName,
    this.rmId,
    this.receptionistId,
    this.consultantId,
    this.salesmanId,
    this.helperId,
    this.assemblerId,
    this.notes = '',
    this.status = 'new',
    this.history = const [],
  });

  factory LeadModel.fromJson(Map<String, dynamic> json) {
    final team = json['teams'] as Map<String, dynamic>?;
    final leader = json['leader'] as Map<String, dynamic>?;
    final assignList = json['lead_assignments'];
    final assign = assignList is List && assignList.isNotEmpty
        ? assignList.first as Map<String, dynamic>
        : (assignList is Map<String, dynamic> ? assignList : null);

    return LeadModel(
      id: json['id'] as String,
      leadNumber: json['lead_number'] as String? ?? '',
      leadDate: DateTime.tryParse(json['lead_date'] as String? ?? '') ??
          DateTime.now(),
      customerName: json['customer_name'] as String? ?? '',
      customerPhone: json['customer_phone'] as String? ?? '',
      requirement: json['requirement'] as String? ?? '',
      teamId: json['team_id'] as String?,
      teamName: team?['name'] as String?,
      teamLeaderId: json['team_leader_id'] as String?,
      teamLeaderName: leader?['full_name'] as String?,
      rmId: assign?['rm_id'] as String?,
      receptionistId: assign?['receptionist_id'] as String?,
      consultantId: assign?['consultant_id'] as String?,
      salesmanId: assign?['salesman_id'] as String?,
      helperId: assign?['helper_id'] as String?,
      assemblerId: assign?['assembler_id'] as String?,
      notes: json['notes'] as String? ?? '',
      status: json['status'] as String? ?? 'new',
      history: List<Map<String, dynamic>>.from(json['history'] as List? ?? []),
    );
  }
}

class LeadsRepository {
  const LeadsRepository();

  Future<List<LeadModel>> fetchAll() async {
    final rows = await SupabaseService.client
        .from('leads')
        .select(
          '*, teams(name), leader:employees!leads_team_leader_id_fkey(full_name), lead_assignments(*)',
        )
        .order('lead_date', ascending: false);
    return (rows as List)
        .map((r) => LeadModel.fromJson(r as Map<String, dynamic>))
        .toList();
  }

  Future<void> saveLead({
    String? id,
    required String customerName,
    required String customerPhone,
    required String requirement,
    String? teamId,
    String? teamLeaderId,
    String? rmId,
    String? receptionistId,
    String? consultantId,
    String? salesmanId,
    String? helperId,
    String? assemblerId,
    required String notes,
    required String status,
    List<Map<String, dynamic>> existingHistory = const [],
  }) async {
    final c = SupabaseService.client;
    final event = {
      'status': status,
      'note': id == null ? 'Lead created' : 'Lead updated ($status)',
      'at': DateTime.now().toIso8601String(),
    };
    final history = [event, ...existingHistory];

    String leadId;
    if (id == null) {
      // Ensure customer exists or create new customer row
      final existingCust = await c
          .from('customers')
          .select('id')
          .eq('phone', customerPhone.trim())
          .maybeSingle();
      String custId;
      if (existingCust != null) {
        custId = existingCust['id'] as String;
      } else {
        final createdCust = await c
            .from('customers')
            .insert({
              'name': customerName.trim(),
              'phone': customerPhone.trim(),
            })
            .select('id')
            .single();
        custId = createdCust['id'] as String;
      }

      final inserted = await c
          .from('leads')
          .insert({
            'customer_id': custId,
            'customer_name': customerName.trim(),
            'customer_phone': customerPhone.trim(),
            'requirement': requirement.trim(),
            'team_id': teamId,
            'team_leader_id': teamLeaderId,
            'notes': notes.trim(),
            'status': status,
            'history': history,
          })
          .select('id')
          .single();
      leadId = inserted['id'] as String;
    } else {
      await c.from('leads').update({
        'customer_name': customerName.trim(),
        'customer_phone': customerPhone.trim(),
        'requirement': requirement.trim(),
        'team_id': teamId,
        'team_leader_id': teamLeaderId,
        'notes': notes.trim(),
        'status': status,
        'history': history,
      }).eq('id', id);
      leadId = id;
    }

    await c.from('lead_assignments').upsert({
      'lead_id': leadId,
      'rm_id': rmId,
      'receptionist_id': receptionistId,
      'consultant_id': consultantId,
      'salesman_id': salesmanId,
      'helper_id': helperId,
      'assembler_id': assemblerId,
    }, onConflict: 'lead_id');
  }
}

final leadsRepositoryProvider = Provider<LeadsRepository>(
  (ref) => const LeadsRepository(),
);

final leadsListProvider = FutureProvider<List<LeadModel>>((ref) {
  return ref.read(leadsRepositoryProvider).fetchAll();
});

class LeadsAdminScreen extends ConsumerStatefulWidget {
  const LeadsAdminScreen({super.key});

  @override
  ConsumerState<LeadsAdminScreen> createState() => _LeadsAdminScreenState();
}

class _LeadsAdminScreenState extends ConsumerState<LeadsAdminScreen> {
  final _searchCtrl = TextEditingController();
  String? _statusFilter;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final leadsAsync = ref.watch(leadsListProvider);
    final q = _searchCtrl.text.trim().toLowerCase();

    return Scaffold(
      appBar: AppBar(title: const Text('Lead Management')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openLeadForm(context),
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('New Lead'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Column(
              children: [
                TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    hintText: 'Search lead #, customer, phone or requirement...',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      ChoiceChip(
                        label: const Text('All'),
                        selected: _statusFilter == null,
                        onSelected: (_) =>
                            setState(() => _statusFilter = null),
                      ),
                      const SizedBox(width: 8),
                      for (final s in [
                        ('new', 'New'),
                        ('in_progress', 'In Progress'),
                        ('won', 'Won'),
                        ('lost', 'Lost'),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(s.$2),
                            selected: _statusFilter == s.$1,
                            onSelected: (_) =>
                                setState(() => _statusFilter = s.$1),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: leadsAsync.when(
              loading: () => const AdminLoadingView(),
              error: (e, _) => AdminErrorView(
                error: e.toString(),
                onRetry: () => ref.invalidate(leadsListProvider),
              ),
              data: (leads) {
                final filtered = leads.where((l) {
                  if (_statusFilter != null && l.status != _statusFilter) {
                    return false;
                  }
                  if (q.isEmpty) return true;
                  return l.leadNumber.toLowerCase().contains(q) ||
                      l.customerName.toLowerCase().contains(q) ||
                      l.customerPhone.toLowerCase().contains(q) ||
                      l.requirement.toLowerCase().contains(q);
                }).toList();

                if (filtered.isEmpty) {
                  return AdminEmptyView(
                    icon: Icons.people_outline_rounded,
                    title: 'No leads found',
                    subtitle:
                        'Capture walk-in enquiries and assign RM, Receptionist, Consultant, Salesman, Helper, Assembler & Team.',
                    actionLabel: 'Create Lead',
                    onAction: () => _openLeadForm(context),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async => ref.invalidate(leadsListProvider),
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 90),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, idx) {
                      final l = filtered[idx];
                      return Card(
                        child: ListTile(
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${l.leadNumber} • ${l.customerName}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              AdminStatusBadge.lead(l.status),
                            ],
                          ),
                          subtitle: Text(
                            '${l.requirement}  •  ${l.customerPhone}\nTeam: ${l.teamName ?? "-"}  •  ${AppFormat.dateShort(l.leadDate)}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          isThreeLine: true,
                          trailing: IconButton(
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () =>
                                _openLeadForm(context, existing: l),
                          ),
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

  void _openLeadForm(BuildContext context, {LeadModel? existing}) {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: existing?.customerName ?? '');
    final phoneCtrl =
        TextEditingController(text: existing?.customerPhone ?? '');
    final reqCtrl = TextEditingController(text: existing?.requirement ?? '');
    final noteCtrl = TextEditingController(text: existing?.notes ?? '');
    String status = existing?.status ?? 'new';
    String? teamId = existing?.teamId;
    String? leaderId = existing?.teamLeaderId;
    String? rmId = existing?.rmId;
    String? recId = existing?.receptionistId;
    String? consId = existing?.consultantId;
    String? salesId = existing?.salesmanId;
    String? helpId = existing?.helperId;
    String? asmId = existing?.assemblerId;

    final employees = ref.read(employeesListProvider).value ?? [];
    final teams = ref.read(teamsListProvider).value ?? [];

    Widget empSelect(String label, String? val, ValueChanged<String?> onCh) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: DropdownButtonFormField<String?>(
          initialValue: employees.any((e) => e.id == val) ? val : null,
          isExpanded: true,
          decoration: InputDecoration(labelText: label),
          items: [
            const DropdownMenuItem<String?>(value: null, child: Text('None')),
            ...employees.map(
              (e) => DropdownMenuItem<String?>(
                value: e.id,
                child: Text(
                  '${e.fullName} (${e.roleName ?? "Staff"})',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
          onChanged: onCh,
        ),
      );
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AdminColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => StatefulBuilder(
        builder: (ctx, setLocal) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.9,
            builder: (_, scrollCtrl) => Form(
              key: formKey,
              child: ListView(
                controller: scrollCtrl,
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    existing == null
                        ? 'Create Walk-in Lead'
                        : 'Edit ${existing.leadNumber}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: nameCtrl,
                    decoration:
                        const InputDecoration(labelText: 'Customer Name *'),
                    validator: (v) =>
                        AppValidators.requiredField(v, 'Customer name'),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration:
                        const InputDecoration(labelText: 'Customer Phone *'),
                    validator: AppValidators.phone,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: reqCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Customer Requirement *',
                      hintText: 'e.g. Payal, Ring, Gold Necklace',
                    ),
                    validator: (v) =>
                        AppValidators.requiredField(v, 'Requirement'),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: status,
                    decoration: const InputDecoration(labelText: 'Lead Status'),
                    items: const [
                      DropdownMenuItem(value: 'new', child: Text('New')),
                      DropdownMenuItem(
                        value: 'in_progress',
                        child: Text('In Progress'),
                      ),
                      DropdownMenuItem(value: 'won', child: Text('Won')),
                      DropdownMenuItem(value: 'lost', child: Text('Lost')),
                    ],
                    onChanged: (v) {
                      if (v != null) setLocal(() => status = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String?>(
                    initialValue:
                        teams.any((t) => t.id == teamId) ? teamId : null,
                    decoration: const InputDecoration(labelText: 'Team'),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('None'),
                      ),
                      ...teams.map(
                        (t) => DropdownMenuItem<String?>(
                          value: t.id,
                          child: Text(t.name),
                        ),
                      ),
                    ],
                    onChanged: (v) {
                      final t = teams.where((x) => x.id == v).firstOrNull;
                      setLocal(() {
                        teamId = v;
                        leaderId = t?.leaderId;
                      });
                    },
                  ),
                  const SizedBox(height: 10),
                  empSelect('Team Leader', leaderId,
                      (v) => setLocal(() => leaderId = v)),
                  empSelect('RM', rmId, (v) => setLocal(() => rmId = v)),
                  empSelect('Receptionist', recId,
                      (v) => setLocal(() => recId = v)),
                  empSelect('Consultant', consId,
                      (v) => setLocal(() => consId = v)),
                  empSelect('Salesman', salesId,
                      (v) => setLocal(() => salesId = v)),
                  empSelect('Helper', helpId,
                      (v) => setLocal(() => helpId = v)),
                  empSelect('Assembler', asmId,
                      (v) => setLocal(() => asmId = v)),
                  TextFormField(
                    controller: noteCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'Notes'),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () async {
                      if (!formKey.currentState!.validate()) return;
                      try {
                        await ref.read(leadsRepositoryProvider).saveLead(
                              id: existing?.id,
                              customerName: nameCtrl.text,
                              customerPhone: phoneCtrl.text,
                              requirement: reqCtrl.text,
                              teamId: teamId,
                              teamLeaderId: leaderId,
                              rmId: rmId,
                              receptionistId: recId,
                              consultantId: consId,
                              salesmanId: salesId,
                              helperId: helpId,
                              assemblerId: asmId,
                              notes: noteCtrl.text,
                              status: status,
                              existingHistory: existing?.history ?? const [],
                            );
                        ref.invalidate(leadsListProvider);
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
                    child: const Text('Save Lead'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
