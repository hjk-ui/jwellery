import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/app_sync_store.dart';
import '../../core/services/push_notification_service.dart';
import '../../core/services/supabase_service.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/admin_widgets.dart';
import '../../shared/admin_shell.dart';
import '../auth/auth_provider.dart';
import '../billing/billing_admin_screen.dart';
import '../roles/role_model.dart';
import '../roles/roles_screen.dart';
import '../teams/teams_screen.dart';
import '../users/employee_model.dart';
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

  bool get isUnassigned {
    bool empty(String? s) => s == null || s.trim().isEmpty;
    return empty(teamId) &&
        empty(teamLeaderId) &&
        empty(rmId) &&
        empty(receptionistId) &&
        empty(consultantId) &&
        empty(salesmanId) &&
        empty(helperId) &&
        empty(assemblerId) &&
        empty(billerId) &&
        empty(cashierId);
  }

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

/// Returns employee IDs whose assigned role (code, name, or role matrix) matches [roleKey].
Set<String> matchingEmployeeIdsForRole({
  required String roleKey,
  required List<EmployeeModel> employees,
  required List<RoleModel> roles,
}) {
  final key = roleKey.trim().toLowerCase();
  if (key.isEmpty || key == 'team') return const {};
  final aliases = <String>{
    key,
    if (key == 'incharge') ...['leader', 'team leader', 'team_leader'],
    if (key == 'rm') 'relationship',
    if (key == 'receptionist') 'reception',
  };
  final roleIds = <String>{};
  final roleNames = <String>{};
  final matrixKey = key == 'biller' ? 'billing' : key;
  for (final r in roles) {
    final rName = r.name.trim().toLowerCase();
    final rCode = r.code.trim().toLowerCase();
    var matches = aliases.any(
      (a) => rCode == a || rCode.contains(a) || rName.contains(a),
    );
    if (!matches && r.description.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(r.description);
        if (decoded is Map<String, dynamic>) {
          final matrix = decoded['matrix'];
          if (matrix is Map<String, dynamic>) {
            final row = matrix[matrixKey];
            if (row is Map<String, dynamic>) {
              matches = row.values.any((v) => v == true);
            }
          }
        }
      } catch (_) {}
    }
    if (matches) {
      roleIds.add(r.id);
      if (rName.isNotEmpty) roleNames.add(rName);
    }
  }
  final out = <String>{};
  for (final e in employees) {
    final ec = (e.roleCode ?? '').trim().toLowerCase();
    final en = (e.roleName ?? '').trim().toLowerCase();
    final matched =
        aliases.any((a) => ec == a || ec.contains(a) || en.contains(a)) ||
        (e.roleId != null && roleIds.contains(e.roleId)) ||
        (en.isNotEmpty && roleNames.contains(en));
    if (matched) out.add(e.id);
  }
  return out;
}

class LeadStaffMetaStore {
  LeadStaffMetaStore._();
  static const String _prefsKey = 'lead_staff_meta_v1';
  static final Map<String, Map<String, String>> _map = {};
  static bool _loaded = false;

  static Future<void> ensureLoaded({bool force = false}) async {
    if (_loaded && !force) return;
    _loaded = true;
    try {
      final raw = await AppSyncStore.getString(_prefsKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        _map.clear();
        for (final e in decoded.entries) {
          if (e.value is Map) {
            final m = e.value as Map;
            final entry = <String, String>{};
            final b = (m['biller_id'] as String? ?? '').trim();
            final ca = (m['cashier_id'] as String? ?? '').trim();
            if (b.isNotEmpty) entry['biller_id'] = b;
            if (ca.isNotEmpty) entry['cashier_id'] = ca;
            if (entry.isNotEmpty) _map[e.key] = entry;
          }
        }
      }
    } catch (_) {}
  }

  static ({String? billerId, String? cashierId})? get(String leadId) {
    if (leadId.isEmpty) return null;
    final m = _map[leadId];
    if (m == null) return null;
    final b = m['biller_id']?.trim();
    final ca = m['cashier_id']?.trim();
    return (
      billerId: (b != null && b.isNotEmpty) ? b : null,
      cashierId: (ca != null && ca.isNotEmpty) ? ca : null,
    );
  }

  static Future<void> saveForLead(
    String leadId, {
    String? billerId,
    String? cashierId,
  }) async {
    if (leadId.isEmpty) return;
    await ensureLoaded();
    final b = billerId?.trim() ?? '';
    final ca = cashierId?.trim() ?? '';
    if (b.isEmpty && ca.isEmpty) {
      _map.remove(leadId);
    } else {
      _map[leadId] = {
        if (b.isNotEmpty) 'biller_id': b,
        if (ca.isNotEmpty) 'cashier_id': ca,
      };
    }
    if (_map.length > 1000) {
      final keysToRemove = _map.keys.take(_map.length - 1000).toList();
      for (final k in keysToRemove) {
        _map.remove(k);
      }
    }
    try {
      await AppSyncStore.setString(_prefsKey, jsonEncode(_map));
    } catch (_) {}
  }

  static Future<void> remove(String leadId) async {
    if (leadId.isEmpty) return;
    await ensureLoaded();
    if (_map.remove(leadId) != null) {
      try {
        await AppSyncStore.setString(_prefsKey, jsonEncode(_map));
      } catch (_) {}
    }
  }
}

class LeadsRepository {
  const LeadsRepository();

  Future<List<LeadModel>> fetchAll() async {
    await LeadStaffMetaStore.ensureLoaded(force: true);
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
      final leadId = (map['id'] as String? ?? '').trim();
      final assignList = map['lead_assignments'];
      final rawAssign = assignList is List && assignList.isNotEmpty
          ? assignList.first as Map<String, dynamic>
          : (assignList is Map<String, dynamic> ? assignList : null);
      final meta = LeadStaffMetaStore.get(leadId);
      final assign = (rawAssign != null || meta != null)
          ? <String, dynamic>{...?rawAssign}
          : null;
      if (assign != null && meta != null) {
        if ((assign['biller_id'] as String? ?? '').trim().isEmpty &&
            meta.billerId != null) {
          assign['biller_id'] = meta.billerId;
        }
        if ((assign['cashier_id'] as String? ?? '').trim().isEmpty &&
            meta.cashierId != null) {
          assign['cashier_id'] = meta.cashierId;
        }
        map['lead_assignments'] = assign;
      }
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

    String? cleanUuid(String? v) {
      final t = v?.trim() ?? '';
      return t.isEmpty ? null : t;
    }

    await c.from('lead_assignments').upsert({
      'lead_id': leadId,
      'rm_id': cleanUuid(rmId),
      'receptionist_id': cleanUuid(receptionistId),
      'consultant_id': cleanUuid(consultantId),
      'salesman_id': cleanUuid(salesmanId),
      'helper_id': cleanUuid(helperId),
      'assembler_id': cleanUuid(assemblerId),
    }, onConflict: 'lead_id');

    await LeadStaffMetaStore.saveForLead(
      leadId,
      billerId: cleanUuid(billerId),
      cashierId: cleanUuid(cashierId),
    );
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
    await LeadStaffMetaStore.remove(id);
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
  static const String _teamOrderPrefsKey = 'teams_order_v1';
  final _searchCtrl = TextEditingController();
  final ScrollController _teamStripScrollCtrl = ScrollController();
  final GlobalKey _teamStripKey = GlobalKey();
  late String? _statusFilter;
  String? _selectedTeamId;
  List<String> _teamOrder = const [];
  String? _dragHoverTeamId;
  Timer? _teamAutoScrollTimer;
  double _teamAutoScrollSpeed = 0;

  @override
  void initState() {
    super.initState();
    _statusFilter = widget.initialStatusFilter;
    _loadTeamOrder();
  }

  @override
  void dispose() {
    _stopTeamAutoScroll();
    _teamStripScrollCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadTeamOrder() async {
    try {
      final saved = await AppSyncStore.getStringList(_teamOrderPrefsKey);
      if (saved != null && mounted) {
        setState(() => _teamOrder = saved);
      }
    } catch (_) {}
  }

  List<TeamModel> _sortTeams(List<TeamModel> teams) {
    if (_teamOrder.isEmpty) return teams;
    final rank = <String, int>{
      for (var i = 0; i < _teamOrder.length; i++) _teamOrder[i]: i,
    };
    final copy = List<TeamModel>.from(teams);
    copy.sort((a, b) {
      final ra = rank[a.id] ?? 9999;
      final rb = rank[b.id] ?? 9999;
      if (ra != rb) return ra.compareTo(rb);
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return copy;
  }

  Future<void> _reorderTeam(
    List<TeamModel> currentList,
    String draggedId,
    String targetId,
  ) async {
    if (draggedId == targetId) return;
    final ids = currentList.map((t) => t.id).toList();
    final oldIdx = ids.indexOf(draggedId);
    final newIdx = ids.indexOf(targetId);
    if (oldIdx < 0 || newIdx < 0) return;
    ids.removeAt(oldIdx);
    ids.insert(newIdx, draggedId);
    _stopTeamAutoScroll();
    setState(() {
      _teamOrder = ids;
      _dragHoverTeamId = null;
    });
    try {
      await AppSyncStore.setStringList(_teamOrderPrefsKey, ids);
    } catch (_) {}
  }

  void _handleTeamDragUpdate(DragUpdateDetails details) {
    final ctx = _teamStripKey.currentContext;
    if (ctx == null || !_teamStripScrollCtrl.hasClients) {
      _stopTeamAutoScroll();
      return;
    }
    final box = ctx.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) {
      _stopTeamAutoScroll();
      return;
    }
    final localX = box.globalToLocal(details.globalPosition).dx;
    final width = box.size.width;
    const edgeZone = 60.0;
    const maxSpeed = 12.0;

    double speed = 0;
    if (localX < edgeZone) {
      final factor = ((edgeZone - localX) / edgeZone).clamp(0.15, 1.0);
      speed = -maxSpeed * factor;
    } else if (localX > width - edgeZone) {
      final factor = ((localX - (width - edgeZone)) / edgeZone).clamp(0.15, 1.0);
      speed = maxSpeed * factor;
    }

    if (speed == 0) {
      _stopTeamAutoScroll();
      return;
    }
    _teamAutoScrollSpeed = speed;
    _teamAutoScrollTimer ??= Timer.periodic(
      const Duration(milliseconds: 16),
      (_) {
        if (!mounted ||
            !_teamStripScrollCtrl.hasClients ||
            _teamAutoScrollSpeed == 0) {
          _stopTeamAutoScroll();
          return;
        }
        final pos = _teamStripScrollCtrl.position;
        final next = (pos.pixels + _teamAutoScrollSpeed).clamp(
          pos.minScrollExtent,
          pos.maxScrollExtent,
        );
        if (next != pos.pixels) {
          _teamStripScrollCtrl.jumpTo(next);
        }
      },
    );
  }

  void _stopTeamAutoScroll() {
    _teamAutoScrollSpeed = 0;
    _teamAutoScrollTimer?.cancel();
    _teamAutoScrollTimer = null;
  }

  bool _matchesStatus(LeadModel l) {
    if (_statusFilter == null) return true;
    if (_statusFilter == 'on_hold') {
      return l.status == 'on_hold' || l.status == 'hold';
    }
    if (_statusFilter == 'unassigned') {
      return l.isUnassigned;
    }
    return l.status == _statusFilter;
  }

  @override
  Widget build(BuildContext context) {
    final leadsAsync = ref.watch(leadsListProvider);
    final teams = _sortTeams(
      ref.watch(teamsListProvider).value ?? const <TeamModel>[],
    );
    final bills = ref.watch(billsListProvider).value ?? const [];
    final billsByLead = <String, List<Map<String, dynamic>>>{};
    for (final bill in bills) {
      final leadId = bill['lead_id'] as String?;
      if (leadId != null) {
        billsByLead.putIfAbsent(leadId, () => []).add(bill);
      }
    }
    final employees = ref.watch(employeesListProvider).value ?? const [];
    final roles = ref.watch(rolesListProvider).value ?? const <RoleModel>[];
    final employeeNames = {
      for (final employee in employees) employee.id: employee.fullName,
    };
    final admin = ref.watch(adminAuthProvider).admin;
    final canAddLead = admin == null || admin.permissions.canAdd('leads');
    final canEditLead =
        admin == null || admin.isAdmin || admin.permissions.canEdit('leads');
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
                      final dateScoped = (leadsAsync.value ?? const <LeadModel>[])
                          .where((l) {
                            if (!widget.onlyToday) return true;
                            final d = l.leadDate.toLocal();
                            return d.year == now.year &&
                                d.month == now.month &&
                                d.day == now.day;
                          })
                          .toList();
                      final scoped = _selectedTeamId == null
                          ? dateScoped
                          : dateScoped
                                .where((l) => l.teamId == _selectedTeamId)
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
                      final unassignedCount = scoped
                          .where((l) => l.isUnassigned)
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
                          const SizedBox(width: 4),
                          compactChip(
                            'Won ($wonCount)',
                            _statusFilter == 'won',
                            () => setState(() => _statusFilter = 'won'),
                          ),
                          const SizedBox(width: 4),
                          compactChip(
                            'Lost ($lostCount)',
                            _statusFilter == 'lost',
                            () => setState(() => _statusFilter = 'lost'),
                          ),
                          const SizedBox(width: 4),
                          compactChip(
                            'Open ($openCount)',
                            _statusFilter == 'open',
                            () => setState(() => _statusFilter = 'open'),
                          ),
                          const SizedBox(width: 4),
                          compactChip(
                            'Unassigned ($unassignedCount)',
                            _statusFilter == 'unassigned',
                            () => setState(() => _statusFilter = 'unassigned'),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                if (teams.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    key: _teamStripKey,
                    height: 32,
                    child: Builder(
                      builder: (_) {
                        final now = DateTime.now().toLocal();
                        final statusScoped =
                            (leadsAsync.value ?? const <LeadModel>[])
                                .where((l) {
                                  if (widget.onlyToday) {
                                    final d = l.leadDate.toLocal();
                                    if (d.year != now.year ||
                                        d.month != now.month ||
                                        d.day != now.day) {
                                      return false;
                                    }
                                  }
                                  return _matchesStatus(l);
                                })
                                .toList();
                        final countByTeam = <String, int>{};
                        for (final l in statusScoped) {
                          final tid = l.teamId;
                          if (tid != null && tid.isNotEmpty) {
                            countByTeam[tid] = (countByTeam[tid] ?? 0) + 1;
                          }
                        }

                        Widget buildTeamChip({
                          required String label,
                          required bool selected,
                          bool isDropTarget = false,
                        }) {
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: selected
                                  ? AdminColors.charcoal
                                  : AdminColors.surface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isDropTarget
                                    ? AdminColors.goldDark
                                    : (selected
                                          ? AdminColors.charcoal
                                          : AdminColors.border),
                                width: isDropTarget ? 2.2 : 1,
                              ),
                            ),
                            child: Text(
                              label,
                              maxLines: 1,
                              softWrap: false,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: selected
                                    ? Colors.white
                                    : AdminColors.charcoal,
                              ),
                            ),
                          );
                        }

                        return SingleChildScrollView(
                          controller: _teamStripScrollCtrl,
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              InkWell(
                                borderRadius: BorderRadius.circular(16),
                                onTap: () =>
                                    setState(() => _selectedTeamId = null),
                                child: buildTeamChip(
                                  label: 'All Teams (${statusScoped.length})',
                                  selected: _selectedTeamId == null,
                                ),
                              ),
                              for (final team in teams)
                                Padding(
                                  padding: const EdgeInsets.only(left: 6),
                                  child: DragTarget<String>(
                                    onWillAcceptWithDetails: (details) =>
                                        details.data != team.id,
                                    onMove: (_) {
                                      if (_dragHoverTeamId != team.id) {
                                        setState(
                                          () => _dragHoverTeamId = team.id,
                                        );
                                      }
                                    },
                                    onLeave: (_) {
                                      if (_dragHoverTeamId == team.id) {
                                        setState(() => _dragHoverTeamId = null);
                                      }
                                    },
                                    onAcceptWithDetails: (details) {
                                      _reorderTeam(
                                        teams,
                                        details.data,
                                        team.id,
                                      );
                                    },
                                    builder: (_, _, _) {
                                      final chip = buildTeamChip(
                                        label:
                                            '${team.name} (${countByTeam[team.id] ?? 0})',
                                        selected: _selectedTeamId == team.id,
                                        isDropTarget:
                                            _dragHoverTeamId == team.id,
                                      );
                                      return LongPressDraggable<String>(
                                        data: team.id,
                                        feedback: Material(
                                          color: Colors.transparent,
                                          child: SizedBox(
                                            height: 32,
                                            child: Opacity(
                                              opacity: 0.9,
                                              child: chip,
                                            ),
                                          ),
                                        ),
                                        childWhenDragging: Opacity(
                                          opacity: 0.35,
                                          child: chip,
                                        ),
                                        onDragUpdate: _handleTeamDragUpdate,
                                        onDragCompleted: _stopTeamAutoScroll,
                                        onDraggableCanceled: (_, _) =>
                                            _stopTeamAutoScroll(),
                                        onDragEnd: (_) {
                                          _stopTeamAutoScroll();
                                          if (_dragHoverTeamId != null) {
                                            setState(
                                              () => _dragHoverTeamId = null,
                                            );
                                          }
                                        },
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                          onTap: () => setState(
                                            () => _selectedTeamId =
                                                _selectedTeamId == team.id
                                                ? null
                                                : team.id,
                                          ),
                                          child: chip,
                                        ),
                                      );
                                    },
                                  ),
                                ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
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
                  if (!_matchesStatus(l)) return false;
                  if (_selectedTeamId != null && l.teamId != _selectedTeamId) {
                    return false;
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
                                            onTap: () => _pickRoleForLead(
                                              lead: l,
                                              roleKey: 'rm',
                                              label: 'RM',
                                              currentId: l.rmId,
                                              employees: employees,
                                              roles: roles,
                                              teams: teams,
                                              canEditLead: canEditLead,
                                            ),
                                          ),
                                          _RoleInfoChip(
                                            label: 'Receptionist',
                                            value: l.receptionistName ?? '-',
                                            onTap: () => _pickRoleForLead(
                                              lead: l,
                                              roleKey: 'receptionist',
                                              label: 'Receptionist',
                                              currentId: l.receptionistId,
                                              employees: employees,
                                              roles: roles,
                                              teams: teams,
                                              canEditLead: canEditLead,
                                            ),
                                          ),
                                          _RoleInfoChip(
                                            label: 'Team',
                                            value: l.teamName ?? '-',
                                            onTap: () => _pickRoleForLead(
                                              lead: l,
                                              roleKey: 'team',
                                              label: 'Team',
                                              currentId: l.teamId,
                                              employees: employees,
                                              roles: roles,
                                              teams: teams,
                                              canEditLead: canEditLead,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Row(
                                        children: [
                                          _RoleInfoChip(
                                            label: 'Incharge',
                                            value: l.teamLeaderName ?? '-',
                                            onTap: () => _pickRoleForLead(
                                              lead: l,
                                              roleKey: 'incharge',
                                              label: 'Incharge',
                                              currentId: l.teamLeaderId,
                                              employees: employees,
                                              roles: roles,
                                              teams: teams,
                                              canEditLead: canEditLead,
                                            ),
                                          ),
                                          _RoleInfoChip(
                                            label: 'Consultant',
                                            value: l.consultantName ?? '-',
                                            onTap: () => _pickRoleForLead(
                                              lead: l,
                                              roleKey: 'consultant',
                                              label: 'Consultant',
                                              currentId: l.consultantId,
                                              employees: employees,
                                              roles: roles,
                                              teams: teams,
                                              canEditLead: canEditLead,
                                            ),
                                          ),
                                          _RoleInfoChip(
                                            label: 'Salesman',
                                            value: l.salesmanName ?? '-',
                                            onTap: () => _pickRoleForLead(
                                              lead: l,
                                              roleKey: 'salesman',
                                              label: 'Salesman',
                                              currentId: l.salesmanId,
                                              employees: employees,
                                              roles: roles,
                                              teams: teams,
                                              canEditLead: canEditLead,
                                            ),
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

  Future<void> _pickRoleForLead({
    required LeadModel lead,
    required String roleKey,
    required String label,
    required String? currentId,
    required List<EmployeeModel> employees,
    required List<RoleModel> roles,
    required List<TeamModel> teams,
    required bool canEditLead,
  }) async {
    if (!canEditLead) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('View only: you do not have Leads Edit permission.'),
        ),
      );
      return;
    }
    final isTeam = roleKey == 'team';
    final matchedIds = isTeam
        ? const <String>{}
        : matchingEmployeeIdsForRole(
            roleKey: roleKey,
            employees: employees,
            roles: roles,
          );
    final roleTeamMemberIds = <String>{};
    if (!isTeam) {
      for (final t in teams) {
        final tn = t.name.trim().toLowerCase();
        final matchesRoleTeam = switch (roleKey) {
          'rm' =>
            tn == 'rm' ||
                tn.startsWith('rm ') ||
                tn.endsWith(' rm') ||
                tn.contains(' rm ') ||
                tn.contains('relationship'),
          'receptionist' => tn.contains('reception'),
          'incharge' => tn.contains('incharge') || tn.contains('leader'),
          _ => tn.contains(roleKey),
        };
        if (matchesRoleTeam) {
          for (final m in t.members) {
            roleTeamMemberIds.add(m.id);
          }
          if (t.leaderId != null && t.leaderId!.isNotEmpty) {
            roleTeamMemberIds.add(t.leaderId!);
          }
        }
      }
    }
    final selected = await showModalBottomSheet<({String? id})>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AdminColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetCtx) {
        final searchCtrl = TextEditingController();
        return StatefulBuilder(
          builder: (ctx, setSheet) {
            final q = searchCtrl.text.trim().toLowerCase();
            final options = isTeam
                ? teams
                      .where(
                        (t) => q.isEmpty || t.name.toLowerCase().contains(q),
                      )
                      .map((t) => (id: t.id, name: t.name, isRole: false))
                      .toList()
                : employees
                      .where(
                        (e) =>
                            q.isEmpty ||
                            e.fullName.toLowerCase().contains(q) ||
                            (e.roleName ?? '').toLowerCase().contains(q),
                      )
                      .map(
                        (e) => (
                          id: e.id,
                          name: e.fullName,
                          isRole:
                              matchedIds.contains(e.id) ||
                              roleTeamMemberIds.contains(e.id),
                        ),
                      )
                      .toList();
            final roleUsers = isTeam
                ? const <({String id, String name, bool isRole})>[]
                : options.where((o) => o.isRole).toList();
            roleUsers.sort((a, b) {
              final at = roleTeamMemberIds.contains(a.id) ? 0 : 1;
              final bt = roleTeamMemberIds.contains(b.id) ? 0 : 1;
              if (at != bt) return at.compareTo(bt);
              return a.name.toLowerCase().compareTo(b.name.toLowerCase());
            });
            final others = isTeam
                ? options
                : options.where((o) => !o.isRole).toList();

            Widget chip({
              required String? id,
              required String name,
              bool isNone = false,
            }) {
              final sel = isNone
                  ? (currentId == null || currentId.isEmpty)
                  : currentId == id;
              return InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => Navigator.of(sheetCtx).pop((id: id)),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: sel
                        ? AdminColors.goldSoft
                        : (isNone
                              ? AdminColors.surfaceAlt
                              : AdminColors.surface),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: sel ? AdminColors.goldDark : AdminColors.border,
                      width: sel ? 1.4 : 1,
                    ),
                  ),
                  child: Text(
                    name,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: sel ? FontWeight.w800 : FontWeight.w600,
                      color: sel
                          ? AdminColors.goldDark
                          : (isNone ? AdminColors.muted : AdminColors.charcoal),
                    ),
                  ),
                ),
              );
            }

            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  14,
                  12,
                  14,
                  MediaQuery.viewInsetsOf(ctx).bottom + 14,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(ctx).height * 0.65,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Select $label • ${lead.leadNumber}',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: AdminColors.charcoal,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () => Navigator.of(sheetCtx).pop(),
                          ),
                        ],
                      ),
                      TextField(
                        controller: searchCtrl,
                        onChanged: (_) => setSheet(() {}),
                        decoration: InputDecoration(
                          hintText: 'Search $label...',
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            size: 18,
                          ),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Flexible(
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  chip(id: null, name: 'None', isNone: true),
                                ],
                              ),
                              if (roleUsers.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Text(
                                  '${label.toUpperCase()} USERS',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.5,
                                    color: AdminColors.goldDark,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: roleUsers
                                      .map((o) => chip(id: o.id, name: o.name))
                                      .toList(),
                                ),
                              ],
                              if (others.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Text(
                                  isTeam
                                      ? 'TEAMS'
                                      : (roleUsers.isNotEmpty
                                            ? 'OTHER STAFF'
                                            : 'ALL STAFF'),
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.5,
                                    color: AdminColors.muted,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: others
                                      .map((o) => chip(id: o.id, name: o.name))
                                      .toList(),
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
            );
          },
        );
      },
    );
    if (selected == null || !mounted) return;
    final newId = selected.id;
    try {
      final c = SupabaseService.client;
      String? clean(String? v) {
        final t = v?.trim() ?? '';
        return t.isEmpty ? null : t;
      }

      if (roleKey == 'team') {
        final pickedTeam = teams.where((t) => t.id == newId).firstOrNull;
        await c
            .from('leads')
            .update({
              'team_id': clean(newId),
              'team_leader_id': clean(pickedTeam?.leaderId),
            })
            .eq('id', lead.id);
      } else if (roleKey == 'incharge') {
        await c
            .from('leads')
            .update({'team_leader_id': clean(newId)})
            .eq('id', lead.id);
      } else {
        await c.from('lead_assignments').upsert({
          'lead_id': lead.id,
          'rm_id': clean(roleKey == 'rm' ? newId : lead.rmId),
          'receptionist_id': clean(
            roleKey == 'receptionist' ? newId : lead.receptionistId,
          ),
          'consultant_id': clean(
            roleKey == 'consultant' ? newId : lead.consultantId,
          ),
          'salesman_id': clean(roleKey == 'salesman' ? newId : lead.salesmanId),
          'helper_id': clean(roleKey == 'helper' ? newId : lead.helperId),
          'assembler_id': clean(
            roleKey == 'assembler' ? newId : lead.assemblerId,
          ),
        }, onConflict: 'lead_id');
      }
      ref.invalidate(leadsListProvider);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(SupabaseService.readableError(e))),
        );
      }
    }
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
  final VoidCallback? onTap;

  const _RoleInfoChip({
    required this.label,
    required this.value,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.only(right: 6, top: 2, bottom: 2),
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
          Row(
            children: [
              Expanded(
                child: Text(
                  value,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AdminColors.charcoal,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (onTap != null)
                const Icon(
                  Icons.arrow_drop_down_rounded,
                  size: 14,
                  color: AdminColors.muted,
                ),
            ],
          ),
        ],
      ),
    );
    return Expanded(
      child: onTap == null
          ? content
          : InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: onTap,
              child: content,
            ),
    );
  }
}
