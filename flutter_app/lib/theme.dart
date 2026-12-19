import 'package:material_ui/material_ui.dart';

import 'engine/valuation.dart';

class AppColors {
  static const bg = Color(0xFFF4F7F6);
  static const card = Color(0xFFFFFFFF);
  static const text = Color(0xFF0B1726);
  static const muted = Color(0xFF5F7085);
  static const border = Color(0xFFE3EAE8);
  static const primary = Color(0xFF0A7B64);
  static const primaryDark = Color(0xFF065646);
  static const primaryDeep = Color(0xFF053B31);
  static const primarySoft = Color(0xFFE4F6F1);
  static const accent = Color(0xFFE89B2D);
  static const accentSoft = Color(0xFFFEF5E6);
  static const danger = Color(0xFFD63E47);
  static const dangerSoft = Color(0xFFFCEAEB);
  static const success = Color(0xFF159A49);
  static const successSoft = Color(0xFFE6F7EC);
  static const navy = Color(0xFF0B1F33);
  static const navyLight = Color(0xFF163654);
  static const field = Color(0xFFF7FAF9);
  static const track = Color(0xFFEAEEF0);
}

class AppGradients {
  static const primaryHero = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0D8E73), Color(0xFF075C4B), Color(0xFF053E33)],
  );

  static const navyHero = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF132F4C), Color(0xFF0B1F33), Color(0xFF071625)],
  );

  static const authHeader = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF07342E), Color(0xFF0A5647), Color(0xFF0D7660)],
  );

  static const primaryButton = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0E8F74), Color(0xFF086955)],
  );
}

class AppShadows {
  static const card = [
    BoxShadow(color: Color(0x0A0B1726), blurRadius: 20, offset: Offset(0, 6)),
    BoxShadow(color: Color(0x050B1726), blurRadius: 4, offset: Offset(0, 1)),
  ];

  static const hero = [
    BoxShadow(color: Color(0x28064E40), blurRadius: 24, offset: Offset(0, 12)),
    BoxShadow(color: Color(0x10064E40), blurRadius: 6, offset: Offset(0, 3)),
  ];

  static const navyHero = [
    BoxShadow(color: Color(0x2E0B1F33), blurRadius: 24, offset: Offset(0, 12)),
    BoxShadow(color: Color(0x120B1F33), blurRadius: 6, offset: Offset(0, 3)),
  ];
}

const typeColors = {
  PropertyType.daire: Color(0xFF2563EB),
  PropertyType.mustakil: Color(0xFF7C3AED),
  PropertyType.arsa: Color(0xFFD97706),
  PropertyType.tarla: Color(0xFF159A49),
};

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.primary,
    primary: AppColors.primary,
    secondary: AppColors.accent,
    surface: AppColors.bg,
  );
  // Başlık stili temanın yazı tipinden türetilir (Android'de Roboto, iOS'ta sistem yazı tipi).
  final baslik = ThemeData(useMaterial3: true, colorScheme: scheme).textTheme.titleLarge!.copyWith(
        fontSize: 17,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.3,
        color: AppColors.text,
      );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.bg,
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.bg,
      foregroundColor: AppColors.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      titleTextStyle: baslik,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.field,
      isDense: true,
      hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontWeight: FontWeight.w400),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.6),
      ),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.navy,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      contentTextStyle: TextStyle(fontFamily: baslik.fontFamily, color: Colors.white, fontSize: 14, fontWeight: FontWeight.w500),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.card,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 66,
      indicatorColor: AppColors.primarySoft,
      indicatorShape: const StadiumBorder(),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          size: 23,
          color: s.contains(WidgetState.selected) ? AppColors.primaryDark : AppColors.muted,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontSize: 11.5,
          letterSpacing: -0.1,
          fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? AppColors.primaryDark : AppColors.muted,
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
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.primary,
        textStyle: TextStyle(fontFamily: baslik.fontFamily, fontWeight: FontWeight.w700, fontSize: 14),
      ),
    ),
  );
}
