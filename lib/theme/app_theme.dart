import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  // Neumorphic base
  static const base = Color(0xFFE6EAF2);
  static const bgGradientTop = Color(0xFFE9ECF2);
  static const bgGradientBottom = Color(0xFFDDE1EA);

  // Shadows
  static const shadowDark = Color(0xFFC3C9D6);
  static const shadowLight = Color(0xFFFFFFFF);

  // Accent
  static const accent = Color(0xFF6E76D6);
  static const accentLight = Color(0xFF7D84E0);
  static const accentDark = Color(0xFF6A72D8);

  // Text
  static const textDark = Color(0xFF3C4458);
  static const textMid = Color(0xFF4A5266);
  static const textSub = Color(0xFF5A6276);
  static const textMuted = Color(0xFF8A92A6);
  static const textFaint = Color(0xFF9AA2B4);
  static const textHint = Color(0xFFA6ADBE);

  // Status
  static const green = Color(0xFF5AA17A);
  static const red = Color(0xFFC0563F);
  static const amber = Color(0xFFE0A23A);
}

class AppShadows {
  /// Raised neumorphic surface (pops out)
  static List<BoxShadow> raised({double blur = 12, double offset = 6}) => [
        BoxShadow(
          color: AppColors.shadowDark,
          blurRadius: blur,
          offset: Offset(offset, offset),
        ),
        BoxShadow(
          color: AppColors.shadowLight,
          blurRadius: blur,
          offset: Offset(-offset, -offset),
        ),
      ];

  /// Inset neumorphic surface (pushed in)
  static List<BoxShadow> inset({double blur = 8, double offset = 4}) => [
        BoxShadow(
          color: AppColors.shadowDark,
          blurRadius: blur,
          offset: Offset(offset, offset),
        ),
        BoxShadow(
          color: AppColors.shadowLight,
          blurRadius: blur,
          offset: Offset(-offset, -offset),
        ),
      ].map((s) => BoxShadow(
            color: s.color,
            blurRadius: s.blurRadius,
            offset: s.offset,
            spreadRadius: -1,
          )).toList();

  /// Accent shadow (for gradient buttons)
  static List<BoxShadow> accent({double blur = 15, double offset = 6}) => [
        BoxShadow(
          color: AppColors.shadowDark,
          blurRadius: blur,
          offset: Offset(offset, offset),
        ),
        BoxShadow(
          color: AppColors.shadowLight,
          blurRadius: blur,
          offset: Offset(-offset, -offset),
        ),
      ];
}

class AppTheme {
  static ThemeData get theme => ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: AppColors.bgGradientTop,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.accent,
          background: AppColors.base,
        ),
        textTheme: GoogleFonts.plusJakartaSansTextTheme().copyWith(
          displayLarge: GoogleFonts.plusJakartaSans(
            fontSize: 28, fontWeight: FontWeight.w800, color: AppColors.textDark,
          ),
          headlineMedium: GoogleFonts.plusJakartaSans(
            fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.textDark,
          ),
          titleLarge: GoogleFonts.plusJakartaSans(
            fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textDark,
          ),
          bodyMedium: GoogleFonts.plusJakartaSans(
            fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.textMid,
          ),
          labelSmall: GoogleFonts.spaceMono(
            fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.textMuted,
            letterSpacing: 0.04,
          ),
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          titleTextStyle: GoogleFonts.plusJakartaSans(
            fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.textDark,
          ),
        ),
      );
}
