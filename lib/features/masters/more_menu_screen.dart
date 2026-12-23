// [LEGACY - COMMENTED OUT FOR PHASE 1 ADMIN PANEL]
// Kept for reference only; active Phase 1 Admin code lives in the new modular structure.
// import 'package:flutter/material.dart';
// import 'package:flutter_riverpod/flutter_riverpod.dart';
//
// import '../../core/theme/app_theme.dart';
// import '../../models/enums.dart';
// import '../../providers/app_provider.dart';
// import '../settings/settings_screen.dart';
// import 'catalog_screen.dart';
// import 'incentive_rules_screen.dart';
// import 'inventory_screen.dart';
// import 'staff_screen.dart';
// import 'teams_screen.dart';
//
// class MoreMenuScreen extends ConsumerWidget {
//   const MoreMenuScreen({super.key});
//
//   @override
//   Widget build(BuildContext context, WidgetRef ref) {
//     final state = ref.watch(appStateProvider);
//     final user = state.activeEmployee;
//
//     void push(Widget screen) {
//       Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
//     }
//
//     return Scaffold(
//       appBar: AppBar(title: const Text('Masters & Settings')),
//       body: ListView(
//         padding: const EdgeInsets.all(14),
//         children: [
//           // Current User Profile Banner
//           if (user != null)
//             Card(
//               color: AppColors.emeraldSoft,
//               child: ListTile(
//                 leading: CircleAvatar(
//                   backgroundColor: AppColors.emeraldDark,
//                   child: Text(
//                     user.name.characters.first,
//                     style: const TextStyle(
//                       color: Colors.white,
//                       fontWeight: FontWeight.w700,
//                     ),
//                   ),
//                 ),
//                 title: Text(
//                   user.name,
//                   style: const TextStyle(fontWeight: FontWeight.w800),
//                 ),
//                 subtitle: Text('${user.role.label} â€¢ ${user.phone}'),
//                 trailing: TextButton.icon(
//                   onPressed: () =>
//                       ref.read(appStateProvider.notifier).logout(),
//                   icon: const Icon(Icons.logout, size: 18),
//                   label: const Text('Switch'),
//                 ),
//               ),
//             ),
//           const SizedBox(height: 16),
//
//           _SectionTitle('STAFF & TEAMS'),
//           Card(
//             child: Column(
//               children: [
//                 _MenuTile(
//                   icon: Icons.badge_outlined,
//                   title: 'Employees & Users',
//                   subtitle: '${state.employees.length} staff members',
//                   onTap: () => push(const StaffScreen()),
//                 ),
//                 const Divider(height: 1),
//                 _MenuTile(
//                   icon: Icons.groups_outlined,
//                   title: 'Teams Management',
//                   subtitle: '${state.teams.length} showroom teams',
//                   onTap: () => push(const TeamsScreen()),
//                 ),
//                 const Divider(height: 1),
//                 _MenuTile(
//                   icon: Icons.admin_panel_settings_outlined,
//                   title: 'Roles & Permissions',
//                   subtitle: 'Screen-level access control',
//                   onTap: () => push(const RolesPermissionsScreen()),
//                 ),
//               ],
//             ),
//           ),
//           const SizedBox(height: 16),
//
//           _SectionTitle('CATALOG & INVENTORY'),
//           Card(
//             child: Column(
//               children: [
//                 _MenuTile(
//                   icon: Icons.category_outlined,
//                   title: 'Categories',
//                   subtitle: '${state.categories.length} jewellery categories',
//                   onTap: () => push(const CategoriesScreen()),
//                 ),
//                 const Divider(height: 1),
//                 _MenuTile(
//                   icon: Icons.diamond_outlined,
//                   title: 'Items & Variants',
//                   subtitle:
//                       '${state.items.length} items â€¢ ${state.variants.length} variants',
//                   onTap: () => push(const ItemsVariantsScreen()),
//                 ),
//                 const Divider(height: 1),
//                 _MenuTile(
//                   icon: Icons.inventory_2_outlined,
//                   title: 'Inventory & Stock',
//                   subtitle: 'Stock In / Stock Out & movement log',
//                   onTap: () => push(const InventoryScreen()),
//                 ),
//               ],
//             ),
//           ),
//           const SizedBox(height: 16),
//
//           _SectionTitle('INCENTIVES & SETTINGS'),
//           Card(
//             child: Column(
//               children: [
//                 _MenuTile(
//                   icon: Icons.workspace_premium_outlined,
//                   title: 'Incentive Rules',
//                   subtitle:
//                       '${state.incentiveRules.length} configurable rules (no hardcoded rates)',
//                   iconColor: AppColors.goldDark,
//                   onTap: () => push(const IncentiveRulesScreen()),
//                 ),
//                 const Divider(height: 1),
//                 _MenuTile(
//                   icon: Icons.storefront_outlined,
//                   title: 'Business & GST Settings',
//                   subtitle:
//                       '${state.settings.businessName} â€¢ GST ${state.settings.taxMode == TaxMode.exclusive ? "Exclusive" : "Inclusive"}',
//                   onTap: () => push(const BusinessSettingsScreen()),
//                 ),
//                 const Divider(height: 1),
//                 _MenuTile(
//                   icon: Icons.history_rounded,
//                   title: 'Audit Logs',
//                   subtitle: '${state.auditLogs.length} activity records',
//                   onTap: () => push(const AuditLogsScreen()),
//                 ),
//               ],
//             ),
//           ),
//           const SizedBox(height: 16),
//
//           Card(
//             child: ListTile(
//               leading: const Icon(Icons.restore_rounded, color: AppColors.danger),
//               title: const Text(
//                 'Reset Demo Data',
//                 style: TextStyle(
//                   color: AppColors.danger,
//                   fontWeight: FontWeight.w700,
//                 ),
//               ),
//               subtitle: const Text(
//                 'Restore original Subhash Jewellers sample dataset',
//               ),
//               onTap: () async {
//                 final ok = await showDialog<bool>(
//                   context: context,
//                   builder: (ctx) => AlertDialog(
//                     title: const Text('Reset Demo Data?'),
//                     content: const Text(
//                       'All local changes will be replaced with the default Subhash Jewellers sample data.',
//                     ),
//                     actions: [
//                       TextButton(
//                         onPressed: () => Navigator.of(ctx).pop(false),
//                         child: const Text('Cancel'),
//                       ),
//                       FilledButton(
//                         style: FilledButton.styleFrom(
//                           backgroundColor: AppColors.danger,
//                         ),
//                         onPressed: () => Navigator.of(ctx).pop(true),
//                         child: const Text('Reset'),
//                       ),
//                     ],
//                   ),
//                 );
//                 if (ok == true) {
//                   await ref.read(appStateProvider.notifier).resetDemoData();
//                   if (context.mounted) {
//                     ScaffoldMessenger.of(context).showSnackBar(
//                       const SnackBar(content: Text('Demo data restored.')),
//                     );
//                   }
//                 }
//               },
//             ),
//           ),
//           const SizedBox(height: 24),
//         ],
//       ),
//     );
//   }
// }
//
// class _SectionTitle extends StatelessWidget {
//   final String text;
//   const _SectionTitle(this.text);
//
//   @override
//   Widget build(BuildContext context) {
//     return Padding(
//       padding: const EdgeInsets.only(left: 4, bottom: 6),
//       child: Text(
//         text,
//         style: const TextStyle(
//           fontSize: 11.5,
//           fontWeight: FontWeight.w800,
//           letterSpacing: 0.7,
//           color: AppColors.textMuted,
//         ),
//       ),
//     );
//   }
// }
//
// class _MenuTile extends StatelessWidget {
//   final IconData icon;
//   final String title;
//   final String subtitle;
//   final Color? iconColor;
//   final VoidCallback onTap;
//
//   const _MenuTile({
//     required this.icon,
//     required this.title,
//     required this.subtitle,
//     this.iconColor,
//     required this.onTap,
//   });
//
//   @override
//   Widget build(BuildContext context) {
//     return ListTile(
//       leading: Container(
//         width: 38,
//         height: 38,
//         decoration: BoxDecoration(
//           color: iconColor == AppColors.goldDark
//               ? AppColors.goldSoft
//               : AppColors.emeraldSoft,
//           borderRadius: BorderRadius.circular(10),
//         ),
//         child: Icon(icon, color: iconColor ?? AppColors.emeraldDark, size: 20),
//       ),
//       title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
//       subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
//       trailing: const Icon(Icons.chevron_right_rounded),
//       onTap: onTap,
//     );
//   }
// }
