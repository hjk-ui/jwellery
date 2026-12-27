import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/app_sync_store.dart';
import '../../core/services/supabase_service.dart';
import '../../core/services/trash_store.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/utils/responsive.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/admin_widgets.dart';
import '../../shared/admin_shell.dart';
import '../billing/bill_line_editor_screen.dart';
import '../billing/billing_admin_screen.dart';
import '../categories/categories_screen.dart';
import '../incentives/incentives_screen.dart';
import '../items/item_models.dart';
import '../items/items_repository.dart';
import '../rates/rates_screen.dart';

class InventoryCatalogueScreen extends ConsumerStatefulWidget {
  const InventoryCatalogueScreen({super.key});

  @override
  ConsumerState<InventoryCatalogueScreen> createState() =>
      _InventoryCatalogueScreenState();
}

class _InventoryCatalogueScreenState
    extends ConsumerState<InventoryCatalogueScreen> {
  static const String _catOrderPrefsKey = 'inventory_category_order_v1';

  String? _selectedCatId;
  String? _selectedItemId;
  bool _showDisabled = false;
  List<String> _categoryOrder = const [];
  String? _dragHoverCatId;

  final _newUnitCtrl = TextEditingController();
  final Map<String, bool> _units = {'pc': true, 'gm': true, 'kg': false};

  @override
  void initState() {
    super.initState();
    DynamicRateVariantStore.ensureLoaded().then((_) {
      if (mounted) setState(() {});
    });
    _loadCategoryOrder();
  }

  Future<void> _loadCategoryOrder() async {
    try {
      final saved = await AppSyncStore.getStringList(_catOrderPrefsKey);
      if (saved != null && mounted) {
        setState(() => _categoryOrder = saved);
      }
    } catch (_) {}
  }

  Future<void> _reorderCategory(
    List<CategoryModel> currentList,
    String draggedId,
    String targetId,
  ) async {
    if (draggedId == targetId) return;
    final ids = currentList.map((c) => c.id).toList();
    final oldIdx = ids.indexOf(draggedId);
    final newIdx = ids.indexOf(targetId);
    if (oldIdx < 0 || newIdx < 0) return;
    ids.removeAt(oldIdx);
    ids.insert(newIdx, draggedId);
    setState(() {
      _categoryOrder = ids;
      _dragHoverCatId = null;
    });
    await AppSyncStore.setStringList(_catOrderPrefsKey, ids);
  }

  @override
  void dispose() {
    _newUnitCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final catsAsync = ref.watch(categoriesListProvider);
    final itemsAsync = ref.watch(itemsListProvider);
    final varsAsync = ref.watch(variantsListProvider);

    final cats = catsAsync.value ?? const <CategoryModel>[];
    final items = itemsAsync.value ?? const <ItemModel>[];
    final variants = varsAsync.value ?? const <VariantModel>[];

    // Add any units discovered in variants
    for (final v in variants) {
      final u = v.unit.trim().toLowerCase();
      if (u.isNotEmpty && !_units.containsKey(u)) {
        _units[u] = true;
      }
    }

    final orderIndex = <String, int>{
      for (var i = 0; i < _categoryOrder.length; i++) _categoryOrder[i]: i,
    };
    final sortedCats =
        (_showDisabled ? [...cats] : cats.where((c) => c.isActive).toList())
          ..sort((a, b) {
            final activeCmp = (b.isActive ? 1 : 0).compareTo(
              a.isActive ? 1 : 0,
            );
            if (activeCmp != 0) return activeCmp;
            final ia = orderIndex[a.id] ?? 100000;
            final ib = orderIndex[b.id] ?? 100000;
            if (ia != ib) return ia.compareTo(ib);
            return a.name.toLowerCase().compareTo(b.name.toLowerCase());
          });

    final activeCatId = sortedCats.any((c) => c.id == _selectedCatId)
        ? _selectedCatId
        : (sortedCats.isNotEmpty ? sortedCats.first.id : null);

    final catItems = activeCatId == null
        ? const <ItemModel>[]
        : (items
              .where(
                (i) =>
                    i.categoryId == activeCatId &&
                    (_showDisabled || i.isActive),
              )
              .toList()
            ..sort(
              (a, b) => (b.isActive ? 1 : 0).compareTo(a.isActive ? 1 : 0),
            ));

    final activeItemId = catItems.any((i) => i.id == _selectedItemId)
        ? _selectedItemId
        : (catItems.isNotEmpty ? catItems.first.id : null);

    final itemVariants = activeItemId == null
        ? const <VariantModel>[]
        : (variants
              .where(
                (v) =>
                    v.itemId == activeItemId && (_showDisabled || v.isActive),
              )
              .toList()
            ..sort(
              (a, b) => (b.isActive ? 1 : 0).compareTo(a.isActive ? 1 : 0),
            ));

    final isLoading =
        (catsAsync.isLoading && cats.isEmpty) ||
        (itemsAsync.isLoading && items.isEmpty);

    return Scaffold(
      drawer: const AdminDrawer(),
        appBar: AppBar(
          leading: const AdminDrawerMenuButton(),
          title: const Text('Inventory › Index'),
          actions: [
            IconButton(
              tooltip: 'Refresh',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: () {
                ref.invalidate(categoriesListProvider);
                ref.invalidate(itemsListProvider);
                ref.invalidate(variantsListProvider);
              },
            ),
            const BackButton(),
          ],
        ),
        body: isLoading
            ? const AdminLoadingView(message: 'Loading catalogue...')
            : RefreshIndicator(
                color: AdminColors.goldDark,
                onRefresh: () async {
                  ref.invalidate(categoriesListProvider);
                  ref.invalidate(itemsListProvider);
                  ref.invalidate(variantsListProvider);
                },
                child: ResponsiveContainer(
                  maxWidth: 920,
                  child: Padding(
                    padding: EdgeInsets.all(Responsive.pagePadding(context)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                      // Show Inactive / Disabled checkbox directly above the table
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () =>
                              setState(() => _showDisabled = !_showDisabled),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 22,
                                height: 22,
                                child: Checkbox(
                                  value: _showDisabled,
                                  activeColor: AdminColors.charcoal,
                                  materialTapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  visualDensity: VisualDensity.compact,
                                  onChanged: (v) => setState(
                                    () => _showDisabled = v ?? false,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Text(
                                'Show Inactive Inventory',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: AdminColors.charcoal,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // 3-Column Index Grid: Category | Item | Variant
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            color: AdminColors.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AdminColors.border),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Column(
                            children: [
                            // Header Row
                            Container(
                              color: AdminColors.background,
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Row(
                                children: [
                                  Expanded(
                                    flex: 4,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                      ),
                                      child: Text(
                                        'Category ',
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: AdminColors.muted,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 3,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                      ),
                                      child: Text(
                                        'Item (${catItems.length})',
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: AdminColors.muted,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 3,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                      ),
                                      child: Text(
                                        'Variant (${itemVariants.length})',
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: AdminColors.muted,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Divider(height: 1),

                            // Top "+ Add" Row
                            Row(
                              children: [
                                Expanded(
                                  flex: 4,
                                  child: InkWell(
                                    onTap: () => _showCategoryDialog(),
                                    child: const Padding(
                                      padding: EdgeInsets.symmetric(
                                        vertical: 10,
                                        horizontal: 10,
                                      ),
                                      child: Text(
                                        '+ Add',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: AdminColors.charcoal,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 3,
                                  child: Container(
                                    decoration: const BoxDecoration(
                                      border: Border(
                                        left: BorderSide(
                                          color: AdminColors.border,
                                        ),
                                        right: BorderSide(
                                          color: AdminColors.border,
                                        ),
                                      ),
                                    ),
                                    child: InkWell(
                                      onTap: activeCatId == null
                                          ? null
                                          : () => _showItemDialog(
                                              cats,
                                              defaultCatId: activeCatId,
                                            ),
                                      child: const Padding(
                                        padding: EdgeInsets.symmetric(
                                          vertical: 10,
                                          horizontal: 10,
                                        ),
                                        child: Text(
                                          '+ Add',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: AdminColors.charcoal,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 3,
                                  child: InkWell(
                                    onTap: activeItemId == null
                                        ? null
                                        : () => _openNewVariantCalcEditor(
                                            cats,
                                            items,
                                            activeItemId,
                                          ),
                                    child: const Padding(
                                      padding: EdgeInsets.symmetric(
                                        vertical: 10,
                                        horizontal: 10,
                                      ),
                                      child: Text(
                                        '+ Add',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: AdminColors.charcoal,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            const Divider(height: 1),

                            // 3 Columns Body (scrollable while headers & +Add stay fixed)
                            Expanded(
                              child: SingleChildScrollView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                child: IntrinsicHeight(
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                  // Column 1: Categories
                                  Expanded(
                                    flex: 4,
                                    child: Container(
                                      decoration: const BoxDecoration(
                                        border: Border(
                                          right: BorderSide(
                                            color: AdminColors.border,
                                          ),
                                        ),
                                      ),
                                      child: Column(
                                        children: [
                                          for (final c in sortedCats)
                                            _draggableCatCell(
                                              c: c,
                                              selected: c.id == activeCatId,
                                              items: items,
                                              sortedCats: sortedCats,
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),

                                  // Column 2: Items
                                  Expanded(
                                    flex: 3,
                                    child: Container(
                                      decoration: const BoxDecoration(
                                        border: Border(
                                          right: BorderSide(
                                            color: AdminColors.border,
                                          ),
                                        ),
                                      ),
                                      child: Column(
                                        children: [
                                          for (final it in catItems)
                                            _itemCell(
                                              it: it,
                                              selected: it.id == activeItemId,
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),

                                  // Column 3: Variants
                                  Expanded(
                                    flex: 3,
                                    child: Column(
                                      children: [
                                        for (final v in itemVariants)
                                          _variantCell(v, cats, items),
                                      ],
                                    ),
                                  ),
                                ],
                                  ),
                                ),
                              ),
                            ),

                            const Divider(height: 1),

                            // Bottom Totals Row
                            Container(
                              color: AdminColors.goldSoft,
                              child: Row(
                                children: [
                                  Expanded(
                                    flex: 4,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 9,
                                      ),
                                      child: Text(
                                        'Total: ${sortedCats.length}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: AdminColors.charcoal,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 3,
                                    child: Container(
                                      decoration: const BoxDecoration(
                                        border: Border(
                                          left: BorderSide(
                                            color: AdminColors.border,
                                          ),
                                          right: BorderSide(
                                            color: AdminColors.border,
                                          ),
                                        ),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 9,
                                      ),
                                      child: Text(
                                        'Total: ${catItems.length}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: AdminColors.charcoal,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 3,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 9,
                                      ),
                                      child: Text(
                                        'Total: ${itemVariants.length}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: AdminColors.charcoal,
                                        ),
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
                      const SizedBox(height: 10),
                      const Text(
                        'Tap a highlighted category or item again to edit it.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AdminColors.muted,
                          fontStyle: FontStyle.italic,
                        ),
                      ),

                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ),
      );
  }

  Widget _draggableCatCell({
    required CategoryModel c,
    required bool selected,
    required List<ItemModel> items,
    required List<CategoryModel> sortedCats,
  }) {
    final cell = _catCell(
      c: c,
      selected: selected,
      items: items,
      isDropTarget: _dragHoverCatId == c.id,
    );
    return DragTarget<String>(
      onWillAcceptWithDetails: (details) => details.data != c.id,
      onMove: (_) {
        if (_dragHoverCatId != c.id) {
          setState(() => _dragHoverCatId = c.id);
        }
      },
      onLeave: (_) {
        if (_dragHoverCatId == c.id) {
          setState(() => _dragHoverCatId = null);
        }
      },
      onAcceptWithDetails: (details) {
        _reorderCategory(sortedCats, details.data, c.id);
      },
      builder: (_, _, _) => LongPressDraggable<String>(
        data: c.id,
        feedback: Material(
          elevation: 6,
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            width: 160,
            child: Opacity(opacity: 0.92, child: cell),
          ),
        ),
        childWhenDragging: Opacity(opacity: 0.35, child: cell),
        onDragEnd: (_) {
          if (_dragHoverCatId != null) {
            setState(() => _dragHoverCatId = null);
          }
        },
        child: cell,
      ),
    );
  }

  Widget _catCell({
    required CategoryModel c,
    required bool selected,
    required List<ItemModel> items,
    bool isDropTarget = false,
  }) {
    final firstItem = items.where((i) => i.categoryId == c.id).firstOrNull;
    final hsn = c.hsnCode.isNotEmpty
        ? c.hsnCode
        : (firstItem?.hsnCode.isNotEmpty == true ? firstItem!.hsnCode : '-');
    final gst = c.hsnCode.isNotEmpty
        ? c.gstPercent
        : (firstItem?.gstPercent ?? c.gstPercent);
    final meta = '$hsn · ${gst.toStringAsFixed(0)}%';
    return InkWell(
      onTap: () {
        if (selected) {
          _showCategoryDialog(existing: c);
        } else {
          setState(() {
            _selectedCatId = c.id;
            _selectedItemId = null;
          });
        }
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
        decoration: BoxDecoration(
          color: !c.isActive
              ? (selected ? AdminColors.charcoal : const Color(0xFF2B2D31))
              : (selected ? const Color(0xFFF6E08B) : Colors.transparent),
          border: Border(
            top: isDropTarget
                ? const BorderSide(color: AdminColors.goldDark, width: 2.2)
                : BorderSide.none,
            bottom: const BorderSide(color: AdminColors.border),
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.drag_indicator_rounded,
              size: 16,
              color: !c.isActive ? Colors.white54 : AdminColors.muted,
            ),
            const SizedBox(width: 2),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.name,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      color: !c.isActive ? Colors.white : AdminColors.charcoal,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    !c.isActive ? '$meta · Inactive' : meta,
                    style: TextStyle(
                      fontSize: 11,
                      color: !c.isActive ? Colors.white70 : AdminColors.muted,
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

  Widget _itemCell({required ItemModel it, required bool selected}) {
    return InkWell(
      onTap: () {
        if (selected) {
          _showItemDialog(
            ref.read(categoriesListProvider).value ?? const [],
            existing: it,
          );
        } else {
          setState(() => _selectedItemId = it.id);
        }
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
        decoration: BoxDecoration(
          color: !it.isActive
              ? (selected ? AdminColors.charcoal : const Color(0xFF2B2D31))
              : (selected ? const Color(0xFFF6E08B) : Colors.transparent),
          border: const Border(bottom: BorderSide(color: AdminColors.border)),
        ),
        child: Text(
          !it.isActive ? '${it.name} (Off)' : it.name,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: !it.isActive ? Colors.white : AdminColors.charcoal,
          ),
        ),
      ),
    );
  }

  Widget _variantCell(
    VariantModel v,
    List<CategoryModel> cats,
    List<ItemModel> items,
  ) {
    final isWt = v.pricingMode == 'weight';
    final unitUpper = v.unit.trim().toUpperCase();
    final isGramUnit = isWt || unitUpper == 'GR' || unitUpper == 'GM';
    final rates = ref.watch(ratesListProvider).value ?? const <RateEntry>[];
    final dynSource =
        DynamicRateVariantStore.get(v.id) ??
        (isGramUnit
            ? inferGramRateSource(
                v.categoryName,
                v.itemName,
                v.variantName,
                rates,
              )
            : null);
    final dynRate = dynSource != null
        ? resolveDynamicRateEntry(rates, dynSource)?.todayRate
        : null;
    final displayRate = (dynRate != null && dynRate > 0) ? dynRate : v.rate;
    final priceText = isWt
        ? (displayRate > 0
              ? (v.weightGrams > 0
                    ? '₹${displayRate.toStringAsFixed(0)} × ${v.weightGrams == v.weightGrams.roundToDouble() ? v.weightGrams.round() : v.weightGrams} $unitUpper = ₹${(displayRate * v.weightGrams).toStringAsFixed(0)}'
                    : '₹${displayRate.toStringAsFixed(0)}/$unitUpper')
              : 'open')
        : '₹${displayRate.toStringAsFixed(0)}';
    return InkWell(
      onTap: () => _openVariantCalcEditor(v),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: !v.isActive ? const Color(0xFF2B2D31) : Colors.transparent,
          border: const Border(bottom: BorderSide(color: AdminColors.border)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    v.variantName,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: !v.isActive ? Colors.white : AdminColors.charcoal,
                    ),
                  ),
                  Text(
                    '$priceText${!v.isActive ? ' · Off' : ''}',
                    style: TextStyle(
                      fontSize: 11,
                      color: !v.isActive ? Colors.white70 : AdminColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: () => _openVariantCalcEditor(v),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Icon(
                  Icons.edit_outlined,
                  size: 16,
                  color: !v.isActive ? Colors.white70 : AdminColors.charcoalSoft,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openNewVariantCalcEditor(
    List<CategoryModel> cats,
    List<ItemModel> items,
    String itemId,
  ) async {
    final item = items.where((i) => i.id == itemId).firstOrNull;
    if (item == null) return;
    final cat = cats.where((c) => c.id == item.categoryId).firstOrNull;
    final draftVariant = VariantModel(
      id: '',
      categoryId: item.categoryId,
      categoryName: cat?.name ?? item.categoryName,
      itemId: item.id,
      itemName: item.name,
      hsnCode: item.hsnCode.isNotEmpty ? item.hsnCode : (cat?.hsnCode ?? ''),
      variantName: '',
      rate: 0,
      gstPercent: item.gstPercent > 0
          ? item.gstPercent
          : (cat?.gstPercent ?? 3.0),
      unit: 'PC',
    );
    await _openVariantCalcEditor(draftVariant, isNew: true);
  }

  Future<void> _openVariantCalcEditor(
    VariantModel v, {
    bool isNew = false,
  }) async {
    final usedInBill = isNew
        ? false
        : await ref.read(itemsRepositoryProvider).isVariantUsedInBill(v.id);
    final rawSettings =
        ref.read(incentiveSettingsProvider).value ??
        await ref.read(incentivesRepositoryProvider).fetchSettings();
    final rules = rawSettings
        .where(
          (r) =>
              r['is_active'] == true &&
              (r['item_id'] == null || r['item_id'] == v.itemId),
        )
        .map(
          (r) => (
            roleCode: r['role_code'] as String? ?? '',
            roleName: r['role_name'] as String? ?? '',
            percentage: (r['percentage'] as num?)?.toDouble() ?? 0,
          ),
        )
        .toList();
    if (!mounted) return;
    await VariantCalcMetaStore.ensureLoaded();
    final meta = isNew ? null : VariantCalcMetaStore.get(v.id);
    if (!mounted) return;

    final u = v.unit.toLowerCase();
    final isGram = u == 'gr' || u == 'gm';
    final initialQty = (isGram && v.weightGrams > 0) ? v.weightGrams : 1.0;

    final draft = DraftBillLine(
      variant: v,
      quantity: initialQty,
      weightGrams: v.weightGrams,
      discountPercent: v.discountPercent,
      valueAdditionPercent: v.valueAdditionPercent,
      less1Percent: meta?.less1 ?? v.discountPercent,
      less2Percent: meta?.less2 ?? 0,
      va1Percent: meta?.va1 ?? v.valueAdditionPercent,
      va2Percent: meta?.va2 ?? 0,
      roundOffPercent: meta?.roundPct ?? 0,
      roundOffRupees: meta?.roundRs ?? 0,
      unit: v.unit.toLowerCase(),
      applyBillLevelOff: false,
    );

    var allItems = ref.read(itemsListProvider).value ?? const <ItemModel>[];
    if (allItems.isEmpty) {
      try {
        allItems = await ref.read(itemsListProvider.future);
      } catch (_) {}
    }
    if (!mounted) return;

    final updated = await Navigator.of(context).push<DraftBillLine>(
      MaterialPageRoute(
        builder: (routeCtx) => BillLineEditorScreen(
          line: draft,
          employees: const [],
          isCatalogueMode: true,
          titleOverride: isNew
              ? '${v.itemName.toUpperCase()} (NEW VARIANT)'
              : '${v.itemName.toUpperCase()} (${v.variantName})',
          incentiveRules: rules,
          availableItems: allItems,
          onDelete: (isNew || usedInBill)
              ? null
              : () async {
                  final ok = await showDialog<bool>(
                    context: routeCtx,
                    builder: (dCtx) => AlertDialog(
                      title: const Text('Delete Variant'),
                      content: Text(
                        'Delete "${v.variantName}"? This cannot be undone.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(dCtx).pop(false),
                          child: const Text('Cancel'),
                        ),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: AdminColors.danger,
                          ),
                          onPressed: () => Navigator.of(dCtx).pop(true),
                          child: const Text('Delete'),
                        ),
                      ],
                    ),
                  );
                  if (ok != true) return;
                  try {
                    await ref.read(itemsRepositoryProvider).deleteVariant(v.id);
                    await TrashStore.addItem(
                      entityType: 'variant',
                      label: v.variantName,
                      subtitle: v.itemName,
                    );
                    ref.invalidate(variantsListProvider);
                    if (routeCtx.mounted) Navigator.of(routeCtx).pop();
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('${v.variantName} deleted')),
                      );
                    }
                  } catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(SupabaseService.readableError(e)),
                        ),
                      );
                    }
                  }
                },
        ),
      ),
    );
    if (updated == null || !mounted) return;

    final editedName = updated.variantNameOverride?.trim() ?? '';
    final finalName = editedName.isNotEmpty
        ? editedName
        : (v.variantName.trim().isNotEmpty
              ? v.variantName.trim()
              : '${v.itemName} @ ${updated.effectiveRate.toStringAsFixed(0)}');

    try {
      final compoundDisc =
          (100 -
                  (100 - updated.less1Percent) *
                      (100 - updated.less2Percent) /
                      100)
              .clamp(0.0, 100.0)
              .toDouble();
      final savedId = await ref
          .read(itemsRepositoryProvider)
          .saveVariant(
            id: isNew ? null : v.id,
            categoryId: updated.variant.categoryId,
            itemId: updated.variant.itemId,
            variantName: finalName,
            pricingMode: updated.unit.toLowerCase() == 'gr'
                ? 'weight'
                : 'fixed',
            rate: updated.effectiveRate,
            discountPercent: compoundDisc,
            valueAdditionPercent: updated.va1Percent + updated.va2Percent,
            unit: updated.unit.toUpperCase(),
            gstPercent: updated.variant.gstPercent,
            incentivePerPiece:
                updated.incentivePerPieceOverride ?? v.incentivePerPiece,
            weightGrams: updated.weightGrams,
            availableQty: v.availableQty,
            isActive: v.isActive,
          );
      await VariantCalcMetaStore.set(
        savedId,
        VariantCalcMeta(
          less1: updated.less1Percent,
          less2: updated.less2Percent,
          va1: updated.va1Percent,
          va2: updated.va2Percent,
          va2PerPiece: updated.va2PerPiece,
          va2FlatAmount: updated.va2FlatAmount,
          roundPct: updated.roundOffPercent,
          roundRs: updated.roundOffRupees,
          description: updated.note,
          incentiveByPercent: updated.incentiveByPercent,
          incentivePercent: updated.incentivePercent,
          incentivePerPiece: updated.incentivePerPieceOverride ?? 0,
        ),
      );
      final rs = updated.rateSource;
      final isDynamic =
          rs == 'dynamic_gold' ||
          rs == 'dynamic_silver' ||
          (rs?.startsWith('dynamic:') ?? false);
      await DynamicRateVariantStore.set(savedId, isDynamic ? rs : null);
      ref.invalidate(variantsListProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$finalName ${isNew ? 'added' : 'updated'}!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(SupabaseService.readableError(e))),
        );
      }
    }
  }

  Future<void> _showCategoryDialog({CategoryModel? existing}) async {
    final usedInBill = existing != null
        ? await ref
              .read(itemsRepositoryProvider)
              .isCategoryUsedInBill(existing.id)
        : false;
    if (!mounted) return;

    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final hsnCtrl = TextEditingController(text: existing?.hsnCode ?? '');
    final gstCtrl = TextEditingController(
      text: (existing?.gstPercent ?? 3.0).toString(),
    );
    bool active = existing?.isActive ?? true;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(existing == null ? 'Add Category' : 'Edit Category'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Category Name *',
                  ),
                  validator: (v) =>
                      AppValidators.requiredField(v, 'Category name'),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: hsnCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'HSN Code',
                    hintText: 'e.g. 7114',
                  ),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: gstCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'GST Rate (%)',
                    hintText: 'e.g. 3',
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Active'),
                  value: active,
                  onChanged: (v) => setLocal(() => active = v),
                ),
                if (usedInBill)
                  const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: Text(
                      'Bill generated for this category — cannot be deleted.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AdminColors.warning,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            if (existing != null && !usedInBill)
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: AdminColors.danger,
                ),
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: const Text('Delete'),
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: ctx,
                    builder: (dCtx) => AlertDialog(
                      title: const Text('Delete Category'),
                      content: Text(
                        'Delete "${existing.name}" and its unbilled items? This cannot be undone.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(dCtx).pop(false),
                          child: const Text('Cancel'),
                        ),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: AdminColors.danger,
                          ),
                          onPressed: () => Navigator.of(dCtx).pop(true),
                          child: const Text('Delete'),
                        ),
                      ],
                    ),
                  );
                  if (ok != true) return;
                  try {
                    await ref
                        .read(categoriesRepositoryProvider)
                        .deleteCategory(existing.id);
                    await TrashStore.addItem(
                      entityType: 'category',
                      label: existing.name,
                    );
                    ref.invalidate(categoriesListProvider);
                    ref.invalidate(itemsListProvider);
                    ref.invalidate(variantsListProvider);
                    if (ctx.mounted) Navigator.of(ctx).pop();
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('${existing.name} deleted')),
                      );
                    }
                  } catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(SupabaseService.readableError(e)),
                        ),
                      );
                    }
                  }
                },
              ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                try {
                  await ref
                      .read(categoriesRepositoryProvider)
                      .save(
                        id: existing?.id,
                        name: nameCtrl.text,
                        hsnCode: hsnCtrl.text,
                        gstPercent: double.tryParse(gstCtrl.text.trim()) ?? 3.0,
                        isActive: active,
                      );
                  ref.invalidate(categoriesListProvider);
                  if (ctx.mounted) Navigator.of(ctx).pop();
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(SupabaseService.readableError(e))),
                    );
                  }
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showItemDialog(
    List<CategoryModel> cats, {
    ItemModel? existing,
    String? defaultCatId,
  }) async {
    final usedInBill = existing != null
        ? await ref.read(itemsRepositoryProvider).isItemUsedInBill(existing.id)
        : false;
    if (!mounted) return;

    final formKey = GlobalKey<FormState>();
    String catId =
        existing?.categoryId ??
        defaultCatId ??
        (cats.isNotEmpty ? cats.first.id : '');
    final initialCat = cats.where((c) => c.id == catId).firstOrNull;
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final hsnCtrl = TextEditingController(
      text: existing?.hsnCode ??
          (initialCat != null && initialCat.hsnCode.isNotEmpty
              ? initialCat.hsnCode
              : '7117'),
    );
    final gstCtrl = TextEditingController(
      text: (existing?.gstPercent ?? initialCat?.gstPercent ?? 3.0).toString(),
    );
    bool active = existing?.isActive ?? true;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(existing == null ? 'Add Item' : 'Edit Item'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: cats.any((c) => c.id == catId)
                        ? catId
                        : (cats.isNotEmpty ? cats.first.id : null),
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Category *'),
                    items: cats
                        .map(
                          (c) => DropdownMenuItem(
                            value: c.id,
                            child: Text(c.name),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        final pickedCat =
                            cats.where((c) => c.id == v).firstOrNull;
                        setLocal(() {
                          catId = v;
                          if (pickedCat != null) {
                            if (pickedCat.hsnCode.isNotEmpty) {
                              hsnCtrl.text = pickedCat.hsnCode;
                            }
                            gstCtrl.text = pickedCat.gstPercent.toString();
                          }
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Item Name *'),
                    validator: (v) =>
                        AppValidators.requiredField(v, 'Item name'),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: hsnCtrl,
                    readOnly: true,
                    enabled: false,
                    decoration: const InputDecoration(
                      labelText: 'HSN Code (from Category)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: gstCtrl,
                    readOnly: true,
                    enabled: false,
                    decoration: const InputDecoration(
                      labelText: 'GST % (from Category)',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Active'),
                    value: active,
                    onChanged: (v) => setLocal(() => active = v),
                  ),
                  if (usedInBill)
                    const Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: Text(
                        'Bill generated for this item — cannot be deleted.',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AdminColors.warning,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            if (existing != null && !usedInBill)
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: AdminColors.danger,
                ),
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: const Text('Delete'),
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: ctx,
                    builder: (dCtx) => AlertDialog(
                      title: const Text('Delete Item'),
                      content: Text(
                        'Delete "${existing.name}" and its unbilled variants? This cannot be undone.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(dCtx).pop(false),
                          child: const Text('Cancel'),
                        ),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: AdminColors.danger,
                          ),
                          onPressed: () => Navigator.of(dCtx).pop(true),
                          child: const Text('Delete'),
                        ),
                      ],
                    ),
                  );
                  if (ok != true) return;
                  try {
                    await ref
                        .read(itemsRepositoryProvider)
                        .deleteItem(existing.id);
                    await TrashStore.addItem(
                      entityType: 'item',
                      label: existing.name,
                    );
                    ref.invalidate(itemsListProvider);
                    ref.invalidate(variantsListProvider);
                    if (ctx.mounted) Navigator.of(ctx).pop();
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('${existing.name} deleted')),
                      );
                    }
                  } catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(SupabaseService.readableError(e)),
                        ),
                      );
                    }
                  }
                },
              ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                try {
                  await ref
                      .read(itemsRepositoryProvider)
                      .saveItem(
                        id: existing?.id,
                        categoryId: catId,
                        name: nameCtrl.text,
                        hsnCode: hsnCtrl.text,
                        gstPercent: double.tryParse(gstCtrl.text.trim()) ?? 3.0,
                        description: existing?.description ?? '',
                        isActive: active,
                      );
                  ref.invalidate(itemsListProvider);
                  if (ctx.mounted) Navigator.of(ctx).pop();
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(SupabaseService.readableError(e))),
                    );
                  }
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
