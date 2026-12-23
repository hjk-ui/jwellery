// [LEGACY - COMMENTED OUT FOR PHASE 1 ADMIN PANEL]
// Kept for reference only; active Phase 1 Admin code lives in the new modular structure.
// import 'package:flutter/material.dart';
// import 'package:flutter_riverpod/flutter_riverpod.dart';
//
// import '../../core/theme/app_theme.dart';
// import '../../core/utils/formatters.dart';
// import '../../providers/app_provider.dart';
//
// class InventoryScreen extends ConsumerWidget {
//   const InventoryScreen({super.key});
//
//   @override
//   Widget build(BuildContext context, WidgetRef ref) {
//     final state = ref.watch(appStateProvider);
//     final threshold = state.settings.lowStockThreshold;
//
//     return DefaultTabController(
//       length: 2,
//       child: Scaffold(
//         appBar: AppBar(
//           title: const Text('Inventory & Stock'),
//           bottom: const TabBar(
//             indicatorColor: AppColors.goldBright,
//             labelColor: Colors.white,
//             unselectedLabelColor: Colors.white70,
//             tabs: [
//               Tab(text: 'Available Stock'),
//               Tab(text: 'Stock Movements'),
//             ],
//           ),
//         ),
//         body: TabBarView(
//           children: [
//             ListView.separated(
//               padding: const EdgeInsets.all(14),
//               itemCount: state.variants.length,
//               separatorBuilder: (_, _) => const SizedBox(height: 8),
//               itemBuilder: (_, idx) {
//                 final v = state.variants[idx];
//                 final item = state.findItem(v.itemId);
//                 final isLow = v.stockQty <= threshold;
//                 return Card(
//                   child: ListTile(
//                     leading: CircleAvatar(
//                       backgroundColor: isLow
//                           ? AppColors.warningSoft
//                           : AppColors.emeraldSoft,
//                       child: Icon(
//                         isLow
//                             ? Icons.warning_amber_rounded
//                             : Icons.inventory_2_outlined,
//                         color: isLow
//                             ? AppColors.warning
//                             : AppColors.emeraldDark,
//                       ),
//                     ),
//                     title: Text(
//                       '${item?.name ?? "Item"} â€” ${v.name}',
//                       style: const TextStyle(fontWeight: FontWeight.w700),
//                     ),
//                     subtitle: Text(
//                       'SKU: ${v.sku.isEmpty ? "-" : v.sku} â€¢ ${AppFormat.weight(v.weightGrams)} â€¢ ${AppFormat.inrWhole(v.sellingPrice)}',
//                       style: const TextStyle(fontSize: 12),
//                     ),
//                     trailing: Row(
//                       mainAxisSize: MainAxisSize.min,
//                       children: [
//                         Container(
//                           padding: const EdgeInsets.symmetric(
//                             horizontal: 10,
//                             vertical: 5,
//                           ),
//                           decoration: BoxDecoration(
//                             color: isLow
//                                 ? AppColors.warningSoft
//                                 : AppColors.successSoft,
//                             borderRadius: BorderRadius.circular(8),
//                           ),
//                           child: Text(
//                             '${v.stockQty}',
//                             style: TextStyle(
//                               fontWeight: FontWeight.w800,
//                               color: isLow
//                                   ? AppColors.warning
//                                   : AppColors.success,
//                             ),
//                           ),
//                         ),
//                         IconButton(
//                           tooltip: 'Adjust Stock',
//                           icon: const Icon(Icons.swap_vert_rounded),
//                           onPressed: () =>
//                               _showAdjustDialog(context, ref, v.id, v.name),
//                         ),
//                       ],
//                     ),
//                   ),
//                 );
//               },
//             ),
//             state.stockMovements.isEmpty
//                 ? const Center(
//                     child: Text(
//                       'Stock movements appear automatically on bills & adjustments.',
//                       style: TextStyle(color: AppColors.textSecondary),
//                     ),
//                   )
//                 : ListView.separated(
//                     padding: const EdgeInsets.all(14),
//                     itemCount: state.stockMovements.length,
//                     separatorBuilder: (_, _) => const SizedBox(height: 8),
//                     itemBuilder: (_, idx) {
//                       final m = state.stockMovements[idx];
//                       final isIn = m.deltaQty > 0;
//                       return Card(
//                         child: ListTile(
//                           leading: Icon(
//                             isIn ? Icons.arrow_downward : Icons.arrow_upward,
//                             color: isIn ? AppColors.success : AppColors.danger,
//                           ),
//                           title: Text(
//                             '${m.itemName} â€” ${m.variantName}',
//                             style: const TextStyle(fontWeight: FontWeight.w700),
//                           ),
//                           subtitle: Text(
//                             '${m.reason} â€¢ ${m.actorName} â€¢ ${AppFormat.dateTime(m.createdAt)}',
//                             style: const TextStyle(fontSize: 12),
//                           ),
//                           trailing: Text(
//                             isIn ? '+${m.deltaQty}' : '${m.deltaQty}',
//                             style: TextStyle(
//                               fontWeight: FontWeight.w900,
//                               fontSize: 16,
//                               color:
//                                   isIn ? AppColors.success : AppColors.danger,
//                             ),
//                           ),
//                         ),
//                       );
//                     },
//                   ),
//           ],
//         ),
//       ),
//     );
//   }
//
//   void _showAdjustDialog(
//     BuildContext context,
//     WidgetRef ref,
//     String variantId,
//     String name,
//   ) {
//     final qtyCtrl = TextEditingController(text: '1');
//     final reasonCtrl = TextEditingController();
//     bool isStockIn = true;
//
//     showDialog(
//       context: context,
//       builder: (ctx) => StatefulBuilder(
//         builder: (ctx, setLocal) => AlertDialog(
//           title: Text('Adjust Stock: $name'),
//           content: Column(
//             mainAxisSize: MainAxisSize.min,
//             children: [
//               SegmentedButton<bool>(
//                 segments: const [
//                   ButtonSegment(value: true, label: Text('Stock In (+)')),
//                   ButtonSegment(value: false, label: Text('Stock Out (-)')),
//                 ],
//                 selected: {isStockIn},
//                 onSelectionChanged: (s) =>
//                     setLocal(() => isStockIn = s.first),
//               ),
//               const SizedBox(height: 12),
//               TextField(
//                 controller: qtyCtrl,
//                 keyboardType: TextInputType.number,
//                 decoration: const InputDecoration(labelText: 'Quantity'),
//               ),
//               const SizedBox(height: 10),
//               TextField(
//                 controller: reasonCtrl,
//                 decoration: const InputDecoration(
//                   labelText: 'Reason (e.g. New purchase / Damaged)',
//                 ),
//               ),
//             ],
//           ),
//           actions: [
//             TextButton(
//               onPressed: () => Navigator.of(ctx).pop(),
//               child: const Text('Cancel'),
//             ),
//             FilledButton(
//               onPressed: () {
//                 final q = int.tryParse(qtyCtrl.text.trim()) ?? 0;
//                 if (q > 0) {
//                   ref.read(appStateProvider.notifier).adjustStock(
//                         variantId: variantId,
//                         deltaQty: isStockIn ? q : -q,
//                         reason: reasonCtrl.text.trim(),
//                       );
//                 }
//                 Navigator.of(ctx).pop();
//               },
//               child: const Text('Update'),
//             ),
//           ],
//         ),
//       ),
//     );
//   }
// }
