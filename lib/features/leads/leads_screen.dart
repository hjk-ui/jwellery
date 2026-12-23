import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/admin_static_store.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/admin_widgets.dart';
import 'lead_editor_screen.dart';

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
    final store = AdminStaticStore.instance;
    return store.leads.map((l) {
      final team = store.findById(store.teams, l['team_id'] as String?);
      final leader =
          store.findById(store.employees, l['team_leader_id'] as String?);
      return LeadModel.fromJson({
        ...l,
        'teams': team == null ? null : {'name': team['name']},
        'leader': leader == null ? null : {'full_name': leader['full_name']},
        'lead_assignments': {
          'rm_id': l['rm_id'],
          'receptionist_id': l['receptionist_id'],
          'consultant_id': l['consultant_id'],
          'salesman_id': l['salesman_id'],
          'helper_id': l['helper_id'],
          'assembler_id': l['assembler_id'],
        },
      });
    }).toList();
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
    final store = AdminStaticStore.instance;
    final event = {
      'status': status,
      'note': id == null ? 'Lead created' : 'Lead updated ($status)',
      'at': DateTime.now().toIso8601String(),
    };
    final history = [event, ...existingHistory];

    final payload = {
      'customer_name': customerName.trim(),
      'customer_phone': customerPhone.trim(),
      'requirement': requirement.trim(),
      'team_id': teamId,
      'team_leader_id': teamLeaderId,
      'rm_id': rmId,
      'receptionist_id': receptionistId,
      'consultant_id': consultantId,
      'salesman_id': salesmanId,
      'helper_id': helperId,
      'assembler_id': assemblerId,
      'notes': notes.trim(),
      'status': status,
      'history': history,
    };

    if (id == null) {
      store.leads.insert(0, {
        'id': store.nextId(),
        'lead_number': store.nextLeadNumber(),
        'lead_date': DateTime.now().toIso8601String(),
        ...payload,
      });
    } else {
      final row = store.findById(store.leads, id);
      if (row != null) row.addAll(payload);
    }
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
                          onTap: () => _openLeadForm(context, existing: l),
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
                            icon: const Icon(Icons.chevron_right_rounded),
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
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LeadEditorScreen(existing: existing),
      ),
    );
  }
}
