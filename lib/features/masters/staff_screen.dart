// [LEGACY - COMMENTED OUT FOR PHASE 1 ADMIN PANEL]
// Kept for reference only; active Phase 1 Admin code lives in the new modular structure.
// import 'package:flutter/material.dart';
// import 'package:flutter_riverpod/flutter_riverpod.dart';
// import 'package:uuid/uuid.dart';
//
// import '../../core/theme/app_theme.dart';
// import '../../models/core_models.dart';
// import '../../models/enums.dart';
// import '../../providers/app_provider.dart';
//
// const _uuid = Uuid();
//
// class StaffScreen extends ConsumerWidget {
//   const StaffScreen({super.key});
//
//   @override
//   Widget build(BuildContext context, WidgetRef ref) {
//     final state = ref.watch(appStateProvider);
//
//     return Scaffold(
//       appBar: AppBar(title: const Text('Employees & Users')),
//       floatingActionButton: FloatingActionButton.extended(
//         onPressed: () => _showEmployeeDialog(context, ref),
//         icon: const Icon(Icons.person_add_alt_1_rounded),
//         label: const Text('Add Staff'),
//       ),
//       body: ListView.separated(
//         padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
//         itemCount: state.employees.length,
//         separatorBuilder: (_, _) => const SizedBox(height: 8),
//         itemBuilder: (_, idx) {
//           final e = state.employees[idx];
//           final team = state.findTeam(e.teamId);
//           return Card(
//             child: ListTile(
//               leading: CircleAvatar(
//                 backgroundColor:
//                     e.active ? AppColors.emeraldSoft : AppColors.surfaceAlt,
//                 child: Text(
//                   e.name.characters.first,
//                   style: TextStyle(
//                     fontWeight: FontWeight.w800,
//                     color: e.active
//                         ? AppColors.emeraldDark
//                         : AppColors.textMuted,
//                   ),
//                 ),
//               ),
//               title: Text(
//                 e.name,
//                 style: const TextStyle(fontWeight: FontWeight.w700),
//               ),
//               subtitle: Text(
//                 '${e.code} â€¢ ${e.role.label}${team != null ? " â€¢ ${team.name}" : ""}\n${e.phone}',
//                 style: const TextStyle(fontSize: 12),
//               ),
//               isThreeLine: true,
//               trailing: IconButton(
//                 icon: const Icon(Icons.edit_outlined),
//                 onPressed: () => _showEmployeeDialog(context, ref, existing: e),
//               ),
//             ),
//           );
//         },
//       ),
//     );
//   }
//
//   void _showEmployeeDialog(
//     BuildContext context,
//     WidgetRef ref, {
//     Employee? existing,
//   }) {
//     final state = ref.read(appStateProvider);
//     final nameCtrl = TextEditingController(text: existing?.name ?? '');
//     final phoneCtrl = TextEditingController(text: existing?.phone ?? '');
//     final codeCtrl = TextEditingController(
//       text: existing?.code ??
//           'SJ-${(state.employees.length + 1).toString().padLeft(3, '0')}',
//     );
//     final pinCtrl = TextEditingController(text: existing?.pin ?? '1234');
//     StaffRole role = existing?.role ?? StaffRole.salesman;
//     String? teamId = existing?.teamId;
//     bool active = existing?.active ?? true;
//
//     showDialog(
//       context: context,
//       builder: (ctx) => StatefulBuilder(
//         builder: (ctx, setLocal) => AlertDialog(
//           title: Text(existing == null ? 'Add Employee' : 'Edit Employee'),
//           content: SingleChildScrollView(
//             child: Column(
//               mainAxisSize: MainAxisSize.min,
//               children: [
//                 TextField(
//                   controller: nameCtrl,
//                   decoration: const InputDecoration(labelText: 'Full Name *'),
//                 ),
//                 const SizedBox(height: 10),
//                 TextField(
//                   controller: codeCtrl,
//                   decoration: const InputDecoration(labelText: 'Employee Code'),
//                 ),
//                 const SizedBox(height: 10),
//                 TextField(
//                   controller: phoneCtrl,
//                   keyboardType: TextInputType.phone,
//                   decoration: const InputDecoration(labelText: 'Mobile Number'),
//                 ),
//                 const SizedBox(height: 10),
//                 DropdownButtonFormField<StaffRole>(
//                   initialValue: role,
//                   decoration: const InputDecoration(labelText: 'Role'),
//                   items: StaffRole.values
//                       .map(
//                         (r) => DropdownMenuItem(value: r, child: Text(r.label)),
//                       )
//                       .toList(),
//                   onChanged: (v) {
//                     if (v != null) setLocal(() => role = v);
//                   },
//                 ),
//                 const SizedBox(height: 10),
//                 DropdownButtonFormField<String?>(
//                   initialValue: teamId,
//                   decoration: const InputDecoration(labelText: 'Team'),
//                   items: [
//                     const DropdownMenuItem<String?>(
//                       value: null,
//                       child: Text('No Team'),
//                     ),
//                     ...state.teams.map(
//                       (t) => DropdownMenuItem<String?>(
//                         value: t.id,
//                         child: Text(t.name),
//                       ),
//                     ),
//                   ],
//                   onChanged: (v) => setLocal(() => teamId = v),
//                 ),
//                 const SizedBox(height: 10),
//                 TextField(
//                   controller: pinCtrl,
//                   keyboardType: TextInputType.number,
//                   decoration: const InputDecoration(labelText: 'Login PIN'),
//                 ),
//                 SwitchListTile(
//                   contentPadding: EdgeInsets.zero,
//                   title: const Text('Active Account'),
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
//                 if (nameCtrl.text.trim().isEmpty) return;
//                 final emp = Employee(
//                   id: existing?.id ?? _uuid.v4(),
//                   code: codeCtrl.text.trim(),
//                   name: nameCtrl.text.trim(),
//                   phone: phoneCtrl.text.trim(),
//                   role: role,
//                   teamId: teamId,
//                   pin: pinCtrl.text.trim().isEmpty ? '1234' : pinCtrl.text.trim(),
//                   active: active,
//                   joinedAt: existing?.joinedAt ?? DateTime.now(),
//                 );
//                 ref.read(appStateProvider.notifier).upsertEmployee(emp);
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
