import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/supabase_service.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/responsive.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/admin_widgets.dart';
import '../../shared/admin_shell.dart';
import '../categories/categories_screen.dart';
import 'item_models.dart';
import 'items_repository.dart';

class ItemsAdminScreen extends ConsumerWidget {
  const ItemsAdminScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        drawer: const AdminDrawer(),
        appBar: AppBar(
          leading: const AdminDrawerMenuButton(),
          title: const Text('Items & Variants'),
          actions: const [BackButton()],
          bottom: const TabBar(
            indicatorColor: AdminColors.goldDark,
            labelColor: AdminColors.charcoal,
            unselectedLabelColor: AdminColors.muted,
            labelStyle: TextStyle(fontWeight: FontWeight.w700),
            tabs: [
              Tab(text: 'Items'),
              Tab(text: 'Variants'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _ItemsTab(),
            _VariantsTab(),
          ],
        ),
      ),
    );
  }
}

class _ItemsTab extends ConsumerWidget {
  const _ItemsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final itemsAsync = ref.watch(itemsListProvider);

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showItemDialog(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Add Item'),
      ),
      body: itemsAsync.when(
        loading: () => const AdminLoadingView(),
        error: (e, _) => AdminErrorView(
          error: e.toString(),
          onRetry: () => ref.invalidate(itemsListProvider),
        ),
        data: (items) {
          if (items.isEmpty) {
            return AdminEmptyView(
              icon: Icons.diamond_outlined,
              title: 'No items yet',
              subtitle: 'Add items with HSN code and GST % (e.g. Ring, 7114, 3%).',
              actionLabel: 'Add Item',
              onAction: () => _showItemDialog(context, ref),
            );
          }
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(itemsListProvider),
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, idx) {
                final i = items[idx];
                return Card(
                  child: ListTile(
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                            i.name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        AdminStatusBadge.active(i.isActive),
                      ],
                    ),
                    subtitle: Text(
                      '${i.categoryName}  •  HSN: ${i.hsnCode}  •  GST: ${AppFormat.percent(i.gstPercent)}',
                      style: const TextStyle(fontSize: 12),
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () => confirmEditWithSnackBar(
                        context,
                        label: i.name,
                        onConfirm: () =>
                            _showItemDialog(context, ref, existing: i),
                      ),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }

  void _showItemDialog(
    BuildContext context,
    WidgetRef ref, {
    ItemModel? existing,
  }) {
    final cats = ref.read(categoriesListProvider).value ?? [];
    if (cats.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Create a Category first.')),
      );
      return;
    }
    final formKey = GlobalKey<FormState>();
    String catId = existing?.categoryId ?? cats.first.id;
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final hsnCtrl = TextEditingController(text: existing?.hsnCode ?? '');
    final gstCtrl = TextEditingController(
      text: (existing?.gstPercent ?? 3.0).toString(),
    );
    final descCtrl = TextEditingController(text: existing?.description ?? '');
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
                    initialValue:
                        cats.any((c) => c.id == catId) ? catId : cats.first.id,
                    decoration: const InputDecoration(labelText: 'Category *'),
                    items: cats
                        .map((c) =>
                            DropdownMenuItem(value: c.id, child: Text(c.name)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setLocal(() => catId = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Item Name *'),
                    validator: (v) => AppValidators.requiredField(v, 'Name'),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: hsnCtrl,
                          decoration:
                              const InputDecoration(labelText: 'HSN Code'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: gstCtrl,
                          keyboardType: TextInputType.number,
                          decoration:
                              const InputDecoration(labelText: 'GST % *'),
                          validator: AppValidators.percent,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: descCtrl,
                    decoration: const InputDecoration(labelText: 'Description'),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Active'),
                    value: active,
                    onChanged: (v) => setLocal(() => active = v),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                try {
                  await ref.read(itemsRepositoryProvider).saveItem(
                        id: existing?.id,
                        categoryId: catId,
                        name: nameCtrl.text,
                        hsnCode: hsnCtrl.text,
                        gstPercent: double.parse(gstCtrl.text.trim()),
                        description: descCtrl.text,
                        isActive: active,
                      );
                  ref.invalidate(itemsListProvider);
                  ref.invalidate(variantsListProvider);
                  if (ctx.mounted) Navigator.of(ctx).pop();
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(SupabaseService.readableError(e)),
                      ),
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

class _VariantsTab extends ConsumerWidget {
  const _VariantsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final varsAsync = ref.watch(variantsListProvider);

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showVariantDialog(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Add Variant'),
      ),
      body: varsAsync.when(
        loading: () => const AdminLoadingView(),
        error: (e, _) => AdminErrorView(
          error: e.toString(),
          onRetry: () => ref.invalidate(variantsListProvider),
        ),
        data: (list) {
          if (list.isEmpty) {
            return AdminEmptyView(
              icon: Icons.layers_outlined,
              title: 'No variants yet',
              subtitle:
                  'Add variants like Ring @500, Ring @800, Ring @1100 (fixed or weight-based).',
              actionLabel: 'Add Variant',
              onAction: () => _showVariantDialog(context, ref),
            );
          }
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(variantsListProvider),
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, idx) {
                final v = list[idx];
                return Card(
                  child: ListTile(
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                            v.variantName,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          AppFormat.inrExact(v.rate),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: AdminColors.goldDark,
                          ),
                        ),
                      ],
                    ),
                    subtitle: Text(
                      '${v.categoryName} • ${v.itemName} • ${v.pricingMode == "weight" ? "Weight" : "Fixed"}\nDisc: ${v.discountPercent}% • VA: ${v.valueAdditionPercent}% • GST: ${v.gstPercent}% • Inc/pc: ₹${v.incentivePerPiece.toStringAsFixed(0)} • Qty: ${v.availableQty}',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    isThreeLine: true,
                    trailing: IconButton(
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () => confirmEditWithSnackBar(
                        context,
                        label: v.variantName,
                        onConfirm: () =>
                            _showVariantDialog(context, ref, existing: v),
                      ),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }

  void _showVariantDialog(
    BuildContext context,
    WidgetRef ref, {
    VariantModel? existing,
  }) {
    final items = ref.read(itemsListProvider).value ?? [];
    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Create an Item first.')),
      );
      return;
    }

    final formKey = GlobalKey<FormState>();
    String itemId = existing?.itemId ?? items.first.id;
    String pricingMode = existing?.pricingMode ?? 'fixed';
    String unit = existing?.unit ?? 'PC';
    final nameCtrl = TextEditingController(text: existing?.variantName ?? '');
    final rateCtrl = TextEditingController(
      text: existing != null ? existing.rate.toString() : '',
    );
    final discCtrl = TextEditingController(
      text: (existing?.discountPercent ?? 0).toString(),
    );
    final vaCtrl = TextEditingController(
      text: (existing?.valueAdditionPercent ?? 0).toString(),
    );
    final gstCtrl = TextEditingController(
      text: (existing?.gstPercent ?? 3.0).toString(),
    );
    final incCtrl = TextEditingController(
      text: (existing?.incentivePerPiece ?? 0).toString(),
    );
    final wtCtrl = TextEditingController(
      text: (existing?.weightGrams ?? 0).toString(),
    );
    final qtyCtrl = TextEditingController(
      text: (existing?.availableQty ?? 0).toString(),
    );
    bool active = existing?.isActive ?? true;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(existing == null ? 'Add Variant' : 'Edit Variant'),
          content: SizedBox(
            width: responsiveDialogMaxWidth(ctx, max: 480),
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: items.any((i) => i.id == itemId)
                          ? itemId
                          : items.first.id,
                      decoration: const InputDecoration(labelText: 'Item *'),
                      items: items
                          .map((i) => DropdownMenuItem(
                                value: i.id,
                                child: Text('${i.name} (${i.categoryName})'),
                              ))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) {
                          final picked = items.firstWhere((i) => i.id == v);
                          setLocal(() {
                            itemId = v;
                            gstCtrl.text = picked.gstPercent.toString();
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Variant Name * (e.g. Ring @1100)',
                      ),
                      validator: (v) =>
                          AppValidators.requiredField(v, 'Variant name'),
                    ),
                    const SizedBox(height: 10),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'fixed', label: Text('Fixed Price')),
                        ButtonSegment(value: 'weight', label: Text('Weight Based')),
                      ],
                      selected: {pricingMode},
                      onSelectionChanged: (s) =>
                          setLocal(() => pricingMode = s.first),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: rateCtrl,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: pricingMode == 'weight'
                                  ? 'Rate / Gram *'
                                  : 'Rate (₹) *',
                            ),
                            validator: (v) =>
                                AppValidators.nonNegativeNumber(v, 'rate'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue:
                                AppConstants.itemUnits.contains(unit)
                                    ? unit
                                    : 'PC',
                            decoration:
                                const InputDecoration(labelText: 'Unit'),
                            items: AppConstants.itemUnits
                                .map((u) =>
                                    DropdownMenuItem(value: u, child: Text(u)))
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setLocal(() => unit = v);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: discCtrl,
                            keyboardType: TextInputType.number,
                            decoration:
                                const InputDecoration(labelText: 'Disc %'),
                            validator: AppValidators.percent,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: vaCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'VA %'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: gstCtrl,
                            keyboardType: TextInputType.number,
                            decoration:
                                const InputDecoration(labelText: 'GST %'),
                            validator: AppValidators.percent,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: incCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Incentive/pc (₹)',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: wtCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Weight (g)',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: qtyCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Available Quantity',
                      ),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Active'),
                      value: active,
                      onChanged: (v) => setLocal(() => active = v),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                final pickedItem =
                    items.firstWhere((i) => i.id == itemId);
                try {
                  await ref.read(itemsRepositoryProvider).saveVariant(
                        id: existing?.id,
                        categoryId: pickedItem.categoryId,
                        itemId: itemId,
                        variantName: nameCtrl.text,
                        pricingMode: pricingMode,
                        rate: double.parse(rateCtrl.text.trim()),
                        discountPercent:
                            double.tryParse(discCtrl.text.trim()) ?? 0,
                        valueAdditionPercent:
                            double.tryParse(vaCtrl.text.trim()) ?? 0,
                        unit: unit,
                        gstPercent: double.tryParse(gstCtrl.text.trim()) ?? 3,
                        incentivePerPiece:
                            double.tryParse(incCtrl.text.trim()) ?? 0,
                        weightGrams: double.tryParse(wtCtrl.text.trim()) ?? 0,
                        availableQty: double.tryParse(qtyCtrl.text.trim()) ?? 0,
                        isActive: active,
                      );
                  ref.invalidate(variantsListProvider);
                  if (ctx.mounted) Navigator.of(ctx).pop();
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(SupabaseService.readableError(e)),
                      ),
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
