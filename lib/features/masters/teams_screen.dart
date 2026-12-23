// [LEGACY - COMMENTED OUT FOR PHASE 1 ADMIN PANEL]
// Kept for reference only; active Phase 1 Admin code lives in the new modular structure.
// import 'package:flutter/material.dart';
// import 'package:flutter_riverpod/flutter_riverpod.dart';
// import 'package:uuid/uuid.dart';
//
// import '../../core/theme/app_theme.dart';
// import '../../models/core_models.dart';
// import '../../providers/app_provider.dart';
//
// const _uuid = Uuid();
//
// class TeamsScreen extends ConsumerWidget {
//   const TeamsScreen({super.key});
//
//   @override
//   Widget build(BuildContext context, WidgetRef ref) {
//     final state = ref.watch(appStateProvider);
//
//     return Scaffold(
//       appBar: AppBar(title: const Text('Showroom Teams')),
//       floatingActionButton: FloatingActionButton.extended(
//         onPressed: () => _showTeamDialog(context, ref),
//         icon: const Icon(Icons.group_add_outlined),
//         label: const Text('Add Team'),
//       ),
//       body: ListView.separated(
//         padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
//         itemCount: state.teams.length,
//         separatorBuilder: (_, _) => const SizedBox(height: 10),
//         itemBuilder: (_, idx) {
//           final t = state.teams[idx];
//           String empName(String? id) => state.findEmployee(id)?.name ?? '-';
//           return Card(
//             child: Padding(
//               padding: const EdgeInsets.all(14),
//               child: Column(
//                 crossAxisAlignment: CrossAxisAlignment.start,
//                 children: [
//                   Row(
//                     children: [
//                       const CircleAvatar(
//                         backgroundColor: AppColors.emeraldSoft,
//                         child: Icon(
//                           Icons.groups_rounded,
//                           color: AppColors.emeraldDark,
//                         ),
//                       ),
//                       const SizedBox(width: 10),
//                       Expanded(
//                         child: Column(
//                           crossAxisAlignment: CrossAxisAlignment.start,
//                           children: [
//                             Text(
//                               t.name,
//                               style: const TextStyle(
//                                 fontSize: 16,
//                                 fontWeight: FontWeight.w800,
//                               ),
//                             ),
//                             Text(
//                               'Leader: ${empName(t.leaderId)}',
//                               style: const TextStyle(
//                                 fontSize: 12,
//                                 color: AppColors.textSecondary,
//                               ),
//                             ),
//                           ],
//                         ),
//                       ),
//                       IconButton(
//                         icon: const Icon(Icons.edit_outlined),
//                         onPressed: () =>
//                             _showTeamDialog(context, ref, existing: t),
//                       ),
//                     ],
//                   ),
//                   const Divider(height: 16),
//                   Wrap(
//                     spacing: 12,
//                     runSpacing: 6,
//                     children: [
//                       _Chip('Incharge', empName(t.defaultInchargeId)),
//                       _Chip('Consultant', empName(t.defaultConsultantId)),
//                       _Chip('Salesman', empName(t.defaultSalesmanId)),
//                       _Chip('Helper', empName(t.defaultHelperId)),
//                       _Chip('Assembler', empName(t.defaultAssemblerId)),
//                     ],
//                   ),
//                 ],
//               ),
//             ),
//           );
//         },
//       ),
//     );
//   }
//
//   void _showTeamDialog(
//     BuildContext context,
//     WidgetRef ref, {
//     Team? existing,
//   }) {
//     final state = ref.read(appStateProvider);
//     final staff = state.employees.where((e) => e.active).toList();
//     final nameCtrl = TextEditingController(text: existing?.name ?? '');
//     String? leaderId = existing?.leaderId;
//     String? inchargeId = existing?.defaultInchargeId;
//     String? consultantId = existing?.defaultConsultantId;
//     String? salesmanId = existing?.defaultSalesmanId;
//     String? helperId = existing?.defaultHelperId;
//     String? assemblerId = existing?.defaultAssemblerId;
//
//     Widget picker(
//       String label,
//       String? value,
//       ValueChanged<String?> onChanged,
//     ) {
//       return Padding(
//         padding: const EdgeInsets.only(bottom: 10),
//         child: DropdownButtonFormField<String?>(
//           initialValue: staff.any((e) => e.id == value) ? value : null,
//           decoration: InputDecoration(labelText: label),
//           items: [
//             const DropdownMenuItem<String?>(
//               value: null,
//               child: Text('Not Set'),
//             ),
//             ...staff.map(
//               (e) => DropdownMenuItem<String?>(
//                 value: e.id,
//                 child: Text('${e.name} (${e.role.label})'),
//               ),
//             ),
//           ],
//           onChanged: onChanged,
//         ),
//       );
//     }
//
//     showDialog(
//       context: context,
//       builder: (ctx) => StatefulBuilder(
//         builder: (ctx, setLocal) => AlertDialog(
//           title: Text(existing == null ? 'Create Team' : 'Edit Team'),
//           content: SingleChildScrollView(
//             child: Column(
//               mainAxisSize: MainAxisSize.min,
//               children: [
//                 TextField(
//                   controller: nameCtrl,
//                   decoration: const InputDecoration(labelText: 'Team Name *'),
//                 ),
//                 const SizedBox(height: 10),
//                 picker('Team Leader', leaderId,
//                     (v) => setLocal(() => leaderId = v)),
//                 picker('Default Incharge', inchargeId,
//                     (v) => setLocal(() => inchargeId = v)),
//                 picker('Default Consultant', consultantId,
//                     (v) => setLocal(() => consultantId = v)),
//                 picker('Default Salesman', salesmanId,
//                     (v) => setLocal(() => salesmanId = v)),
//                 picker('Default Helper', helperId,
//                     (v) => setLocal(() => helperId = v)),
//                 picker('Default Assembler', assemblerId,
//                     (v) => setLocal(() => assemblerId = v)),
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
//                 final members = {
//                   leaderId,
//                   inchargeId,
//                   consultantId,
//                   salesmanId,
//                   helperId,
//                   assemblerId,
//                 }.whereType<String>().toList();
//                 final team = Team(
//                   id: existing?.id ?? _uuid.v4(),
//                   name: nameCtrl.text.trim(),
//                   leaderId: leaderId,
//                   defaultInchargeId: inchargeId,
//                   defaultConsultantId: consultantId,
//                   defaultSalesmanId: salesmanId,
//                   defaultHelperId: helperId,
//                   defaultAssemblerId: assemblerId,
//                   memberIds: members,
//                 );
//                 ref.read(appStateProvider.notifier).upsertTeam(team);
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
//
// class _Chip extends StatelessWidget {
//   final String role;
//   final String name;
//   const _Chip(this.role, this.name);
//
//   @override
//   Widget build(BuildContext context) {
//     return Container(
//       padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
//       decoration: BoxDecoration(
//         color: AppColors.surfaceAlt,
//         borderRadius: BorderRadius.circular(8),
//       ),
//       child: Text(
//         '$role: $name',
//         style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
//       ),
//     );
//   }
// }
