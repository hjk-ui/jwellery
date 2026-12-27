import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/services/trash_store.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/widgets/admin_widgets.dart';
import '../../shared/admin_shell.dart';

class TrashScreen extends ConsumerStatefulWidget {
  const TrashScreen({super.key});

  @override
  ConsumerState<TrashScreen> createState() => _TrashScreenState();
}

class _TrashScreenState extends ConsumerState<TrashScreen> {
  final _searchCtrl = TextEditingController();
  bool _loading = true;
  String _typeFilter = 'all';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    await TrashStore.ensureLoaded(force: true);
    if (mounted) setState(() => _loading = false);
  }

  /// Shows 2 consecutive alert snackbars before permanently deleting.
  void _confirmPermanentDeleteTwoStep({
    required String label,
    required Future<void> Function() onConfirmed,
  }) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    // Alert Snackbar 1 of 2
    messenger.showSnackBar(
      SnackBar(
        backgroundColor: AdminColors.charcoal,
        duration: const Duration(seconds: 6),
        content: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: Color(0xFFFF8A80), size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '1/2: Delete "$label" permanently?',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            TextButton(
              onPressed: () => messenger.hideCurrentSnackBar(),
              child: const Text('Cancel', style: TextStyle(color: Colors.white70)),
            ),
            TextButton(
              onPressed: () {
                messenger.hideCurrentSnackBar();
                // Alert Snackbar 2 of 2
                messenger.showSnackBar(
                  SnackBar(
                    backgroundColor: AdminColors.danger,
                    duration: const Duration(seconds: 6),
                    content: Row(
                      children: [
                        const Icon(Icons.delete_forever_rounded, color: Colors.white, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '2/2: Final alert! Remove "$label" forever?',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        TextButton(
                          onPressed: () => messenger.hideCurrentSnackBar(),
                          child: const Text('No', style: TextStyle(color: Colors.white70)),
                        ),
                        TextButton(
                          onPressed: () async {
                            messenger.hideCurrentSnackBar();
                            await onConfirmed();
                          },
                          child: const Text(
                            'DELETE',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
              child: const Text(
                'Next',
                style: TextStyle(
                  color: Color(0xFFFF8A80),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _iconForType(String type) {
    return switch (type) {
      'bill' => Icons.receipt_long_rounded,
      'estimate' => Icons.description_outlined,
      'lead' => Icons.person_outline_rounded,
      'category' => Icons.category_outlined,
      'item' => Icons.diamond_outlined,
      'variant' => Icons.style_outlined,
      _ => Icons.delete_outline_rounded,
    };
  }

  @override
  Widget build(BuildContext context) {
    final all = TrashStore.items;
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = all.where((e) {
      if (_typeFilter != 'all' && e.entityType != _typeFilter) return false;
      if (q.isEmpty) return true;
      return e.label.toLowerCase().contains(q) ||
          e.subtitle.toLowerCase().contains(q) ||
          e.entityType.toLowerCase().contains(q) ||
          e.deletedBy.toLowerCase().contains(q);
    }).toList();

    Widget chip(String key, String label, int count) {
      final sel = _typeFilter == key;
      return ChoiceChip(
        label: Text(
          '$label ($count)',
          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
        ),
        showCheckmark: false,
        visualDensity: VisualDensity.compact,
        selected: sel,
        onSelected: (_) => setState(() => _typeFilter = key),
      );
    }

    return Scaffold(
      drawer: const AdminDrawer(),
      appBar: AppBar(
        leading: const AdminDrawerMenuButton(),
        title: const Text(
          'Trash',
          style: TextStyle(color: AdminColors.danger, fontWeight: FontWeight.w800),
        ),
        actions: [
          if (all.isNotEmpty)
            IconButton(
              tooltip: 'Empty Trash',
              icon: const Icon(Icons.delete_sweep_rounded, color: AdminColors.danger),
              onPressed: () {
                final messenger = ScaffoldMessenger.of(context);
                _confirmPermanentDeleteTwoStep(
                  label: 'all ${all.length} trash items',
                  onConfirmed: () async {
                    await TrashStore.clearAll();
                    if (mounted) {
                      setState(() {});
                      messenger.showSnackBar(
                        const SnackBar(content: Text('Trash emptied permanently.')),
                      );
                    }
                  },
                );
              },
            ),
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _load,
          ),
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
      body: _loading
          ? const AdminLoadingView(message: 'Loading trash...')
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      hintText: 'Search deleted items...',
                      prefixIcon: Icon(Icons.search),
                      isDense: true,
                    ),
                  ),
                ),
                SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    children: [
                      chip('all', 'All', all.length),
                      const SizedBox(width: 6),
                      chip(
                        'bill',
                        'Bills',
                        all.where((e) => e.entityType == 'bill').length,
                      ),
                      const SizedBox(width: 6),
                      chip(
                        'estimate',
                        'Estimates',
                        all.where((e) => e.entityType == 'estimate').length,
                      ),
                      const SizedBox(width: 6),
                      chip(
                        'category',
                        'Categories',
                        all.where((e) => e.entityType == 'category').length,
                      ),
                      const SizedBox(width: 6),
                      chip(
                        'item',
                        'Items',
                        all.where((e) => e.entityType == 'item').length,
                      ),
                      const SizedBox(width: 6),
                      chip(
                        'variant',
                        'Variants',
                        all.where((e) => e.entityType == 'variant').length,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Expanded(
                  child: filtered.isEmpty
                      ? const AdminEmptyView(
                          icon: Icons.delete_outline_rounded,
                          title: 'Trash is empty',
                          subtitle: 'Deleted bills, estimates, and items will appear here.',
                        )
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView.separated(
                            padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 8),
                            itemBuilder: (_, idx) {
                              final item = filtered[idx];
                              final dtStr = DateFormat('dd MMM yy, hh:mm a')
                                  .format(item.deletedAt.toLocal());
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: AdminColors.dangerSoft.withValues(alpha: 0.45),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: AdminColors.danger.withValues(alpha: 0.3),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 18,
                                      backgroundColor: AdminColors.dangerSoft,
                                      child: Icon(
                                        _iconForType(item.entityType),
                                        size: 18,
                                        color: AdminColors.danger,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item.label,
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w800,
                                              color: AdminColors.charcoal,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            [
                                              item.entityType.toUpperCase(),
                                              if (item.subtitle.isNotEmpty) item.subtitle,
                                              dtStr,
                                              if (item.deletedBy.isNotEmpty) 'by ${item.deletedBy}',
                                            ].join(' • '),
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: AdminColors.muted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Delete Permanently',
                                      icon: const Icon(
                                        Icons.delete_forever_rounded,
                                        color: AdminColors.danger,
                                      ),
                                      onPressed: () {
                                        final messenger = ScaffoldMessenger.of(context);
                                        _confirmPermanentDeleteTwoStep(
                                          label: item.label,
                                          onConfirmed: () async {
                                            await TrashStore.removePermanently(item.id);
                                            if (mounted) {
                                              setState(() {});
                                              messenger.showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    '"${item.label}" deleted permanently.',
                                                  ),
                                                ),
                                              );
                                            }
                                          },
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                ),
              ],
            ),
    );
  }
}
