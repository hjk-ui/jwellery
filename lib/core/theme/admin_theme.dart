import 'package:flutter/material.dart';

/// Premium jewellery-inspired Admin Panel palette:
/// White / off-white surfaces, warm gold accents, and dark charcoal text.
class AdminColors {
  AdminColors._();

  static const Color charcoal = Color(0xFF1E1F22);
  static const Color charcoalSoft = Color(0xFF34373D);
  static const Color muted = Color(0xFF6B7078);
  static const Color hint = Color(0xFF989DA5);

  static const Color gold = Color(0xFFC59B27);
  static const Color goldDark = Color(0xFF947010);
  static const Color goldLight = Color(0xFFE6C86E);
  static const Color goldSoft = Color(0xFFFBF6E7);

  static const Color background = Color(0xFFF8F7F4);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceAlt = Color(0xFFF2F0EA);
  static const Color border = Color(0xFFE4E0D5);

  static const Color success = Color(0xFF157A4C);
  static const Color successSoft = Color(0xFFE4F6EC);
  static const Color warning = Color(0xFFB45309);
  static const Color warningSoft = Color(0xFFFEF3C7);
  static const Color danger = Color(0xFFB91C1C);
  static const Color dangerSoft = Color(0xFFFEE2E2);
  static const Color info = Color(0xFF1D4ED8);
  static const Color infoSoft = Color(0xFFDBEAFE);
}

class AdminTheme {
  AdminTheme._();

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AdminColors.gold,
      primary: AdminColors.goldDark,
      onPrimary: Colors.white,
      secondary: AdminColors.charcoal,
      onSecondary: Colors.white,
      surface: AdminColors.surface,
      onSurface: AdminColors.charcoal,
      error: AdminColors.danger,
      onError: Colors.white,
      brightness: Brightness.light,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AdminColors.background,
      appBarTheme: const AppBarTheme(
        backgroundColor: AdminColors.surface,
        foregroundColor: AdminColors.charcoal,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: AdminColors.charcoal,
          fontSize: 18.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.1,
        ),
        iconTheme: IconThemeData(color: AdminColors.charcoal),
      ),
      drawerTheme: const DrawerThemeData(
        backgroundColor: AdminColors.surface,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: AdminColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AdminColors.border),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AdminColors.charcoal,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AdminColors.gold,
          foregroundColor: AdminColors.charcoal,
          elevation: 0,
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AdminColors.charcoal,
          minimumSize: const Size(0, 46),
          side: const BorderSide(color: AdminColors.border, width: 1.2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AdminColors.surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AdminColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AdminColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AdminColors.goldDark, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AdminColors.danger),
        ),
        labelStyle: const TextStyle(color: AdminColors.muted, fontSize: 13.5),
        hintStyle: const TextStyle(color: AdminColors.hint, fontSize: 13.5),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AdminColors.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AdminColors.goldSoft,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? AdminColors.goldDark : AdminColors.muted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? AdminColors.goldDark : AdminColors.muted,
          );
        }),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AdminColors.charcoal,
        foregroundColor: AdminColors.goldLight,
      ),
      dividerTheme: const DividerThemeData(
        color: AdminColors.border,
        thickness: 1,
        space: 1,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: const Color(0xFFFCFAF4),
        surfaceTintColor: Colors.transparent,
        elevation: 10,
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: AdminColors.gold.withValues(alpha: 0.45),
            width: 1.2,
          ),
        ),
        titleTextStyle: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w800,
          color: AdminColors.charcoal,
        ),
        contentTextStyle: const TextStyle(
          fontSize: 13.5,
          color: AdminColors.charcoalSoft,
          height: 1.4,
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Color(0xFFFCFAF4),
        surfaceTintColor: Colors.transparent,
        elevation: 12,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        insetPadding: const EdgeInsets.fromLTRB(24, 0, 24, 280),
        backgroundColor: AdminColors.charcoal,
        contentTextStyle: const TextStyle(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
