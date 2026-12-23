import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/supabase_service.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/admin_widgets.dart';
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

  String _status = 'new';
  String? _teamId;
  String? _leaderId;
  String? _rmId;
  String? _recId;
  String? _consId;
  String? _salesId;
  String? _helpId;
  String? _asmId;
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.customerName ?? '');
    _phoneCtrl = TextEditingController(text: e?.customerPhone ?? '');
    _reqCtrl = TextEditingController(text: e?.requirement ?? '');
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

  List<String> _selectedRequirements() {
    return _reqCtrl.text
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  void _selectFromDropdown(String suggestion) {
    final parts = _reqCtrl.text.split(',').map((s) => s.trim()).toList();
    // Replace trailing partial search query with the picked suggestion
    if (parts.isNotEmpty) {
      parts.removeLast();
    }
    final cleaned = parts.where((s) => s.isNotEmpty).toList();
    final alreadyExists = cleaned.any(
      (s) => s.toLowerCase() == suggestion.toLowerCase(),
    );
    if (!alreadyExists) {
      cleaned.add(suggestion);
    }
    setState(() {
      _reqCtrl.text = cleaned.join(', ');
      _reqCtrl.selection = TextSelection.fromPosition(
        TextPosition(offset: _reqCtrl.text.length),
      );
      _showReqDropdown = false;
    });
    _reqFocus.unfocus();
  }

  List<String> _allSuggestions() {
    final catalogItems = ref.watch(itemsListProvider).value ?? [];
    final seen = <String>{};
    final out = <String>[];
    for (final s in [
      ..._baseSuggestions,
      ...catalogItems.map((i) => i.name),
    ]) {
      final key = s.trim().toLowerCase();
      if (key.isNotEmpty && seen.add(key)) {
        out.add(s.trim());
      }
    }
    return out;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ref.read(leadsRepositoryProvider).saveLead(
            id: widget.existing?.id,
            customerName: _nameCtrl.text,
            customerPhone: _phoneCtrl.text,
            requirement: _reqCtrl.text,
            teamId: _teamId,
            teamLeaderId: _leaderId,
            rmId: _rmId,
            receptionistId: _recId,
            consultantId: _consId,
            salesmanId: _salesId,
            helperId: _helpId,
            assemblerId: _asmId,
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

  @override
  Widget build(BuildContext context) {
    final employees = ref.watch(employeesListProvider).value ?? [];
    final teams = ref.watch(teamsListProvider).value ?? [];
    final suggestions = _allSuggestions();
    final selectedReqs = _selectedRequirements()
        .map((s) => s.toLowerCase())
        .toSet();

    final lastToken = _reqCtrl.text.split(',').last.trim().toLowerCase();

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

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isEdit ? widget.existing!.leadNumber : 'New Customer Lead',
        ),
        actions: [
          if (_isEdit)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(child: AdminStatusBadge.lead(_status)),
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 36),
          children: [
            if (_isEdit) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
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
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.diamond_outlined,
                          size: 18,
                          color: AdminColors.goldDark,
                        ),
                        SizedBox(width: 6),
                        Text(
                          'Customer Requirement',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: AdminColors.charcoal,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _reqCtrl,
                      focusNode: _reqFocus,
                      onTap: () => setState(() => _showReqDropdown = true),
                      onChanged: (_) => setState(() => _showReqDropdown = true),
                      decoration: InputDecoration(
                        labelText: 'Search or Select Requirement *',
                        hintText: 'Type e.g. Payal, Ring, Earrings...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_reqCtrl.text.isNotEmpty)
                              IconButton(
                                icon: const Icon(Icons.clear, size: 18),
                                onPressed: () => setState(() {
                                  _reqCtrl.clear();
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
                                () => _showReqDropdown = !_showReqDropdown,
                              ),
                            ),
                          ],
                        ),
                      ),
                      validator: (v) =>
                          AppValidators.requiredField(v, 'Requirement'),
                    ),

                    // Searchable dropdown menu
                    if (_showReqDropdown) ...[
                      const SizedBox(height: 6),
                      Container(
                        constraints: const BoxConstraints(maxHeight: 220),
                        decoration: BoxDecoration(
                          color: AdminColors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AdminColors.gold.withValues(alpha: 0.7),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color:
                                  AdminColors.charcoal.withValues(alpha: 0.08),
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
                                          .where((s) => s
                                              .toLowerCase()
                                              .contains(lastToken))
                                          .toList();
                              final exactMatch = isExactExisting;

                              return ListView(
                                shrinkWrap: true,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 4),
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
                                          fontWeight: (picked || isPayal)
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
                                                fontWeight: FontWeight.w700,
                                                color: AdminColors.goldDark,
                                              ),
                                            )
                                          : null,
                                      onTap: () => _selectFromDropdown(item),
                                    );
                                  }),
                                  if (lastToken.isNotEmpty && !exactMatch)
                                    ListTile(
                                      dense: true,
                                      leading: const Icon(
                                        Icons.add_circle_outline_rounded,
                                        size: 18,
                                        color: AdminColors.goldDark,
                                      ),
                                      title: Text(
                                        'Add "${_reqCtrl.text.split(',').last.trim()}"',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: AdminColors.goldDark,
                                        ),
                                      ),
                                      onTap: () => _selectFromDropdown(
                                        _reqCtrl.text.split(',').last.trim(),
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
            const SizedBox(height: 12),

            // 2. Customer Information
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Customer Information',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: AdminColors.charcoal,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Customer Name *',
                        prefixIcon: Icon(Icons.person_outline_rounded),
                      ),
                      validator: (v) =>
                          AppValidators.requiredField(v, 'Customer name'),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Customer Phone *',
                        prefixIcon: Icon(Icons.phone_outlined),
                      ),
                      validator: AppValidators.phone,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // 3. Lead Status & Team Assignment
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Lead Status & Team Assignment',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: AdminColors.charcoal,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final s in [
                          ('new', 'New'),
                          ('in_progress', 'In Progress'),
                          ('won', 'Won'),
                          ('lost', 'Lost'),
                        ])
                          ChoiceChip(
                            label: Text(s.$2),
                            selected: _status == s.$1,
                            selectedColor: AdminColors.goldSoft,
                            onSelected: (_) => setState(() => _status = s.$1),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String?>(
                      initialValue:
                          teams.any((t) => t.id == _teamId) ? _teamId : null,
                      decoration: const InputDecoration(
                        labelText: 'Team',
                        prefixIcon: Icon(Icons.groups_outlined),
                      ),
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
                        setState(() {
                          _teamId = v;
                          _leaderId = t?.leaderId;
                        });
                      },
                    ),
                    const SizedBox(height: 10),
                    empSelect('Team Leader', _leaderId,
                        (v) => setState(() => _leaderId = v)),
                    empSelect('RM', _rmId, (v) => setState(() => _rmId = v)),
                    empSelect('Receptionist', _recId,
                        (v) => setState(() => _recId = v)),
                    empSelect('Consultant', _consId,
                        (v) => setState(() => _consId = v)),
                    empSelect('Salesman', _salesId,
                        (v) => setState(() => _salesId = v)),
                    empSelect('Helper', _helpId,
                        (v) => setState(() => _helpId = v)),
                    empSelect('Assembler', _asmId,
                        (v) => setState(() => _asmId = v)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // 4. Notes
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Notes',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: AdminColors.charcoal,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _noteCtrl,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        hintText: 'Follow-up details, design preference, budget...',
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // 5. History Timeline (existing leads)
            if (_isEdit && widget.existing!.history.isNotEmpty) ...[
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Lead History',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: AdminColors.charcoal,
                        ),
                      ),
                      const SizedBox(height: 8),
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
                                AppFormat.dateShort(
                                  DateTime.tryParse(h['at'] as String? ?? '') ??
                                      DateTime.now(),
                                ),
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AdminColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],

            const SizedBox(height: 18),
            SizedBox(
              height: 52,
              child: FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.check_circle_outline_rounded),
                label: Text(
                  _saving
                      ? 'Saving...'
                      : (_isEdit ? 'Save Lead Changes' : 'Create Lead'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
