// [LEGACY - COMMENTED OUT FOR PHASE 1 ADMIN PANEL]
// Kept for reference only; active Phase 1 Admin code lives in the new modular structure.
// import 'package:flutter/material.dart';
// import 'package:flutter_riverpod/flutter_riverpod.dart';
//
// import '../../core/theme/app_theme.dart';
// import '../../providers/app_provider.dart';
//
// class LoginScreen extends ConsumerStatefulWidget {
//   const LoginScreen({super.key});
//
//   @override
//   ConsumerState<LoginScreen> createState() => _LoginScreenState();
// }
//
// class _LoginScreenState extends ConsumerState<LoginScreen> {
//   final _phoneCtrl = TextEditingController(text: '9815000032');
//   final _pinCtrl = TextEditingController(text: '1234');
//   String? _error;
//
//   @override
//   void dispose() {
//     _phoneCtrl.dispose();
//     _pinCtrl.dispose();
//     super.dispose();
//   }
//
//   void _signIn() {
//     final ok = ref
//         .read(appStateProvider.notifier)
//         .loginWithPhoneAndPin(_phoneCtrl.text, _pinCtrl.text);
//     if (!ok) {
//       setState(() => _error = 'Invalid mobile number or PIN (default: 1234).');
//     } else {
//       setState(() => _error = null);
//     }
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     final state = ref.watch(appStateProvider);
//     final activeStaff = state.employees.where((e) => e.active).toList();
//
//     return Scaffold(
//       backgroundColor: AppColors.emeraldDark,
//       body: SafeArea(
//         child: Center(
//           child: SingleChildScrollView(
//             padding: const EdgeInsets.all(20),
//             child: ConstrainedBox(
//               constraints: const BoxConstraints(maxWidth: 460),
//               child: Column(
//                 crossAxisAlignment: CrossAxisAlignment.stretch,
//                 children: [
//                   const SizedBox(height: 12),
//                   Center(
//                     child: Container(
//                       width: 68,
//                       height: 68,
//                       decoration: BoxDecoration(
//                         color: AppColors.gold,
//                         borderRadius: BorderRadius.circular(20),
//                       ),
//                       child: const Icon(
//                         Icons.diamond_rounded,
//                         size: 38,
//                         color: AppColors.emeraldDark,
//                       ),
//                     ),
//                   ),
//                   const SizedBox(height: 14),
//                   Text(
//                     state.settings.businessName.toUpperCase(),
//                     textAlign: TextAlign.center,
//                     style: const TextStyle(
//                       color: Colors.white,
//                       fontSize: 22,
//                       fontWeight: FontWeight.w800,
//                       letterSpacing: 1.0,
//                     ),
//                   ),
//                   const SizedBox(height: 4),
//                   Text(
//                     'Asli Bill  â€¢  ${state.settings.fullAddress}',
//                     textAlign: TextAlign.center,
//                     style: const TextStyle(
//                       color: AppColors.goldSoft,
//                       fontSize: 13,
//                       fontWeight: FontWeight.w500,
//                     ),
//                   ),
//                   const SizedBox(height: 24),
//                   Card(
//                     child: Padding(
//                       padding: const EdgeInsets.all(20),
//                       child: Column(
//                         crossAxisAlignment: CrossAxisAlignment.stretch,
//                         children: [
//                           const Text(
//                             'Staff Sign In',
//                             style: TextStyle(
//                               fontSize: 18,
//                               fontWeight: FontWeight.w700,
//                               color: AppColors.textPrimary,
//                             ),
//                           ),
//                           const SizedBox(height: 4),
//                           const Text(
//                             'Sign in with registered mobile number & 4-digit PIN',
//                             style: TextStyle(
//                               fontSize: 12.5,
//                               color: AppColors.textSecondary,
//                             ),
//                           ),
//                           const SizedBox(height: 16),
//                           TextField(
//                             controller: _phoneCtrl,
//                             keyboardType: TextInputType.phone,
//                             decoration: const InputDecoration(
//                               labelText: 'Mobile Number',
//                               prefixIcon: Icon(Icons.phone_outlined),
//                             ),
//                           ),
//                           const SizedBox(height: 12),
//                           TextField(
//                             controller: _pinCtrl,
//                             obscureText: true,
//                             keyboardType: TextInputType.number,
//                             decoration: const InputDecoration(
//                               labelText: 'PIN',
//                               prefixIcon: Icon(Icons.lock_outline),
//                             ),
//                             onSubmitted: (_) => _signIn(),
//                           ),
//                           if (_error != null) ...[
//                             const SizedBox(height: 10),
//                             Text(
//                               _error!,
//                               style: const TextStyle(
//                                 color: AppColors.danger,
//                                 fontSize: 12.5,
//                                 fontWeight: FontWeight.w600,
//                               ),
//                             ),
//                           ],
//                           const SizedBox(height: 16),
//                           FilledButton(
//                             onPressed: _signIn,
//                             child: const Text('Login to Showroom App'),
//                           ),
//                           const SizedBox(height: 18),
//                           const Divider(),
//                           const SizedBox(height: 12),
//                           const Text(
//                             'Quick Switch Staff (Demo PIN: 1234)',
//                             style: TextStyle(
//                               fontSize: 12,
//                               fontWeight: FontWeight.w600,
//                               color: AppColors.textSecondary,
//                             ),
//                           ),
//                           const SizedBox(height: 10),
//                           Wrap(
//                             spacing: 8,
//                             runSpacing: 8,
//                             children: activeStaff.take(8).map((emp) {
//                               return ActionChip(
//                                 avatar: CircleAvatar(
//                                   backgroundColor: AppColors.emeraldSoft,
//                                   child: Text(
//                                     emp.name.characters.first,
//                                     style: const TextStyle(
//                                       fontSize: 11,
//                                       fontWeight: FontWeight.w700,
//                                       color: AppColors.emeraldDark,
//                                     ),
//                                   ),
//                                 ),
//                                 label: Text('${emp.name} (${emp.role.label})'),
//                                 onPressed: () => ref
//                                     .read(appStateProvider.notifier)
//                                     .switchUser(emp.id),
//                               );
//                             }).toList(),
//                           ),
//                         ],
//                       ),
//                     ),
//                   ),
//                 ],
//               ),
//             ),
//           ),
//         ),
//       ),
//     );
//   }
// }
