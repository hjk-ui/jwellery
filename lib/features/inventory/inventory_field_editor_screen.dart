import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/supabase_service.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/utils/responsive.dart';
import '../../core/widgets/admin_widgets.dart';
import '../../shared/admin_shell.dart';
import '../categories/categories_screen.dart';
import '../items/item_models.dart';
import '../items/items_repository.dart';

enum InventoryFieldType {
  itemIndex('Index', Icons.format_list_numbered_rounded),
  category('Category', Icons.category_outlined),
  items('Items', Icons.diamond_outlined),
  variant('Variant', Icons.style_outlined),
  units('Units', Icons.straighten_outlined),
  gst('GST', Icons.percent_rounded);

  final String title;
  final IconData icon;
  const InventoryFieldType(this.title, this.icon);
}

class InventoryFieldEditorScreen extends ConsumerStatefulWidget {
  final InventoryFieldType fieldType;
  const InventoryFieldEditorScreen({super.key, required this.fieldType});

  @override
  ConsumerState<InventoryFieldEditorScreen> createState() =>
      _InventoryFieldEditorScreenState();
}

class _InventoryFieldEditorScreenState
    extends ConsumerState<InventoryFieldEditorScreen> {
  final _searchCtrl = TextEditingController();
  final Map<String, TextEditingController> _textCtrls = {};
  final Map<String, String> _dropdownVals = {};
  final Set<String> _dirtyIds = {};
  bool _saving = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    for (final c in _textCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _ctrlFor(String key, String initial) {
    return _textCtrls.putIfAbsent(key, () => TextEditingController(text: initial));
  }

  Future<bool> _confirmExit() async {
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Exit Screen?'),
        content: Text(
          _dirtyIds.isNotEmpty
              ? 'You have unsaved ${widget.fieldType.title} changes. Are you sure you want to exit?'
              : 'Are you sure you want to exit?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('No, Stay'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AdminColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Yes, Exit'),
          ),
        ],
      ),
    );
    return res == true;
  }

  Future<void> _saveAll(
    List<ItemModel> items,
    List<VariantModel> variants,
  ) async {
    if (_dirtyIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No changes to save.')),
      );
      return;
    }

    setState(() => _saving = true);
    final c = SupabaseService.client;
    try {
      switch (widget.fieldType) {
        case InventoryFieldType.gst:
          for (final id in _dirtyIds) {
            final gst =
                double.tryParse(_textCtrls[id]?.text.trim() ?? '') ?? 3.0;
            await c.from('items').update({'gst_percent': gst}).eq('id', id);
            await c
                .from('item_variants')
                .update({'gst_percent': gst}).eq('item_id', id);
          }
        case InventoryFieldType.itemIndex:
          for (final id in _dirtyIds) {
            final code = _textCtrls[id]?.text.trim() ?? '';
            await c.from('items').update({'hsn_code': code}).eq('id', id);
          }
        case InventoryFieldType.items:
          for (final id in _dirtyIds) {
            final name = _textCtrls[id]?.text.trim() ?? '';
            if (name.isNotEmpty) {
              await c.from('items').update({'name': name}).eq('id', id);
            }
          }
        case InventoryFieldType.category:
          for (final id in _dirtyIds) {
            final catId = _dropdownVals[id];
            if (catId != null) {
              await c
                  .from('items')
                  .update({'category_id': catId}).eq('id', id);
              await c
                  .from('item_variants')
                  .update({'category_id': catId}).eq('item_id', id);
            }
          }
        case InventoryFieldType.variant:
          for (final id in _dirtyIds) {
            final rate =
                double.tryParse(_textCtrls[id]?.text.trim() ?? '') ?? 0;
            await c.from('item_variants').update({'rate': rate}).eq('id', id);
          }
        case InventoryFieldType.units:
          for (final id in _dirtyIds) {
            final unit = (_dropdownVals[id] ?? 'PC').trim().toUpperCase();
            await c.from('item_variants').update({'unit': unit}).eq('id', id);
          }
      }

      _dirtyIds.clear();
      ref.invalidate(itemsListProvider);
      ref.invalidate(variantsListProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${widget.fieldType.title} updated successfully!'),
          ),
        );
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
    final itemsAsync = ref.watch(itemsListProvider);
    final variantsAsync = ref.watch(variantsListProvider);
    final categories = ref.watch(categoriesListProvider).value ?? const [];
    final pad = Responsive.pagePadding(context);
    final q = _searchCtrl.text.trim().toLowerCase();

    final isVariantMode = widget.fieldType == InventoryFieldType.variant ||
        widget.fieldType == InventoryFieldType.units;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final exit = await _confirmExit();
        if (exit && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        drawer: const AdminDrawer(),
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.fieldType.title, style: const TextStyle(fontSize: 18)),
              Text(
                'Inventory › ${widget.fieldType.title}',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AdminColors.goldDark,
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Refresh',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: () {
                ref.invalidate(itemsListProvider);
                ref.invalidate(variantsListProvider);
              },
            ),
            const AdminDrawerMenuButton(),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(pad, 10, pad, 6),
              child: TextField(
                controller: _searchCtrl,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Search ${widget.fieldType.title.toLowerCase()}...',
                  isDense: true,
                  prefixIcon: const Icon(Icons.search_rounded),
                ),
              ),
            ),
            Expanded(
              child: (isVariantMode ? variantsAsync : itemsAsync).when(
                loading: () => const AdminLoadingView(),
                error: (e, _) => AdminErrorView(
                  error: e.toString(),
                  onRetry: () {
                    ref.invalidate(itemsListProvider);
                    ref.invalidate(variantsListProvider);
                  },
                ),
                data: (_) {
                  final items = itemsAsync.value ?? const <ItemModel>[];
                  final variants =
                      variantsAsync.value ?? const <VariantModel>[];

                  if (isVariantMode) {
                    final filtered = variants.where((v) {
                      if (q.isEmpty) return true;
                      return v.itemName.toLowerCase().contains(q) ||
                          v.variantName.toLowerCase().contains(q) ||
                          v.categoryName.toLowerCase().contains(q);
                    }).toList();

                    if (filtered.isEmpty) {
                      return const AdminEmptyView(
                        icon: Icons.inventory_2_outlined,
                        title: 'No variants found',
                        subtitle: 'Add variants from Items & Variants.',
                      );
                    }

                    return RefreshIndicator(
                      color: AdminColors.goldDark,
                      onRefresh: () => ref.refresh(variantsListProvider.future),
                      child: ResponsiveContainer(
                        maxWidth: 780,
                        child: ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsets.fromLTRB(pad, 6, pad, 90),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (_, idx) {
                            final v = filtered[idx];
                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            v.itemName,
                                            style: const TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w800,
                                              color: AdminColors.charcoal,
                                            ),
                                          ),
                                          Text(
                                            '${v.variantName} • ${v.categoryName}',
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              color: AdminColors.muted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    if (widget.fieldType ==
                                        InventoryFieldType.variant)
                                      SizedBox(
                                        width: 115,
                                        child: TextField(
                                          controller: _ctrlFor(
                                            v.id,
                                            v.rate.toStringAsFixed(0),
                                          ),
                                          keyboardType: const TextInputType
                                              .numberWithOptions(decimal: true),
                                          textAlign: TextAlign.right,
                                          onChanged: (_) =>
                                              _dirtyIds.add(v.id),
                                          decoration: const InputDecoration(
                                            labelText: 'Rate (₹)',
                                            isDense: true,
                                            contentPadding:
                                                EdgeInsets.symmetric(
                                                  horizontal: 10,
                                                  vertical: 8,
                                                ),
                                          ),
                                        ),
                                      )
                                    else
                                      SizedBox(
                                        width: 105,
                                        child: DropdownButtonFormField<String>(
                                          initialValue: [
                                            'PC',
                                            'GR',
                                            'SET',
                                            'PAIR',
                                            'TO',
                                          ].contains(
                                            (_dropdownVals[v.id] ?? v.unit)
                                                .toUpperCase(),
                                          )
                                              ? (_dropdownVals[v.id] ?? v.unit)
                                                    .toUpperCase()
                                              : 'PC',
                                          isDense: true,
                                          decoration: const InputDecoration(
                                            labelText: 'Unit',
                                            isDense: true,
                                            contentPadding:
                                                EdgeInsets.symmetric(
                                                  horizontal: 8,
                                                  vertical: 8,
                                                ),
                                          ),
                                          items: const [
                                            DropdownMenuItem(
                                              value: 'PC',
                                              child: Text('PC'),
                                            ),
                                            DropdownMenuItem(
                                              value: 'GR',
                                              child: Text('GR'),
                                            ),
                                            DropdownMenuItem(
                                              value: 'SET',
                                              child: Text('SET'),
                                            ),
                                            DropdownMenuItem(
                                              value: 'PAIR',
                                              child: Text('PAIR'),
                                            ),
                                            DropdownMenuItem(
                                              value: 'TO',
                                              child: Text('TO'),
                                            ),
                                          ],
                                          onChanged: (val) {
                                            if (val != null) {
                                              setState(() {
                                                _dropdownVals[v.id] = val;
                                                _dirtyIds.add(v.id);
                                              });
                                            }
                                          },
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    );
                  }

                  // Item-level modes: index, category, items, gst
                  final filtered = items.where((it) {
                    if (q.isEmpty) return true;
                    return it.name.toLowerCase().contains(q) ||
                        it.categoryName.toLowerCase().contains(q) ||
                        it.hsnCode.toLowerCase().contains(q);
                  }).toList();

                  if (filtered.isEmpty) {
                    return const AdminEmptyView(
                      icon: Icons.inventory_2_outlined,
                      title: 'No items found',
                      subtitle: 'Add items from Items & Variants.',
                    );
                  }

                  return RefreshIndicator(
                    color: AdminColors.goldDark,
                    onRefresh: () => ref.refresh(itemsListProvider.future),
                    child: ResponsiveContainer(
                      maxWidth: 780,
                      child: ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(pad, 6, pad, 90),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, idx) {
                          final it = filtered[idx];
                          return Card(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          it.name,
                                          style: const TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w800,
                                            color: AdminColors.charcoal,
                                          ),
                                        ),
                                        Text(
                                          it.categoryName,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: AdminColors.muted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  if (widget.fieldType ==
                                      InventoryFieldType.gst)
                                    SizedBox(
                                      width: 105,
                                      child: TextField(
                                        controller: _ctrlFor(
                                          it.id,
                                          it.gstPercent.toString(),
                                        ),
                                        keyboardType: const TextInputType
                                            .numberWithOptions(decimal: true),
                                        textAlign: TextAlign.right,
                                        onChanged: (_) => _dirtyIds.add(it.id),
                                        decoration: const InputDecoration(
                                          labelText: 'GST %',
                                          isDense: true,
                                          contentPadding: EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 8,
                                          ),
                                        ),
                                      ),
                                    )
                                  else if (widget.fieldType ==
                                      InventoryFieldType.itemIndex)
                                    SizedBox(
                                      width: 115,
                                      child: TextField(
                                        controller: _ctrlFor(
                                          it.id,
                                          it.hsnCode.isEmpty
                                              ? '${idx + 1}'
                                              : it.hsnCode,
                                        ),
                                        keyboardType: TextInputType.number,
                                        textAlign: TextAlign.right,
                                        onChanged: (_) => _dirtyIds.add(it.id),
                                        decoration: const InputDecoration(
                                          labelText: 'Index / HSN',
                                          isDense: true,
                                          contentPadding: EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 8,
                                          ),
                                        ),
                                      ),
                                    )
                                  else if (widget.fieldType ==
                                      InventoryFieldType.items)
                                    SizedBox(
                                      width: 155,
                                      child: TextField(
                                        controller: _ctrlFor(it.id, it.name),
                                        onChanged: (_) => _dirtyIds.add(it.id),
                                        decoration: const InputDecoration(
                                          labelText: 'Item Name',
                                          isDense: true,
                                          contentPadding: EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 8,
                                          ),
                                        ),
                                      ),
                                    )
                                  else
                                    SizedBox(
                                      width: 155,
                                      child: DropdownButtonFormField<String>(
                                        initialValue: categories.any(
                                          (c) =>
                                              c.id ==
                                              (_dropdownVals[it.id] ??
                                                  it.categoryId),
                                        )
                                            ? (_dropdownVals[it.id] ??
                                                  it.categoryId)
                                            : (categories.isNotEmpty
                                                  ? categories.first.id
                                                  : null),
                                        isExpanded: true,
                                        isDense: true,
                                        decoration: const InputDecoration(
                                          labelText: 'Category',
                                          isDense: true,
                                          contentPadding: EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 8,
                                          ),
                                        ),
                                        items: categories
                                            .map(
                                              (c) => DropdownMenuItem(
                                                value: c.id,
                                                child: Text(
                                                  c.name,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                            )
                                            .toList(),
                                        onChanged: (val) {
                                          if (val != null) {
                                            setState(() {
                                              _dropdownVals[it.id] = val;
                                              _dirtyIds.add(it.id);
                                            });
                                          }
                                        },
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
            decoration: const BoxDecoration(
              color: AdminColors.surface,
              border: Border(top: BorderSide(color: AdminColors.border)),
            ),
            child: FilledButton.icon(
              onPressed: _saving
                  ? null
                  : () => _saveAll(
                        itemsAsync.value ?? const [],
                        variantsAsync.value ?? const [],
                      ),
              icon: const Icon(Icons.save_outlined),
              label: Text(
                _saving
                    ? 'Saving...'
                    : 'Save ${widget.fieldType.title} Changes',
              ),
            ),
          ),
        ),
      ),
    );
  }
}
