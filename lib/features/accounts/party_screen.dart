import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/supabase_service.dart';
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
    final nameCtrl = TextEditingController(
      text: (existing?['name'] as String? ?? '').trim(),
    );
    final phoneCtrl = TextEditingController(
      text: (existing?['phone'] as String? ?? '').trim(),
    );
    final isEdit = existing != null;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isEdit ? 'Edit Party' : 'Add Party'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Party Name'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Phone Number'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final name = nameCtrl.text.trim();
              final phone = phoneCtrl.text.trim();
              if (name.isEmpty) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('Party name is required.')),
                );
                return;
              }
              try {
                if (isEdit) {
                  await SupabaseService.client
                      .from('customers')
                      .update({'name': name, 'phone': phone})
                      .eq('id', existing['id']);
                } else {
                  await SupabaseService.client.from('customers').insert({
                    'name': name,
                    'phone': phone,
                  });
                }
                if (ctx.mounted) Navigator.of(ctx).pop(true);
              } catch (e) {
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(content: Text(SupabaseService.readableError(e))),
                  );
                }
              }
            },
            child: Text(isEdit ? 'Update' : 'Save'),
          ),
        ],
      ),
    );
    nameCtrl.dispose();
    phoneCtrl.dispose();
    if (saved == true) {
      ref.invalidate(partiesListProvider);
    }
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
                  return name.contains(q) || phone.contains(q);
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
                      final name = (p['name'] as String? ?? 'Unnamed').trim();
                      final phone = (p['phone'] as String? ?? '').trim();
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
                          subtitle: phone.isNotEmpty
                              ? Text(
                                  phone,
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
