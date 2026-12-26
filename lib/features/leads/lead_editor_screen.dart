import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/supabase_service.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/utils/responsive.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/admin_widgets.dart';
import '../../shared/admin_shell.dart';
import '../auth/auth_provider.dart';
import '../billing/billing_admin_screen.dart';
import '../items/items_repository.dart';
import '../teams/teams_screen.dart';
import '../users/employees_repository.dart';
import 'leads_screen.dart';

/// Full-screen Lead view / create / edit page with smart requirement
/// suggestions (`Payal` first, plus catalog items & common jewellery items).
class LeadEditorScreen extends ConsumerStatefulWidget {
  final LeadModel? existing;
  const LeadEditorScreen({super.key, this.existing});

  @override
  ConsumerState<LeadEditorScreen> createState() => _LeadEditorScreenState();
}

class _LeadEditorScreenState extends ConsumerState<LeadEditorScreen> {
  static const List<String> _baseSuggestions = [
    'Payal',
    'Ring',
    'Earrings',
    'Tops',
    'Gold Necklace',
    'Diamond Bangle',
    'Bangles',
    'Chain',
    'Bracelet',
    'Mangalsutra',
    'Nose Pin',
    'MMTC Silver Coin',
    'MMTC Gold Coin',
    'Bridal Set',
  ];

  final _formKey = GlobalKey<FormState>();
  final _reqKey = GlobalKey();
  final _reqFocus = FocusNode();
  bool _showReqSuggestions = false;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _reqCtrl;
  late final TextEditingController _noteCtrl;

  late final List<String> _selectedReqs;

  String _status = 'new';
  String? _teamId;
  String? _leaderId;
  String? _rmId;
  String? _recId;
  String? _consId;
  String? _salesId;
  String? _helpId;
  String? _asmId;
  String? _billerId;
  String? _cashierId;
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.customerName ?? '');
    _phoneCtrl = TextEditingController(text: e?.customerPhone ?? '');
    _reqCtrl = TextEditingController();
    _selectedReqs = (e?.requirement ?? '')
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    _noteCtrl = TextEditingController(text: e?.notes ?? '');
    _status = e?.status ?? 'new';
    _teamId = e?.teamId;
    _leaderId = e?.teamLeaderId;
    _rmId = e?.rmId;
    _recId = e?.receptionistId;
    _consId = e?.consultantId;
    _salesId = e?.salesmanId;
    _helpId = e?.helperId;
    _asmId = e?.assemblerId;
    _billerId = e?.billerId;
    _cashierId = e?.cashierId;
    _reqFocus.addListener(_onReqFocusChanged);
  }

  void _onReqFocusChanged() {
    if (!mounted) return;
    if (_reqFocus.hasFocus && !_showReqSuggestions) {
      setState(() => _showReqSuggestions = true);
    } else if (!_reqFocus.hasFocus && _showReqSuggestions) {
      setState(() => _showReqSuggestions = false);
    }
  }

  @override
  void dispose() {
    _reqFocus.removeListener(_onReqFocusChanged);
    _reqFocus.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _reqCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _toggleRequirement(String item, {bool clearSearch = false}) {
    final trimmed = item.trim();
    if (trimmed.isEmpty) return;
    setState(() {
      final existingIndex = _selectedReqs.indexWhere(
        (s) => s.toLowerCase() == trimmed.toLowerCase(),
      );
      if (existingIndex >= 0) {
        _selectedReqs.removeAt(existingIndex);
      } else {
        _selectedReqs.add(trimmed);
      }
      if (clearSearch) {
        _reqCtrl.clear();
      }
    });
  }

  String _finalRequirementString() {
    final combined = List<String>.from(_selectedReqs);
    final pending = _reqCtrl.text.trim();
    if (pending.isNotEmpty &&
        !combined.any((s) => s.toLowerCase() == pending.toLowerCase())) {
      combined.add(pending);
    }
    return combined.join(', ');
  }

  List<String> _allSuggestions() {
    final catalogItems = ref.watch(itemsListProvider).value ?? [];
    final seen = <String>{};
    final out = <String>[];
    for (final s in [..._baseSuggestions, ...catalogItems.map((i) => i.name)]) {
      final key = s.trim().toLowerCase();
      if (key.isNotEmpty && seen.add(key)) {
        out.add(s.trim());
      }
    }
    return out;
  }

  Future<void> _save() async {
    final admin = ref.read(adminAuthProvider).admin;
    final canSave =
        admin == null ||
        admin.isAdmin ||
        (_isEdit
            ? admin.permissions.canEdit('leads')
            : admin.permissions.canAdd('leads'));
    if (!canSave) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isEdit
                ? 'View only: you do not have Leads Edit permission.'
                : 'You do not have Leads Add permission.',
          ),
        ),
      );
      return;
    }
    if (_finalRequirementString().isEmpty) {
      _formKey.currentState!.validate();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select or enter Customer Requirement.'),
        ),
      );
      final reqCtx = _reqKey.currentContext;
      if (reqCtx != null) {
        Scrollable.ensureVisible(
          reqCtx,
          alignment: 0.2,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
      _reqFocus.requestFocus();
      return;
    }
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(leadsRepositoryProvider)
          .saveLead(
            id: widget.existing?.id,
            customerName: _nameCtrl.text,
            customerPhone: _phoneCtrl.text,
            requirement: _finalRequirementString(),
            teamId: _teamId,
            teamLeaderId: _leaderId,
            rmId: _rmId,
            receptionistId: _recId,
            consultantId: _consId,
            salesmanId: _salesId,
            helperId: _helpId,
            assemblerId: _asmId,
            billerId: _billerId,
            cashierId: _cashierId,
            notes: _noteCtrl.text,
            status: _status,
            existingHistory: widget.existing?.history ?? const [],
          );
      ref.invalidate(leadsListProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isEdit
                  ? '${widget.existing!.leadNumber} updated!'
                  : 'New lead created!',
            ),
          ),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(SupabaseService.readableError(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _onLostPressed() async {
    final lead = widget.existing;
    if (lead == null) return;
    final reasonCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final reason = await showDialog<String>(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: const Text('Reason for Lost Lead'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: reasonCtrl,
            autofocus: true,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Why was this lead lost? *',
              hintText: 'Enter reason for workers & admin approval...',
            ),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Reason is required' : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dCtx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AdminColors.danger),
            onPressed: () {
              if (!formKey.currentState!.validate()) return;
              Navigator.of(dCtx).pop(reasonCtrl.text.trim());
            },
            child: const Text('Submit'),
          ),
        ],
      ),
    );
    reasonCtrl.dispose();
    if (reason == null || reason.isEmpty || !mounted) return;

    final admin = ref.read(adminAuthProvider).admin;
    final requesterName = admin?.fullName ?? 'Staff';
    final assignedIds = <String>[
      ?_leaderId,
      ?_rmId,
      ?_recId,
      ?_consId,
      ?_salesId,
      ?_helpId,
      ?_asmId,
      ?_billerId,
      ?_cashierId,
    ];

    setState(() => _saving = true);
    try {
      await ref
          .read(leadsRepositoryProvider)
          .requestLostApproval(
            lead: lead,
            reason: reason,
            requestedBy: requesterName,
            assignedEmployeeIds: assignedIds,
          );
      ref.invalidate(leadsListProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Lost reason sent to assigned workers & Admin for approval.',
            ),
          ),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(SupabaseService.readableError(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _resolveLost(bool approve) async {
    final lead = widget.existing;
    if (lead == null) return;
    final admin = ref.read(adminAuthProvider).admin;
    setState(() => _saving = true);
    try {
      await ref
          .read(leadsRepositoryProvider)
          .resolveLostApproval(
            lead: lead,
            approve: approve,
            resolvedBy: admin?.fullName ?? 'Admin',
          );
      ref.invalidate(leadsListProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              approve
                  ? '${lead.leadNumber} marked as Lost (Approved).'
                  : '${lead.leadNumber} Lost request rejected.',
            ),
          ),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(SupabaseService.readableError(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _deleteCurrentLead() async {
    final lead = widget.existing;
    if (lead == null) return;
    final label =
        '${lead.leadNumber}${lead.customerName.trim().isNotEmpty ? " (${lead.customerName})" : ""}';
    confirmDeleteWithSnackBar(
      context,
      label: label,
      onConfirm: () async {
        try {
          await ref.read(leadsRepositoryProvider).deleteLead(lead.id);
          ref.invalidate(leadsListProvider);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('${lead.leadNumber} deleted')),
            );
            Navigator.of(context).pop();
          }
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(SupabaseService.readableError(e))),
            );
          }
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final admin = ref.watch(adminAuthProvider).admin;
    final canSave =
        admin == null ||
        admin.isAdmin ||
        (_isEdit
            ? admin.permissions.canEdit('leads')
            : admin.permissions.canAdd('leads'));
    final canDeleteLead =
        _isEdit &&
        (admin == null ||
            admin.isAdmin ||
            admin.permissions.canDelete('leads'));
    final canCreateBill =
        admin == null || admin.isAdmin || admin.permissions.canAdd('billing');
    final canEditBill =
        admin == null || admin.isAdmin || admin.permissions.canEdit('billing');
    final existingLeadBill = _isEdit
        ? (ref.watch(billsListProvider).value ?? const [])
              .where((b) => b['lead_id'] == widget.existing!.id)
              .firstOrNull
        : null;
    final showBillBtn = existingLeadBill != null ? canEditBill : canCreateBill;
    final employees = ref.watch(employeesListProvider).value ?? [];
    final teams = ref.watch(teamsListProvider).value ?? [];
    final suggestions = _allSuggestions();
    final selectedReqs = _selectedReqs.map((s) => s.toLowerCase()).toSet();

    final searchQuery = _reqCtrl.text.trim();
    final lastToken = searchQuery.toLowerCase();

    Widget stepContainer({
      required int step,
      required String label,
      required IconData icon,
      required Widget child,
    }) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 5),
        child: Row(
          children: [
            SizedBox(
              width: 112,
              child: Row(
                children: [
                  Text(
                    '$step.',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: AdminColors.goldDark,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(icon, size: 14, color: AdminColors.goldDark),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AdminColors.charcoal,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Expanded(child: child),
          ],
        ),
      );
    }

    Widget compactSelect({
      required String? selectedLabel,
      required List<({String? value, String label})> options,
      required ValueChanged<String?> onSelected,
    }) {
      return Builder(
        builder: (btnCtx) => InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () async {
            FocusManager.instance.primaryFocus?.unfocus();
            final box = btnCtx.findRenderObject() as RenderBox?;
            final overlay =
                Overlay.of(btnCtx).context.findRenderObject() as RenderBox?;
            if (box == null || overlay == null) return;
            final topLeft = box.localToGlobal(Offset.zero, ancestor: overlay);
            final bottomRight = box.localToGlobal(
              box.size.bottomRight(Offset.zero),
              ancestor: overlay,
            );
            final picked = await showDialog<({String? value})>(
              context: btnCtx,
              barrierColor: Colors.transparent,
              useSafeArea: false,
              builder: (_) => _SearchableDropdownDialog(
                topLeft: topLeft,
                bottomRight: bottomRight,
                overlaySize: overlay.size,
                boxWidth: box.size.width,
                selectedLabel: selectedLabel,
                options: options,
              ),
            );
            if (picked != null) {
              onSelected(picked.value);
            }
          },
          child: InputDecorator(
            isEmpty: selectedLabel == null,
            decoration: const InputDecoration(
              hintText: 'Select',
              hintStyle: TextStyle(fontSize: 12),
              isDense: true,
              filled: true,
              fillColor: AdminColors.surface,
              contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    selectedLabel ?? 'Select',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: selectedLabel == null
                          ? AdminColors.muted
                          : AdminColors.charcoal,
                    ),
                  ),
                ),
                const Icon(
                  Icons.arrow_drop_down,
                  size: 20,
                  color: AdminColors.muted,
                ),
              ],
            ),
          ),
        ),
      );
    }

    Widget empSelect(
      int step,
      String label,
      IconData icon,
      String? val,
      ValueChanged<String?> onCh,
    ) {
      final matched = employees.where((e) => e.id == val).firstOrNull;
      return stepContainer(
        step: step,
        label: label,
        icon: icon,
        child: compactSelect(
          selectedLabel: matched?.fullName,
          options: [
            (value: null, label: 'None'),
            ...employees.map((e) => (value: e.id, label: e.fullName)),
          ],
          onSelected: onCh,
        ),
      );
    }

    return Scaffold(
      drawer: const AdminDrawer(),
      appBar: AppBar(
        leading: const AdminDrawerMenuButton(),
        title: Text(
          _isEdit ? widget.existing!.leadNumber : 'New Customer Lead',
        ),
        actions: [
          if (_isEdit)
            Padding(
              padding: EdgeInsets.only(right: canDeleteLead ? 4 : 12),
              child: Center(child: AdminStatusBadge.lead(_status)),
            ),
          if (canDeleteLead)
            IconButton(
              tooltip: 'Delete Lead',
              icon: const Icon(
                Icons.delete_outline_rounded,
                color: AdminColors.danger,
              ),
              onPressed: _deleteCurrentLead,
            ),
          const BackButton(),
        ],
      ),
      body: ResponsiveContainer(
        maxWidth: 820,
        child: Form(
          key: _formKey,
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              Responsive.pagePadding(context),
              8,
              Responsive.pagePadding(context),
              20,
            ),
            children: [
              if (_isEdit && !canSave)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AdminColors.surfaceAlt,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AdminColors.border),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.visibility_outlined,
                        size: 16,
                        color: AdminColors.muted,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'View only — you do not have Edit permission for Leads.',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AdminColors.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (_isEdit) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AdminColors.goldSoft,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AdminColors.gold.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.event_note_outlined,
                        size: 18,
                        color: AdminColors.goldDark,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Created ${AppFormat.dateTime(widget.existing!.leadDate)}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AdminColors.goldDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // 1. Customer Requirement (AT TOP) with Searchable Dropdown & Payal Suggestions
              AbsorbPointer(
                absorbing: !canSave,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TapRegion(
                      onTapOutside: (_) {
                        if (_showReqSuggestions || _reqFocus.hasFocus) {
                          _reqFocus.unfocus();
                          setState(() => _showReqSuggestions = false);
                        }
                      },
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.diamond_outlined,
                                    size: 16,
                                    color: AdminColors.goldDark,
                                  ),
                                  const SizedBox(width: 5),
                                  const Text(
                                    'Customer Requirement',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13.5,
                                      color: AdminColors.charcoal,
                                    ),
                                  ),
                                  if (_selectedReqs.isNotEmpty) ...[
                                    const Spacer(),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AdminColors.goldSoft,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        '${_selectedReqs.length} selected',
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: AdminColors.goldDark,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 6),
                              TextFormField(
                                key: _reqKey,
                                controller: _reqCtrl,
                                focusNode: _reqFocus,
                                textInputAction: TextInputAction.done,
                                onTap: () {
                                  if (!_showReqSuggestions) {
                                    setState(() => _showReqSuggestions = true);
                                  }
                                },
                                onChanged: (_) => setState(() {
                                  _showReqSuggestions = true;
                                }),
                                onFieldSubmitted: (value) {
                                  if (value.trim().isNotEmpty) {
                                    _toggleRequirement(
                                      value,
                                      clearSearch: true,
                                    );
                                  }
                                },
                                decoration: InputDecoration(
                                  labelText: 'Search or Select Requirement *',
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 9,
                                  ),
                                  floatingLabelBehavior:
                                      _selectedReqs.isNotEmpty
                                      ? FloatingLabelBehavior.always
                                      : FloatingLabelBehavior.auto,
                                  hintText: _selectedReqs.isNotEmpty
                                      ? _selectedReqs.join(', ')
                                      : 'Type e.g. Payal, Ring, Earrings...',
                                  hintStyle: _selectedReqs.isNotEmpty
                                      ? const TextStyle(
                                          color: AdminColors.charcoal,
                                          fontWeight: FontWeight.w600,
                                        )
                                      : null,
                                  prefixIcon: const Icon(Icons.search_rounded),
                                  suffixIcon:
                                      (_reqCtrl.text.isNotEmpty ||
                                          _selectedReqs.isNotEmpty)
                                      ? IconButton(
                                          tooltip: _reqCtrl.text.isNotEmpty
                                              ? 'Clear search'
                                              : 'Clear all selected',
                                          icon: const Icon(
                                            Icons.clear,
                                            size: 18,
                                          ),
                                          onPressed: () => setState(() {
                                            if (_reqCtrl.text.isNotEmpty) {
                                              _reqCtrl.clear();
                                            } else {
                                              _selectedReqs.clear();
                                            }
                                          }),
                                        )
                                      : null,
                                ),
                                validator: (_) {
                                  if (_selectedReqs.isEmpty &&
                                      _reqCtrl.text.trim().isEmpty) {
                                    return 'Requirement is required';
                                  }
                                  return null;
                                },
                              ),
                              if (_selectedReqs.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 5,
                                  runSpacing: 5,
                                  children: [
                                    for (final sel in _selectedReqs)
                                      InkWell(
                                        borderRadius: BorderRadius.circular(8),
                                        onTap: () => _toggleRequirement(sel),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AdminColors.goldSoft,
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                            border: Border.all(
                                              color: AdminColors.goldDark,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                sel,
                                                style: const TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: AdminColors.goldDark,
                                                ),
                                              ),
                                              const SizedBox(width: 4),
                                              const Icon(
                                                Icons.close_rounded,
                                                size: 13,
                                                color: AdminColors.goldDark,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ],

                              // Filtered requirement chips container (only shown when field is tapped/focused)
                              if (_showReqSuggestions) ...[
                                const SizedBox(height: 6),
                                Builder(
                                  builder: (_) {
                                    final available = suggestions
                                        .where(
                                          (s) => !selectedReqs.contains(
                                            s.toLowerCase(),
                                          ),
                                        )
                                        .toList();
                                    final isExactExisting = suggestions.any(
                                      (s) => s.toLowerCase() == lastToken,
                                    );
                                    final quickItems = lastToken.isEmpty
                                        ? available.take(10).toList()
                                        : available
                                              .where(
                                                (s) => s.toLowerCase().contains(
                                                  lastToken,
                                                ),
                                              )
                                              .toList();
                                    return Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Wrap(
                                          spacing: 5,
                                          runSpacing: 5,
                                          children: [
                                            for (final item in quickItems)
                                              InkWell(
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                                onTap: () => _toggleRequirement(
                                                  item,
                                                  clearSearch:
                                                      lastToken.isNotEmpty,
                                                ),
                                                child: Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 10,
                                                        vertical: 5,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: AdminColors.surface,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          8,
                                                        ),
                                                    border: Border.all(
                                                      color: AdminColors.border,
                                                    ),
                                                  ),
                                                  child: Text(
                                                    item,
                                                    style: const TextStyle(
                                                      fontSize: 11.5,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color:
                                                          AdminColors.charcoal,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                        if (lastToken.isNotEmpty &&
                                            !isExactExisting)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              top: 4,
                                            ),
                                            child: InkWell(
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              onTap: () => _toggleRequirement(
                                                searchQuery,
                                                clearSearch: true,
                                              ),
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 6,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: AdminColors.goldSoft,
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                  border: Border.all(
                                                    color: AdminColors.goldDark,
                                                  ),
                                                ),
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    const Icon(
                                                      Icons
                                                          .add_circle_outline_rounded,
                                                      size: 15,
                                                      color:
                                                          AdminColors.goldDark,
                                                    ),
                                                    const SizedBox(width: 6),
                                                    Text(
                                                      'Add "$searchQuery"',
                                                      style: const TextStyle(
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: AdminColors
                                                            .goldDark,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    );
                                  },
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),

                    // 2. Customer Information

                    // 3. Lead Status & Team Assignment
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Lead Status & Team Assignment',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                                color: AdminColors.charcoal,
                              ),
                            ),
                            const SizedBox(height: 6),
                            empSelect(
                              1,
                              'RM',
                              Icons.badge_outlined,
                              _rmId,
                              (v) => setState(() => _rmId = v),
                            ),
                            empSelect(
                              2,
                              'Receptionist',
                              Icons.support_agent_outlined,
                              _recId,
                              (v) => setState(() => _recId = v),
                            ),
                            stepContainer(
                              step: 3,
                              label: 'Team',
                              icon: Icons.groups_outlined,
                              child: compactSelect(
                                selectedLabel: teams
                                    .where((t) => t.id == _teamId)
                                    .firstOrNull
                                    ?.name,
                                options: [
                                  (value: null, label: 'None'),
                                  ...teams.map(
                                    (t) => (value: t.id, label: t.name),
                                  ),
                                ],
                                onSelected: (v) {
                                  final t = teams
                                      .where((x) => x.id == v)
                                      .firstOrNull;
                                  setState(() {
                                    _teamId = v;
                                    _leaderId = t?.leaderId;
                                  });
                                },
                              ),
                            ),
                            empSelect(
                              4,
                              'Incharge',
                              Icons.star_outline_rounded,
                              _leaderId,
                              (v) => setState(() => _leaderId = v),
                            ),
                            empSelect(
                              5,
                              'Consultant',
                              Icons.record_voice_over_outlined,
                              _consId,
                              (v) => setState(() => _consId = v),
                            ),
                            empSelect(
                              6,
                              'Salesman',
                              Icons.person_outline_rounded,
                              _salesId,
                              (v) => setState(() => _salesId = v),
                            ),
                            empSelect(
                              7,
                              'Helper',
                              Icons.handshake_outlined,
                              _helpId,
                              (v) => setState(() => _helpId = v),
                            ),
                            empSelect(
                              8,
                              'Assembler',
                              Icons.build_outlined,
                              _asmId,
                              (v) => setState(() => _asmId = v),
                            ),
                            empSelect(
                              9,
                              'Biller',
                              Icons.receipt_long_outlined,
                              _billerId,
                              (v) => setState(() => _billerId = v),
                            ),
                            empSelect(
                              10,
                              'Cashier',
                              Icons.point_of_sale_outlined,
                              _cashierId,
                              (v) => setState(() => _cashierId = v),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),

                    // 4. Notes
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Notes',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                                color: AdminColors.charcoal,
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _noteCtrl,
                              minLines: 2,
                              maxLines: 3,
                              decoration: const InputDecoration(
                                isDense: true,
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 9,
                                ),
                                hintText:
                                    'Follow-up details, design preference, budget...',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),

              Card(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Customer Information',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                          color: AdminColors.charcoal,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _nameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Customer Name (Optional)',
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 9,
                          ),
                          prefixIcon: Icon(
                            Icons.person_outline_rounded,
                            size: 19,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(10),
                        ],
                        decoration: const InputDecoration(
                          labelText: 'Customer Phone (Optional)',
                          hintText: '10-digit mobile number',
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 9,
                          ),
                          prefixIcon: Icon(Icons.phone_outlined, size: 19),
                        ),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return null;
                          return AppValidators.phone(v);
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              // 5. History Timeline & Bill/Payment History (existing leads)
              if (_isEdit) ...[
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Lead & Bill History',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: AdminColors.charcoal,
                          ),
                        ),
                        const SizedBox(height: 10),

                        // Linked Bills & Payments
                        Consumer(
                          builder: (context, ref, _) {
                            final billsAsync = ref.watch(billsListProvider);
                            return billsAsync.when(
                              loading: () => const Padding(
                                padding: EdgeInsets.symmetric(vertical: 8),
                                child: LinearProgressIndicator(minHeight: 2),
                              ),
                              error: (_, _) => const SizedBox.shrink(),
                              data: (allBills) {
                                final leadBills = allBills
                                    .where(
                                      (b) =>
                                          b['lead_id'] == widget.existing!.id,
                                    )
                                    .toList();
                                if (leadBills.isEmpty) {
                                  return const SizedBox.shrink();
                                }
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Bills & Payments',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: AdminColors.goldDark,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    ...leadBills.map((b) {
                                      final finalAmt =
                                          (b['final_amount'] as num?)
                                              ?.toDouble() ??
                                          0;
                                      final paidAmt =
                                          (b['paid_amount'] as num?)
                                              ?.toDouble() ??
                                          0;
                                      final dueAmt = (finalAmt - paidAmt).clamp(
                                        0.0,
                                        double.infinity,
                                      );
                                      final lessAmt =
                                          (b['total_discount'] as num?)
                                              ?.toDouble() ??
                                          0;
                                      final vaAmt =
                                          (b['total_value_addition'] as num?)
                                              ?.toDouble() ??
                                          0;
                                      final gstAmt =
                                          (b['gst_amount'] as num?)
                                              ?.toDouble() ??
                                          0;
                                      final payments =
                                          List<Map<String, dynamic>>.from(
                                            b['payments'] as List? ?? const [],
                                          );
                                      final billDate = DateTime.tryParse(
                                        b['bill_date'] as String? ?? '',
                                      );

                                      return Container(
                                        margin: const EdgeInsets.only(
                                          bottom: 8,
                                        ),
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: AdminColors.background,
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                          border: Border.all(
                                            color: AdminColors.gold.withValues(
                                              alpha: 0.45,
                                            ),
                                          ),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    '${b['bill_number'] ?? 'Bill'}',
                                                    style: const TextStyle(
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      color:
                                                          AdminColors.charcoal,
                                                    ),
                                                  ),
                                                ),
                                                AdminStatusBadge.payment(
                                                  b['payment_status']
                                                          as String? ??
                                                      'unpaid',
                                                ),
                                                IconButton(
                                                  tooltip: 'Print PDF',
                                                  constraints:
                                                      const BoxConstraints(),
                                                  padding:
                                                      const EdgeInsets.only(
                                                        left: 6,
                                                      ),
                                                  icon: const Icon(
                                                    Icons
                                                        .picture_as_pdf_outlined,
                                                    size: 18,
                                                  ),
                                                  onPressed: () => ref
                                                      .read(
                                                        billingRepositoryProvider,
                                                      )
                                                      .printBillPdf(b),
                                                ),
                                              ],
                                            ),
                                            if (billDate != null)
                                              Text(
                                                AppFormat.dateTime(billDate),
                                                style: const TextStyle(
                                                  fontSize: 10.5,
                                                  color: AdminColors.muted,
                                                ),
                                              ),
                                            const SizedBox(height: 6),
                                            Wrap(
                                              spacing: 6,
                                              runSpacing: 4,
                                              children: [
                                                _historyPill(
                                                  'Total ${AppFormat.inrExact(finalAmt)}',
                                                  AdminColors.charcoal,
                                                  AdminColors.surfaceAlt,
                                                ),
                                                _historyPill(
                                                  'Paid ${AppFormat.inrExact(paidAmt)}',
                                                  AdminColors.success,
                                                  AdminColors.successSoft,
                                                ),
                                                if (dueAmt > 0.01)
                                                  _historyPill(
                                                    'Due ${AppFormat.inrExact(dueAmt)}',
                                                    AdminColors.danger,
                                                    AdminColors.dangerSoft,
                                                  ),
                                                if (lessAmt > 0)
                                                  _historyPill(
                                                    'Less -${AppFormat.inrExact(lessAmt)}',
                                                    AdminColors.danger,
                                                    AdminColors.dangerSoft,
                                                  ),
                                                if (vaAmt > 0)
                                                  _historyPill(
                                                    'VA +${AppFormat.inrExact(vaAmt)}',
                                                    AdminColors.success,
                                                    AdminColors.successSoft,
                                                  ),
                                                if (gstAmt > 0)
                                                  _historyPill(
                                                    'GST +${AppFormat.inrExact(gstAmt)}',
                                                    AdminColors.info,
                                                    AdminColors.infoSoft,
                                                  ),
                                              ],
                                            ),
                                            if (payments.isNotEmpty) ...[
                                              const Divider(height: 12),
                                              ...payments.map((p) {
                                                final method =
                                                    (p['method'] as String? ??
                                                            'cash')
                                                        .toUpperCase();
                                                final amt =
                                                    (p['amount'] as num?)
                                                        ?.toDouble() ??
                                                    0;
                                                final refNo =
                                                    (p['reference_no']
                                                                as String? ??
                                                            '')
                                                        .trim();
                                                final paidAt =
                                                    DateTime.tryParse(
                                                      p['payment_date']
                                                              as String? ??
                                                          p['created_at']
                                                              as String? ??
                                                          '',
                                                    );
                                                return Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                        bottom: 3,
                                                      ),
                                                  child: Row(
                                                    children: [
                                                      const Icon(
                                                        Icons.payments_outlined,
                                                        size: 13,
                                                        color:
                                                            AdminColors.success,
                                                      ),
                                                      const SizedBox(width: 5),
                                                      Expanded(
                                                        child: Text(
                                                          '$method${refNo.isNotEmpty ? " · $refNo" : ""}',
                                                          style: const TextStyle(
                                                            fontSize: 11.5,
                                                            fontWeight:
                                                                FontWeight.w600,
                                                            color: AdminColors
                                                                .charcoal,
                                                          ),
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                        ),
                                                      ),
                                                      if (paidAt != null) ...[
                                                        Text(
                                                          AppFormat.dateShort(
                                                            paidAt,
                                                          ),
                                                          style:
                                                              const TextStyle(
                                                                fontSize: 10.5,
                                                                color:
                                                                    AdminColors
                                                                        .muted,
                                                              ),
                                                        ),
                                                        const SizedBox(
                                                          width: 6,
                                                        ),
                                                      ],
                                                      Text(
                                                        AppFormat.inrExact(amt),
                                                        style: const TextStyle(
                                                          fontSize: 11.5,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                          color: AdminColors
                                                              .success,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                );
                                              }),
                                            ],
                                          ],
                                        ),
                                      );
                                    }),
                                    if (widget.existing!.history.isNotEmpty)
                                      const Divider(height: 16),
                                  ],
                                );
                              },
                            );
                          },
                        ),

                        if (widget.existing!.history.isNotEmpty) ...[
                          const Text(
                            'Lead Updates',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AdminColors.muted,
                            ),
                          ),
                          const SizedBox(height: 6),
                          ...widget.existing!.history.map(
                            (h) => Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Row(
                                children: [
                                  AdminStatusBadge.lead(
                                    h['status'] as String? ?? 'new',
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      h['note'] as String? ?? '',
                                      style: const TextStyle(fontSize: 12.5),
                                    ),
                                  ),
                                  Text(
                                    AppFormat.dateTime(
                                      DateTime.tryParse(
                                            h['at'] as String? ?? '',
                                          ) ??
                                          DateTime.now(),
                                    ),
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      color: AdminColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 12),
              if (_isEdit) ...[
                if (canDeleteLead || canSave)
                  Row(
                    children: [
                      if (canDeleteLead)
                        Expanded(
                          child: SizedBox(
                            height: 46,
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AdminColors.danger,
                                side: const BorderSide(
                                  color: AdminColors.danger,
                                ),
                              ),
                              onPressed: _deleteCurrentLead,
                              icon: const Icon(Icons.delete_outline_rounded),
                              label: const Text('Delete'),
                            ),
                          ),
                        ),
                      if (canDeleteLead && canSave) const SizedBox(width: 8),
                      if (canSave)
                        Expanded(
                          child: SizedBox(
                            height: 46,
                            child: FilledButton.icon(
                              onPressed: _saving ? null : _save,
                              icon: const Icon(
                                Icons.check_circle_outline_rounded,
                              ),
                              label: Text(
                                _saving ? 'Saving...' : 'update',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 46,
                        child: OutlinedButton.icon(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.exit_to_app_rounded),
                          label: const Text('Exit'),
                        ),
                      ),
                    ),
                    if (showBillBtn) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: SizedBox(
                          height: 46,
                          child: OutlinedButton.icon(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => BillingAdminScreen(
                                    initialLead: widget.existing,
                                    existingBill: existingLeadBill,
                                  ),
                                ),
                              );
                            },
                            icon: Icon(
                              existingLeadBill != null
                                  ? Icons.edit_document
                                  : Icons.receipt_long_outlined,
                            ),
                            label: Text(
                              existingLeadBill != null
                                  ? 'Update Bill'
                                  : 'Create Bill',
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (canSave) ...[
                  const SizedBox(height: 8),
                  if (widget.existing?.hasPendingLostRequest == true &&
                      (admin?.isAdmin ?? false))
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AdminColors.dangerSoft,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AdminColors.danger),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Lost Approval Requested${(widget.existing?.pendingLostBy ?? '').isNotEmpty ? ' by ${widget.existing!.pendingLostBy}' : ''}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: AdminColors.danger,
                            ),
                          ),
                          if ((widget.existing?.pendingLostReason ?? '')
                              .isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                'Reason: ${widget.existing!.pendingLostReason}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AdminColors.charcoal,
                                ),
                              ),
                            ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: _saving
                                      ? null
                                      : () => _resolveLost(false),
                                  child: const Text('Reject'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AdminColors.danger,
                                  ),
                                  onPressed: _saving
                                      ? null
                                      : () => _resolveLost(true),
                                  child: const Text('Approve Lost'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    )
                  else
                    SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AdminColors.danger,
                          side: const BorderSide(color: AdminColors.danger),
                        ),
                        onPressed:
                            (_saving ||
                                _status == 'lost' ||
                                widget.existing?.hasPendingLostRequest == true)
                            ? null
                            : _onLostPressed,
                        icon: const Icon(Icons.cancel_outlined),
                        label: Text(
                          _status == 'lost'
                              ? 'Marked as Lost'
                              : (widget.existing?.hasPendingLostRequest == true
                                    ? 'Lost Pending Admin Approval'
                                    : 'Lost'),
                        ),
                      ),
                    ),
                ],
              ] else if (!_isEdit && canSave)
                SizedBox(
                  height: 46,
                  child: FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: const Icon(Icons.check_circle_outline_rounded),
                    label: Text(_saving ? 'Saving...' : 'Create Lead'),
                  ),
                ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}

Widget _historyPill(String text, Color fg, Color bg) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      text,
      style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: fg),
    ),
  );
}

class _SearchableDropdownDialog extends StatefulWidget {
  final Offset topLeft;
  final Offset bottomRight;
  final Size overlaySize;
  final double boxWidth;
  final String? selectedLabel;
  final List<({String? value, String label})> options;

  const _SearchableDropdownDialog({
    required this.topLeft,
    required this.bottomRight,
    required this.overlaySize,
    required this.boxWidth,
    required this.selectedLabel,
    required this.options,
  });

  @override
  State<_SearchableDropdownDialog> createState() =>
      _SearchableDropdownDialogState();
}

class _SearchableDropdownDialogState extends State<_SearchableDropdownDialog> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.of(context).viewInsets.bottom;
    final usableBottom = widget.overlaySize.height - viewInsets - 12;
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = q.isEmpty
        ? widget.options
        : widget.options
              .where((o) => o.label.toLowerCase().contains(q))
              .toList();
    const double searchHeaderH = 40;
    const double rowH = 34;
    final listH = (filtered.isEmpty ? 1 : filtered.length) * rowH;
    final desiredH = (searchHeaderH + listH + 4).clamp(80.0, 260.0);
    final availBelow = usableBottom - (widget.bottomRight.dy + 2);
    final showBelow =
        availBelow >= 130 || availBelow >= (widget.topLeft.dy - 16);
    final maxH = showBelow
        ? availBelow.clamp(110.0, 260.0)
        : (widget.topLeft.dy - 16).clamp(110.0, 260.0);
    final popupH = desiredH.clamp(80.0, maxH);
    final topPos = showBelow
        ? (widget.bottomRight.dy + 2).clamp(
            12.0,
            (usableBottom - popupH).clamp(12.0, usableBottom),
          )
        : (widget.topLeft.dy - popupH - 2).clamp(12.0, usableBottom);

    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () => Navigator.of(context).pop(),
          ),
        ),
        Positioned(
          left: widget.topLeft.dx,
          top: topPos,
          width: widget.boxWidth,
          height: popupH,
          child: Material(
            color: AdminColors.surface,
            elevation: 6,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
              side: const BorderSide(color: AdminColors.border),
            ),
            child: Column(
              children: [
                SizedBox(
                  height: searchHeaderH,
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    style: const TextStyle(fontSize: 12.5),
                    decoration: InputDecoration(
                      hintText: 'Search...',
                      hintStyle: const TextStyle(
                        fontSize: 12,
                        color: AdminColors.muted,
                      ),
                      isDense: true,
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 10,
                      ),
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        size: 16,
                        color: AdminColors.muted,
                      ),
                      prefixIconConstraints: const BoxConstraints(
                        minWidth: 30,
                        minHeight: 30,
                      ),
                      suffixIcon: _searchCtrl.text.isEmpty
                          ? null
                          : IconButton(
                              padding: EdgeInsets.zero,
                              iconSize: 15,
                              icon: const Icon(
                                Icons.close_rounded,
                                color: AdminColors.muted,
                              ),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() {});
                              },
                            ),
                    ),
                  ),
                ),
                const Divider(height: 1, color: AdminColors.border),
                Expanded(
                  child: filtered.isEmpty
                      ? const Center(
                          child: Text(
                            'No match',
                            style: TextStyle(
                              fontSize: 12,
                              color: AdminColors.muted,
                            ),
                          ),
                        )
                      : ListView.builder(
                          padding: EdgeInsets.zero,
                          itemCount: filtered.length,
                          itemBuilder: (_, idx) {
                            final opt = filtered[idx];
                            final isSelected =
                                opt.label == widget.selectedLabel;
                            return InkWell(
                              onTap: () =>
                                  Navigator.of(context).pop((value: opt.value)),
                              child: Container(
                                height: rowH,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                                color: isSelected ? AdminColors.goldSoft : null,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  opt.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: isSelected
                                        ? AdminColors.goldDark
                                        : AdminColors.charcoal,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
