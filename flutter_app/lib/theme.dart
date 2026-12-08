import 'package:material_ui/material_ui.dart';

import 'engine/valuation.dart';

class AppColors {
  static const bg = Color(0xFFF3F6F9);
  static const card = Color(0xFFFFFFFF);
  static const text = Color(0xFF0F1B2D);
  static const muted = Color(0xFF64748B);
  static const border = Color(0xFFE2E8F0);
  static const primary = Color(0xFF0E7C66);
  static const primaryDark = Color(0xFF095C4C);
  static const primarySoft = Color(0xFFE3F4EF);
  static const accent = Color(0xFFF2A33A);
  static const danger = Color(0xFFD64545);
  static const dangerSoft = Color(0xFFFBE9E9);
  static const success = Color(0xFF16A34A);
  static const successSoft = Color(0xFFE7F6EC);
  static const navy = Color(0xFF0F2A44);
  static const field = Color(0xFFF8FAFC);
  static const track = Color(0xFFEEF2F6);
}

const typeColors = {
  PropertyType.daire: Color(0xFF2563EB),
  PropertyType.mustakil: Color(0xFF7C3AED),
  PropertyType.arsa: Color(0xFFD97706),
  PropertyType.tarla: Color(0xFF16A34A),
};

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: AppColors.primary, primary: AppColors.primary, surface: AppColors.bg);
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.bg,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.bg,
      foregroundColor: AppColors.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.card,
      indicatorColor: AppColors.primarySoft,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: s.contains(WidgetState.selected) ? AppColors.primary : AppColors.muted,
        ),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.all(Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? AppColors.primary : const Color(0xFFCBD5E1),
      ),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
  );
}
