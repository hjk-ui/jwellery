import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/edit_history_store.dart';
import '../../core/services/supabase_service.dart';
import '../../core/services/trash_store.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/widgets/admin_widgets.dart';
import '../../shared/admin_shell.dart';

final partiesListProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  final rows = await SupabaseService.client
      .from('customers')
      .select()
      .order('name');
  return List<Map<String, dynamic>>.from(rows as List);
});

class _PartyDialog extends StatefulWidget {
  final Map<String, dynamic>? existing;
  final VoidCallback? onDelete;

  const _PartyDialog({this.existing, this.onDelete});

  @override
  State<_PartyDialog> createState() => _PartyDialogState();
}

class _PartyDialogState extends State<_PartyDialog> {
  static const List<String> _indianStatesAndUTs = [
    'Andhra Pradesh',
    'Arunachal Pradesh',
    'Assam',
    'Bihar',
    'Chhattisgarh',
    'Goa',
    'Gujarat',
    'Haryana',
    'Himachal Pradesh',
    'Jharkhand',
    'Karnataka',
    'Kerala',
    'Madhya Pradesh',
    'Maharashtra',
    'Manipur',
    'Meghalaya',
    'Mizoram',
    'Nagaland',
    'Odisha',
    'Punjab',
    'Rajasthan',
    'Sikkim',
    'Tamil Nadu',
    'Telangana',
    'Tripura',
    'Uttar Pradesh',
    'Uttarakhand',
    'West Bengal',
    'Andaman and Nicobar Islands',
    'Chandigarh',
    'Dadra and Nagar Haveli and Daman and Diu',
    'Delhi',
    'Jammu and Kashmir',
    'Ladakh',
    'Lakshadweep',
    'Puducherry',
  ];

  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _stateCtrl;
  late final TextEditingController _gstCtrl;
  final List<String> _otherNoteParts = [];
  bool _showStateDropdown = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(
      text: (widget.existing?['name'] as String? ?? '').trim(),
    );
    _phoneCtrl = TextEditingController(
      text: (widget.existing?['phone'] as String? ?? '').trim(),
    );
    _addressCtrl = TextEditingController(
      text: (widget.existing?['address'] as String? ?? '').trim(),
    );
    var state = '';
    var gst = '';
    final rawNotes = (widget.existing?['notes'] as String? ?? '').trim();
    if (rawNotes.isNotEmpty) {
      for (final part in rawNotes.split('|')) {
        final p = part.trim();
        if (p.isEmpty) continue;
        final lower = p.toLowerCase();
        if (lower.startsWith('state:')) {
          final v = p.substring(6).trim();
          if (v.isNotEmpty && v != '0') state = v;
        } else if (lower.startsWith('gstin:')) {
          gst = p.substring(6).trim().toUpperCase();
        } else {
          _otherNoteParts.add(p);
        }
      }
    }
    _stateCtrl = TextEditingController(text: state);
    _gstCtrl = TextEditingController(text: gst);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _stateCtrl.dispose();
    _gstCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sq = _stateCtrl.text.trim().toLowerCase();
    final stateMatches = _indianStatesAndUTs
        .where((st) => sq.isEmpty || st.toLowerCase().contains(sq))
        .toList();

    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 24),
      title: Text(_isEdit ? 'Edit Party' : 'Add Party'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _nameCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Party Name (Optional)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Phone Number (Optional)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _addressCtrl,
                maxLines: 2,
                minLines: 1,
                decoration: const InputDecoration(
                  labelText: 'Address (Optional)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _stateCtrl,
                textCapitalization: TextCapitalization.words,
                onTap: () => setState(() => _showStateDropdown = true),
                onChanged: (_) => setState(() => _showStateDropdown = true),
                decoration: InputDecoration(
                  labelText: 'State (Optional)',
                  hintText: 'Search or select state...',
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_stateCtrl.text.isNotEmpty)
                        IconButton(
                          tooltip: 'Clear state',
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () => setState(() {
                            _stateCtrl.clear();
                            _showStateDropdown = true;
                          }),
                        ),
                      IconButton(
                        tooltip: _showStateDropdown ? 'Hide list' : 'Show list',
                        icon: Icon(
                          _showStateDropdown
                              ? Icons.arrow_drop_up_rounded
                              : Icons.arrow_drop_down_rounded,
                        ),
                        onPressed: () => setState(
                          () => _showStateDropdown = !_showStateDropdown,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_showStateDropdown)
                Container(
                  margin: const EdgeInsets.only(top: 4),
                  constraints: const BoxConstraints(maxHeight: 190),
                  decoration: BoxDecoration(
                    color: AdminColors.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AdminColors.goldDark),
                  ),
                  child: stateMatches.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: Text(
                            'No matching state',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AdminColors.muted,
                            ),
                          ),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          itemCount: stateMatches.length,
                          separatorBuilder: (_, _) =>
                              const Divider(height: 1, color: AdminColors.border),
                          itemBuilder: (_, idx) {
                            final st = stateMatches[idx];
                            final sel =
                                st.toLowerCase() ==
                                _stateCtrl.text.trim().toLowerCase();
                            return ListTile(
                              dense: true,
                              selected: sel,
                              selectedTileColor: AdminColors.goldSoft,
                              title: Text(
                                st,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: sel
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  color: sel
                                      ? AdminColors.goldDark
                                      : AdminColors.charcoal,
                                ),
                              ),
                              onTap: () => setState(() {
                                _stateCtrl.text = st;
                                _showStateDropdown = false;
                              }),
                            );
                          },
                        ),
                ),
              const SizedBox(height: 10),
              TextField(
                controller: _gstCtrl,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'GST No. (Optional)',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        if (_isEdit && widget.onDelete != null)
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: AdminColors.danger),
            onPressed: () {
              Navigator.of(context).pop(false);
              widget.onDelete!();
            },
            icon: const Icon(Icons.delete_outline_rounded, size: 18),
            label: const Text('Delete'),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () async {
            final name = _nameCtrl.text.trim();
            final phone = _phoneCtrl.text.trim();
            final address = _addressCtrl.text.trim();
            final state = _stateCtrl.text.trim();
            final gst = _gstCtrl.text.trim().toUpperCase();
            final noteParts = <String>[
              ..._otherNoteParts,
              if (state.isNotEmpty && state != '0') 'State: $state',
              if (gst.isNotEmpty) 'GSTIN: $gst',
            ];
            final payload = <String, dynamic>{
              'name': name,
              'phone': phone,
              'address': address,
              'notes': noteParts.join(' | '),
            };
            try {
              if (_isEdit) {
                await SupabaseService.client
                    .from('customers')
                    .update(payload)
                    .eq('id', widget.existing!['id']);
              } else {
                await SupabaseService.client.from('customers').insert(payload);
              }
              if (context.mounted) Navigator.of(context).pop(true);
            } catch (e) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(SupabaseService.readableError(e))),
                );
              }
            }
          },
          child: Text(_isEdit ? 'Update' : 'Save'),
        ),
      ],
    );
  }
}

class PartyScreen extends ConsumerStatefulWidget {
  const PartyScreen({super.key});

  @override
  ConsumerState<PartyScreen> createState() => _PartyScreenState();
}

class _PartyScreenState extends ConsumerState<PartyScreen> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openPartyDialog({Map<String, dynamic>? existing}) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _PartyDialog(
        existing: existing,
        onDelete: existing == null ? null : () => _confirmDeleteParty(existing),
      ),
    );
    if (saved == true) {
      ref.invalidate(partiesListProvider);
    }
  }

  void _confirmDeleteParty(Map<String, dynamic> party) {
    final rawName = (party['name'] as String? ?? '').trim();
    final phone = (party['phone'] as String? ?? '').trim();
    final displayName = rawName.isNotEmpty
        ? rawName
        : (phone.isNotEmpty ? phone : 'Unnamed');
    confirmDeleteWithSnackBar(
      context,
      label: displayName,
      onConfirm: () async {
        try {
          await SupabaseService.client
              .from('customers')
              .delete()
              .eq('id', party['id']);
          await TrashStore.addItem(
            entityType: 'party',
            label: displayName,
            subtitle: phone,
            payload: Map<String, dynamic>.from(party),
          );
          await EditHistoryStore.log(
            category: 'account',
            action: 'Deleted party',
            title: displayName,
            changes: phone.isNotEmpty ? 'Phone: $phone' : '',
          );
          ref.invalidate(partiesListProvider);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('$displayName deleted')),
            );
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
    final partiesAsync = ref.watch(partiesListProvider);
    final q = _searchCtrl.text.trim().toLowerCase();

    return Scaffold(
      drawer: const AdminDrawer(),
      appBar: AppBar(
        leading: const AdminDrawerMenuButton(),
        title: const Text('Party'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref.invalidate(partiesListProvider),
          ),
          const BackButton(),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openPartyDialog(),
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Add Party'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hintText: 'Search party name or phone...',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
          Expanded(
            child: partiesAsync.when(
              loading: () => const AdminLoadingView(),
              error: (e, _) => AdminErrorView(
                error: e.toString(),
                onRetry: () => ref.invalidate(partiesListProvider),
              ),
              data: (parties) {
                final filtered = parties.where((p) {
                  if (q.isEmpty) return true;
                  final name = (p['name'] as String? ?? '').toLowerCase();
                  final phone = (p['phone'] as String? ?? '').toLowerCase();
                  final notes = (p['notes'] as String? ?? '').toLowerCase();
                  return name.contains(q) ||
                      phone.contains(q) ||
                      notes.contains(q);
                }).toList();

                if (filtered.isEmpty) {
                  return AdminEmptyView(
                    icon: Icons.account_balance_wallet_outlined,
                    title: 'No parties found',
                    subtitle: 'Add a party account to manage your contacts.',
                    actionLabel: 'Add Party',
                    onAction: () => _openPartyDialog(),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async => ref.invalidate(partiesListProvider),
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 88),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, idx) {
                      final p = filtered[idx];
                      final rawName = (p['name'] as String? ?? '').trim();
                      final name = rawName.isEmpty ? 'Unnamed' : rawName;
                      final phone = (p['phone'] as String? ?? '').trim();
                      final address = (p['address'] as String? ?? '').trim();
                      var state = '';
                      var gst = '';
                      for (final part
                          in (p['notes'] as String? ?? '').split('|')) {
                        final t = part.trim();
                        final lower = t.toLowerCase();
                        if (lower.startsWith('state:')) {
                          final v = t.substring(6).trim();
                          if (v.isNotEmpty && v != '0') state = v;
                        } else if (lower.startsWith('gstin:')) {
                          gst = t.substring(6).trim().toUpperCase();
                        }
                      }
                      final subParts = <String>[
                        if (phone.isNotEmpty) phone,
                        if (address.isNotEmpty) address,
                        if (state.isNotEmpty) state,
                        if (gst.isNotEmpty) 'GST: $gst',
                      ];
                      return Material(
                        color: AdminColors.surface,
                        borderRadius: BorderRadius.circular(12),
                        child: ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: const BorderSide(color: AdminColors.border),
                          ),
                          leading: CircleAvatar(
                            backgroundColor: AdminColors.goldSoft,
                            child: Text(
                              name.isNotEmpty ? name[0].toUpperCase() : 'P',
                              style: const TextStyle(
                                color: AdminColors.goldDark,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          title: Text(
                            name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AdminColors.charcoal,
                            ),
                          ),
                          subtitle: subParts.isNotEmpty
                              ? Text(
                                  subParts.join(' • '),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AdminColors.muted,
                                    fontSize: 12.5,
                                  ),
                                )
                              : null,
                          trailing: IconButton(
                            tooltip: 'Edit Party',
                            icon: const Icon(
                              Icons.edit_outlined,
                              size: 20,
                              color: AdminColors.charcoalSoft,
                            ),
                            onPressed: () => _openPartyDialog(existing: p),
                          ),
                          onTap: () => _openPartyDialog(existing: p),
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
}
