// [LEGACY - COMMENTED OUT FOR PHASE 1 ADMIN PANEL]
// Kept for reference only; active Phase 1 Admin code lives in the new modular structure.
// import 'package:flutter/material.dart';
// import 'package:flutter_riverpod/flutter_riverpod.dart';
// import 'package:uuid/uuid.dart';
//
// import '../../core/theme/app_theme.dart';
// import '../../core/utils/formatters.dart';
// import '../../models/commerce_models.dart';
// import '../../models/enums.dart';
// import '../../providers/app_provider.dart';
//
// const _uuid = Uuid();
//
// class IncentiveRulesScreen extends ConsumerWidget {
//   const IncentiveRulesScreen({super.key});
//
//   @override
//   Widget build(BuildContext context, WidgetRef ref) {
//     final state = ref.watch(appStateProvider);
//     final canEdit = ref
//         .read(appStateProvider.notifier)
//         .can(AppPermission.configureIncentives);
//
//     return Scaffold(
//       appBar: AppBar(title: const Text('Incentive Rules')),
//       floatingActionButton: canEdit
//           ? FloatingActionButton.extended(
//               onPressed: () => _showRuleDialog(context, ref),
//               icon: const Icon(Icons.add),
//               label: const Text('Add Rule'),
//             )
//           : null,
//       body: ListView(
//         padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
//         children: [
//           Container(
//             padding: const EdgeInsets.all(12),
//             decoration: BoxDecoration(
//               color: AppColors.goldSoft,
//               borderRadius: BorderRadius.circular(12),
//               border: Border.all(
//                 color: AppColors.gold.withValues(alpha: 0.45),
//               ),
//             ),
//             child: const Text(
//               'Priority: Item-specific rule â†’ Category-specific rule â†’ Global Role default. Rates are never hardcoded and apply to all future confirmed bills.',
//               style: TextStyle(
//                 fontSize: 12.5,
//                 color: AppColors.goldDark,
//                 fontWeight: FontWeight.w600,
//               ),
//             ),
//           ),
//           const SizedBox(height: 12),
//           ...state.incentiveRules.map((rule) {
//             final cat = state.findCategory(rule.categoryId);
//             final item = state.findItem(rule.itemId);
//             final scope = item != null
//                 ? 'Item: ${item.name}'
//                 : cat != null
//                     ? 'Category: ${cat.name}'
//                     : 'All Categories & Items';
//             final valueText =
//                 rule.calcType == IncentiveCalcType.percentageOfSales
//                     ? AppFormat.percent(rule.value)
//                     : AppFormat.inrWhole(rule.value);
//
//             return Padding(
//               padding: const EdgeInsets.only(bottom: 8),
//               child: Card(
//                 child: ListTile(
//                   leading: const CircleAvatar(
//                     backgroundColor: AppColors.goldSoft,
//                     child: Icon(
//                       Icons.workspace_premium_rounded,
//                       color: AppColors.goldDark,
//                     ),
//                   ),
//                   title: Text(
//                     '${rule.role.label}  â€¢  $valueText',
//                     style: const TextStyle(fontWeight: FontWeight.w800),
//                   ),
//                   subtitle: Text(
//                     '${rule.calcType.label}\n$scope',
//                     style: const TextStyle(fontSize: 12),
//                   ),
//                   isThreeLine: true,
//                   trailing: canEdit
//                       ? Row(
//                           mainAxisSize: MainAxisSize.min,
//                           children: [
//                             IconButton(
//                               icon: const Icon(Icons.edit_outlined),
//                               onPressed: () => _showRuleDialog(
//                                 context,
//                                 ref,
//                                 existing: rule,
//                               ),
//                             ),
//                             IconButton(
//                               icon: const Icon(
//                                 Icons.delete_outline,
//                                 color: AppColors.danger,
//                               ),
//                               onPressed: () => ref
//                                   .read(appStateProvider.notifier)
//                                   .deleteIncentiveRule(rule.id),
//                             ),
//                           ],
//                         )
//                       : null,
//                 ),
//               ),
//             );
//           }),
//         ],
//       ),
//     );
//   }
//
//   void _showRuleDialog(
//     BuildContext context,
//     WidgetRef ref, {
//     IncentiveRule? existing,
//   }) {
//     final state = ref.read(appStateProvider);
//     StaffRole role = existing?.role ?? StaffRole.salesman;
//     IncentiveCalcType calcType =
//         existing?.calcType ?? IncentiveCalcType.percentageOfSales;
//     String? catId = existing?.categoryId;
//     String? itemId = existing?.itemId;
//     final valCtrl = TextEditingController(
//       text: existing != null ? existing.value.toString() : '1',
//     );
//     bool active = existing?.active ?? true;
//
//     showDialog(
//       context: context,
//       builder: (ctx) => StatefulBuilder(
//         builder: (ctx, setLocal) => AlertDialog(
//           title: Text(
//             existing == null ? 'Add Incentive Rule' : 'Edit Incentive Rule',
//           ),
//           content: SingleChildScrollView(
//             child: Column(
//               mainAxisSize: MainAxisSize.min,
//               children: [
//                 DropdownButtonFormField<StaffRole>(
//                   initialValue: role,
//                   decoration: const InputDecoration(labelText: 'Staff Role'),
//                   items: StaffRole.incentiveRoles
//                       .map(
//                         (r) => DropdownMenuItem(value: r, child: Text(r.label)),
//                       )
//                       .toList(),
//                   onChanged: (v) {
//                     if (v != null) setLocal(() => role = v);
//                   },
//                 ),
//                 const SizedBox(height: 10),
//                 DropdownButtonFormField<IncentiveCalcType>(
//                   initialValue: calcType,
//                   decoration:
//                       const InputDecoration(labelText: 'Calculation Method'),
//                   items: IncentiveCalcType.values
//                       .map(
//                         (t) => DropdownMenuItem(value: t, child: Text(t.label)),
//                       )
//                       .toList(),
//                   onChanged: (v) {
//                     if (v != null) setLocal(() => calcType = v);
//                   },
//                 ),
//                 const SizedBox(height: 10),
//                 TextField(
//                   controller: valCtrl,
//                   keyboardType: TextInputType.number,
//                   decoration: InputDecoration(
//                     labelText: calcType == IncentiveCalcType.percentageOfSales
//                         ? 'Percentage (%)'
//                         : 'Amount (â‚¹)',
//                   ),
//                 ),
//                 const SizedBox(height: 10),
//                 DropdownButtonFormField<String?>(
//                   initialValue: catId,
//                   decoration: const InputDecoration(
//                     labelText: 'Category Override (Optional)',
//                   ),
//                   items: [
//                     const DropdownMenuItem<String?>(
//                       value: null,
//                       child: Text('All Categories'),
//                     ),
//                     ...state.categories.map(
//                       (c) => DropdownMenuItem<String?>(
//                         value: c.id,
//                         child: Text(c.name),
//                       ),
//                     ),
//                   ],
//                   onChanged: (v) => setLocal(() => catId = v),
//                 ),
//                 const SizedBox(height: 10),
//                 DropdownButtonFormField<String?>(
//                   initialValue: itemId,
//                   decoration: const InputDecoration(
//                     labelText: 'Item Override (Optional)',
//                   ),
//                   items: [
//                     const DropdownMenuItem<String?>(
//                       value: null,
//                       child: Text('All Items'),
//                     ),
//                     ...state.items.map(
//                       (i) => DropdownMenuItem<String?>(
//                         value: i.id,
//                         child: Text(i.name),
//                       ),
//                     ),
//                   ],
//                   onChanged: (v) => setLocal(() => itemId = v),
//                 ),
//                 SwitchListTile(
//                   contentPadding: EdgeInsets.zero,
//                   title: const Text('Rule Active'),
//                   value: active,
//                   onChanged: (v) => setLocal(() => active = v),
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
//                 ref.read(appStateProvider.notifier).upsertIncentiveRule(
//                       IncentiveRule(
//                         id: existing?.id ?? _uuid.v4(),
//                         role: role,
//                         categoryId: catId,
//                         itemId: itemId,
//                         calcType: calcType,
//                         value: double.tryParse(valCtrl.text.trim()) ?? 0,
//                         active: active,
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
// }
