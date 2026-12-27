import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/push_notification_service.dart';
import '../../core/services/supabase_service.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/admin_widgets.dart';
import '../../shared/admin_shell.dart';
import '../auth/auth_provider.dart';
import '../billing/billing_admin_screen.dart';
import '../users/employees_repository.dart';
import 'lead_audit_screen.dart';
import 'lead_bill_index_summary.dart';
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
  final String? rmName;
  final String? receptionistId;
  final String? receptionistName;
  final String? consultantId;
  final String? consultantName;
  final String? salesmanId;
  final String? salesmanName;
  final String? helperId;
  final String? assemblerId;
  final String? billerId;
  final String? cashierId;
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
    this.rmName,
    this.receptionistId,
    this.receptionistName,
    this.consultantId,
    this.consultantName,
    this.salesmanId,
    this.salesmanName,
    this.helperId,
    this.assemblerId,
    this.billerId,
    this.cashierId,
    this.notes = '',
    this.status = 'new',
    this.history = const [],
  });

  Map<String, dynamic>? get _latestLostDecision {
    for (final h in history) {
      final st = (h['status'] as String? ?? '').trim();
      if (st == 'lost_pending' || st == 'lost_rejected' || st == 'lost') {
        return h;
      }
    }
    return null;
  }

  bool get hasPendingLostRequest =>
      status != 'lost' && _latestLostDecision?['status'] == 'lost_pending';

  String? get pendingLostReason =>
      (_latestLostDecision?['reason'] as String?)?.trim();

  String? get pendingLostBy =>
      (_latestLostDecision?['requested_by'] as String?)?.trim();

  factory LeadModel.fromJson(Map<String, dynamic> json) {
    final team = json['teams'] as Map<String, dynamic>?;
    final leader = json['leader'] as Map<String, dynamic>?;
    final rm = json['rm'] as Map<String, dynamic>?;
    final receptionist = json['receptionist'] as Map<String, dynamic>?;
    final consultant = json['consultant'] as Map<String, dynamic>?;
    final salesman = json['salesman'] as Map<String, dynamic>?;
    final assignList = json['lead_assignments'];
    final assign = assignList is List && assignList.isNotEmpty
        ? assignList.first as Map<String, dynamic>
        : (assignList is Map<String, dynamic> ? assignList : null);

    return LeadModel(
      id: json['id'] as String,
      leadNumber: json['lead_number'] as String? ?? '',
      leadDate:
          DateTime.tryParse(json['lead_date'] as String? ?? '') ??
          DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now(),
      customerName: json['customer_name'] as String? ?? '',
      customerPhone: json['customer_phone'] as String? ?? '',
      requirement: json['requirement'] as String? ?? '',
      teamId: json['team_id'] as String?,
      teamName: team?['name'] as String?,
      teamLeaderId: json['team_leader_id'] as String?,
      teamLeaderName: leader?['full_name'] as String?,
      rmId: assign?['rm_id'] as String?,
      rmName: rm?['full_name'] as String?,
      receptionistId: assign?['receptionist_id'] as String?,
      receptionistName: receptionist?['full_name'] as String?,
      consultantId: assign?['consultant_id'] as String?,
      consultantName: consultant?['full_name'] as String?,
      salesmanId: assign?['salesman_id'] as String?,
      salesmanName: salesman?['full_name'] as String?,
      helperId: assign?['helper_id'] as String?,
      assemblerId: assign?['assembler_id'] as String?,
      billerId: assign?['biller_id'] as String?,
      cashierId: assign?['cashier_id'] as String?,
      notes: json['notes'] as String? ?? '',
      status: json['status'] as String? ?? 'new',
      history: List<Map<String, dynamic>>.from(json['history'] as List? ?? []),
    );
  }
}

class LeadsRepository {
  const LeadsRepository();

  Future<List<LeadModel>> fetchAll() async {
    final c = SupabaseService.client;
    final rows = await c
        .from('leads')
        .select(
          '*, teams(name), leader:employees!leads_team_leader_id_fkey(full_name), lead_assignments(*)',
        )
        .order('lead_date', ascending: false);

    final empRows = await c.from('employees').select('id, full_name');
    final empNames = {
      for (final e in (empRows as List))
        e['id'] as String: e['full_name'] as String,
    };

    return (rows as List).map((raw) {
      final map = Map<String, dynamic>.from(raw as Map<String, dynamic>);
      final assignList = map['lead_assignments'];
      final assign = assignList is List && assignList.isNotEmpty
          ? assignList.first as Map<String, dynamic>
          : (assignList is Map<String, dynamic> ? assignList : null);
      if (assign != null) {
        final rmId = assign['rm_id'] as String?;
        final recId = assign['receptionist_id'] as String?;
        final consId = assign['consultant_id'] as String?;
        final salesId = assign['salesman_id'] as String?;
        if (rmId != null && empNames.containsKey(rmId)) {
          map['rm'] = {'full_name': empNames[rmId]};
        }
        if (recId != null && empNames.containsKey(recId)) {
          map['receptionist'] = {'full_name': empNames[recId]};
        }
        if (consId != null && empNames.containsKey(consId)) {
          map['consultant'] = {'full_name': empNames[consId]};
        }
        if (salesId != null && empNames.containsKey(salesId)) {
          map['salesman'] = {'full_name': empNames[salesId]};
        }
      }
      return LeadModel.fromJson(map);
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
    String? billerId,
    String? cashierId,
    required String notes,
    required String status,
    List<Map<String, dynamic>> existingHistory = const [],
  }) async {
    final c = SupabaseService.client;
    var currentStatus = status;
    var currentHistory = existingHistory;
    if (id != null) {
      // A Lost request may have been submitted from another screen while this
      // editor is open. Never replace that newer history with the editor copy.
      final current = await c
          .from('leads')
          .select('status, history')
          .eq('id', id)
          .single();
      currentStatus = current['status'] as String? ?? status;
      currentHistory = List<Map<String, dynamic>>.from(
        current['history'] as List? ?? const [],
      );
    }
    final event = {
      'status': currentStatus,
      'note': id == null ? 'Lead created' : 'Lead updated ($currentStatus)',
      'at': DateTime.now().toIso8601String(),
    };
    final history = [event, ...currentHistory];

    String leadId;
    if (id == null) {
      String? custId;
      final phone = customerPhone.trim();
      if (phone.isNotEmpty) {
        final existingCust = await c
            .from('customers')
            .select('id')
            .eq('phone', phone)
            .maybeSingle();
        if (existingCust != null) {
          custId = existingCust['id'] as String;
        } else {
          final createdCust = await c
              .from('customers')
              .insert({
                'name': customerName.trim().isEmpty
                    ? requirement.trim()
                    : customerName.trim(),
                'phone': phone,
              })
              .select('id')
              .single();
          custId = createdCust['id'] as String;
        }
      }

      final nowIst = DateTime.now().toUtc().add(
        const Duration(hours: 5, minutes: 30),
      );
      final dd = nowIst.day.toString().padLeft(2, '0');
      final mm = nowIst.month.toString().padLeft(2, '0');
      final yyyy = nowIst.year.toString().padLeft(4, '0');
      final datePrefix = '$dd$mm$yyyy-';
      var maxSeq = 0;
      try {
        final todayRows = await c
            .from('leads')
            .select('lead_number')
            .ilike('lead_number', '$datePrefix%');
        for (final row in (todayRows as List)) {
          final ln = (row['lead_number'] as String? ?? '').trim();
          if (ln.startsWith(datePrefix)) {
            final seq = int.tryParse(ln.substring(datePrefix.length)) ?? 0;
            if (seq > maxSeq) maxSeq = seq;
          }
        }
      } catch (_) {}
      final generatedLeadNo =
          '$datePrefix${(maxSeq + 1).toString().padLeft(2, '0')}';

      final inserted = await c
          .from('leads')
          .insert({
            'lead_number': generatedLeadNo,
            'customer_id': ?custId,
            'customer_name': customerName.trim(),
            'customer_phone': phone,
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
      await c
          .from('leads')
          .update({
            'customer_name': customerName.trim(),
            'customer_phone': customerPhone.trim(),
            'requirement': requirement.trim(),
            'team_id': teamId,
            'team_leader_id': teamLeaderId,
            'notes': notes.trim(),
            'status': currentStatus,
            'history': history,
          })
          .eq('id', id);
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

  Future<void> deleteLead(String id) async {
    final c = SupabaseService.client;
    final linkedBill = await c
        .from('bills')
        .select('id')
        .eq('lead_id', id)
        .limit(1);
    if (linkedBill.isNotEmpty) {
      throw StateError('A lead with a bill cannot be deleted.');
    }
    await c.from('lead_assignments').delete().eq('lead_id', id);
    await c.from('leads').delete().eq('id', id);
  }

  Future<void> requestLostApproval({
    required LeadModel lead,
    required String reason,
    required String requestedBy,
    required List<String> assignedEmployeeIds,
  }) async {
    final c = SupabaseService.client;
    final linkedBill = await c
        .from('bills')
        .select('id')
        .eq('lead_id', lead.id)
        .limit(1);
    if (linkedBill.isNotEmpty) {
      throw StateError('A lead with a bill cannot be marked lost.');
    }
    final cleanReason = reason.trim();
    final event = {
      'status': 'lost_pending',
      'note': 'Lost approval requested by $requestedBy: $cleanReason',
      'reason': cleanReason,
      'requested_by': requestedBy,
      'at': DateTime.now().toIso8601String(),
    };
    final history = [event, ...lead.history];
    await c.from('leads').update({'history': history}).eq('id', lead.id);

    final title = 'Lead Lost Approval • ${lead.leadNumber}';
    final body = '$requestedBy marked Lost: $cleanReason';

    try {
      await c.from('notifications').insert({
        'title': title,
        'body': body,
        'event_type': 'lead_lost_approval',
        'target_role': 'admin',
      });
      final empIds = assignedEmployeeIds
          .where((e) => e.trim().isNotEmpty)
          .toSet()
          .toList();
      if (empIds.isNotEmpty) {
        final empRows = await c
            .from('employees')
            .select('auth_user_id')
            .inFilter('id', empIds);
        final authIds = <String>{};
        for (final r in (empRows as List)) {
          final uid = (r['auth_user_id'] as String? ?? '').trim();
          if (uid.isNotEmpty) authIds.add(uid);
        }
        if (authIds.isNotEmpty) {
          await c
              .from('notifications')
              .insert(
                authIds
                    .map(
                      (uid) => {
                        'title': 'Lead Lost Reason • ${lead.leadNumber}',
                        'body': body,
                        'event_type': 'lead_lost_worker',
                        'target_user_id': uid,
                      },
                    )
                    .toList(),
              );
        }
      }
    } catch (_) {}

    try {
      await PushNotificationService.showLocalNotification(
        id: lead.id.hashCode,
        title: title,
        body: body,
      );
    } catch (_) {}
  }

  Future<void> resolveLostApproval({
    required LeadModel lead,
    required bool approve,
    required String resolvedBy,
  }) async {
    final c = SupabaseService.client;
    if (approve) {
      final linkedBill = await c
          .from('bills')
          .select('id')
          .eq('lead_id', lead.id)
          .limit(1);
      if (linkedBill.isNotEmpty) {
        throw StateError('A lead with a bill cannot be marked lost.');
      }
    }
    final event = {
      'status': approve ? 'lost' : 'lost_rejected',
      'note': approve
          ? 'Lost approved by $resolvedBy'
          : 'Lost request rejected by $resolvedBy',
      'at': DateTime.now().toIso8601String(),
    };
    final history = [event, ...lead.history];
    await c
        .from('leads')
        .update({if (approve) 'status': 'lost', 'history': history})
        .eq('id', lead.id);

    try {
      await c.from('notifications').insert({
        'title':
            'Lead Lost ${approve ? 'Approved' : 'Rejected'} • ${lead.leadNumber}',
        'body': approve
            ? 'Admin ($resolvedBy) approved Lead Lost.'
            : 'Admin ($resolvedBy) rejected Lead Lost request.',
        'event_type': 'lead_lost_decision',
      });
    } catch (_) {}
  }
}

final leadsRepositoryProvider = Provider<LeadsRepository>(
  (ref) => const LeadsRepository(),
);

final leadsListProvider = FutureProvider<List<LeadModel>>((ref) {
  return ref.read(leadsRepositoryProvider).fetchAll();
});

class LeadsAdminScreen extends ConsumerStatefulWidget {
  final String? initialStatusFilter;
  final bool onlyToday;
  final String? titleOverride;
  const LeadsAdminScreen({
    super.key,
    this.initialStatusFilter,
    this.onlyToday = false,
    this.titleOverride,
  });

  @override
  ConsumerState<LeadsAdminScreen> createState() => _LeadsAdminScreenState();
}

class _LeadsAdminScreenState extends ConsumerState<LeadsAdminScreen> {
  final _searchCtrl = TextEditingController();
  late String? _statusFilter;

  @override
  void initState() {
    super.initState();
    _statusFilter = widget.initialStatusFilter;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final leadsAsync = ref.watch(leadsListProvider);
    final bills = ref.watch(billsListProvider).value ?? const [];
    final billsByLead = <String, List<Map<String, dynamic>>>{};
    for (final bill in bills) {
      final leadId = bill['lead_id'] as String?;
      if (leadId != null) {
        billsByLead.putIfAbsent(leadId, () => []).add(bill);
      }
    }
    final employees = ref.watch(employeesListProvider).value ?? const [];
    final employeeNames = {
      for (final employee in employees) employee.id: employee.fullName,
    };
    final admin = ref.watch(adminAuthProvider).admin;
    final canAddLead = admin == null || admin.permissions.canAdd('leads');
    final canDeleteLead = admin == null || admin.permissions.canDelete('leads');
    final q = _searchCtrl.text.trim().toLowerCase();

    return Scaffold(
      drawer: const AdminDrawer(),
      appBar: AppBar(
        leading: const AdminDrawerMenuButton(),
        title: Text(widget.titleOverride ?? 'Lead Management'),
        actions: [
          IconButton(
            tooltip: 'Back',
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () {
              if (Navigator.of(context).canPop()) {
                Navigator.of(context).pop();
              } else {
                ref.read(adminShellTabProvider.notifier).setTab(0);
              }
            },
          ),
        ],
      ),
      floatingActionButton: canAddLead
          ? FloatingActionButton.extended(
              onPressed: () => _openLeadForm(context),
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: const Text('New Lead'),
            )
          : null,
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
                    hintText:
                        'Search name, requirement, date, team, won/lost/open...',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 36,
                  child: Builder(
                    builder: (_) {
                      final now = DateTime.now().toLocal();
                      final scoped = (leadsAsync.value ?? const <LeadModel>[])
                          .where((l) {
                            if (!widget.onlyToday) return true;
                            final d = l.leadDate.toLocal();
                            return d.year == now.year &&
                                d.month == now.month &&
                                d.day == now.day;
                          })
                          .toList();
                      final allCount = scoped.length;
                      final wonCount = scoped
                          .where((l) => l.status == 'won')
                          .length;
                      final lostCount = scoped
                          .where((l) => l.status == 'lost')
                          .length;
                      final openCount = scoped
                          .where((l) => l.status == 'open')
                          .length;
                      Widget compactChip(
                        String label,
                        bool selected,
                        VoidCallback onTap,
                      ) {
                        return Expanded(
                          child: ChoiceChip(
                            label: SizedBox(
                              width: double.infinity,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  label,
                                  maxLines: 1,
                                  softWrap: false,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                            labelPadding: const EdgeInsets.symmetric(
                              horizontal: 4,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 2,
                              vertical: 0,
                            ),
                            visualDensity: const VisualDensity(
                              horizontal: -4,
                              vertical: -3,
                            ),
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            showCheckmark: false,
                            selected: selected,
                            onSelected: (_) => onTap(),
                          ),
                        );
                      }

                      return Row(
                        children: [
                          compactChip(
                            'All ($allCount)',
                            _statusFilter == null,
                            () => setState(() => _statusFilter = null),
                          ),
                          const SizedBox(width: 6),
                          compactChip(
                            'Won ($wonCount)',
                            _statusFilter == 'won',
                            () => setState(() => _statusFilter = 'won'),
                          ),
                          const SizedBox(width: 6),
                          compactChip(
                            'Lost ($lostCount)',
                            _statusFilter == 'lost',
                            () => setState(() => _statusFilter = 'lost'),
                          ),
                          const SizedBox(width: 6),
                          compactChip(
                            'Open ($openCount)',
                            _statusFilter == 'open',
                            () => setState(() => _statusFilter = 'open'),
                          ),
                        ],
                      );
                    },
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
                final now = DateTime.now().toLocal();
                final filtered = leads.where((l) {
                  if (widget.onlyToday) {
                    final d = l.leadDate.toLocal();
                    if (d.year != now.year ||
                        d.month != now.month ||
                        d.day != now.day) {
                      return false;
                    }
                  }
                  if (_statusFilter != null) {
                    if (_statusFilter == 'on_hold') {
                      if (l.status != 'on_hold' && l.status != 'hold') {
                        return false;
                      }
                    } else if (l.status != _statusFilter) {
                      return false;
                    }
                  }
                  if (q.isEmpty) return true;
                  final localDt = l.leadDate.toLocal();
                  final dd = localDt.day.toString().padLeft(2, '0');
                  final mm = localDt.month.toString().padLeft(2, '0');
                  final yy = (localDt.year % 100).toString().padLeft(2, '0');
                  final yyyy = localDt.year.toString();
                  final dateTokens =
                      '$dd/$mm/$yy $dd/$mm/$yyyy $dd-$mm-$yyyy ${AppFormat.dateShort(l.leadDate)} ${AppFormat.time(l.leadDate)}'
                          .toLowerCase();
                  final teamMembers = [
                    l.teamName,
                    l.teamLeaderName,
                    l.rmName,
                    l.receptionistName,
                    l.consultantName,
                    l.salesmanName,
                    employeeNames[l.teamLeaderId],
                    employeeNames[l.rmId],
                    employeeNames[l.receptionistId],
                    employeeNames[l.consultantId],
                    employeeNames[l.salesmanId],
                    employeeNames[l.helperId],
                    employeeNames[l.assemblerId],
                    employeeNames[l.billerId],
                    employeeNames[l.cashierId],
                  ].whereType<String>().join(' ').toLowerCase();
                  return l.leadNumber.toLowerCase().contains(q) ||
                      l.customerName.toLowerCase().contains(q) ||
                      l.customerPhone.toLowerCase().contains(q) ||
                      l.requirement.toLowerCase().contains(q) ||
                      l.status.toLowerCase().contains(q) ||
                      dateTokens.contains(q) ||
                      teamMembers.contains(q);
                }).toList();

                if (filtered.isEmpty) {
                  return AdminEmptyView(
                    icon: Icons.people_outline_rounded,
                    title: 'No leads found',
                    subtitle:
                        'Capture walk-in enquiries and assign RM, Receptionist, Consultant, Salesman, Helper, Assembler & Team.',
                    actionLabel: canAddLead ? 'Create Lead' : null,
                    onAction: canAddLead ? () => _openLeadForm(context) : null,
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async {
                    ref.invalidate(leadsListProvider);
                    ref.invalidate(billsListProvider);
                    ref.invalidate(employeesListProvider);
                  },
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 90),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, idx) {
                      final l = filtered[idx];
                      final reqs = l.requirement
                          .split(',')
                          .map((s) => s.trim())
                          .where((s) => s.isNotEmpty)
                          .toList();
                      final isLost = l.status.toLowerCase() == 'lost';
                      return Card(
                        color: isLost ? const Color(0xFFFFF8D6) : null,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => _openLeadForm(context, existing: l),
                          onLongPress:
                              canDeleteLead &&
                                  (billsByLead[l.id]?.isEmpty ?? true)
                              ? () => _confirmDeleteLead(context, l, true)
                              : null,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Row 1: Lead Number + Created Date/Time + Status + Chevron
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AdminColors.goldSoft,
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: AdminColors.gold.withValues(
                                            alpha: 0.55,
                                          ),
                                        ),
                                      ),
                                      child: Text(
                                        'no.${l.leadNumber}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: AdminColors.goldDark,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        AppFormat.time(l.leadDate),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: AdminColors.muted,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    AdminStatusBadge.lead(l.status),
                                    if (l.hasPendingLostRequest) ...[
                                      const SizedBox(width: 4),
                                      const AdminStatusBadge(
                                        label: 'Lost Pending',
                                        color: AdminColors.danger,
                                        bgColor: AdminColors.dangerSoft,
                                      ),
                                    ],
                                  ],
                                ),
                                if (l.customerName.trim().isNotEmpty ||
                                    l.customerPhone.trim().isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      if (l.customerName.trim().isNotEmpty)
                                        Flexible(
                                          child: Text(
                                            l.customerName,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 14,
                                              color: AdminColors.charcoal,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      if (l.customerName.trim().isNotEmpty &&
                                          l.customerPhone.trim().isNotEmpty)
                                        const SizedBox(width: 6),
                                      if (l.customerPhone.trim().isNotEmpty)
                                        Text(
                                          l.customerPhone,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w500,
                                            color: AdminColors.muted,
                                          ),
                                        ),
                                    ],
                                  ),
                                ],

                                // Row 2: Multiple Requirements chips
                                if (reqs.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: reqs.map((req) {
                                      return Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AdminColors.surfaceAlt,
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                          border: Border.all(
                                            color: AdminColors.border,
                                          ),
                                        ),
                                        child: Text(
                                          "Requirement: $req",
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: AdminColors.charcoal,
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ],

                                // Row 3: RM, Receptionist, Team -> Incharge, Consultant, Salesman
                                const SizedBox(height: 8),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AdminColors.background,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: AdminColors.border,
                                    ),
                                  ),
                                  child: Column(
                                    children: [
                                      Row(
                                        children: [
                                          _RoleInfoChip(
                                            label: 'RM',
                                            value: l.rmName ?? '-',
                                          ),
                                          _RoleInfoChip(
                                            label: 'Receptionist',
                                            value: l.receptionistName ?? '-',
                                          ),
                                          _RoleInfoChip(
                                            label: 'Team',
                                            value: l.teamName ?? '-',
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Row(
                                        children: [
                                          _RoleInfoChip(
                                            label: 'Incharge',
                                            value: l.teamLeaderName ?? '-',
                                          ),
                                          _RoleInfoChip(
                                            label: 'Consultant',
                                            value: l.consultantName ?? '-',
                                          ),
                                          _RoleInfoChip(
                                            label: 'Salesman',
                                            value: l.salesmanName ?? '-',
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),

                                for (final bill
                                    in billsByLead[l.id] ??
                                        const <Map<String, dynamic>>[])
                                  LeadBillIndexSummary(
                                    bill: bill,
                                    employeeNames: employeeNames,
                                  ),

                                // Footer: Date & Time
                                const SizedBox(height: 6),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    if (l.status == 'lost' ||
                                        l.hasPendingLostRequest) ...[
                                      TextButton.icon(
                                        onPressed: () =>
                                            Navigator.of(context).push(
                                              MaterialPageRoute(
                                                builder: (_) =>
                                                    LeadAuditScreen(lead: l),
                                              ),
                                            ),
                                        icon: const Icon(
                                          Icons.fact_check_outlined,
                                          size: 17,
                                        ),
                                        label: const Text('Audit'),
                                      ),
                                      const Spacer(),
                                    ],
                                    const Icon(
                                      Icons.schedule_rounded,
                                      size: 13,
                                      color: AdminColors.muted,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      '${AppFormat.dateShort(l.leadDate)}, ${AppFormat.time(l.leadDate)}',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: AdminColors.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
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
      MaterialPageRoute(builder: (_) => LeadEditorScreen(existing: existing)),
    );
  }

  Future<void> _confirmDeleteLead(
    BuildContext context,
    LeadModel lead,
    bool canDeleteLead,
  ) async {
    if (!canDeleteLead) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You do not have permission to delete leads.'),
        ),
      );
      return;
    }

    final label =
        '${lead.leadNumber}${lead.customerName.trim().isNotEmpty ? " (${lead.customerName})" : ""}';
    confirmDeleteWithSnackBar(
      context,
      label: label,
      onConfirm: () async {
        try {
          await ref.read(leadsRepositoryProvider).deleteLead(lead.id);
          ref.invalidate(leadsListProvider);
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('${lead.leadNumber} deleted')),
            );
          }
        } catch (e) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(SupabaseService.readableError(e))),
            );
          }
        }
      },
    );
  }
}

class _RoleInfoChip extends StatelessWidget {
  final String label;
  final String value;

  const _RoleInfoChip({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.only(right: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: AdminColors.muted,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 1),
            Text(
              value,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: AdminColors.charcoal,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
