import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
import 'lead_audit_screen.dart';
import 'lead_lost_screen.dart';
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
  bool _lostRequested = false;

  bool get _isEdit => widget.existing != null;

  static const int _maxRecentPerRole = 5;
  static const String _recentPrefsKey = 'lead_recent_assignments_v1';
  Map<String, List<String>> _recentByRole = {};

  final Set<String> _expandedBillIds = {};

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
    _loadRecentAssignments();
  }

  Future<void> _loadRecentAssignments() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_recentPrefsKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      final parsed = <String, List<String>>{};
      decoded.forEach((k, v) {
        if (k is String && v is List) {
          parsed[k] = v.map((item) => item.toString()).toList();
        }
      });
      if (mounted) {
        setState(() => _recentByRole = parsed);
      }
    } catch (_) {}
  }

  Future<void> _recordRecent(String roleKey, String? id) async {
    if (id == null || id.trim().isEmpty) return;
    final cleanId = id.trim();
    final current = List<String>.from(_recentByRole[roleKey] ?? const []);
    current.remove(cleanId);
    current.insert(0, cleanId);
    if (current.length > _maxRecentPerRole) {
      current.removeRange(_maxRecentPerRole, current.length);
    }
    _recentByRole[roleKey] = current;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_recentPrefsKey, jsonEncode(_recentByRole));
    } catch (_) {}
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
    final billsState = ref.watch(billsListProvider);
    final linkedBill =
        _isEdit &&
        (billsState.value ?? const []).any(
          (bill) => bill['lead_id'] == widget.existing!.id,
        );
    final canDeleteLead =
        _isEdit &&
        billsState.hasValue &&
        !linkedBill &&
        (admin == null ||
            admin.isAdmin ||
            admin.permissions.canDelete('leads'));
    final canCreateBill =
        admin == null || admin.isAdmin || admin.permissions.canAdd('billing');
    final existingLeadBill = _isEdit
        ? (billsState.value ?? const [])
              .where((b) => b['lead_id'] == widget.existing!.id)
              .firstOrNull
        : null;
    final showBillBtn = existingLeadBill == null && canCreateBill;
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
      List<({String id, String label})> recentItems = const [],
      String? selectedId,
      ValueChanged<String>? onRecentTap,
    }) {
      return Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        decoration: BoxDecoration(
          color: AdminColors.surfaceAlt.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AdminColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SizedBox(
                  width: 118,
                  child: Row(
                    children: [
                      Text(
                        '$step.',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: AdminColors.goldDark,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(icon, size: 16, color: AdminColors.goldDark),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: AdminColors.charcoal,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(child: child),
              ],
            ),
            if (recentItems.isNotEmpty && onRecentTap != null) ...[
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    const Text(
                      'Recent: ',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AdminColors.muted,
                      ),
                    ),
                    ...recentItems.map((item) {
                      final isSelected = item.id == selectedId;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => onRecentTap(item.id),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AdminColors.goldSoft
                                  : AdminColors.surface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isSelected
                                    ? AdminColors.goldDark
                                    : AdminColors.border,
                              ),
                            ),
                            child: Text(
                              item.label,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: isSelected
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: isSelected
                                    ? AdminColors.goldDark
                                    : AdminColors.charcoal,
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ],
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
              hintStyle: TextStyle(fontSize: 13),
              isDense: true,
              filled: true,
              fillColor: AdminColors.surface,
              contentPadding: EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 12,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    selectedLabel ?? 'Select',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: selectedLabel == null
                          ? FontWeight.w400
                          : FontWeight.w700,
                      color: selectedLabel == null
                          ? AdminColors.muted
                          : Colors.black,
                    ),
                  ),
                ),
                const Icon(
                  Icons.arrow_drop_down,
                  size: 22,
                  color: AdminColors.muted,
                ),
              ],
            ),
          ),
        ),
      );
    }

    List<({String id, String label})> recentEmployeesFor(String roleKey) {
      final ids = _recentByRole[roleKey] ?? const [];
      final out = <({String id, String label})>[];
      for (final id in ids) {
        final emp = employees.where((e) => e.id == id).firstOrNull;
        if (emp != null) {
          out.add((id: emp.id, label: emp.fullName));
        }
      }
      return out;
    }

    final recentTeams = <({String id, String label})>[];
    for (final id in _recentByRole['team'] ?? const []) {
      final t = teams.where((x) => x.id == id).firstOrNull;
      if (t != null) {
        recentTeams.add((id: t.id, label: t.name));
      }
    }

    void selectTeam(String? v) {
      final t = teams.where((x) => x.id == v).firstOrNull;
      setState(() {
        _teamId = v;
        _leaderId = t?.leaderId;
      });
      _recordRecent('team', v);
      if (t?.leaderId != null) {
        _recordRecent('incharge', t!.leaderId);
      }
    }

    Widget empSelect(
      int step,
      String roleKey,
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
        recentItems: recentEmployeesFor(roleKey),
        selectedId: val,
        onRecentTap: (id) {
          onCh(id);
          _recordRecent(roleKey, id);
        },
        child: compactSelect(
          selectedLabel: matched?.fullName,
          options: [
            (value: null, label: 'None'),
            ...employees.map((e) => (value: e.id, label: e.fullName)),
          ],
          onSelected: (v) {
            onCh(v);
            _recordRecent(roleKey, v);
          },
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
                              'rm',
                              'RM',
                              Icons.badge_outlined,
                              _rmId,
                              (v) => setState(() => _rmId = v),
                            ),
                            empSelect(
                              2,
                              'receptionist',
                              'Receptionist',
                              Icons.support_agent_outlined,
                              _recId,
                              (v) => setState(() => _recId = v),
                            ),
                            stepContainer(
                              step: 3,
                              label: 'Team',
                              icon: Icons.groups_outlined,
                              recentItems: recentTeams,
                              selectedId: _teamId,
                              onRecentTap: selectTeam,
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
                                onSelected: selectTeam,
                              ),
                            ),
                            empSelect(
                              4,
                              'incharge',
                              'Incharge',
                              Icons.star_outline_rounded,
                              _leaderId,
                              (v) => setState(() => _leaderId = v),
                            ),
                            empSelect(
                              5,
                              'consultant',
                              'Consultant',
                              Icons.record_voice_over_outlined,
                              _consId,
                              (v) => setState(() => _consId = v),
                            ),
                            empSelect(
                              6,
                              'salesman',
                              'Salesman',
                              Icons.person_outline_rounded,
                              _salesId,
                              (v) => setState(() => _salesId = v),
                            ),
                            empSelect(
                              7,
                              'helper',
                              'Helper',
                              Icons.handshake_outlined,
                              _helpId,
                              (v) => setState(() => _helpId = v),
                            ),
                            empSelect(
                              8,
                              'assembler',
                              'Assembler',
                              Icons.build_outlined,
                              _asmId,
                              (v) => setState(() => _asmId = v),
                            ),
                            empSelect(
                              9,
                              'biller',
                              'Biller',
                              Icons.receipt_long_outlined,
                              _billerId,
                              (v) => setState(() => _billerId = v),
                            ),
                            empSelect(
                              10,
                              'cashier',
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
                                      final billItems =
                                          List<Map<String, dynamic>>.from(
                                            b['bill_items'] as List? ??
                                                const [],
                                          );
                                      final totalQty = billItems.fold<double>(
                                        0,
                                        (s, item) => s + _billItemPieces(item),
                                      );
                                      final billerId =
                                          (b['biller_id'] as String? ?? '')
                                              .trim();
                                      final cashierId =
                                          (b['cashier_id'] as String? ?? '')
                                              .trim();
                                      final rawBillerName =
                                          (b['biller_name'] as String? ?? '')
                                              .trim();
                                      final rawCashierName =
                                          (b['cashier_name'] as String? ?? '')
                                              .trim();
                                      final fallbackBillerId =
                                          billerId.isNotEmpty
                                          ? billerId
                                          : (widget.existing?.billerId ?? '')
                                                .trim();
                                      final fallbackCashierId =
                                          cashierId.isNotEmpty
                                          ? cashierId
                                          : (widget.existing?.cashierId ?? '')
                                                .trim();
                                      final billerName =
                                          rawBillerName.isNotEmpty
                                          ? rawBillerName
                                          : (fallbackBillerId.isNotEmpty
                                                ? (employees
                                                          .where(
                                                            (e) =>
                                                                e.id ==
                                                                fallbackBillerId,
                                                          )
                                                          .firstOrNull
                                                          ?.fullName ??
                                                      '')
                                                : '');
                                      final cashierName =
                                          rawCashierName.isNotEmpty
                                          ? rawCashierName
                                          : (fallbackCashierId.isNotEmpty
                                                ? (employees
                                                          .where(
                                                            (e) =>
                                                                e.id ==
                                                                fallbackCashierId,
                                                          )
                                                          .firstOrNull
                                                          ?.fullName ??
                                                      '')
                                                : '');
                                      final payments =
                                          List<Map<String, dynamic>>.from(
                                            b['payments'] as List? ?? const [],
                                          );
                                      final billDate = DateTime.tryParse(
                                        b['bill_date'] as String? ??
                                            b['created_at'] as String? ??
                                            '',
                                      );
                                      final editedDate = DateTime.tryParse(
                                        b['updated_at'] as String? ?? '',
                                      );
                                      final showEditedDate =
                                          editedDate != null &&
                                          (billDate == null ||
                                              editedDate
                                                      .difference(billDate)
                                                      .inSeconds
                                                      .abs() >
                                                  5);

                                      final userName =
                                          (b['edited_by_name'] as String? ??
                                                  b['updated_by_name']
                                                      as String? ??
                                                  b['editor_name'] as String? ??
                                                  billerName)
                                              .trim();
                                      final versions =
                                          BillVersionStore.versionsFor(
                                            b,
                                            fallbackBiller: billerName,
                                            fallbackCashier: cashierName,
                                            fallbackUser: userName,
                                            fallbackQty: totalQty,
                                          );
                                      final billKey =
                                          (b['id'] ?? b['bill_number'] ?? '')
                                              .toString();
                                      final isExpanded = _expandedBillIds
                                          .contains(billKey);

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
                                            InkWell(
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                              onTap: () => _openBillReceiptView(
                                                b,
                                                billerName: billerName,
                                                cashierName: cashierName,
                                                employees: employees,
                                                teams: teams,
                                              ),
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    children: [
                                                      Expanded(
                                                        child: Text(
                                                          'Bill no ${b['bill_number'] ?? 'Bill'}${billDate != null ? '  Dt.${_fmtNumericDateTime(billDate)}' : ''}',
                                                          style: const TextStyle(
                                                            fontSize: 12.5,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            color: AdminColors
                                                                .charcoal,
                                                          ),
                                                        ),
                                                      ),
                                                      AdminStatusBadge.payment(
                                                        b['payment_status']
                                                                as String? ??
                                                            'unpaid',
                                                      ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 6),
                                                  Builder(
                                                    builder: (_) {
                                                      final qtyText =
                                                          '${totalQty == totalQty.roundToDouble() ? totalQty.round() : totalQty.toStringAsFixed(2)} pc';
                                                      final amtText =
                                                          finalAmt ==
                                                              finalAmt
                                                                  .roundToDouble()
                                                          ? '${finalAmt.round()}'
                                                          : finalAmt
                                                                .toStringAsFixed(
                                                                  2,
                                                                );
                                                      final cols =
                                                          <
                                                            ({
                                                              String header,
                                                              String val,
                                                            })
                                                          >[
                                                            if (totalQty > 0)
                                                              (
                                                                header: 'qyt',
                                                                val: qtyText,
                                                              ),
                                                            (
                                                              header: 'amt',
                                                              val: amtText,
                                                            ),
                                                            if (billerName
                                                                .isNotEmpty)
                                                              (
                                                                header:
                                                                    'biller',
                                                                val: billerName,
                                                              ),
                                                            if (cashierName
                                                                .isNotEmpty)
                                                              (
                                                                header:
                                                                    'cashier',
                                                                val:
                                                                    cashierName,
                                                              ),
                                                            if (userName
                                                                .isNotEmpty)
                                                              (
                                                                header: 'user',
                                                                val: userName,
                                                              ),
                                                          ];
                                                      return Column(
                                                        children: [
                                                          Container(
                                                            color: AdminColors
                                                                .surfaceAlt,
                                                            padding:
                                                                const EdgeInsets.symmetric(
                                                                  horizontal: 4,
                                                                  vertical: 4,
                                                                ),
                                                            child: Row(
                                                              children: cols
                                                                  .map(
                                                                    (
                                                                      c,
                                                                    ) => Expanded(
                                                                      child: Text(
                                                                        c.header,
                                                                        style: const TextStyle(
                                                                          fontSize:
                                                                              11.5,
                                                                          fontWeight:
                                                                              FontWeight.w700,
                                                                          color:
                                                                              AdminColors.charcoal,
                                                                        ),
                                                                      ),
                                                                    ),
                                                                  )
                                                                  .toList(),
                                                            ),
                                                          ),
                                                          Padding(
                                                            padding:
                                                                const EdgeInsets.symmetric(
                                                                  horizontal: 4,
                                                                  vertical: 5,
                                                                ),
                                                            child: Row(
                                                              children: cols
                                                                  .map(
                                                                    (
                                                                      c,
                                                                    ) => Expanded(
                                                                      child: Text(
                                                                        c.val,
                                                                        maxLines:
                                                                            1,
                                                                        overflow:
                                                                            TextOverflow.ellipsis,
                                                                        style: const TextStyle(
                                                                          fontSize:
                                                                              12,
                                                                          fontWeight:
                                                                              FontWeight.w600,
                                                                          color:
                                                                              AdminColors.charcoal,
                                                                        ),
                                                                      ),
                                                                    ),
                                                                  )
                                                                  .toList(),
                                                            ),
                                                          ),
                                                        ],
                                                      );
                                                    },
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const Divider(
                                              height: 8,
                                              thickness: 1.2,
                                              color: AdminColors.charcoal,
                                            ),
                                            InkWell(
                                              onTap: () async {
                                                await Navigator.of(
                                                  context,
                                                ).push(
                                                  MaterialPageRoute(
                                                    builder: (_) =>
                                                        BillVersionsScreen(
                                                          bill: b,
                                                          lead:
                                                              widget.existing!,
                                                          versions: versions,
                                                          onView: () =>
                                                              _openBillReceiptView(
                                                                b,
                                                                billerName:
                                                                    billerName,
                                                                cashierName:
                                                                    cashierName,
                                                                employees:
                                                                    employees,
                                                                teams: teams,
                                                              ),
                                                          onEdited: () =>
                                                              ref.invalidate(
                                                                billsListProvider,
                                                              ),
                                                        ),
                                                  ),
                                                );
                                                ref.invalidate(
                                                  billsListProvider,
                                                );
                                              },
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      vertical: 4,
                                                    ),
                                                child: Row(
                                                  children: [
                                                    Text(
                                                      'versions ${versions.length}',
                                                      style: const TextStyle(
                                                        fontSize: 12.5,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: AdminColors
                                                            .charcoal,
                                                      ),
                                                    ),
                                                    const Spacer(),
                                                    const Icon(
                                                      Icons
                                                          .chevron_right_rounded,
                                                      size: 18,
                                                      color: AdminColors.muted,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                            if (isExpanded) ...[
                                              const Divider(height: 14),
                                              if (showEditedDate)
                                                Builder(
                                                  builder: (_) {
                                                    final ed =
                                                        (b['edited_by_name']
                                                                    as String? ??
                                                                b['updated_by_name']
                                                                    as String? ??
                                                                b['editor_name']
                                                                    as String? ??
                                                                billerName)
                                                            .trim();
                                                    if (ed.isEmpty) {
                                                      return const SizedBox.shrink();
                                                    }
                                                    return Padding(
                                                      padding:
                                                          const EdgeInsets.only(
                                                            bottom: 6,
                                                          ),
                                                      child: Text(
                                                        'Editor: $ed',
                                                        style: const TextStyle(
                                                          fontSize: 11.5,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color: AdminColors
                                                              .charcoal,
                                                        ),
                                                      ),
                                                    );
                                                  },
                                                ),
                                              if (billItems.isNotEmpty) ...[
                                                const Row(
                                                  children: [
                                                    Expanded(
                                                      flex: 4,
                                                      child: Text(
                                                        'Item',
                                                        style: TextStyle(
                                                          fontSize: 11,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color:
                                                              AdminColors.muted,
                                                        ),
                                                      ),
                                                    ),
                                                    Expanded(
                                                      flex: 2,
                                                      child: Text(
                                                        'Price',
                                                        textAlign:
                                                            TextAlign.right,
                                                        style: TextStyle(
                                                          fontSize: 11,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color:
                                                              AdminColors.muted,
                                                        ),
                                                      ),
                                                    ),
                                                    Expanded(
                                                      flex: 2,
                                                      child: Text(
                                                        'Qty',
                                                        textAlign:
                                                            TextAlign.right,
                                                        style: TextStyle(
                                                          fontSize: 11,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color:
                                                              AdminColors.muted,
                                                        ),
                                                      ),
                                                    ),
                                                    Expanded(
                                                      flex: 3,
                                                      child: Text(
                                                        'Amt',
                                                        textAlign:
                                                            TextAlign.right,
                                                        style: TextStyle(
                                                          fontSize: 11,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color:
                                                              AdminColors.muted,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 3),
                                                ...billItems.map((it) {
                                                  final name =
                                                      (it['item_name']
                                                                  as String? ??
                                                              it['variant_name']
                                                                  as String? ??
                                                              'Item')
                                                          .trim();
                                                  final effQ = _billItemPieces(
                                                    it,
                                                  );
                                                  final unit =
                                                      (it['unit'] as String? ??
                                                              'pc')
                                                          .toLowerCase();
                                                  final unitPrice =
                                                      (it['unit_price'] as num?)
                                                          ?.toDouble() ??
                                                      0;
                                                  final lineAmt =
                                                      (it['total_amount']
                                                              as num?)
                                                          ?.toDouble() ??
                                                      (it['final_amount']
                                                              as num?)
                                                          ?.toDouble() ??
                                                      0;
                                                  return Padding(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          vertical: 2,
                                                        ),
                                                    child: Row(
                                                      children: [
                                                        Expanded(
                                                          flex: 4,
                                                          child: Text(
                                                            name,
                                                            style: const TextStyle(
                                                              fontSize: 12,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600,
                                                              color: AdminColors
                                                                  .charcoal,
                                                            ),
                                                          ),
                                                        ),
                                                        Expanded(
                                                          flex: 2,
                                                          child: Text(
                                                            AppFormat.inrExact(
                                                              unitPrice,
                                                            ),
                                                            textAlign:
                                                                TextAlign.right,
                                                            style: const TextStyle(
                                                              fontSize: 11.5,
                                                              color: AdminColors
                                                                  .charcoal,
                                                            ),
                                                          ),
                                                        ),
                                                        Expanded(
                                                          flex: 2,
                                                          child: Text(
                                                            effQ > 0
                                                                ? '${effQ == effQ.roundToDouble() ? effQ.round() : effQ.toStringAsFixed(2)} $unit'
                                                                : '-',
                                                            textAlign:
                                                                TextAlign.right,
                                                            style:
                                                                const TextStyle(
                                                                  fontSize:
                                                                      11.5,
                                                                  color:
                                                                      AdminColors
                                                                          .muted,
                                                                ),
                                                          ),
                                                        ),
                                                        Expanded(
                                                          flex: 3,
                                                          child: Text(
                                                            AppFormat.inrExact(
                                                              lineAmt,
                                                            ),
                                                            textAlign:
                                                                TextAlign.right,
                                                            style: const TextStyle(
                                                              fontSize: 12,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                              color: AdminColors
                                                                  .charcoal,
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  );
                                                }),
                                              ],
                                              const SizedBox(height: 8),
                                              Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.end,
                                                children: [
                                                  OutlinedButton(
                                                    onPressed: () => setState(
                                                      () => _expandedBillIds
                                                          .remove(billKey),
                                                    ),
                                                    style: OutlinedButton.styleFrom(
                                                      minimumSize: const Size(
                                                        76,
                                                        32,
                                                      ),
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 12,
                                                          ),
                                                    ),
                                                    child: const Text(
                                                      'BACK',
                                                      style: TextStyle(
                                                        fontSize: 11.5,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  FilledButton(
                                                    onPressed: () async {
                                                      await Navigator.of(
                                                        context,
                                                      ).push(
                                                        MaterialPageRoute(
                                                          builder: (_) =>
                                                              BillingAdminScreen(
                                                                initialLead: widget
                                                                    .existing!,
                                                                existingBill: b,
                                                              ),
                                                        ),
                                                      );
                                                      ref.invalidate(
                                                        billsListProvider,
                                                      );
                                                    },
                                                    style: FilledButton.styleFrom(
                                                      backgroundColor:
                                                          const Color(
                                                            0xFF3E6E58,
                                                          ),
                                                      minimumSize: const Size(
                                                        76,
                                                        32,
                                                      ),
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 12,
                                                          ),
                                                    ),
                                                    child: const Text(
                                                      'EDIT',
                                                      style: TextStyle(
                                                        fontSize: 11.5,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: Colors.white,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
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
                              label: const Text('Delete Lead'),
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
                                _saving ? 'Saving...' : 'Save Lead',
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
                          label: const Text('Quit'),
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
                              Navigator.of(context)
                                  .push(
                                    MaterialPageRoute(
                                      builder: (_) => BillingAdminScreen(
                                        initialLead: widget.existing,
                                      ),
                                    ),
                                  )
                                  .then(
                                    (_) => ref.invalidate(billsListProvider),
                                  );
                            },
                            icon: const Icon(Icons.receipt_long_outlined),
                            label: const Text('Add Bill'),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (_status == 'lost' ||
                    widget.existing?.hasPendingLostRequest == true ||
                    _lostRequested) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              LeadAuditScreen(lead: widget.existing!),
                        ),
                      ),
                      icon: const Icon(Icons.fact_check_outlined),
                      label: const Text('Audit'),
                    ),
                  ),
                ],
                if (canSave && billsState.hasValue && !linkedBill) ...[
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
                  else if (_status != 'lost' &&
                      !_lostRequested &&
                      widget.existing?.hasPendingLostRequest != true)
                    SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AdminColors.danger,
                          side: const BorderSide(color: AdminColors.danger),
                        ),
                        onPressed: _saving
                            ? null
                            : () {
                                final lead = widget.existing;
                                if (lead == null) return;
                                Navigator.of(context)
                                    .push(
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            LeadLostScreen(lead: lead),
                                      ),
                                    )
                                    .then((_) async {
                                      ref.invalidate(leadsListProvider);
                                      try {
                                        final leads = await ref.read(
                                          leadsListProvider.future,
                                        );
                                        final updated = leads
                                            .where((item) => item.id == lead.id)
                                            .firstOrNull;
                                        if (mounted && updated != null) {
                                          setState(
                                            () => _lostRequested =
                                                updated.status == 'lost' ||
                                                updated.hasPendingLostRequest,
                                          );
                                        }
                                      } catch (_) {
                                        // The next lead refresh will show the saved state.
                                      }
                                    });
                              },
                        icon: const Icon(Icons.cancel_outlined),
                        label: Text(
                          _status == 'lost'
                              ? 'Marked as Lost'
                              : (widget.existing?.hasPendingLostRequest == true
                                    ? 'Lost Pending Admin Approval'
                                    : 'Mark Lost'),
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

  void _openBillReceiptView(
    Map<String, dynamic> b, {
    required String billerName,
    required String cashierName,
    required List<dynamic> employees,
    required List<dynamic> teams,
  }) {
    final lead = widget.existing;
    String empName(String? id) {
      if (id == null || id.isEmpty) return '';
      for (final e in employees) {
        if (e.id == id) return e.fullName as String;
      }
      return '';
    }

    String teamName(String? id) {
      if (id == null || id.isEmpty) return '';
      for (final t in teams) {
        if (t.id == id) return t.name as String;
      }
      return '';
    }

    final payments = List<Map<String, dynamic>>.from(
      b['payments'] as List? ?? const [],
    );
    double sumMethod(String m) => payments.fold<double>(0, (s, p) {
      final pm = (p['method'] as String? ?? '').toLowerCase();
      return pm == m ? s + ((p['amount'] as num?)?.toDouble() ?? 0) : s;
    });
    final rawItems = List<Map<String, dynamic>>.from(
      b['bill_items'] as List? ?? const [],
    );
    final enrichedItems = rawItems.map((it) {
      final sm = (it['salesman_name'] as String? ?? '').trim();
      final hp = (it['helper_name'] as String? ?? '').trim();
      final asm = (it['assembler_name'] as String? ?? '').trim();
      final smId = it['salesman_id'] as String?;
      final hpId = it['helper_id'] as String?;
      final asmId = it['assembler_id'] as String?;
      return <String, dynamic>{
        ...it,
        'salesman_name': sm.isNotEmpty
            ? sm
            : (empName(smId).isNotEmpty
                  ? empName(smId)
                  : (lead?.salesmanName ?? '')),
        'helper_name': hp.isNotEmpty
            ? hp
            : (empName(hpId).isNotEmpty
                  ? empName(hpId)
                  : empName(lead?.helperId)),
        'assembler_name': asm.isNotEmpty
            ? asm
            : (empName(asmId).isNotEmpty
                  ? empName(asmId)
                  : empName(lead?.assemblerId)),
      };
    }).toList();
    final enriched = <String, dynamic>{
      ...b,
      'bill_items': enrichedItems,
      'customer_name':
          (b['customer_name'] as String?)?.trim().isNotEmpty == true
          ? b['customer_name']
          : (lead?.customerName ?? ''),
      'customer_phone':
          (b['customer_phone'] as String?)?.trim().isNotEmpty == true
          ? b['customer_phone']
          : (lead?.customerPhone ?? ''),
      'rm_name': (b['rm_name'] as String?)?.trim().isNotEmpty == true
          ? b['rm_name']
          : (lead?.rmName ?? empName(b['rm_id'] as String? ?? lead?.rmId)),
      'receptionist_name':
          (b['receptionist_name'] as String?)?.trim().isNotEmpty == true
          ? b['receptionist_name']
          : (lead?.receptionistName ??
                empName(
                  b['receptionist_id'] as String? ?? lead?.receptionistId,
                )),
      'consultant_name':
          (b['consultant_name'] as String?)?.trim().isNotEmpty == true
          ? b['consultant_name']
          : (lead?.consultantName ??
                empName(b['consultant_id'] as String? ?? lead?.consultantId)),
      'team_name': (b['team_name'] as String?)?.trim().isNotEmpty == true
          ? b['team_name']
          : (lead?.teamName ?? teamName(lead?.teamId)),
      'incharge_name':
          (b['incharge_name'] as String?)?.trim().isNotEmpty == true
          ? b['incharge_name']
          : (lead?.teamLeaderName ?? empName(lead?.teamLeaderId)),
      'biller_name': billerName,
      'cashier_name': cashierName,
      'cash_amount':
          (b['cash_amount'] as num?)?.toDouble() ?? sumMethod('cash'),
      'upi_amount': (b['upi_amount'] as num?)?.toDouble() ?? sumMethod('upi'),
      'bank_amount':
          (b['bank_amount'] as num?)?.toDouble() ?? sumMethod('bank'),
      'card_amount':
          (b['card_amount'] as num?)?.toDouble() ?? sumMethod('card'),
    };
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => _BillReceiptViewScreen(bill: enriched)),
    );
  }
}

class BillVersionsScreen extends StatefulWidget {
  final Map<String, dynamic> bill;
  final LeadModel lead;
  final List<BillVersionEntry> versions;
  final VoidCallback? onView;
  final VoidCallback onEdited;

  const BillVersionsScreen({
    super.key,
    required this.bill,
    required this.lead,
    required this.versions,
    this.onView,
    required this.onEdited,
  });

  @override
  State<BillVersionsScreen> createState() => BillVersionsScreenState();
}

class BillVersionsScreenState extends State<BillVersionsScreen> {
  @override
  Widget build(BuildContext context) {
    final reversed = widget.versions.reversed.toList();
    final billNo = '${widget.bill['bill_number'] ?? 'Bill'}';
    return Scaffold(
      backgroundColor: AdminColors.background,
      appBar: AppBar(
        backgroundColor: AdminColors.surfaceAlt,
        title: Text(
          'Bill $billNo Versions',
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: AdminColors.charcoal,
          ),
        ),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        itemCount: reversed.length,
        itemBuilder: (ctx, i) {
          final v = reversed[i];
          final prev = i + 1 < reversed.length ? reversed[i + 1] : null;
          final qStr = v.qty == v.qty.roundToDouble()
              ? '${v.qty.round()}'
              : v.qty.toStringAsFixed(2);
          final prevQStr = prev == null
              ? ''
              : (prev.qty == prev.qty.roundToDouble()
                    ? '${prev.qty.round()}'
                    : prev.qty.toStringAsFixed(2));
          final amtDiff = prev == null ? 0.0 : (v.amount - prev.amount);
          final amtChanged = prev != null && amtDiff.abs() >= 0.01;
          final qtyChanged = prev != null && (v.qty - prev.qty).abs() >= 0.005;

          String itemKey(Map<String, dynamic> it) {
            final vid = (it['variant_id'] as String? ?? '').trim();
            final nm =
                (it['item_name'] as String? ??
                        it['variant_name'] as String? ??
                        '')
                    .trim()
                    .toLowerCase();
            return vid.isNotEmpty ? '$vid|$nm' : nm;
          }

          double itemAmt(Map<String, dynamic> it) =>
              (it['total_amount'] as num?)?.toDouble() ??
              (it['final_amount'] as num?)?.toDouble() ??
              0;

          final prevByKey = <String, Map<String, dynamic>>{};
          if (prev != null) {
            for (final pit in prev.items) {
              prevByKey[itemKey(pit)] = pit;
            }
          }
          final curKeys = <String>{for (final cit in v.items) itemKey(cit)};
          final removedItems = prev == null
              ? const <Map<String, dynamic>>[]
              : prev.items
                    .where((pit) => !curKeys.contains(itemKey(pit)))
                    .toList();

          Widget diffBadge(String text, Color bg, Color fg) => Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: fg.withValues(alpha: 0.35)),
            ),
            child: Text(
              text,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: fg,
              ),
            ),
          );

          final versionBill = <String, dynamic>{
            ...widget.bill,
            'bill_date': AppFormat.istIso(v.timestamp),
            'final_amount': v.amount,
            if (v.billerName.isNotEmpty) 'biller_name': v.billerName,
            if (v.cashierName.isNotEmpty) 'cashier_name': v.cashierName,
            if (v.items.isNotEmpty) 'bill_items': v.items,
          };

          return InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => BillingAdminScreen(
                    initialLead: widget.lead,
                    existingBill: versionBill,
                    viewOnly: true,
                  ),
                ),
              );
            },
            child: Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: AdminColors.surface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AdminColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        Text(
                          'version ${v.version}',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: AdminColors.charcoal,
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (prev == null)
                          diffBadge(
                            'CREATED',
                            const Color(0xFFE8F5E9),
                            const Color(0xFF2E7D32),
                          )
                        else if (i == 0)
                          diffBadge(
                            'LATEST',
                            AdminColors.goldSoft,
                            AdminColors.goldDark,
                          ),
                        const Spacer(),
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: AdminColors.muted,
                        ),
                      ],
                    ),
                  ),
                Container(
                  width: double.infinity,
                  color: AdminColors.surfaceAlt,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  child: Text(
                    '${_fmtNumericDateTime(v.timestamp)}  A=${v.amount.toStringAsFixed(2)}, Q=${qStr}pc${v.userName.isNotEmpty ? '  ${v.userName}' : ''}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AdminColors.charcoal,
                    ),
                  ),
                ),
                if (amtChanged || qtyChanged)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        if (amtChanged)
                          diffBadge(
                            'Amt: ${prev.amount.toStringAsFixed(0)} → ${v.amount.toStringAsFixed(0)} (${amtDiff > 0 ? '+' : ''}${amtDiff.toStringAsFixed(0)})',
                            const Color(0xFFFFF8D6),
                            const Color(0xFF9A6700),
                          ),
                        if (qtyChanged)
                          diffBadge(
                            'Qty: ${prevQStr}pc → ${qStr}pc',
                            const Color(0xFFE3F2FD),
                            const Color(0xFF1565C0),
                          ),
                      ],
                    ),
                  ),
                if (v.items.isNotEmpty || removedItems.isNotEmpty) ...[
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      children: [
                        const Row(
                          children: [
                            Expanded(
                              flex: 4,
                              child: Text(
                                'Item',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AdminColors.muted,
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: Text(
                                'Price',
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AdminColors.muted,
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: Text(
                                'Qty',
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AdminColors.muted,
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: Text(
                                'Amt',
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AdminColors.muted,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        ...v.items.map((it) {
                          final name =
                              (it['item_name'] as String? ??
                                      it['variant_name'] as String? ??
                                      'Item')
                                  .trim();
                          final price =
                              (it['unit_price'] as num?)?.toDouble() ?? 0;
                          final effQ = _billItemPieces(it);
                          final unit = (it['unit'] as String? ?? 'pc')
                              .toLowerCase();
                          final amt = itemAmt(it);

                          final prevIt = prev == null
                              ? null
                              : prevByKey[itemKey(it)];
                          final isAdded = prev != null && prevIt == null;
                          final prevPrice = prevIt == null
                              ? price
                              : ((prevIt['unit_price'] as num?)?.toDouble() ??
                                    0);
                          final prevEffQ = prevIt == null
                              ? effQ
                              : _billItemPieces(prevIt);
                          final prevAmt = prevIt == null
                              ? amt
                              : itemAmt(prevIt);
                          final priceChanged =
                              prevIt != null &&
                              (price - prevPrice).abs() >= 0.01;
                          final itemQtyChanged =
                              prevIt != null &&
                              (effQ - prevEffQ).abs() >= 0.005;
                          final itemAmtChanged =
                              prevIt != null && (amt - prevAmt).abs() >= 0.01;
                          final isModified =
                              priceChanged || itemQtyChanged || itemAmtChanged;

                          final rowBg = isAdded
                              ? const Color(0xFFE8F5E9)
                              : (isModified
                                    ? const Color(0xFFFFF8D6)
                                    : Colors.transparent);

                          String fQ(double q) => q == q.roundToDouble()
                              ? '${q.round()}'
                              : q.toStringAsFixed(2);

                          return Container(
                            margin: const EdgeInsets.symmetric(vertical: 1.5),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: rowBg,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 4,
                                  child: Wrap(
                                    spacing: 4,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(
                                        name,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      if (isAdded)
                                        const Text(
                                          '+ADDED',
                                          style: TextStyle(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w800,
                                            color: Color(0xFF2E7D32),
                                          ),
                                        )
                                      else if (isModified)
                                        const Text(
                                          'EDITED',
                                          style: TextStyle(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w800,
                                            color: Color(0xFF9A6700),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    priceChanged
                                        ? '${prevPrice.toStringAsFixed(0)}→${price.toStringAsFixed(0)}'
                                        : AppFormat.inrExact(price),
                                    textAlign: TextAlign.right,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: priceChanged
                                          ? FontWeight.w800
                                          : FontWeight.w500,
                                      color: priceChanged
                                          ? const Color(0xFF9A6700)
                                          : AdminColors.charcoal,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    itemQtyChanged
                                        ? '${fQ(prevEffQ)}→${fQ(effQ)}$unit'
                                        : '${fQ(effQ)} $unit',
                                    textAlign: TextAlign.right,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: itemQtyChanged
                                          ? FontWeight.w800
                                          : FontWeight.w500,
                                      color: itemQtyChanged
                                          ? const Color(0xFF1565C0)
                                          : AdminColors.muted,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 3,
                                  child: Text(
                                    itemAmtChanged
                                        ? '${prevAmt.toStringAsFixed(0)}→${amt.toStringAsFixed(0)}'
                                        : AppFormat.inrExact(amt),
                                    textAlign: TextAlign.right,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: itemAmtChanged
                                          ? const Color(0xFF9A6700)
                                          : AdminColors.charcoal,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                        ...removedItems.map((it) {
                          final name =
                              (it['item_name'] as String? ??
                                      it['variant_name'] as String? ??
                                      'Item')
                                  .trim();
                          final effQ = _billItemPieces(it);
                          final unit = (it['unit'] as String? ?? 'pc')
                              .toLowerCase();
                          final amt = itemAmt(it);
                          return Container(
                            margin: const EdgeInsets.symmetric(vertical: 1.5),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFEBEE),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 6,
                                  child: Wrap(
                                    spacing: 4,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(
                                        name,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          decoration:
                                              TextDecoration.lineThrough,
                                          color: Color(0xFFC62828),
                                        ),
                                      ),
                                      const Text(
                                        'REMOVED',
                                        style: TextStyle(
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFFC62828),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    '${effQ == effQ.roundToDouble() ? effQ.round() : effQ.toStringAsFixed(2)} $unit',
                                    textAlign: TextAlign.right,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFFC62828),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 3,
                                  child: Text(
                                    AppFormat.inrExact(amt),
                                    textAlign: TextAlign.right,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      decoration: TextDecoration.lineThrough,
                                      color: Color(0xFFC62828),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          decoration: const BoxDecoration(
            color: AdminColors.surface,
            border: Border(top: BorderSide(color: AdminColors.border)),
          ),
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AdminColors.charcoal),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      'BACK',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AdminColors.charcoal,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: FilledButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => BillingAdminScreen(
                            initialLead: widget.lead,
                            existingBill: widget.bill,
                            viewOnly: true,
                          ),
                        ),
                      );
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF3E6E58),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      'VIEW',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _fmtNumericDateTime(DateTime dt) {
  final local = dt.toLocal();
  final dd = local.day.toString().padLeft(2, '0');
  final mm = local.month.toString().padLeft(2, '0');
  final yy = (local.year % 100).toString().padLeft(2, '0');
  final h12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final hh = h12.toString().padLeft(2, '0');
  final min = local.minute.toString().padLeft(2, '0');
  final ampm = local.hour >= 12 ? 'pm' : 'am';
  return '$dd/$mm/$yy $hh.$min $ampm';
}

double _billItemPieces(Map<String, dynamic> it) {
  final pc = (it['piece_count'] as num?)?.toDouble() ?? 0;
  if (pc > 0) return pc;
  final unit = (it['unit'] as String? ?? 'pc').trim().toLowerCase();
  if (unit == 'gr' || unit == 'gm') return 1;
  final q = (it['quantity'] as num?)?.toDouble() ?? 0;
  return q > 0 ? q : 1;
}

class _BillReceiptViewScreen extends StatelessWidget {
  final Map<String, dynamic> bill;
  const _BillReceiptViewScreen({required this.bill});

  @override
  Widget build(BuildContext context) {
    final billNo = '${bill['bill_number'] ?? '-'}';
    final custName = (bill['customer_name'] as String? ?? '').trim();
    final custPhone = (bill['customer_phone'] as String? ?? '').trim();
    final notes = (bill['notes'] as String? ?? '').trim();

    String extractTag(String prefix) {
      for (final part in notes.split('|')) {
        final t = part.trim();
        if (t.toLowerCase().startsWith(prefix.toLowerCase())) {
          return t.substring(prefix.length).trim();
        }
      }
      return '';
    }

    final address = (bill['address'] as String? ?? '').trim().isNotEmpty
        ? (bill['address'] as String).trim()
        : extractTag('Address:');
    final state = (bill['state'] as String? ?? '').trim().isNotEmpty
        ? (bill['state'] as String).trim()
        : extractTag('State:');
    final gstNo = (bill['gstin'] as String? ?? '').trim().isNotEmpty
        ? (bill['gstin'] as String).trim()
        : extractTag('GSTIN:');
    final promiseDate =
        (bill['promise_date'] as String? ?? '').trim().isNotEmpty
        ? (bill['promise_date'] as String).trim()
        : extractTag('Promise Date:');

    final billDt =
        DateTime.tryParse(bill['bill_date'] as String? ?? '') ??
        DateTime.tryParse(bill['created_at'] as String? ?? '') ??
        DateTime.now();
    final local = billDt.toLocal();
    final dateStr =
        '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${(local.year % 100).toString().padLeft(2, '0')}';

    final items = List<Map<String, dynamic>>.from(
      bill['bill_items'] as List? ?? const [],
    );
    final finalAmt = (bill['final_amount'] as num?)?.toDouble() ?? 0;
    final upiAmt = (bill['upi_amount'] as num?)?.toDouble() ?? 0;
    final cashAmt = (bill['cash_amount'] as num?)?.toDouble() ?? 0;
    final bankAmt = (bill['bank_amount'] as num?)?.toDouble() ?? 0;
    final cardAmt = (bill['card_amount'] as num?)?.toDouble() ?? 0;
    final paidAmt =
        (bill['paid_amount'] as num?)?.toDouble() ??
        (upiAmt + cashAmt + bankAmt + cardAmt);
    final balanceDue = (finalAmt - paidAmt).clamp(0.0, double.infinity);
    final savedAmt =
        (bill['total_discount'] as num?)?.toDouble() ??
        items.fold<double>(
          0,
          (s, it) => s + ((it['discount_amount'] as num?)?.toDouble() ?? 0),
        );
    final billerName = (bill['biller_name'] as String? ?? '').trim();
    final cashierName = (bill['cashier_name'] as String? ?? '').trim();

    Widget kvLine(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 86,
            child: Text(
              label,
              style: const TextStyle(fontSize: 12.5, color: Colors.black87),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: Colors.black,
              ),
            ),
          ),
        ],
      ),
    );

    Widget rightStat(
      String label,
      String value, {
      bool bold = false,
    }) => Container(
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Color(0xFFBDBDBD), width: 0.7),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: const BoxDecoration(
                border: Border(
                  right: BorderSide(color: Color(0xFF757575), width: 0.8),
                ),
              ),
              child: Text(
                label,
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
                  color: Colors.black,
                ),
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              child: Text(
                value,
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                  color: Colors.black,
                ),
              ),
            ),
          ),
        ],
      ),
    );

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: AdminColors.background,
        appBar: AppBar(
          backgroundColor: AdminColors.surfaceAlt,
          title: Text(
            'Bill $billNo (View Only)',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AdminColors.charcoal,
            ),
          ),
          bottom: const TabBar(
            indicatorColor: AdminColors.goldDark,
            labelColor: AdminColors.charcoal,
            unselectedLabelColor: AdminColors.muted,
            labelStyle: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
            tabs: [
              Tab(text: 'Receipt'),
              Tab(text: 'Cart Items'),
              Tab(text: 'Summary'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            InteractiveViewer(
              minScale: 0.8,
              maxScale: 4.0,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AdminColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'subhash jewellers',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: Colors.black,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'scf 31-32 sector 8.b inner market chandigarh',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Colors.black,
                        ),
                      ),
                      const Text(
                        'ph 7087140688',
                        style: TextStyle(fontSize: 12, color: Colors.black87),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const SizedBox(
                                width: 86,
                                child: Text(
                                  'date',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: Colors.black87,
                                  ),
                                ),
                              ),
                              Text(
                                dateStr,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.black,
                                ),
                              ),
                            ],
                          ),
                          Text(
                            'V.no $billNo',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.black,
                            ),
                          ),
                        ],
                      ),
                      if (custName.isNotEmpty) kvLine('buyer', custName),
                      if (custPhone.isNotEmpty) kvLine('mobile no', custPhone),
                      if (address.isNotEmpty) kvLine('address', address),
                      if (state.isNotEmpty && state != '0')
                        kvLine('state', state),
                      if (gstNo.isNotEmpty) kvLine('gst no', gstNo),
                      const SizedBox(height: 16),
                      if (items.isNotEmpty) ...[
                        // Table Header: ITEM | QTY | AMT | +/- | SUM | GST | AMT
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF2F2F2),
                            border: Border.all(color: const Color(0xFFBDBDBD)),
                          ),
                          child: const Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    flex: 15,
                                    child: Text(
                                      'ITEM',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.black,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 8,
                                    child: Text(
                                      'QTY',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.black,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 11,
                                    child: Text(
                                      'AMT',
                                      textAlign: TextAlign.right,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.black,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 10,
                                    child: Text(
                                      '+/-',
                                      textAlign: TextAlign.right,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.black,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 11,
                                    child: Text(
                                      'SUM',
                                      textAlign: TextAlign.right,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.black,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 10,
                                    child: Text(
                                      'GST',
                                      textAlign: TextAlign.right,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.black,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 12,
                                    child: Text(
                                      'AMT',
                                      textAlign: TextAlign.right,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.black,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: 2),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Salesman',
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        color: Colors.black54,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Text(
                                      'Helper',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        color: Colors.black54,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Text(
                                      'Assembler',
                                      textAlign: TextAlign.right,
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        color: Colors.black54,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        for (var idx = 0; idx < items.length; idx++)
                          Builder(
                            builder: (_) {
                              final it = items[idx];
                              final itemName =
                                  (it['item_name'] as String? ?? 'Item').trim();
                              final varName =
                                  (it['variant_name'] as String? ?? '').trim();
                              final note = (it['notes'] as String? ?? '')
                                  .trim();
                              final qty =
                                  (it['quantity'] as num?)?.toDouble() ?? 1;
                              final effQty = _billItemPieces(it);
                              final unitShort = (it['unit'] as String? ?? 'pc')
                                  .trim()
                                  .toLowerCase();
                              final rate =
                                  (it['unit_price'] as num?)?.toDouble() ?? 0;
                              final gross =
                                  (it['gross_amount'] as num?)?.toDouble() ??
                                  (rate * qty);
                              final discPct =
                                  (it['discount_percent'] as num?)
                                      ?.toDouble() ??
                                  0;
                              final discAmt =
                                  (it['discount_amount'] as num?)?.toDouble() ??
                                  0;
                              final vaAmt =
                                  (it['value_addition_amount'] as num?)
                                      ?.toDouble() ??
                                  0;
                              final taxable =
                                  (it['taxable_amount'] as num?)?.toDouble() ??
                                  (gross + vaAmt - discAmt);
                              final gstAmt =
                                  (it['gst_amount'] as num?)?.toDouble() ?? 0;
                              final finalLine =
                                  (it['final_amount'] as num?)?.toDouble() ??
                                  (it['total_amount'] as num?)?.toDouble() ??
                                  (taxable + gstAmt);
                              final rOff = (gross + vaAmt - discAmt) - taxable;
                              final salesman =
                                  (it['salesman_name'] as String? ?? '').trim();
                              final helper =
                                  (it['helper_name'] as String? ?? '').trim();
                              final assembler =
                                  (it['assembler_name'] as String? ?? '')
                                      .trim();

                              String fmtShort(double v) =>
                                  v == v.roundToDouble()
                                  ? v.round().toString()
                                  : v.toStringAsFixed(2);

                              const plainStyle = TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: Colors.black87,
                              );
                              final breakdownSpans = <InlineSpan>[];
                              if (discAmt > 0.005) {
                                breakdownSpans.add(
                                  TextSpan(
                                    text: discPct > 0
                                        ? '-${fmtShort(discPct)}%(${fmtShort(discAmt)}) '
                                        : '-${fmtShort(discAmt)} ',
                                    style: plainStyle,
                                  ),
                                );
                              }
                              if (vaAmt > 0.005) {
                                breakdownSpans.add(
                                  TextSpan(
                                    text: '+VA${fmtShort(vaAmt)} ',
                                    style: plainStyle,
                                  ),
                                );
                              }
                              if (rOff.abs() > 0.05) {
                                breakdownSpans.add(
                                  TextSpan(
                                    text: rOff > 0
                                        ? '-R.off${fmtShort(rOff)}'
                                        : '+R.off${fmtShort(rOff.abs())}',
                                    style: plainStyle,
                                  ),
                                );
                              }

                              final delta = vaAmt - discAmt;
                              final perPcBase =
                                  (gross + vaAmt) / (effQty <= 0 ? 1 : effQty);
                              final catName =
                                  (it['category_name'] as String? ?? '')
                                      .trim()
                                      .toUpperCase();
                              final prevCatName = idx > 0
                                  ? (items[idx - 1]['category_name']
                                                as String? ??
                                            '')
                                        .trim()
                                        .toUpperCase()
                                  : '';
                              final showCatHdr =
                                  catName.isNotEmpty && catName != prevCatName;
                              final hsn = (it['hsn_code'] as String? ?? '')
                                  .trim();
                              final gstPct =
                                  (it['gst_percent'] as num?)?.toDouble() ?? 0;

                              final subLabel = [
                                if (varName.isNotEmpty) varName,
                                if (note.isNotEmpty) note,
                              ].join(' · ');

                              return Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 6,
                                ),
                                decoration: const BoxDecoration(
                                  border: Border(
                                    left: BorderSide(color: Color(0xFFBDBDBD)),
                                    right: BorderSide(color: Color(0xFFBDBDBD)),
                                    bottom: BorderSide(
                                      color: Color(0xFFE0E0E0),
                                    ),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (showCatHdr)
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 3,
                                        ),
                                        child: Text(
                                          'CATEGORY : $catName${hsn.isNotEmpty ? '  HSN $hsn' : ''}${gstPct > 0 ? '  GST ${fmtShort(gstPct)}%' : ''}',
                                          style: const TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.black54,
                                          ),
                                        ),
                                      ),
                                    Text.rich(
                                      TextSpan(
                                        children: [
                                          TextSpan(
                                            text:
                                                '${idx + 1}>${itemName.toUpperCase()} ',
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w800,
                                              color: Colors.black,
                                            ),
                                          ),
                                          TextSpan(
                                            text:
                                                '@${fmtShort(rate)}${vaAmt > 0.005 ? ' +VA${fmtShort(vaAmt)}' : ''} =${fmtShort(rate + (vaAmt / (effQty <= 0 ? 1 : effQty)))}',
                                            style: const TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w600,
                                              color: Colors.black87,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (unitShort == 'gr' ||
                                        unitShort == 'gm' ||
                                        breakdownSpans.isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 1),
                                        child: Text.rich(
                                          TextSpan(
                                            style: plainStyle,
                                            children: [
                                              if (unitShort == 'gr' ||
                                                  unitShort == 'gm')
                                                TextSpan(
                                                  text:
                                                      'x${fmtShort(qty)}$unitShort =${taxable.toStringAsFixed(1)} ',
                                                ),
                                              ...breakdownSpans,
                                            ],
                                          ),
                                        ),
                                      ),
                                    if (subLabel.isNotEmpty) ...[
                                      const SizedBox(height: 1),
                                      Text(
                                        subLabel,
                                        style: const TextStyle(
                                          fontSize: 10,
                                          color: Colors.black45,
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 3),
                                    Row(
                                      children: [
                                        Expanded(
                                          flex: 15,
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            alignment: Alignment.centerLeft,
                                            child: Text(
                                              perPcBase.toStringAsFixed(2),
                                              style: const TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w800,
                                                color: Colors.black,
                                              ),
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          flex: 8,
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            alignment: Alignment.center,
                                            child: Text(
                                              'X ${fmtShort(effQty)} PC',
                                              style: const TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w700,
                                                color: Colors.black,
                                              ),
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          flex: 11,
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            alignment: Alignment.centerRight,
                                            child: Text(
                                              '=${(gross + vaAmt).toStringAsFixed(0)}',
                                              style: const TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w800,
                                                color: Colors.black,
                                              ),
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          flex: 10,
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            alignment: Alignment.centerRight,
                                            child: Text(
                                              delta < 0
                                                  ? delta.toStringAsFixed(0)
                                                  : '+${delta.toStringAsFixed(0)}',
                                              style: const TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w700,
                                                color: Colors.black54,
                                              ),
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          flex: 11,
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            alignment: Alignment.centerRight,
                                            child: Text(
                                              '=${taxable.toStringAsFixed(1)}',
                                              style: const TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w800,
                                                color: Colors.black,
                                              ),
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          flex: 10,
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            alignment: Alignment.centerRight,
                                            child: Text(
                                              '+${gstAmt.toStringAsFixed(1)}',
                                              style: const TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w800,
                                                color: Colors.black,
                                              ),
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          flex: 12,
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            alignment: Alignment.centerRight,
                                            child: Text(
                                              '=${finalLine.round()}',
                                              style: const TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w900,
                                                color: Colors.black,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (salesman.isNotEmpty ||
                                        helper.isNotEmpty ||
                                        assembler.isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              salesman.isEmpty ? '-' : salesman,
                                              style: const TextStyle(
                                                fontSize: 10,
                                                color: Colors.black54,
                                              ),
                                            ),
                                          ),
                                          Expanded(
                                            child: Text(
                                              helper.isEmpty ? '-' : helper,
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                fontSize: 10,
                                                color: Colors.black54,
                                              ),
                                            ),
                                          ),
                                          Expanded(
                                            child: Text(
                                              assembler.isEmpty
                                                  ? '-'
                                                  : assembler,
                                              textAlign: TextAlign.right,
                                              style: const TextStyle(
                                                fontSize: 10,
                                                color: Colors.black54,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              );
                            },
                          ),
                        // Table Footer Totals Row
                        Builder(
                          builder: (_) {
                            double pcOnlyCount = 0;
                            double gramItemPcs = 0;
                            double totalGrams = 0;
                            for (final it in items) {
                              final unit = (it['unit'] as String? ?? '')
                                  .trim()
                                  .toLowerCase();
                              final wt =
                                  (it['weight_grams'] as num?)?.toDouble() ?? 0;
                              final qty =
                                  (it['quantity'] as num?)?.toDouble() ?? 0;
                              final isGram =
                                  unit == 'gr' || unit == 'gm' || wt > 0;
                              final pcs = _billItemPieces(it);
                              if (isGram) {
                                gramItemPcs += pcs;
                                totalGrams += wt > 0 ? wt : qty;
                              } else {
                                pcOnlyCount += pcs;
                              }
                            }
                            final totQty = pcOnlyCount + gramItemPcs;
                            String fmtShortQty(double v) =>
                                (v - v.roundToDouble()).abs() < 0.005
                                ? v.round().toString()
                                : v.toStringAsFixed(1);
                            final String qLabel;
                            if (pcOnlyCount > 0 && gramItemPcs > 0) {
                              qLabel =
                                  '${fmtShortQty(pcOnlyCount)} pc +${fmtShortQty(gramItemPcs)} pc (${fmtShortQty(totalGrams)}gr)= ${fmtShortQty(totQty)} pc';
                            } else if (gramItemPcs > 0) {
                              qLabel =
                                  '${fmtShortQty(gramItemPcs)} pc (${fmtShortQty(totalGrams)}gr)';
                            } else {
                              qLabel = '${fmtShortQty(totQty)} pc';
                            }
                            final totGross = items.fold<double>(0, (s, it) {
                              final q =
                                  (it['quantity'] as num?)?.toDouble() ?? 1;
                              final r =
                                  (it['unit_price'] as num?)?.toDouble() ?? 0;
                              return s +
                                  ((it['gross_amount'] as num?)?.toDouble() ??
                                      r * q);
                            });
                            final totDisc = items.fold<double>(
                              0,
                              (s, it) =>
                                  s +
                                  ((it['discount_amount'] as num?)
                                          ?.toDouble() ??
                                      0),
                            );
                            final totVa = items.fold<double>(
                              0,
                              (s, it) =>
                                  s +
                                  ((it['value_addition_amount'] as num?)
                                          ?.toDouble() ??
                                      0),
                            );
                            final totDelta = totVa - totDisc;
                            final totTaxable = items.fold<double>(
                              0,
                              (s, it) =>
                                  s +
                                  ((it['taxable_amount'] as num?)?.toDouble() ??
                                      0),
                            );
                            final totGst = items.fold<double>(
                              0,
                              (s, it) =>
                                  s +
                                  ((it['gst_amount'] as num?)?.toDouble() ?? 0),
                            );
                            final totFinal = items.fold<double>(
                              0,
                              (s, it) =>
                                  s +
                                  ((it['final_amount'] as num?)?.toDouble() ??
                                      (it['total_amount'] as num?)
                                          ?.toDouble() ??
                                      0),
                            );
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF2F2F2),
                                border: Border.all(
                                  color: const Color(0xFF757575),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    flex: 23,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        qLabel,
                                        textAlign: TextAlign.left,
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.black,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 11,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerRight,
                                      child: Text(
                                        (totGross + totVa).toStringAsFixed(0),
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 10,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerRight,
                                      child: Text(
                                        totDelta < 0
                                            ? totDelta.toStringAsFixed(1)
                                            : (totDelta > 0
                                                  ? '+${totDelta.toStringAsFixed(1)}'
                                                  : '0'),
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 11,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerRight,
                                      child: Text(
                                        '=${totTaxable.toStringAsFixed(1)}',
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 10,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerRight,
                                      child: Text(
                                        '+${totGst.toStringAsFixed(1)}',
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 12,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerRight,
                                      child: Text(
                                        '=${totFinal.round()}',
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 12),
                      ],
                      Align(
                        alignment: Alignment.centerRight,
                        child: Container(
                          width: 240,
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: const Color(0xFF757575),
                              width: 0.9,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              rightStat(
                                '',
                                finalAmt.toStringAsFixed(0),
                                bold: true,
                              ),
                              if (upiAmt > 0)
                                rightStat('upi', upiAmt.toStringAsFixed(0)),
                              if (cashAmt > 0)
                                rightStat('cash', cashAmt.toStringAsFixed(0)),
                              if (bankAmt > 0)
                                rightStat('bank', bankAmt.toStringAsFixed(0)),
                              if (cardAmt > 0)
                                rightStat('card', cardAmt.toStringAsFixed(0)),
                              Builder(
                                builder: (_) {
                                  final modes = <String>[
                                    if (cashAmt > 0) 'CASH',
                                    if (upiAmt > 0) 'UPI',
                                    if (bankAmt > 0) 'BANK',
                                    if (cardAmt > 0) 'CARD',
                                  ];
                                  if (modes.isEmpty) {
                                    return const SizedBox.shrink();
                                  }
                                  return rightStat(
                                    'payment type',
                                    modes.join(' / '),
                                  );
                                },
                              ),
                              rightStat(
                                'balance',
                                balanceDue.toStringAsFixed(0),
                              ),
                              if (promiseDate.isNotEmpty)
                                rightStat('promise date', promiseDate),
                              if (billerName.isNotEmpty)
                                rightStat('biller', billerName),
                              if (cashierName.isNotEmpty)
                                rightStat('cashier', cashierName),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      if (savedAmt.round() > 0) ...[
                        Center(
                          child: Text(
                            'you saved = ${savedAmt.toStringAsFixed(0)}',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: Colors.black,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                      ],
                      const Center(
                        child: Text(
                          'thanks for shopping',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: Colors.black87,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'terms & conditions',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          decoration: TextDecoration.underline,
                          color: Colors.black,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'goods once sold will not be taken back',
                        style: TextStyle(fontSize: 11, color: Colors.black87),
                      ),
                      const Text(
                        'all disputes are subject to chandigarh jurisdiction only',
                        style: TextStyle(fontSize: 11, color: Colors.black87),
                      ),
                      const Text(
                        'no guarantee, no warranty, no return, no exchange, no repair',
                        style: TextStyle(fontSize: 11, color: Colors.black87),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Tab 2: Read-only Cart Items View
            ListView(
              padding: const EdgeInsets.all(12),
              children: [
                if (items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(
                      child: Text(
                        'No items in this bill',
                        style: TextStyle(color: AdminColors.muted),
                      ),
                    ),
                  ),
                for (var idx = 0; idx < items.length; idx++)
                  Builder(
                    builder: (_) {
                      final it = items[idx];
                      final catName = (it['category_name'] as String? ?? '')
                          .trim();
                      final itemName = (it['item_name'] as String? ?? 'Item')
                          .trim();
                      final varName = (it['variant_name'] as String? ?? '')
                          .trim();
                      final qty = (it['quantity'] as num?)?.toDouble() ?? 0;
                      final unit = (it['unit'] as String? ?? 'PC')
                          .toUpperCase();
                      final rate = (it['unit_price'] as num?)?.toDouble() ?? 0;
                      final disc =
                          (it['discount_amount'] as num?)?.toDouble() ?? 0;
                      final va =
                          (it['value_addition_amount'] as num?)?.toDouble() ??
                          0;
                      final gst = (it['gst_amount'] as num?)?.toDouble() ?? 0;
                      final total =
                          (it['final_amount'] as num?)?.toDouble() ??
                          (it['total_amount'] as num?)?.toDouble() ??
                          0;
                      final note = (it['notes'] as String? ?? '').trim();
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AdminColors.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AdminColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${idx + 1}> $itemName${varName.isNotEmpty ? ' ($varName)' : ''}',
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: AdminColors.charcoal,
                              ),
                            ),
                            if (catName.isNotEmpty)
                              Text(
                                catName,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AdminColors.muted,
                                ),
                              ),
                            const Divider(height: 12),
                            kvLine('Rate', AppFormat.inrExact(rate)),
                            kvLine('Qty', '$qty $unit'),
                            if (disc > 0)
                              kvLine(
                                'Less / Disc',
                                '-${AppFormat.inrExact(disc)}',
                              ),
                            if (va > 0)
                              kvLine('VA', '+${AppFormat.inrExact(va)}'),
                            if (gst > 0)
                              kvLine('GST', '+${AppFormat.inrExact(gst)}'),
                            kvLine('Total', AppFormat.inrExact(total)),
                            if (note.isNotEmpty) kvLine('Notes', note),
                          ],
                        ),
                      );
                    },
                  ),
              ],
            ),
            // Tab 3: Read-only Bill Summary View
            ListView(
              padding: const EdgeInsets.all(12),
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AdminColors.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AdminColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Customer & Bill Details',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: AdminColors.charcoal,
                        ),
                      ),
                      const Divider(height: 14),
                      kvLine('Bill No', billNo),
                      kvLine('Date', dateStr),
                      kvLine('Customer', custName.isEmpty ? '-' : custName),
                      kvLine('Phone', custPhone.isEmpty ? '-' : custPhone),
                      if (address.isNotEmpty) kvLine('Address', address),
                      if (state.isNotEmpty && state != '0')
                        kvLine('State', state),
                      if (gstNo.isNotEmpty) kvLine('GST No', gstNo),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AdminColors.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AdminColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Payment & Staff Summary',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: AdminColors.charcoal,
                        ),
                      ),
                      const Divider(height: 14),
                      kvLine('Grand Total', AppFormat.inrExact(finalAmt)),
                      if (upiAmt > 0) kvLine('UPI', AppFormat.inrExact(upiAmt)),
                      if (cashAmt > 0)
                        kvLine('Cash', AppFormat.inrExact(cashAmt)),
                      if (bankAmt > 0)
                        kvLine('Bank', AppFormat.inrExact(bankAmt)),
                      if (cardAmt > 0)
                        kvLine('Card', AppFormat.inrExact(cardAmt)),
                      kvLine('Paid', AppFormat.inrExact(paidAmt)),
                      kvLine('Balance', AppFormat.inrExact(balanceDue)),
                      if (promiseDate.isNotEmpty)
                        kvLine('Promise Date', promiseDate),
                      if (billerName.isNotEmpty) kvLine('Biller', billerName),
                      if (cashierName.isNotEmpty)
                        kvLine('Cashier', cashierName),
                      if (savedAmt.round() > 0)
                        kvLine('Saved', AppFormat.inrExact(savedAmt)),
                    ],
                  ),
                ),
                Builder(
                  builder: (_) {
                    final rm = (bill['rm_name'] as String? ?? '').trim();
                    final rec = (bill['receptionist_name'] as String? ?? '')
                        .trim();
                    final team = (bill['team_name'] as String? ?? '').trim();
                    final inc = (bill['incharge_name'] as String? ?? '').trim();
                    final cons = (bill['consultant_name'] as String? ?? '')
                        .trim();
                    if (rm.isEmpty &&
                        rec.isEmpty &&
                        team.isEmpty &&
                        inc.isEmpty &&
                        cons.isEmpty &&
                        billerName.isEmpty &&
                        cashierName.isEmpty) {
                      return const SizedBox.shrink();
                    }
                    return Container(
                      margin: const EdgeInsets.only(top: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AdminColors.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AdminColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Assigned Workers',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: AdminColors.charcoal,
                            ),
                          ),
                          const Divider(height: 14),
                          if (rm.isNotEmpty) kvLine('RM', rm),
                          if (rec.isNotEmpty) kvLine('Receptionist', rec),
                          if (team.isNotEmpty) kvLine('Team', team),
                          if (inc.isNotEmpty) kvLine('Incharge', inc),
                          if (cons.isNotEmpty) kvLine('Consultant', cons),
                          if (billerName.isNotEmpty)
                            kvLine('Biller', billerName),
                          if (cashierName.isNotEmpty)
                            kvLine('Cashier', cashierName),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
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
