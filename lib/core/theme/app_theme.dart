// [LEGACY - COMMENTED OUT FOR PHASE 1 ADMIN PANEL]
// import 'package:flutter/material.dart';
//
// class AppColors {
//   AppColors._();
//
//   // Brand: Dark Emerald Green & Warm Gold
//   static const Color emeraldDark = Color(0xFF064E3B);
//   static const Color emerald = Color(0xFF0A5C46);
//   static const Color emeraldLight = Color(0xFF147A5E);
//   static const Color emeraldSoft = Color(0xFFE6F3EE);
//
//   static const Color gold = Color(0xFFC89B3C);
//   static const Color goldBright = Color(0xFFD4AF37);
//   static const Color goldDark = Color(0xFF9E7621);
//   static const Color goldSoft = Color(0xFFFBF5E6);
//
//   // Neutral Surfaces
//   static const Color background = Color(0xFFF6F7F4);
//   static const Color surface = Color(0xFFFFFFFF);
//   static const Color surfaceAlt = Color(0xFFF1F3EF);
//   static const Color border = Color(0xFFE2E6DF);
//
//   // Typography
//   static const Color textPrimary = Color(0xFF14211C);
//   static const Color textSecondary = Color(0xFF53635C);
//   static const Color textMuted = Color(0xFF83918A);
//
//   // Status
//   static const Color success = Color(0xFF15803D);
//   static const Color successSoft = Color(0xFFDCFCE7);
//   static const Color warning = Color(0xFFB45309);
//   static const Color warningSoft = Color(0xFFFEF3C7);
//   static const Color danger = Color(0xFFB91C1C);
//   static const Color dangerSoft = Color(0xFFFEE2E2);
//   static const Color info = Color(0xFF1D4ED8);
//   static const Color infoSoft = Color(0xFFDBEAFE);
// }
//
// class AppTheme {
//   AppTheme._();
//
//   static ThemeData light() {
//     final colorScheme = ColorScheme.fromSeed(
//       seedColor: AppColors.emeraldDark,
//       primary: AppColors.emeraldDark,
//       onPrimary: Colors.white,
//       secondary: AppColors.gold,
//       onSecondary: AppColors.textPrimary,
//       surface: AppColors.surface,
//       onSurface: AppColors.textPrimary,
//       error: AppColors.danger,
//       onError: Colors.white,
//       brightness: Brightness.light,
//     );
//
//     return ThemeData(
//       useMaterial3: true,
//       colorScheme: colorScheme,
//       scaffoldBackgroundColor: AppColors.background,
//       appBarTheme: const AppBarTheme(
//         backgroundColor: AppColors.emeraldDark,
//         foregroundColor: Colors.white,
//         elevation: 0,
//         centerTitle: false,
//         titleTextStyle: TextStyle(
//           color: Colors.white,
//           fontSize: 19,
//           fontWeight: FontWeight.w700,
//           letterSpacing: 0.2,
//         ),
//         iconTheme: IconThemeData(color: Colors.white),
//       ),
//       cardTheme: CardThemeData(
//         color: AppColors.surface,
//         elevation: 0,
//         margin: EdgeInsets.zero,
//         shape: RoundedRectangleBorder(
//           borderRadius: BorderRadius.circular(14),
//           side: const BorderSide(color: AppColors.border, width: 1),
//         ),
//       ),
//       elevatedButtonTheme: ElevatedButtonThemeData(
//         style: ElevatedButton.styleFrom(
//           backgroundColor: AppColors.emeraldDark,
//           foregroundColor: Colors.white,
//           minimumSize: const Size(0, 48),
//           elevation: 0,
//           shape: RoundedRectangleBorder(
//             borderRadius: BorderRadius.circular(12),
//           ),
//           textStyle: const TextStyle(
//             fontSize: 15,
//             fontWeight: FontWeight.w600,
//           ),
//         ),
//       ),
//       filledButtonTheme: FilledButtonThemeData(
//         style: FilledButton.styleFrom(
//           backgroundColor: AppColors.emeraldDark,
//           foregroundColor: Colors.white,
//           minimumSize: const Size(0, 48),
//           shape: RoundedRectangleBorder(
//             borderRadius: BorderRadius.circular(12),
//           ),
//           textStyle: const TextStyle(
//             fontSize: 15,
//             fontWeight: FontWeight.w600,
//           ),
//         ),
//       ),
//       outlinedButtonTheme: OutlinedButtonThemeData(
//         style: OutlinedButton.styleFrom(
//           foregroundColor: AppColors.emeraldDark,
//           minimumSize: const Size(0, 46),
//           side: const BorderSide(color: AppColors.emeraldDark, width: 1.2),
//           shape: RoundedRectangleBorder(
//             borderRadius: BorderRadius.circular(12),
//           ),
//           textStyle: const TextStyle(
//             fontSize: 14,
//             fontWeight: FontWeight.w600,
//           ),
//         ),
//       ),
//       inputDecorationTheme: InputDecorationTheme(
//         filled: true,
//         fillColor: AppColors.surface,
//         contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
//         border: OutlineInputBorder(
//           borderRadius: BorderRadius.circular(12),
//           borderSide: const BorderSide(color: AppColors.border),
//         ),
//         enabledBorder: OutlineInputBorder(
//           borderRadius: BorderRadius.circular(12),
//           borderSide: const BorderSide(color: AppColors.border),
//         ),
//         focusedBorder: OutlineInputBorder(
//           borderRadius: BorderRadius.circular(12),
//           borderSide: const BorderSide(color: AppColors.emeraldDark, width: 1.6),
//         ),
//         errorBorder: OutlineInputBorder(
//           borderRadius: BorderRadius.circular(12),
//           borderSide: const BorderSide(color: AppColors.danger),
//         ),
//         labelStyle: const TextStyle(color: AppColors.textSecondary),
//         hintStyle: const TextStyle(color: AppColors.textMuted),
//       ),
//       chipTheme: ChipThemeData(
//         backgroundColor: AppColors.surfaceAlt,
//         selectedColor: AppColors.emeraldSoft,
//         labelStyle: const TextStyle(
//           color: AppColors.textPrimary,
//           fontSize: 13,
//           fontWeight: FontWeight.w500,
//         ),
//         shape: RoundedRectangleBorder(
//           borderRadius: BorderRadius.circular(10),
//           side: const BorderSide(color: AppColors.border),
//         ),
//       ),
//       dividerTheme: const DividerThemeData(
//         color: AppColors.border,
//         thickness: 1,
//         space: 1,
//       ),
//       bottomNavigationBarTheme: const BottomNavigationBarThemeData(
//         backgroundColor: AppColors.surface,
//         selectedItemColor: AppColors.emeraldDark,
//         unselectedItemColor: AppColors.textMuted,
//         type: BottomNavigationBarType.fixed,
//         elevation: 8,
//         selectedLabelStyle: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
//         unselectedLabelStyle: TextStyle(fontWeight: FontWeight.w500, fontSize: 11.5),
//       ),
//       snackBarTheme: SnackBarThemeData(
//         behavior: SnackBarBehavior.floating,
//         backgroundColor: AppColors.emeraldDark,
//         contentTextStyle: const TextStyle(color: Colors.white),
//         shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
//       ),
//       floatingActionButtonTheme: const FloatingActionButtonThemeData(
//         backgroundColor: AppColors.emeraldDark,
//         foregroundColor: Colors.white,
//       ),
//     );
//   }
// }
