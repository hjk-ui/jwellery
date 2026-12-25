import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/services/supabase_service.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/utils/responsive.dart';
import '../../core/widgets/admin_widgets.dart';
import '../../shared/admin_shell.dart';
import '../categories/categories_screen.dart';
import '../items/item_models.dart';
import '../items/items_repository.dart';

enum InventoryFieldType {
  itemIndex('Inventory Index', Icons.format_list_numbered_rounded),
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
  static const String _unitsPrefsKey = 'inventory_units_v1';
  static const String _gstPrefsKey = 'inventory_gst_rates_v1';
  static const List<String> _defaultUnits = ['PC', 'GR', 'SET', 'PAIR', 'TO'];
  static const List<double> _defaultGstRates = [0, 3, 5, 12, 18, 28];
  final _searchCtrl = TextEditingController();
  final Map<String, TextEditingController> _textCtrls = {};
  final Map<String, String> _dropdownVals = {};
  final Set<String> _dirtyIds = {};
  List<String> _units = List<String>.from(_defaultUnits);
  List<double> _gstRates = List<double>.from(_defaultGstRates);
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    if (widget.fieldType == InventoryFieldType.units) {
      _loadUnits();
    } else if (widget.fieldType == InventoryFieldType.gst) {
      _loadGstRates();
    }
  }

  Future<void> _loadGstRates() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(_gstPrefsKey);
      if (saved != null && saved.isNotEmpty && mounted) {
        final parsed = saved
            .map((s) => double.tryParse(s))
            .whereType<double>()
            .toList();
        if (parsed.isNotEmpty) {
          setState(() => _gstRates = parsed);
        }
      }
    } catch (_) {}
  }

  Future<void> _saveGstRates(List<double> rates) async {
    final sorted = [...rates]..sort();
    setState(() => _gstRates = sorted);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        _gstPrefsKey,
        sorted.map((r) => r.toString()).toList(),
      );
    } catch (_) {}
  }

  void _showAddGstDialog() {
    final ctrl = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: const Text('Create GST %'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'GST Rate (%) *',
            hintText: 'e.g. 3, 5, 12, 18',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dCtx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final g = double.tryParse(ctrl.text.trim());
              if (g == null || g < 0 || g > 100) return;
              if (!_gstRates.any((x) => (x - g).abs() < 0.001)) {
                await _saveGstRates([..._gstRates, g]);
              }
              if (dCtx.mounted) Navigator.of(dCtx).pop();
              if (mounted) {
                final label = (g - g.roundToDouble()).abs() < 0.005
                    ? '${g.round()}%'
                    : '$g%';
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('GST $label added.')),
                );
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    ).then((_) {
      Future.delayed(const Duration(milliseconds: 300), ctrl.dispose);
    });
  }

  Future<void> _loadUnits() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(_unitsPrefsKey);
      if (saved != null && saved.isNotEmpty && mounted) {
        setState(() => _units = saved);
      }
    } catch (_) {}
  }

  Future<void> _saveUnits(List<String> units) async {
    setState(() => _units = units);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_unitsPrefsKey, units);
    } catch (_) {}
  }

  void _showAddUnitDialog() {
    final ctrl = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: const Text('Add Unit'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
            labelText: 'Unit Name *',
            hintText: 'e.g. KG, CT, MG, BOX',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dCtx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final u = ctrl.text.trim().toUpperCase();
              if (u.isEmpty) return;
              if (!_units.contains(u)) {
                await _saveUnits([..._units, u]);
              }
              if (dCtx.mounted) Navigator.of(dCtx).pop();
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Unit "$u" added.')),
                );
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    ).then((_) {
      Future.delayed(const Duration(milliseconds: 300), ctrl.dispose);
    });
  }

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
          leading: const AdminDrawerMenuButton(),
          title: Text('Inventory › ${widget.fieldType.title}'),
          actions: [
            IconButton(
              tooltip: 'Refresh',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: () {
                ref.invalidate(itemsListProvider);
                ref.invalidate(variantsListProvider);
              },
            ),
            const BackButton(),
          ],
        ),
        floatingActionButton: widget.fieldType == InventoryFieldType.units
            ? FloatingActionButton.extended(
                onPressed: _showAddUnitDialog,
                icon: const Icon(Icons.add),
                label: const Text('Add Unit'),
              )
            : (widget.fieldType == InventoryFieldType.gst
                  ? FloatingActionButton.extended(
                      onPressed: _showAddGstDialog,
                      icon: const Icon(Icons.add),
                      label: const Text('Add GST'),
                    )
                  : null),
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

                  if (widget.fieldType == InventoryFieldType.units) {
                    final allUnits = <String>[
                      ..._units,
                      for (final v in variants)
                        if (v.unit.trim().isNotEmpty &&
                            !_units.contains(v.unit.trim().toUpperCase()))
                          v.unit.trim().toUpperCase(),
                    ];
                    final filteredUnits = allUnits
                        .where(
                          (u) => q.isEmpty || u.toLowerCase().contains(q),
                        )
                        .toList();
                    return RefreshIndicator(
                      color: AdminColors.goldDark,
                      onRefresh: () => ref.refresh(variantsListProvider.future),
                      child: ResponsiveContainer(
                        maxWidth: 780,
                        child: ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsets.fromLTRB(pad, 6, pad, 90),
                          itemCount: filteredUnits.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 6),
                          itemBuilder: (_, idx) {
                            final u = filteredUnits[idx];
                            final usedCount = variants
                                .where(
                                  (v) => v.unit.trim().toUpperCase() == u,
                                )
                                .length;
                            final canDeleteUnit =
                                !_defaultUnits.contains(u) && usedCount == 0;
                            return Card(
                              margin: EdgeInsets.zero,
                              child: ListTile(
                                dense: true,
                                leading: const CircleAvatar(
                                  radius: 16,
                                  backgroundColor: AdminColors.goldSoft,
                                  child: Icon(
                                    Icons.straighten_outlined,
                                    size: 16,
                                    color: AdminColors.goldDark,
                                  ),
                                ),
                                title: Text(
                                  u,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: AdminColors.charcoal,
                                  ),
                                ),
                                subtitle: Text(
                                  '$usedCount variant(s)',
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                                trailing: canDeleteUnit
                                    ? IconButton(
                                        tooltip: 'Delete Unit',
                                        icon: const Icon(
                                          Icons.delete_outline_rounded,
                                          color: AdminColors.danger,
                                          size: 20,
                                        ),
                                        onPressed: () {
                                          final next = [..._units]..remove(u);
                                          _saveUnits(next);
                                        },
                                      )
                                    : null,
                              ),
                            );
                          },
                        ),
                      ),
                    );
                  }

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

                    if (widget.fieldType == InventoryFieldType.variant) {
                      final grouped = <String, List<VariantModel>>{};
                      for (final v in filtered) {
                        final key = '${v.itemId}|${v.itemName}';
                        grouped.putIfAbsent(key, () => []).add(v);
                      }
                      final groupKeys = grouped.keys.toList()
                        ..sort((a, b) {
                          final nameA = a.split('|').last.toLowerCase();
                          final nameB = b.split('|').last.toLowerCase();
                          return nameA.compareTo(nameB);
                        });
                      for (final k in groupKeys) {
                        grouped[k]!.sort((a, b) => a.rate.compareTo(b.rate));
                      }

                      return RefreshIndicator(
                        color: AdminColors.goldDark,
                        onRefresh: () =>
                            ref.refresh(variantsListProvider.future),
                        child: ResponsiveContainer(
                          maxWidth: 780,
                          child: ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: EdgeInsets.fromLTRB(pad, 6, pad, 90),
                            itemCount: groupKeys.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (_, gIdx) {
                              final groupList = grouped[groupKeys[gIdx]]!;
                              final first = groupList.first;
                              return Container(
                                decoration: BoxDecoration(
                                  color: AdminColors.surface,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: AdminColors.border),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Container(
                                      color: AdminColors.surfaceAlt,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 8,
                                      ),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              first.itemName,
                                              style: const TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w800,
                                                color: AdminColors.charcoal,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          Text(
                                            '${first.categoryName} • ${groupList.length}',
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                              color: AdminColors.muted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Divider(height: 1),
                                    for (var i = 0; i < groupList.length; i++)
                                      () {
                                        final v = groupList[i];
                                        return Container(
                                          decoration: const BoxDecoration(
                                            border: Border(
                                              bottom: BorderSide(
                                                color: AdminColors.border,
                                                width: 0.6,
                                              ),
                                            ),
                                          ),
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
                                                      v.variantName.isNotEmpty
                                                          ? v.variantName
                                                          : v.itemName,
                                                      style: const TextStyle(
                                                        fontSize: 13,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: AdminColors
                                                            .charcoal,
                                                      ),
                                                    ),
                                                    Text(
                                                      'Unit: ${v.unit.toUpperCase()} • Qty: ${v.availableQty}',
                                                      style: const TextStyle(
                                                        fontSize: 11,
                                                        color:
                                                            AdminColors.muted,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(width: 10),
                                              SizedBox(
                                                width: 115,
                                                child: TextField(
                                                  controller: _ctrlFor(
                                                    v.id,
                                                    v.rate.toStringAsFixed(0),
                                                  ),
                                                  keyboardType:
                                                      const TextInputType
                                                          .numberWithOptions(
                                                        decimal: true,
                                                      ),
                                                  textAlign: TextAlign.right,
                                                  onChanged: (_) =>
                                                      _dirtyIds.add(v.id),
                                                  decoration:
                                                      const InputDecoration(
                                                    labelText: 'Rate (₹)',
                                                    isDense: true,
                                                    contentPadding:
                                                        EdgeInsets.symmetric(
                                                          horizontal: 10,
                                                          vertical: 8,
                                                        ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                      }(),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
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

                  if (widget.fieldType == InventoryFieldType.gst) {
                    final allRates = <double>[..._gstRates];
                    for (final it in items) {
                      if (!allRates.any(
                        (x) => (x - it.gstPercent).abs() < 0.001,
                      )) {
                        allRates.add(it.gstPercent);
                      }
                    }
                    for (final c in categories) {
                      if (!allRates.any(
                        (x) => (x - c.gstPercent).abs() < 0.001,
                      )) {
                        allRates.add(c.gstPercent);
                      }
                    }
                    allRates.sort();
                    final filteredRates = allRates.where((g) {
                      if (q.isEmpty) return true;
                      final label = (g - g.roundToDouble()).abs() < 0.005
                          ? '${g.round()}%'
                          : '$g%';
                      return label.toLowerCase().contains(q) ||
                          g.toString().contains(q);
                    }).toList();

                    return RefreshIndicator(
                      color: AdminColors.goldDark,
                      onRefresh: () => ref.refresh(itemsListProvider.future),
                      child: ResponsiveContainer(
                        maxWidth: 780,
                        child: ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsets.fromLTRB(pad, 6, pad, 90),
                          itemCount: filteredRates.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 6),
                          itemBuilder: (_, idx) {
                            final g = filteredRates[idx];
                            final label = (g - g.roundToDouble()).abs() < 0.005
                                ? '${g.round()}%'
                                : '$g%';
                            final usedCount = items
                                .where((it) => (it.gstPercent - g).abs() < 0.001)
                                .length;
                            final isDefault = _defaultGstRates.any(
                              (x) => (x - g).abs() < 0.001,
                            );
                            final canDelete = !isDefault && usedCount == 0;
                            return Card(
                              margin: EdgeInsets.zero,
                              child: ListTile(
                                dense: true,
                                leading: const CircleAvatar(
                                  radius: 16,
                                  backgroundColor: AdminColors.goldSoft,
                                  child: Icon(
                                    Icons.percent_rounded,
                                    size: 16,
                                    color: AdminColors.goldDark,
                                  ),
                                ),
                                title: Text(
                                  'GST $label',
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: AdminColors.charcoal,
                                  ),
                                ),
                                subtitle: Text(
                                  '$usedCount item(s)',
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                                trailing: canDelete
                                    ? IconButton(
                                        tooltip: 'Delete GST',
                                        icon: const Icon(
                                          Icons.delete_outline_rounded,
                                          color: AdminColors.danger,
                                          size: 20,
                                        ),
                                        onPressed: () {
                                          final next = _gstRates
                                              .where(
                                                (x) => (x - g).abs() >= 0.001,
                                              )
                                              .toList();
                                          _saveGstRates(next);
                                        },
                                      )
                                    : null,
                              ),
                            );
                          },
                        ),
                      ),
                    );
                  }

                  // Item-level modes: index, category, items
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

                  if (widget.fieldType == InventoryFieldType.items) {
                    final sortedItems = [...filtered]
                      ..sort((a, b) {
                        final cmp = a.categoryName.toLowerCase().compareTo(
                          b.categoryName.toLowerCase(),
                        );
                        return cmp != 0
                            ? cmp
                            : a.name.toLowerCase().compareTo(
                                b.name.toLowerCase(),
                              );
                      });
                    return RefreshIndicator(
                      color: AdminColors.goldDark,
                      onRefresh: () => ref.refresh(itemsListProvider.future),
                      child: ResponsiveContainer(
                        maxWidth: 780,
                        child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsets.fromLTRB(pad, 6, pad, 90),
                          children: [
                            Container(
                              decoration: BoxDecoration(
                                color: AdminColors.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AdminColors.border),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Column(
                                children: [
                                  Container(
                                    color: AdminColors.surfaceAlt,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 9,
                                    ),
                                    child: const Row(
                                      children: [
                                        Expanded(
                                          flex: 4,
                                          child: Text(
                                            'Category Name',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w800,
                                              color: AdminColors.muted,
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          flex: 5,
                                          child: Text(
                                            'Item Name',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w800,
                                              color: AdminColors.muted,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Divider(height: 1),
                                  for (var i = 0; i < sortedItems.length; i++)
                                    Container(
                                      decoration: BoxDecoration(
                                        color: i.isEven
                                            ? AdminColors.surface
                                            : AdminColors.background,
                                        border: const Border(
                                          bottom: BorderSide(
                                            color: AdminColors.border,
                                            width: 0.6,
                                          ),
                                        ),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 10,
                                      ),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            flex: 4,
                                            child: Text(
                                              sortedItems[i].categoryName,
                                              style: const TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w600,
                                                color: AdminColors.muted,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            flex: 5,
                                            child: Text(
                                              sortedItems[i].name,
                                              style: const TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700,
                                                color: AdminColors.charcoal,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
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
