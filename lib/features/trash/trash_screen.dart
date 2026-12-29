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
    return switch (type.toLowerCase()) {
      'party' || 'customer' => Icons.people_outline_rounded,
      'bill' => Icons.receipt_long_rounded,
      'estimate' => Icons.description_outlined,
      'lead' => Icons.person_outline_rounded,
      'category' => Icons.category_outlined,
      'item' => Icons.diamond_outlined,
      'variant' => Icons.style_outlined,
      'role' => Icons.badge_outlined,
      'employee' => Icons.manage_accounts_outlined,
      _ => Icons.delete_outline_rounded,
    };
  }

  String _labelForType(String type) {
    return switch (type.toLowerCase()) {
      'party' || 'customer' => 'Customers',
      'lead' => 'Leads',
      'bill' => 'Bills',
      'estimate' => 'Estimates',
      'category' => 'Categories',
      'item' => 'Items',
      'variant' => 'Variants',
      'role' => 'Roles',
      'employee' => 'Staff',
      _ => type.isEmpty
          ? 'Other'
          : '${type[0].toUpperCase()}${type.substring(1)}',
    };
  }

  String _filterBucket(String type) {
    final t = type.toLowerCase();
    if (t == 'customer') return 'party';
    return t;
  }

  @override
  Widget build(BuildContext context) {
    final all = TrashStore.items;
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = all.where((e) {
      if (_typeFilter != 'all' && _filterBucket(e.entityType) != _typeFilter) {
        return false;
      }
      if (q.isEmpty) return true;
      return e.label.toLowerCase().contains(q) ||
          e.subtitle.toLowerCase().contains(q) ||
          e.entityType.toLowerCase().contains(q) ||
          e.deletedBy.toLowerCase().contains(q);
    }).toList();

    final baseOrder = <String>[
      'party',
      'lead',
      'bill',
      'estimate',
      'category',
      'item',
      'variant',
    ];
    final presentKeys = all.map((e) => _filterBucket(e.entityType)).toSet();
    final filterKeys = <String>[
      ...baseOrder,
      ...presentKeys.where((k) => !baseOrder.contains(k)).toList()..sort(),
    ];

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
                      for (final k in filterKeys) ...[
                        const SizedBox(width: 6),
                        chip(
                          k,
                          _labelForType(k),
                          all
                              .where((e) => _filterBucket(e.entityType) == k)
                              .length,
                        ),
                      ],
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
                              return InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () async {
                                  final deleted = await Navigator.of(context)
                                      .push<bool>(
                                        MaterialPageRoute(
                                          builder: (_) => _TrashItemDetailScreen(
                                            item: item,
                                            typeLabel: _labelForType(
                                              item.entityType,
                                            ),
                                            icon: _iconForType(item.entityType),
                                          ),
                                        ),
                                      );
                                  if (deleted == true && mounted) {
                                    setState(() {});
                                  }
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AdminColors.dangerSoft.withValues(
                                      alpha: 0.45,
                                    ),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: AdminColors.danger.withValues(
                                        alpha: 0.3,
                                      ),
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
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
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
                                                _labelForType(item.entityType)
                                                    .toUpperCase(),
                                                if (item.subtitle.isNotEmpty)
                                                  item.subtitle,
                                                dtStr,
                                                if (item.deletedBy.isNotEmpty)
                                                  'by ${item.deletedBy}',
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
                                          final messenger =
                                              ScaffoldMessenger.of(context);
                                          _confirmPermanentDeleteTwoStep(
                                            label: item.label,
                                            onConfirmed: () async {
                                              await TrashStore
                                                  .removePermanently(item.id);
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

class _TrashItemDetailScreen extends StatelessWidget {
  final TrashItem item;
  final String typeLabel;
  final IconData icon;

  const _TrashItemDetailScreen({
    required this.item,
    required this.typeLabel,
    required this.icon,
  });

  String _formatKey(String raw) {
    final cleaned = raw.replaceAll('_', ' ').trim();
    if (cleaned.isEmpty) return raw;
    return cleaned
        .split(' ')
        .map(
          (w) => w.isEmpty ? '' : '${w[0].toUpperCase()}${w.substring(1)}',
        )
        .join(' ');
  }

  String _formatVal(dynamic v) {
    if (v == null) return '-';
    if (v is bool) return v ? 'Yes' : 'No';
    if (v is Map) {
      final parts = v.entries
          .where((e) => e.value != null && e.value.toString().trim().isNotEmpty)
          .map((e) => '${_formatKey(e.key.toString())}: ${e.value}')
          .toList();
      return parts.isEmpty ? '-' : parts.join(', ');
    }
    return v.toString().trim().isEmpty ? '-' : v.toString();
  }

  @override
  Widget build(BuildContext context) {
    final dtStr = DateFormat('dd MMM yyyy, hh:mm a')
        .format(item.deletedAt.toLocal());
    final payload = item.payload;
    final listEntries = <MapEntry<String, List<dynamic>>>[];
    final scalarEntries = <MapEntry<String, dynamic>>[];

    for (final e in payload.entries) {
      if (e.value == null) continue;
      if (e.value is String && (e.value as String).trim().isEmpty) continue;
      if (e.value is List) {
        if ((e.value as List).isNotEmpty) {
          listEntries.add(MapEntry(e.key, e.value as List<dynamic>));
        }
      } else {
        scalarEntries.add(e);
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('$typeLabel Detail'),
        actions: [
          IconButton(
            tooltip: 'Delete Permanently',
            icon: const Icon(
              Icons.delete_forever_rounded,
              color: AdminColors.danger,
            ),
            onPressed: () {
              confirmDeleteWithSnackBar(
                context,
                label: '${item.label} permanently',
                onConfirm: () async {
                  await TrashStore.removePermanently(item.id);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('"${item.label}" deleted permanently.'),
                      ),
                    );
                    Navigator.of(context).pop(true);
                  }
                },
              );
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AdminColors.dangerSoft.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AdminColors.danger.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: AdminColors.dangerSoft,
                  child: Icon(icon, color: AdminColors.danger),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AdminColors.danger,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          typeLabel.toUpperCase(),
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        item.label,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AdminColors.charcoal,
                        ),
                      ),
                      if (item.subtitle.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          item.subtitle,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AdminColors.charcoalSoft,
                          ),
                        ),
                      ],
                      const SizedBox(height: 4),
                      Text(
                        'Deleted $dtStr${item.deletedBy.isNotEmpty ? ' • by ${item.deletedBy}' : ''}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AdminColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (scalarEntries.isNotEmpty) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Saved Details',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: AdminColors.charcoal,
                      ),
                    ),
                    const Divider(height: 16),
                    for (final e in scalarEntries)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 128,
                              child: Text(
                                _formatKey(e.key),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AdminColors.muted,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: SelectableText(
                                _formatVal(e.value),
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: AdminColors.charcoal,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
          for (final le in listEntries) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_formatKey(le.key)} (${le.value.length})',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: AdminColors.charcoal,
                      ),
                    ),
                    const Divider(height: 14),
                    for (var i = 0; i < le.value.length; i++)
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AdminColors.surfaceAlt,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AdminColors.border),
                        ),
                        child: Text(
                          '${i + 1}. ${_formatVal(le.value[i])}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AdminColors.charcoal,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
          if (scalarEntries.isEmpty && listEntries.isEmpty) ...[
            const SizedBox(height: 16),
            const Center(
              child: Text(
                'No extra snapshot details saved for this item.',
                style: TextStyle(fontSize: 12.5, color: AdminColors.muted),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
