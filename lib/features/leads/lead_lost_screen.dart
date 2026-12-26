import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/admin_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/admin_widgets.dart';
import '../../shared/admin_shell.dart';
import '../auth/auth_provider.dart';
import '../billing/billing_admin_screen.dart';
import '../users/employees_repository.dart';
import 'leads_screen.dart';

class _RoleFeedbackEntry {
  final bool hasVideo;
  final bool hasPhotos;
  final bool hasVoice;
  final String aiSummary;

  const _RoleFeedbackEntry({
    this.hasVideo = false,
    this.hasPhotos = false,
    this.hasVoice = false,
    this.aiSummary = '',
  });

  bool get isSubmitted =>
      hasVideo || hasPhotos || hasVoice || aiSummary.trim().isNotEmpty;

  Map<String, dynamic> toJson() => {
    'video': hasVideo,
    'photos': hasPhotos,
    'voice': hasVoice,
    'ai_summary': aiSummary,
  };

  factory _RoleFeedbackEntry.fromJson(Map<String, dynamic> j) =>
      _RoleFeedbackEntry(
        hasVideo: j['video'] as bool? ?? false,
        hasPhotos: j['photos'] as bool? ?? false,
        hasVoice: j['voice'] as bool? ?? false,
        aiSummary: (j['ai_summary'] as String? ?? '').trim(),
      );
}

class LeadLostScreen extends ConsumerStatefulWidget {
  final LeadModel lead;
  const LeadLostScreen({super.key, required this.lead});

  @override
  ConsumerState<LeadLostScreen> createState() => _LeadLostScreenState();
}

class _LeadLostScreenState extends ConsumerState<LeadLostScreen> {
  static const Color _yellowFill = Color(0xFFFFFF00);
  static const Color _blueTint = Color(0xFFDCE6F7);
  static const Color _greyHeader = Color(0xFFD9D9D9);

  late LeadModel _lead;
  bool _busy = false;
  bool _showAuditPanel = false;
  final Map<String, _RoleFeedbackEntry> _feedbackByRole = {};
  final ScrollController _scrollCtrl = ScrollController();

  String get _prefsKey => 'lead_lost_feedback_${_lead.id}';

  @override
  void initState() {
    super.initState();
    _lead = widget.lead;
    _loadFeedback();
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadFeedback() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        for (final e in decoded.entries) {
          _feedbackByRole[e.key] = _RoleFeedbackEntry.fromJson(
            Map<String, dynamic>.from(e.value as Map),
          );
        }
      });
    } catch (_) {}
  }

  Future<void> _saveFeedback() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final map = {
        for (final e in _feedbackByRole.entries) e.key: e.value.toJson(),
      };
      await prefs.setString(_prefsKey, jsonEncode(map));
    } catch (_) {}
  }

  Future<void> _editRoleSummary(String roleKey, String roleLabel, String empName) async {
    final existing = _feedbackByRole[roleKey] ?? const _RoleFeedbackEntry();
    final ctrl = TextEditingController(text: existing.aiSummary);
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('$roleLabel — $empName'),
        content: TextField(
          controller: ctrl,
          minLines: 2,
          maxLines: 4,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'AI Summary / Feedback',
            hintText: 'Enter reason or summary...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    ).whenComplete(ctrl.dispose);

    if (res == null || !mounted) return;
    setState(() {
      _feedbackByRole[roleKey] = _RoleFeedbackEntry(
        hasVideo: existing.hasVideo,
        hasPhotos: existing.hasPhotos,
        hasVoice: existing.hasVoice,
        aiSummary: res,
      );
    });
    await _saveFeedback();
  }

  Future<void> _toggleRoleMedia(String roleKey, String kind) async {
    final cur = _feedbackByRole[roleKey] ?? const _RoleFeedbackEntry();
    setState(() {
      _feedbackByRole[roleKey] = _RoleFeedbackEntry(
        hasVideo: kind == 'video' ? !cur.hasVideo : cur.hasVideo,
        hasPhotos: kind == 'photos' ? !cur.hasPhotos : cur.hasPhotos,
        hasVoice: kind == 'voice' ? !cur.hasVoice : cur.hasVoice,
        aiSummary: cur.aiSummary,
      );
    });
    await _saveFeedback();
  }

  Future<void> _onMarkLost() async {
    final reasonCtrl = TextEditingController(
      text: _lead.pendingLostReason ?? '',
    );
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mark Lead Lost'),
        content: TextField(
          controller: reasonCtrl,
          minLines: 2,
          maxLines: 4,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Why was this lead lost? *',
            hintText: 'Enter reason...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AdminColors.danger),
            onPressed: () {
              final txt = reasonCtrl.text.trim();
              if (txt.isEmpty) return;
              Navigator.of(ctx).pop(txt);
            },
            child: const Text('Submit'),
          ),
        ],
      ),
    ).whenComplete(reasonCtrl.dispose);

    if (reason == null || reason.isEmpty || !mounted) return;
    setState(() => _busy = true);
    try {
      final admin = ref.read(adminAuthProvider).admin;
      final requestedBy = (admin?.fullName ?? 'Staff').trim();
      final assignedIds = <String>[
        ?_lead.teamLeaderId,
        ?_lead.rmId,
        ?_lead.receptionistId,
        ?_lead.consultantId,
        ?_lead.salesmanId,
        ?_lead.helperId,
        ?_lead.assemblerId,
        ?_lead.cashierId,
      ];
      await ref
          .read(leadsRepositoryProvider)
          .requestLostApproval(
            lead: _lead,
            reason: reason,
            requestedBy: requestedBy,
            assignedEmployeeIds: assignedIds,
          );
      ref.invalidate(leadsListProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Lost reason sent to assigned workers & Admin for approval.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _onDeleteLead() async {
    confirmDeleteWithSnackBar(
      context,
      label: _lead.leadNumber,
      onConfirm: () async {
        setState(() => _busy = true);
        try {
          await ref.read(leadsRepositoryProvider).deleteLead(_lead.id);
          ref.invalidate(leadsListProvider);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('${_lead.leadNumber} deleted')),
            );
            Navigator.of(context).pop(true);
          }
        } catch (e) {
          if (mounted) {
            setState(() => _busy = false);
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text('Delete failed: $e')));
          }
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bills = ref.watch(billsListProvider).value ?? [];
    final employees = ref.watch(employeesListProvider).value ?? [];
    final empById = {for (final e in employees) e.id: e.fullName};
    final leadBills = bills
        .where((b) => (b['lead_id'] as String? ?? '') == _lead.id)
        .toList();

    final firstBill = leadBills.isNotEmpty ? leadBills.first : null;
    final billerFromBill = firstBill == null
        ? ''
        : ((firstBill['biller_name'] as String?)?.trim().isNotEmpty == true
              ? (firstBill['biller_name'] as String).trim()
              : (empById[firstBill['biller_id'] as String? ?? ''] ?? ''));

    final roleRows = <({String key, String label, String name})>[
      (key: 'rm', label: 'rm', name: _lead.rmName ?? ''),
      (
        key: 'receptions',
        label: 'receptions',
        name: _lead.receptionistName ?? '',
      ),
      (key: 'team', label: 'team', name: _lead.teamName ?? ''),
      (key: 'incharge', label: 'incharge', name: _lead.teamLeaderName ?? ''),
      (key: 'consultant', label: 'consultant', name: _lead.consultantName ?? ''),
      (key: 'saleman', label: 'saleman', name: _lead.salesmanName ?? ''),
      (key: 'helper', label: 'helper', name: empById[_lead.helperId ?? ''] ?? ''),
      (key: 'asembler', label: 'asembler', name: empById[_lead.assemblerId ?? ''] ?? ''),
      (key: 'billar', label: 'billar', name: billerFromBill),
      (key: 'cashier', label: 'cashier', name: empById[_lead.cashierId ?? ''] ?? ''),
    ];

    final assignedCount = roleRows
        .where((r) => r.key != 'team' && r.name.trim().isNotEmpty)
        .length;
    final submittedCount = roleRows
        .where(
          (r) =>
              r.key != 'team' &&
              r.name.trim().isNotEmpty &&
              (_feedbackByRole[r.key]?.isSubmitted ?? false),
        )
        .length;
    final pendingFeedbackCount = (assignedCount - submittedCount).clamp(0, 99);

    final statusLabel = _lead.status == 'lost'
        ? 'Lost'
        : (_lead.hasPendingLostRequest ? 'Lost Pending' : _lead.status);

    final overallSummary = [
      if ((_lead.pendingLostReason ?? '').isNotEmpty)
        _lead.pendingLostReason!,
      ..._feedbackByRole.entries
          .where((e) => e.value.aiSummary.isNotEmpty)
          .map((e) => '${e.key}: ${e.value.aiSummary}'),
    ].join('\n');

    final leftPanel = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'lead no ${_lead.leadNumber}, ${AppFormat.date(_lead.leadDate)} time ${AppFormat.time(_lead.leadDate)}',
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: AdminColors.charcoal,
          ),
        ),
        const Divider(height: 10, thickness: 1.5, color: AdminColors.charcoal),
        _kvRow('STATUS', statusLabel, boldValue: true),
        const SizedBox(height: 8),
        _kvRow(
          'requirement',
          _lead.requirement.trim().isEmpty ? '-' : _lead.requirement.trim(),
        ),
        const SizedBox(height: 8),
        for (final r in roleRows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                SizedBox(
                  width: 92,
                  child: Text(
                    r.label,
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AdminColors.charcoal,
                    ),
                  ),
                ),
                const Text(
                  '  =  ',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                Expanded(
                  child: Text(
                    r.name.trim().isEmpty ? '-' : r.name.trim(),
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AdminColors.charcoal,
                    ),
                  ),
                ),
                SizedBox(
                  width: 28,
                  child: Text(
                    r.key == 'team'
                        ? '-'
                        : (r.name.trim().isEmpty
                              ? '-'
                              : ((_feedbackByRole[r.key]?.isSubmitted ?? false)
                                    ? 'ok'
                                    : 'ok')),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AdminColors.charcoal,
                    ),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 10),
        _kvRow(
          'name',
          _lead.customerName.trim().isEmpty ? '-' : _lead.customerName.trim(),
        ),
        const SizedBox(height: 4),
        _kvRow(
          'mobile no',
          _lead.customerPhone.trim().isEmpty ? '-' : _lead.customerPhone.trim(),
        ),
        const SizedBox(height: 10),
        if (leadBills.isEmpty)
          Container(
            padding: const EdgeInsets.all(10),
            color: _yellowFill,
            child: const Text(
              'date       bill    amt       billar\nNo bills added yet',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AdminColors.charcoal,
              ),
            ),
          )
        else
          for (final b in leadBills)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => BillingAdminScreen(
                        initialLead: _lead,
                        existingBill: b,
                      ),
                    ),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  color: _yellowFill,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: Text(
                              'date',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text(
                              'bill',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text(
                              'amt',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 3,
                            child: Text(
                              'billar',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: Text(
                              AppFormat.date(
                                DateTime.tryParse(
                                      b['created_at'] as String? ?? '',
                                    ) ??
                                    _lead.leadDate,
                              ),
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text(
                              (b['bill_number'] as String? ?? '1'),
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text(
                              '${((b['final_amount'] as num?)?.toDouble() ?? 0).round()}',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                          Expanded(
                            flex: 3,
                            child: Text(
                              (b['biller_name'] as String?)?.trim() ??
                                  empById[b['biller_id'] as String? ?? ''] ??
                                  '-',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
        const SizedBox(height: 6),
        Text(
          'feedback of $pendingFeedbackCount user pending',
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: AdminColors.charcoal,
          ),
        ),
        const Divider(height: 10, thickness: 1.5, color: AdminColors.charcoal),
        Row(
          children: [
            _actionCell('quit', () => Navigator.of(context).pop()),
            _actionCell('mark lost', _busy ? null : _onMarkLost),
            _actionCell('save lead', () => Navigator.of(context).pop()),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            _actionCell(
              'delete lead',
              _busy ? null : _onDeleteLead,
              color: AdminColors.danger,
            ),
            _actionCell('audit', () {
              setState(() => _showAuditPanel = !_showAuditPanel);
            }, color: AdminColors.goldDark),
            _actionCell('add bill', () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => BillingAdminScreen(initialLead: _lead),
                ),
              );
            }),
          ],
        ),
      ],
    );

    final auditPanel = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          color: _blueTint,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'ai summary overall',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: AdminColors.charcoal,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                overallSummary.isEmpty
                    ? 'No AI summary recorded yet.'
                    : overallSummary,
                style: const TextStyle(
                  fontSize: 12,
                  color: AdminColors.charcoal,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        for (final r in roleRows.where((x) => x.key != 'team')) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              border: Border.all(color: AdminColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  color: _greyHeader,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        r.label,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: AdminColors.charcoal,
                        ),
                      ),
                      Text(
                        r.name.trim().isEmpty ? '-' : r.name.trim(),
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AdminColors.charcoal,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  color: _yellowFill,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Builder(
                        builder: (_) {
                          final fb =
                              _feedbackByRole[r.key] ??
                              const _RoleFeedbackEntry();
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  _mediaChip(
                                    'video',
                                    fb.hasVideo,
                                    () => _toggleRoleMedia(r.key, 'video'),
                                  ),
                                  _mediaChip(
                                    'photos',
                                    fb.hasPhotos,
                                    () => _toggleRoleMedia(r.key, 'photos'),
                                  ),
                                  _mediaChip(
                                    'voice',
                                    fb.hasVoice,
                                    () => _toggleRoleMedia(r.key, 'voice'),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              InkWell(
                                onTap: () => _editRoleSummary(
                                  r.key,
                                  r.label,
                                  r.name.trim().isEmpty ? '-' : r.name.trim(),
                                ),
                                child: Text(
                                  fb.aiSummary.isEmpty
                                      ? 'ai summary'
                                      : 'ai summary: ${fb.aiSummary}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AdminColors.charcoal,
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );

    return Scaffold(
      drawer: const AdminDrawer(),
      appBar: AppBar(
        leading: const AdminDrawerMenuButton(),
        title: Text('Lead Lost • ${_lead.leadNumber}'),
        actions: [const BackButton()],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 700;
          return SingleChildScrollView(
            controller: _scrollCtrl,
            padding: const EdgeInsets.all(14),
            child: isWide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 5, child: leftPanel),
                      const SizedBox(width: 24),
                      Expanded(flex: 5, child: auditPanel),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      leftPanel,
                      if (_showAuditPanel) ...[
                        const SizedBox(height: 18),
                        const Divider(thickness: 1.5),
                        const SizedBox(height: 10),
                        auditPanel,
                      ],
                    ],
                  ),
          );
        },
      ),
    );
  }

  Widget _kvRow(String label, String value, {bool boldValue = false}) {
    return Row(
      children: [
        SizedBox(
          width: 92,
          child: Text(
            label,
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AdminColors.charcoal,
            ),
          ),
        ),
        const Text(
          '  =  ',
          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: boldValue ? FontWeight.w800 : FontWeight.w600,
              color: AdminColors.charcoal,
            ),
          ),
        ),
      ],
    );
  }

  Widget _actionCell(String label, VoidCallback? onTap, {Color? color}) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: color ?? AdminColors.charcoal,
            ),
          ),
        ),
      ),
    );
  }

  Widget _mediaChip(String label, bool active, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: active ? AdminColors.charcoal : Colors.transparent,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: active ? AdminColors.charcoal : Colors.black26,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : AdminColors.charcoal,
          ),
        ),
      ),
    );
  }
}
