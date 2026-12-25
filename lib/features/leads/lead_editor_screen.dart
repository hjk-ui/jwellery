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
  final _reqFocus = FocusNode();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _reqCtrl;
  late final TextEditingController _noteCtrl;

  bool _showReqDropdown = false;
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
    _reqFocus.addListener(() {
      if (mounted) {
        setState(() => _showReqDropdown = _reqFocus.hasFocus);
      }
    });
  }

  @override
  void dispose() {
    _reqFocus.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _reqCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _toggleRequirement(
    String item, {
    bool clearSearch = false,
    bool openDropdown = true,
  }) {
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
      _showReqDropdown = openDropdown;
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

  Future<void> _deleteCurrentLead() async {
    final lead = widget.existing;
    if (lead == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Lead'),
        content: Text(
          'Delete ${lead.leadNumber}'
          '${lead.customerName.trim().isNotEmpty ? " (${lead.customerName})" : ""}? '
          'This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AdminColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await ref.read(leadsRepositoryProvider).deleteLead(lead.id);
      ref.invalidate(leadsListProvider);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('${lead.leadNumber} deleted')));
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(SupabaseService.readableError(e))),
        );
      }
    }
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
                        fontSize: 12,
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

    Widget empSelect(
      int step,
      String label,
      IconData icon,
      String? val,
      ValueChanged<String?> onCh,
    ) {
      return stepContainer(
        step: step,
        label: label,
        icon: icon,
        child: DropdownButtonFormField<String?>(
          initialValue: employees.any((e) => e.id == val) ? val : null,
          isExpanded: true,
          isDense: true,
          style: const TextStyle(fontSize: 12.5, color: AdminColors.charcoal),
          decoration: const InputDecoration(
            hintText: 'Select',
            hintStyle: TextStyle(fontSize: 12),
            isDense: true,
            filled: true,
            fillColor: AdminColors.surface,
            contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          ),
          items: [
            const DropdownMenuItem<String?>(
              value: null,
              child: Text('None', overflow: TextOverflow.ellipsis),
            ),
            ...employees.map(
              (e) => DropdownMenuItem<String?>(
                value: e.id,
                child: Text(e.fullName, overflow: TextOverflow.ellipsis),
              ),
            ),
          ],
          onChanged: onCh,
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
                    Card(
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
                              controller: _reqCtrl,
                              focusNode: _reqFocus,
                              textInputAction: TextInputAction.done,
                              onTap: () =>
                                  setState(() => _showReqDropdown = true),
                              onChanged: (_) =>
                                  setState(() => _showReqDropdown = true),
                              onFieldSubmitted: (value) {
                                if (value.trim().isNotEmpty) {
                                  _toggleRequirement(value, clearSearch: true);
                                  _toggleRequirement(
                                    value,
                                    clearSearch: true,
                                    openDropdown: false,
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
                                floatingLabelBehavior: _selectedReqs.isNotEmpty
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
                                suffixIcon: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (_reqCtrl.text.isNotEmpty ||
                                        _selectedReqs.isNotEmpty)
                                      IconButton(
                                        tooltip: _reqCtrl.text.isNotEmpty
                                            ? 'Clear search'
                                            : 'Clear all selected',
                                        icon: const Icon(Icons.clear, size: 18),
                                        onPressed: () => setState(() {
                                          if (_reqCtrl.text.isNotEmpty) {
                                            _reqCtrl.clear();
                                          } else {
                                            _selectedReqs.clear();
                                          }
                                          _showReqDropdown = true;
                                        }),
                                      ),
                                    IconButton(
                                      tooltip: _showReqDropdown
                                          ? 'Hide suggestions'
                                          : 'Show suggestions',
                                      icon: Icon(
                                        _showReqDropdown
                                            ? Icons.keyboard_arrow_up_rounded
                                            : Icons.keyboard_arrow_down_rounded,
                                      ),
                                      onPressed: () => setState(
                                        () => _showReqDropdown =
                                            !_showReqDropdown,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              validator: (_) {
                                if (_selectedReqs.isEmpty &&
                                    _reqCtrl.text.trim().isEmpty) {
                                  return 'Requirement is required';
                                }
                                return null;
                              },
                            ),

                            // Quick-select 10 requirements (2 rows of 5) on new lead only
                            if (!_isEdit) ...[
                              const SizedBox(height: 6),
                              Builder(
                                builder: (_) {
                                  final quickItems = suggestions
                                      .take(10)
                                      .toList();
                                  final rows = <List<String>>[];
                                  for (
                                    var i = 0;
                                    i < quickItems.length;
                                    i += 5
                                  ) {
                                    rows.add(
                                      quickItems.sublist(
                                        i,
                                        (i + 5 > quickItems.length)
                                            ? quickItems.length
                                            : i + 5,
                                      ),
                                    );
                                  }
                                  return Column(
                                    children: rows.map((rowItems) {
                                      return Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 4,
                                        ),
                                        child: Row(
                                          children: List.generate(5, (idx) {
                                            if (idx >= rowItems.length) {
                                              return const Expanded(
                                                child: SizedBox(),
                                              );
                                            }
                                            final item = rowItems[idx];
                                            final picked = selectedReqs
                                                .contains(item.toLowerCase());
                                            return Expanded(
                                              child: Padding(
                                                padding: EdgeInsets.only(
                                                  right: idx == 4 ? 0 : 4,
                                                ),
                                                child: InkWell(
                                                  borderRadius:
                                                      BorderRadius.circular(7),
                                                  onTap: () =>
                                                      _toggleRequirement(
                                                        item,
                                                        openDropdown: false,
                                                      ),
                                                  child: Container(
                                                    height: 26,
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 4,
                                                        ),
                                                    alignment: Alignment.center,
                                                    decoration: BoxDecoration(
                                                      color: picked
                                                          ? AdminColors.goldSoft
                                                          : AdminColors.surface,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            8,
                                                          ),
                                                      border: Border.all(
                                                        color: picked
                                                            ? AdminColors
                                                                  .goldDark
                                                            : AdminColors
                                                                  .border,
                                                        width: picked ? 1.2 : 1,
                                                      ),
                                                    ),
                                                    child: Text(
                                                      item,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      textAlign:
                                                          TextAlign.center,
                                                      style: TextStyle(
                                                        fontSize: 10.5,
                                                        fontWeight: picked
                                                            ? FontWeight.w700
                                                            : FontWeight.w600,
                                                        color: picked
                                                            ? AdminColors
                                                                  .goldDark
                                                            : AdminColors
                                                                  .charcoal,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            );
                                          }),
                                        ),
                                      );
                                    }).toList(),
                                  );
                                },
                              ),
                            ],

                            // Searchable dropdown menu
                            if (_showReqDropdown) ...[
                              const SizedBox(height: 6),
                              Container(
                                constraints: const BoxConstraints(
                                  maxHeight: 220,
                                ),
                                decoration: BoxDecoration(
                                  color: AdminColors.surface,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: AdminColors.gold.withValues(
                                      alpha: 0.7,
                                    ),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AdminColors.charcoal.withValues(
                                        alpha: 0.08,
                                      ),
                                      blurRadius: 10,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Material(
                                  color: Colors.transparent,
                                  borderRadius: BorderRadius.circular(12),
                                  clipBehavior: Clip.antiAlias,
                                  child: Builder(
                                    builder: (_) {
                                      final isExactExisting = suggestions.any(
                                        (s) => s.toLowerCase() == lastToken,
                                      );
                                      final matches =
                                          (lastToken.isEmpty || isExactExisting)
                                          ? suggestions
                                          : suggestions
                                                .where(
                                                  (s) => s
                                                      .toLowerCase()
                                                      .contains(lastToken),
                                                )
                                                .toList();
                                      final exactMatch = isExactExisting;

                                      return ListView(
                                        shrinkWrap: true,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 4,
                                        ),
                                        children: [
                                          ...matches.map((item) {
                                            final picked = selectedReqs
                                                .contains(item.toLowerCase());
                                            final isPayal =
                                                item.toLowerCase() == 'payal';
                                            return ListTile(
                                              dense: true,
                                              leading: Icon(
                                                picked
                                                    ? Icons.check_circle_rounded
                                                    : Icons.diamond_outlined,
                                                size: 18,
                                                color: (picked || isPayal)
                                                    ? AdminColors.goldDark
                                                    : AdminColors.muted,
                                              ),
                                              title: Text(
                                                item,
                                                style: TextStyle(
                                                  fontWeight:
                                                      (picked || isPayal)
                                                      ? FontWeight.w700
                                                      : FontWeight.w500,
                                                  color: AdminColors.charcoal,
                                                ),
                                              ),
                                              trailing: isPayal
                                                  ? const Text(
                                                      'Popular',
                                                      style: TextStyle(
                                                        fontSize: 10.5,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: AdminColors
                                                            .goldDark,
                                                      ),
                                                    )
                                                  : null,
                                              onTap: () => _toggleRequirement(
                                                item,
                                                clearSearch:
                                                    lastToken.isNotEmpty &&
                                                    !picked,
                                              ),
                                            );
                                          }),
                                          if (lastToken.isNotEmpty &&
                                              !exactMatch)
                                            ListTile(
                                              dense: true,
                                              leading: const Icon(
                                                Icons
                                                    .add_circle_outline_rounded,
                                                size: 18,
                                                color: AdminColors.goldDark,
                                              ),
                                              title: Text(
                                                'Add "$searchQuery"',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  color: AdminColors.goldDark,
                                                ),
                                              ),
                                              onTap: () => _toggleRequirement(
                                                searchQuery,
                                                clearSearch: true,
                                                openDropdown: false,
                                              ),
                                            ),
                                        ],
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ],
                          ],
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
                              child: DropdownButtonFormField<String?>(
                                initialValue: teams.any((t) => t.id == _teamId)
                                    ? _teamId
                                    : null,
                                isExpanded: true,
                                isDense: true,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AdminColors.charcoal,
                                ),
                                decoration: const InputDecoration(
                                  hintText: 'Select',
                                  hintStyle: TextStyle(fontSize: 12),
                                  isDense: true,
                                  filled: true,
                                  fillColor: AdminColors.surface,
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                ),
                                items: [
                                  const DropdownMenuItem<String?>(
                                    value: null,
                                    child: Text(
                                      'None',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  ...teams.map(
                                    (t) => DropdownMenuItem<String?>(
                                      value: t.id,
                                      child: Text(
                                        t.name,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ),
                                ],
                                onChanged: (v) {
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
              if (_isEdit && (showBillBtn || canSave))
                Row(
                  children: [
                    if (showBillBtn)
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
                    if (showBillBtn && canSave) const SizedBox(width: 8),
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
                              _saving ? 'Saving...' : 'Save Lead Changes',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                  ],
                )
              else if (!_isEdit && canSave)
                SizedBox(
                  height: 46,
                  child: FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: const Icon(Icons.check_circle_outline_rounded),
                    label: Text(_saving ? 'Saving...' : 'Create Lead'),
                  ),
                ),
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
