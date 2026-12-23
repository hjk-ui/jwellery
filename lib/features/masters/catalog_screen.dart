// [LEGACY - COMMENTED OUT FOR PHASE 1 ADMIN PANEL]
// Kept for reference only; active Phase 1 Admin code lives in the new modular structure.
// import 'package:flutter/material.dart';
// import 'package:flutter_riverpod/flutter_riverpod.dart';
// import 'package:uuid/uuid.dart';
//
// import '../../core/theme/app_theme.dart';
// import '../../core/utils/formatters.dart';
// import '../../models/commerce_models.dart';
// import '../../providers/app_provider.dart';
//
// const _uuid = Uuid();
//
// class CategoriesScreen extends ConsumerWidget {
//   const CategoriesScreen({super.key});
//
//   @override
//   Widget build(BuildContext context, WidgetRef ref) {
//     final state = ref.watch(appStateProvider);
//
//     return Scaffold(
//       appBar: AppBar(title: const Text('Jewellery Categories')),
//       floatingActionButton: FloatingActionButton.extended(
//         onPressed: () => _showDialog(context, ref),
//         icon: const Icon(Icons.add),
//         label: const Text('Add Category'),
//       ),
//       body: ListView.separated(
//         padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
//         itemCount: state.categories.length,
//         separatorBuilder: (_, _) => const SizedBox(height: 8),
//         itemBuilder: (_, idx) {
//           final c = state.categories[idx];
//           final count =
//               state.items.where((i) => i.categoryId == c.id).length;
//           return Card(
//             child: ListTile(
//               leading: const CircleAvatar(
//                 backgroundColor: AppColors.goldSoft,
//                 child: Icon(Icons.category_outlined, color: AppColors.goldDark),
//               ),
//               title: Text(
//                 c.name,
//                 style: const TextStyle(fontWeight: FontWeight.w700),
//               ),
//               subtitle: Text(
//                 'HSN: ${c.hsnCode} â€¢ GST: ${AppFormat.percent(c.gstRate)} â€¢ $count items',
//               ),
//               trailing: IconButton(
//                 icon: const Icon(Icons.edit_outlined),
//                 onPressed: () => _showDialog(context, ref, existing: c),
//               ),
//             ),
//           );
//         },
//       ),
//     );
//   }
//
//   void _showDialog(
//     BuildContext context,
//     WidgetRef ref, {
//     JewelleryCategory? existing,
//   }) {
//     final nameCtrl = TextEditingController(text: existing?.name ?? '');
//     final hsnCtrl = TextEditingController(text: existing?.hsnCode ?? '7113');
//     final gstCtrl = TextEditingController(
//       text: (existing?.gstRate ?? 3.0).toString(),
//     );
//
//     showDialog(
//       context: context,
//       builder: (ctx) => AlertDialog(
//         title: Text(existing == null ? 'Add Category' : 'Edit Category'),
//         content: Column(
//           mainAxisSize: MainAxisSize.min,
//           children: [
//             TextField(
//               controller: nameCtrl,
//               decoration: const InputDecoration(labelText: 'Category Name *'),
//             ),
//             const SizedBox(height: 10),
//             TextField(
//               controller: hsnCtrl,
//               decoration: const InputDecoration(labelText: 'HSN Code'),
//             ),
//             const SizedBox(height: 10),
//             TextField(
//               controller: gstCtrl,
//               keyboardType: TextInputType.number,
//               decoration: const InputDecoration(labelText: 'GST Rate (%)'),
//             ),
//           ],
//         ),
//         actions: [
//           TextButton(
//             onPressed: () => Navigator.of(ctx).pop(),
//             child: const Text('Cancel'),
//           ),
//           FilledButton(
//             onPressed: () {
//               if (nameCtrl.text.trim().isEmpty) return;
//               ref.read(appStateProvider.notifier).upsertCategory(
//                     JewelleryCategory(
//                       id: existing?.id ?? _uuid.v4(),
//                       name: nameCtrl.text.trim(),
//                       hsnCode: hsnCtrl.text.trim(),
//                       gstRate: double.tryParse(gstCtrl.text.trim()) ?? 3.0,
//                     ),
//                   );
//               Navigator.of(ctx).pop();
//             },
//             child: const Text('Save'),
//           ),
//         ],
//       ),
//     );
//   }
// }
//
// class ItemsVariantsScreen extends ConsumerWidget {
//   const ItemsVariantsScreen({super.key});
//
//   @override
//   Widget build(BuildContext context, WidgetRef ref) {
//     final state = ref.watch(appStateProvider);
//
//     return Scaffold(
//       appBar: AppBar(title: const Text('Items & Variants')),
//       floatingActionButton: FloatingActionButton.extended(
//         onPressed: () => _showItemDialog(context, ref),
//         icon: const Icon(Icons.add),
//         label: const Text('Add Item'),
//       ),
//       body: ListView.separated(
//         padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
//         itemCount: state.items.length,
//         separatorBuilder: (_, _) => const SizedBox(height: 10),
//         itemBuilder: (_, idx) {
//           final item = state.items[idx];
//           final cat = state.findCategory(item.categoryId);
//           final variants =
//               state.variants.where((v) => v.itemId == item.id).toList();
//           return Card(
//             child: ExpansionTile(
//               leading: const CircleAvatar(
//                 backgroundColor: AppColors.emeraldSoft,
//                 child: Icon(
//                   Icons.diamond_outlined,
//                   color: AppColors.emeraldDark,
//                 ),
//               ),
//               title: Text(
//                 item.name,
//                 style: const TextStyle(fontWeight: FontWeight.w800),
//               ),
//               subtitle: Text(
//                 '${cat?.name ?? "-"} â€¢ HSN ${item.hsnCode} â€¢ GST ${AppFormat.percent(item.gstRate)} â€¢ ${variants.length} variants',
//                 style: const TextStyle(fontSize: 12),
//               ),
//               trailing: IconButton(
//                 icon: const Icon(Icons.edit_outlined),
//                 onPressed: () => _showItemDialog(context, ref, existing: item),
//               ),
//               children: [
//                 ...variants.map(
//                   (v) => ListTile(
//                     dense: true,
//                     title: Text(
//                       v.name,
//                       style: const TextStyle(fontWeight: FontWeight.w700),
//                     ),
//                     subtitle: Text(
//                       'Wt: ${AppFormat.weight(v.weightGrams)} â€¢ Making: ${AppFormat.inrWhole(v.makingCharge)} â€¢ Inc/pc: ${AppFormat.inrWhole(v.incentivePerPiece)} â€¢ Stock: ${v.stockQty}',
//                       style: const TextStyle(fontSize: 11.5),
//                     ),
//                     trailing: Row(
//                       mainAxisSize: MainAxisSize.min,
//                       children: [
//                         Text(
//                           AppFormat.inrWhole(v.sellingPrice),
//                           style: const TextStyle(
//                             fontWeight: FontWeight.w800,
//                             color: AppColors.emeraldDark,
//                           ),
//                         ),
//                         IconButton(
//                           icon: const Icon(Icons.edit_outlined, size: 18),
//                           onPressed: () => _showVariantDialog(
//                             context,
//                             ref,
//                             itemId: item.id,
//                             existing: v,
//                           ),
//                         ),
//                       ],
//                     ),
//                   ),
//                 ),
//                 Padding(
//                   padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
//                   child: Align(
//                     alignment: Alignment.centerLeft,
//                     child: OutlinedButton.icon(
//                       onPressed: () =>
//                           _showVariantDialog(context, ref, itemId: item.id),
//                       style: OutlinedButton.styleFrom(
//                         minimumSize: const Size(0, 36),
//                       ),
//                       icon: const Icon(Icons.add, size: 16),
//                       label: const Text('Add Variant'),
//                     ),
//                   ),
//                 ),
//               ],
//             ),
//           );
//         },
//       ),
//     );
//   }
//
//   void _showItemDialog(
//     BuildContext context,
//     WidgetRef ref, {
//     JewelleryItem? existing,
//   }) {
//     final state = ref.read(appStateProvider);
//     final nameCtrl = TextEditingController(text: existing?.name ?? '');
//     final subCtrl = TextEditingController(text: existing?.subcategory ?? '');
//     final hsnCtrl = TextEditingController(text: existing?.hsnCode ?? '7114');
//     final gstCtrl =
//         TextEditingController(text: (existing?.gstRate ?? 3.0).toString());
//     final unitCtrl = TextEditingController(text: existing?.unit ?? 'PC');
//     String catId = existing?.categoryId ?? state.categories.first.id;
//
//     showDialog(
//       context: context,
//       builder: (ctx) => StatefulBuilder(
//         builder: (ctx, setLocal) => AlertDialog(
//           title: Text(existing == null ? 'Add Item' : 'Edit Item'),
//           content: SingleChildScrollView(
//             child: Column(
//               mainAxisSize: MainAxisSize.min,
//               children: [
//                 DropdownButtonFormField<String>(
//                   initialValue: catId,
//                   decoration: const InputDecoration(labelText: 'Category'),
//                   items: state.categories
//                       .map(
//                         (c) => DropdownMenuItem(value: c.id, child: Text(c.name)),
//                       )
//                       .toList(),
//                   onChanged: (v) {
//                     if (v != null) setLocal(() => catId = v);
//                   },
//                 ),
//                 const SizedBox(height: 10),
//                 TextField(
//                   controller: nameCtrl,
//                   decoration: const InputDecoration(labelText: 'Item Name *'),
//                 ),
//                 const SizedBox(height: 10),
//                 TextField(
//                   controller: subCtrl,
//                   decoration: const InputDecoration(labelText: 'Subcategory'),
//                 ),
//                 const SizedBox(height: 10),
//                 Row(
//                   children: [
//                     Expanded(
//                       child: TextField(
//                         controller: hsnCtrl,
//                         decoration: const InputDecoration(labelText: 'HSN'),
//                       ),
//                     ),
//                     const SizedBox(width: 8),
//                     Expanded(
//                       child: TextField(
//                         controller: gstCtrl,
//                         keyboardType: TextInputType.number,
//                         decoration: const InputDecoration(labelText: 'GST %'),
//                       ),
//                     ),
//                     const SizedBox(width: 8),
//                     Expanded(
//                       child: TextField(
//                         controller: unitCtrl,
//                         decoration: const InputDecoration(labelText: 'Unit'),
//                       ),
//                     ),
//                   ],
//                 ),
//               ],
//             ),
//           ),
//           actions: [
//             TextButton(
//               onPressed: () => Navigator.of(ctx).pop(),
//               child: const Text('Cancel'),
//             ),
//             FilledButton(
//               onPressed: () {
//                 if (nameCtrl.text.trim().isEmpty) return;
//                 ref.read(appStateProvider.notifier).upsertItem(
//                       JewelleryItem(
//                         id: existing?.id ?? _uuid.v4(),
//                         categoryId: catId,
//                         name: nameCtrl.text.trim(),
//                         subcategory: subCtrl.text.trim(),
//                         hsnCode: hsnCtrl.text.trim(),
//                         gstRate: double.tryParse(gstCtrl.text.trim()) ?? 3.0,
//                         unit: unitCtrl.text.trim().isEmpty
//                             ? 'PC'
//                             : unitCtrl.text.trim().toUpperCase(),
//                       ),
//                     );
//                 Navigator.of(ctx).pop();
//               },
//               child: const Text('Save'),
//             ),
//           ],
//         ),
//       ),
//     );
//   }
//
//   void _showVariantDialog(
//     BuildContext context,
//     WidgetRef ref, {
//     required String itemId,
//     ItemVariant? existing,
//   }) {
//     final nameCtrl = TextEditingController(text: existing?.name ?? '');
//     final skuCtrl = TextEditingController(text: existing?.sku ?? '');
//     final sellCtrl = TextEditingController(
//       text: existing != null ? existing.sellingPrice.toString() : '',
//     );
//     final wtCtrl = TextEditingController(
//       text: existing != null ? existing.weightGrams.toString() : '0',
//     );
//     final makingCtrl = TextEditingController(
//       text: existing != null ? existing.makingCharge.toString() : '0',
//     );
//     final discCtrl = TextEditingController(
//       text: existing != null ? existing.defaultDiscountPercent.toString() : '0',
//     );
//     final incCtrl = TextEditingController(
//       text: existing != null ? existing.incentivePerPiece.toString() : '0',
//     );
//     final stockCtrl = TextEditingController(
//       text: existing != null ? existing.stockQty.toString() : '10',
//     );
//
//     showDialog(
//       context: context,
//       builder: (ctx) => AlertDialog(
//         title: Text(existing == null ? 'Add Variant' : 'Edit Variant'),
//         content: SingleChildScrollView(
//           child: Column(
//             mainAxisSize: MainAxisSize.min,
//             children: [
//               TextField(
//                 controller: nameCtrl,
//                 decoration: const InputDecoration(labelText: 'Variant Name *'),
//               ),
//               const SizedBox(height: 10),
//               Row(
//                 children: [
//                   Expanded(
//                     child: TextField(
//                       controller: skuCtrl,
//                       decoration: const InputDecoration(labelText: 'SKU'),
//                     ),
//                   ),
//                   const SizedBox(width: 8),
//                   Expanded(
//                     child: TextField(
//                       controller: stockCtrl,
//                       keyboardType: TextInputType.number,
//                       decoration: const InputDecoration(labelText: 'Stock Qty'),
//                     ),
//                   ),
//                 ],
//               ),
//               const SizedBox(height: 10),
//               Row(
//                 children: [
//                   Expanded(
//                     child: TextField(
//                       controller: sellCtrl,
//                       keyboardType: TextInputType.number,
//                       decoration:
//                           const InputDecoration(labelText: 'Selling Price (â‚¹)'),
//                     ),
//                   ),
//                   const SizedBox(width: 8),
//                   Expanded(
//                     child: TextField(
//                       controller: wtCtrl,
//                       keyboardType: TextInputType.number,
//                       decoration:
//                           const InputDecoration(labelText: 'Weight (g)'),
//                     ),
//                   ),
//                 ],
//               ),
//               const SizedBox(height: 10),
//               Row(
//                 children: [
//                   Expanded(
//                     child: TextField(
//                       controller: makingCtrl,
//                       keyboardType: TextInputType.number,
//                       decoration:
//                           const InputDecoration(labelText: 'Making/VA (â‚¹)'),
//                     ),
//                   ),
//                   const SizedBox(width: 8),
//                   Expanded(
//                     child: TextField(
//                       controller: discCtrl,
//                       keyboardType: TextInputType.number,
//                       decoration:
//                           const InputDecoration(labelText: 'Discount (%)'),
//                     ),
//                   ),
//                 ],
//               ),
//               const SizedBox(height: 10),
//               TextField(
//                 controller: incCtrl,
//                 keyboardType: TextInputType.number,
//                 decoration:
//                     const InputDecoration(labelText: 'Incentive per Piece (â‚¹)'),
//               ),
//             ],
//           ),
//         ),
//         actions: [
//           TextButton(
//             onPressed: () => Navigator.of(ctx).pop(),
//             child: const Text('Cancel'),
//           ),
//           FilledButton(
//             onPressed: () {
//               if (nameCtrl.text.trim().isEmpty) return;
//               ref.read(appStateProvider.notifier).upsertVariant(
//                     ItemVariant(
//                       id: existing?.id ?? _uuid.v4(),
//                       itemId: itemId,
//                       name: nameCtrl.text.trim(),
//                       sku: skuCtrl.text.trim(),
//                       purchasePrice: existing?.purchasePrice ?? 0,
//                       sellingPrice: double.tryParse(sellCtrl.text.trim()) ?? 0,
//                       weightGrams: double.tryParse(wtCtrl.text.trim()) ?? 0,
//                       makingCharge:
//                           double.tryParse(makingCtrl.text.trim()) ?? 0,
//                       defaultDiscountPercent:
//                           double.tryParse(discCtrl.text.trim()) ?? 0,
//                       incentivePerPiece:
//                           double.tryParse(incCtrl.text.trim()) ?? 0,
//                       stockQty: int.tryParse(stockCtrl.text.trim()) ?? 0,
//                     ),
//                   );
//               Navigator.of(ctx).pop();
//             },
//             child: const Text('Save'),
//           ),
//         ],
//       ),
//     );
//   }
// }
