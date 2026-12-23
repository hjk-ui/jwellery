// [LEGACY - COMMENTED OUT FOR PHASE 1 ADMIN PANEL]
// Kept for reference only; active Phase 1 Admin code lives in the new modular structure.
// import 'package:flutter/material.dart';
// import 'package:flutter_riverpod/flutter_riverpod.dart';
//
// import '../../core/theme/app_theme.dart';
// import '../../core/utils/formatters.dart';
// import '../../models/enums.dart';
// import '../../providers/app_provider.dart';
//
// class BusinessSettingsScreen extends ConsumerStatefulWidget {
//   const BusinessSettingsScreen({super.key});
//
//   @override
//   ConsumerState<BusinessSettingsScreen> createState() =>
//       _BusinessSettingsScreenState();
// }
//
// class _BusinessSettingsScreenState
//     extends ConsumerState<BusinessSettingsScreen> {
//   late final TextEditingController _nameCtrl;
//   late final TextEditingController _addrCtrl;
//   late final TextEditingController _cityCtrl;
//   late final TextEditingController _phoneCtrl;
//   late final TextEditingController _gstinCtrl;
//   late final TextEditingController _prefixCtrl;
//   late final TextEditingController _gstCtrl;
//   late final TextEditingController _lowStockCtrl;
//   late final TextEditingController _footerCtrl;
//   late TaxMode _taxMode;
//   late bool _splitCgst;
//   late bool _reverseOnCancel;
//
//   @override
//   void initState() {
//     super.initState();
//     final s = ref.read(appStateProvider).settings;
//     _nameCtrl = TextEditingController(text: s.businessName);
//     _addrCtrl = TextEditingController(text: s.address);
//     _cityCtrl = TextEditingController(text: s.cityState);
//     _phoneCtrl = TextEditingController(text: s.phone);
//     _gstinCtrl = TextEditingController(text: s.gstin);
//     _prefixCtrl = TextEditingController(text: s.invoicePrefix);
//     _gstCtrl = TextEditingController(text: s.defaultGstRate.toString());
//     _lowStockCtrl = TextEditingController(text: s.lowStockThreshold.toString());
//     _footerCtrl = TextEditingController(text: s.invoiceFooter);
//     _taxMode = s.taxMode;
//     _splitCgst = s.splitCgstSgst;
//     _reverseOnCancel = s.reverseIncentiveOnCancel;
//   }
//
//   @override
//   void dispose() {
//     _nameCtrl.dispose();
//     _addrCtrl.dispose();
//     _cityCtrl.dispose();
//     _phoneCtrl.dispose();
//     _gstinCtrl.dispose();
//     _prefixCtrl.dispose();
//     _gstCtrl.dispose();
//     _lowStockCtrl.dispose();
//     _footerCtrl.dispose();
//     super.dispose();
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       appBar: AppBar(title: const Text('Business & GST Settings')),
//       body: ListView(
//         padding: const EdgeInsets.all(14),
//         children: [
//           Card(
//             child: Padding(
//               padding: const EdgeInsets.all(14),
//               child: Column(
//                 crossAxisAlignment: CrossAxisAlignment.start,
//                 children: [
//                   const Text(
//                     'Showroom Details',
//                     style: TextStyle(
//                       fontWeight: FontWeight.w700,
//                       fontSize: 15,
//                       color: AppColors.emeraldDark,
//                     ),
//                   ),
//                   const SizedBox(height: 12),
//                   TextField(
//                     controller: _nameCtrl,
//                     decoration:
//                         const InputDecoration(labelText: 'Business Name'),
//                   ),
//                   const SizedBox(height: 10),
//                   TextField(
//                     controller: _addrCtrl,
//                     decoration: const InputDecoration(labelText: 'Address'),
//                   ),
//                   const SizedBox(height: 10),
//                   TextField(
//                     controller: _cityCtrl,
//                     decoration:
//                         const InputDecoration(labelText: 'City / State'),
//                   ),
//                   const SizedBox(height: 10),
//                   TextField(
//                     controller: _phoneCtrl,
//                     decoration: const InputDecoration(labelText: 'Phone'),
//                   ),
//                   const SizedBox(height: 10),
//                   TextField(
//                     controller: _gstinCtrl,
//                     decoration: const InputDecoration(labelText: 'GSTIN'),
//                   ),
//                 ],
//               ),
//             ),
//           ),
//           const SizedBox(height: 12),
//           Card(
//             child: Padding(
//               padding: const EdgeInsets.all(14),
//               child: Column(
//                 crossAxisAlignment: CrossAxisAlignment.start,
//                 children: [
//                   const Text(
//                     'GST & Invoice Configuration',
//                     style: TextStyle(
//                       fontWeight: FontWeight.w700,
//                       fontSize: 15,
//                       color: AppColors.emeraldDark,
//                     ),
//                   ),
//                   const SizedBox(height: 12),
//                   Row(
//                     children: [
//                       Expanded(
//                         child: TextField(
//                           controller: _prefixCtrl,
//                           decoration: const InputDecoration(
//                             labelText: 'Invoice Prefix',
//                           ),
//                         ),
//                       ),
//                       const SizedBox(width: 8),
//                       Expanded(
//                         child: TextField(
//                           controller: _gstCtrl,
//                           keyboardType: TextInputType.number,
//                           decoration: const InputDecoration(
//                             labelText: 'Default GST %',
//                           ),
//                         ),
//                       ),
//                     ],
//                   ),
//                   const SizedBox(height: 10),
//                   DropdownButtonFormField<TaxMode>(
//                     initialValue: _taxMode,
//                     decoration: const InputDecoration(labelText: 'Tax Mode'),
//                     items: TaxMode.values
//                         .map(
//                           (m) =>
//                               DropdownMenuItem(value: m, child: Text(m.label)),
//                         )
//                         .toList(),
//                     onChanged: (v) {
//                       if (v != null) setState(() => _taxMode = v);
//                     },
//                   ),
//                   const SizedBox(height: 10),
//                   TextField(
//                     controller: _lowStockCtrl,
//                     keyboardType: TextInputType.number,
//                     decoration: const InputDecoration(
//                       labelText: 'Low Stock Alert Threshold',
//                     ),
//                   ),
//                   const SizedBox(height: 10),
//                   TextField(
//                     controller: _footerCtrl,
//                     decoration: const InputDecoration(
//                       labelText: 'Invoice Footer Note',
//                     ),
//                   ),
//                   SwitchListTile(
//                     contentPadding: EdgeInsets.zero,
//                     title: const Text('Split GST into CGST & SGST'),
//                     value: _splitCgst,
//                     onChanged: (v) => setState(() => _splitCgst = v),
//                   ),
//                   SwitchListTile(
//                     contentPadding: EdgeInsets.zero,
//                     title: const Text(
//                       'Reverse Incentives on Bill Cancel / Return',
//                     ),
//                     value: _reverseOnCancel,
//                     onChanged: (v) => setState(() => _reverseOnCancel = v),
//                   ),
//                 ],
//               ),
//             ),
//           ),
//           const SizedBox(height: 16),
//           FilledButton.icon(
//             onPressed: () {
//               final cur = ref.read(appStateProvider).settings;
//               ref.read(appStateProvider.notifier).updateSettings(
//                     cur.copyWith(
//                       businessName: _nameCtrl.text.trim(),
//                       address: _addrCtrl.text.trim(),
//                       cityState: _cityCtrl.text.trim(),
//                       phone: _phoneCtrl.text.trim(),
//                       gstin: _gstinCtrl.text.trim(),
//                       invoicePrefix: _prefixCtrl.text.trim().isEmpty
//                           ? 'INV'
//                           : _prefixCtrl.text.trim().toUpperCase(),
//                       defaultGstRate:
//                           double.tryParse(_gstCtrl.text.trim()) ?? 3.0,
//                       taxMode: _taxMode,
//                       splitCgstSgst: _splitCgst,
//                       lowStockThreshold:
//                           int.tryParse(_lowStockCtrl.text.trim()) ?? 5,
//                       reverseIncentiveOnCancel: _reverseOnCancel,
//                       invoiceFooter: _footerCtrl.text.trim(),
//                     ),
//                   );
//               ScaffoldMessenger.of(context).showSnackBar(
//                 const SnackBar(content: Text('Settings saved!')),
//               );
//               Navigator.of(context).pop();
//             },
//             icon: const Icon(Icons.save_outlined),
//             label: const Text('Save Settings'),
//           ),
//           const SizedBox(height: 24),
//         ],
//       ),
//     );
//   }
// }
//
// class RolesPermissionsScreen extends ConsumerWidget {
//   const RolesPermissionsScreen({super.key});
//
//   @override
//   Widget build(BuildContext context, WidgetRef ref) {
//     final state = ref.watch(appStateProvider);
//
//     return Scaffold(
//       appBar: AppBar(title: const Text('Roles & Permissions')),
//       body: ListView.separated(
//         padding: const EdgeInsets.all(14),
//         itemCount: StaffRole.values.length,
//         separatorBuilder: (_, _) => const SizedBox(height: 8),
//         itemBuilder: (_, idx) {
//           final role = StaffRole.values[idx];
//           return Card(
//             child: ExpansionTile(
//               title: Text(
//                 role.label,
//                 style: const TextStyle(fontWeight: FontWeight.w800),
//               ),
//               subtitle: Text(
//                 role == StaffRole.admin
//                     ? 'Full showroom access (locked)'
//                     : '${AppPermission.values.where((p) => state.rolePermissions.hasPermission(role, p)).length} permissions enabled',
//                 style: const TextStyle(fontSize: 12),
//               ),
//               children: AppPermission.values.map((perm) {
//                 final enabled = state.rolePermissions.hasPermission(role, perm);
//                 return CheckboxListTile(
//                   dense: true,
//                   title: Text(perm.label),
//                   value: enabled,
//                   onChanged: role == StaffRole.admin
//                       ? null
//                       : (_) => ref
//                           .read(appStateProvider.notifier)
//                           .toggleRolePermission(role, perm),
//                 );
//               }).toList(),
//             ),
//           );
//         },
//       ),
//     );
//   }
// }
//
// class AuditLogsScreen extends ConsumerWidget {
//   const AuditLogsScreen({super.key});
//
//   @override
//   Widget build(BuildContext context, WidgetRef ref) {
//     final logs = ref.watch(appStateProvider).auditLogs;
//
//     return Scaffold(
//       appBar: AppBar(title: const Text('Activity Audit Logs')),
//       body: ListView.separated(
//         padding: const EdgeInsets.all(14),
//         itemCount: logs.length,
//         separatorBuilder: (_, _) => const SizedBox(height: 8),
//         itemBuilder: (_, idx) {
//           final l = logs[idx];
//           return Card(
//             child: ListTile(
//               leading: const CircleAvatar(
//                 backgroundColor: AppColors.emeraldSoft,
//                 child: Icon(
//                   Icons.history_rounded,
//                   color: AppColors.emeraldDark,
//                   size: 19,
//                 ),
//               ),
//               title: Text(
//                 l.action,
//                 style: const TextStyle(
//                   fontSize: 12.5,
//                   fontWeight: FontWeight.w800,
//                   color: AppColors.emeraldDark,
//                 ),
//               ),
//               subtitle: Text(
//                 '${l.details}\n${l.actorName} â€¢ ${AppFormat.dateTime(l.createdAt)}',
//                 style: const TextStyle(fontSize: 12),
//               ),
//               isThreeLine: true,
//             ),
//           );
//         },
//       ),
//     );
//   }
// }
