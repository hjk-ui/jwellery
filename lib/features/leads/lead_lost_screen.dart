import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/admin_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/admin_widgets.dart';
import '../../shared/admin_shell.dart';
import '../auth/auth_provider.dart';
import '../billing/billing_admin_screen.dart';
import '../users/employees_repository.dart';
import 'lead_audit_screen.dart';
import 'leads_screen.dart';

class LeadLostScreen extends ConsumerStatefulWidget {
  final LeadModel lead;
  const LeadLostScreen({super.key, required this.lead});

  @override
  ConsumerState<LeadLostScreen> createState() => _LeadLostScreenState();
}

class _LeadLostScreenState extends ConsumerState<LeadLostScreen> {
  static const Color _yellowFill = Color(0xFFFFFF00);

  late LeadModel _lead;
  bool _busy = false;
  bool _lostRequested = false;
  final ScrollController _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _lead = widget.lead;
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _onMarkLost() async {
    var reasonInput = _lead.pendingLostReason ?? '';
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mark Lead Lost'),
        content: TextField(
          onChanged: (value) => reasonInput = value,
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
              final txt = reasonInput.trim();
              if (txt.isEmpty) return;
              Navigator.of(ctx).pop(txt);
            },
            child: const Text('Submit'),
          ),
        ],
      ),
    );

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
        setState(() => _lostRequested = true);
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
    final billsState = ref.watch(billsListProvider);
    final bills = billsState.value ?? [];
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
      (
        key: 'consultant',
        label: 'consultant',
        name: _lead.consultantName ?? '',
      ),
      (key: 'saleman', label: 'saleman', name: _lead.salesmanName ?? ''),
      (
        key: 'helper',
        label: 'helper',
        name: empById[_lead.helperId ?? ''] ?? '',
      ),
      (
        key: 'asembler',
        label: 'asembler',
        name: empById[_lead.assemblerId ?? ''] ?? '',
      ),
      (key: 'billar', label: 'billar', name: billerFromBill),
      (
        key: 'cashier',
        label: 'cashier',
        name: empById[_lead.cashierId ?? ''] ?? '',
      ),
    ];

    final statusLabel = _lead.status == 'lost'
        ? 'Lost'
        : (_lead.hasPendingLostRequest || _lostRequested
              ? 'Lost Pending'
              : _lead.status);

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
                    r.name.trim().isEmpty ? '-' : '—',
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
          _lead.status == 'lost' ||
                  _lead.hasPendingLostRequest ||
                  _lostRequested
              ? 'Open Audit to review staff videos and photos.'
              : 'Audit is available after Mark Lost is submitted.',
        ),
        const Divider(height: 10, thickness: 1.5, color: AdminColors.charcoal),
        Row(
          children: [
            _actionCell('quit', () => Navigator.of(context).pop()),
            if (billsState.hasValue &&
                leadBills.isEmpty &&
                _lead.status != 'lost' &&
                !_lead.hasPendingLostRequest &&
                !_lostRequested)
              _actionCell('mark lost', _busy ? null : _onMarkLost),
            _actionCell('save lead', () => Navigator.of(context).pop()),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            if (billsState.hasValue && leadBills.isEmpty)
              _actionCell(
                'delete lead',
                _busy ? null : _onDeleteLead,
                color: AdminColors.danger,
              ),
            if (_lead.status == 'lost' ||
                _lead.hasPendingLostRequest ||
                _lostRequested)
              _actionCell('audit', () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => LeadAuditScreen(lead: _lead),
                  ),
                );
              }, color: AdminColors.goldDark),
            _actionCell(firstBill == null ? 'add bill' : 'update bill', () {
              Navigator.of(context)
                  .push(
                    MaterialPageRoute(
                      builder: (_) => BillingAdminScreen(
                        initialLead: _lead,
                        existingBill: firstBill,
                      ),
                    ),
                  )
                  .then((_) => ref.invalidate(billsListProvider));
            }),
          ],
        ),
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
                      Expanded(
                        flex: 5,
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Text(
                              'Open Audit to record videos and photos for each team member.',
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [leftPanel],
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
}
