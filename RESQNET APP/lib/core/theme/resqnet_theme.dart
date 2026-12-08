import 'package:flutter/material.dart';

class ResqnetColors {
  ResqnetColors._();

  static const navy = Color(0xFF0B1F3A);
  static const navyLight = Color(0xFF15325B);
  static const navyTint = Color(0xFFE6EDF7);
  static const navIndicator = Color(0xFFDCE5F2);

  static const red = Color(0xFFD31F26);
  static const redDark = Color(0xFF8E0000);
  static const redSoft = Color(0xFFFEECEE);
  static const redRing = Color(0xFFF6B8BC);

  static const bg = Color(0xFFF3F5F8);
  static const card = Colors.white;
  static const border = Color(0xFFE2E8F0);
  static const divider = Color(0xFFE8EEF5);

  static const textPrimary = Color(0xFF0F172A);
  static const textSecondary = Color(0xFF334155);
  static const muted = Color(0xFF64748B);

  static const success = Color(0xFF15803D);
  static const successSoft = Color(0xFFDCFCE7);

  static const warning = Color(0xFFC2410C);
  static const warningSoft = Color(0xFFFFEDD5);

  static const info = Color(0xFF2563EB);
  static const infoSoft = Color(0xFFDBEAFE);

  static const purple = Color(0xFF7C3AED);
  static const purpleSoft = Color(0xFFEDE9FE);
}

class ResqnetSpacing {
  ResqnetSpacing._();

  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;
  static const double xl = 24.0;
}

class ResqnetRadius {
  ResqnetRadius._();

  static const double sm = 8.0;
  static const double input = 12.0;
  static const double card = 16.0;
  static const double pill = 999.0;
}

class ResqnetTheme {
  ResqnetTheme._();

  static final ThemeData light = _buildLight();

  static ThemeData _buildLight() {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: ResqnetColors.navy,
        primary: ResqnetColors.navy,
        secondary: ResqnetColors.red,
        surface: ResqnetColors.card,
        error: ResqnetColors.red,
      ),
    );

    return base.copyWith(
      scaffoldBackgroundColor: ResqnetColors.bg,
      appBarTheme: const AppBarTheme(
        backgroundColor: ResqnetColors.navy,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: Colors.white,
          fontSize: 19,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: ResqnetColors.card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ResqnetRadius.card),
          side: const BorderSide(color: ResqnetColors.border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: ResqnetSpacing.lg,
          vertical: ResqnetSpacing.md,
        ),
        hintStyle: const TextStyle(color: ResqnetColors.muted, fontSize: 14),
        labelStyle: const TextStyle(color: ResqnetColors.muted, fontSize: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ResqnetRadius.input),
          borderSide: const BorderSide(color: ResqnetColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ResqnetRadius.input),
          borderSide: const BorderSide(color: ResqnetColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ResqnetRadius.input),
          borderSide: const BorderSide(color: ResqnetColors.navy, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: ResqnetColors.navy,
          foregroundColor: Colors.white,
          minimumSize: const Size(64, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(ResqnetRadius.input),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ResqnetColors.navy,
          minimumSize: const Size(64, 48),
          side: const BorderSide(color: ResqnetColors.border),
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(ResqnetRadius.input),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: ResqnetColors.navy,
          minimumSize: const Size(48, 48),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: Colors.transparent,
        elevation: 8,
        surfaceTintColor: Colors.white,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? ResqnetColors.red : ResqnetColors.muted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? ResqnetColors.red : ResqnetColors.muted,
            size: 24,
          );
        }),
      ),
    );
  }
}
