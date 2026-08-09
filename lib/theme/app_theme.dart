import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Design tokens.
///
/// This was a neumorphic palette, which works by making every surface the same
/// colour as the background and separating them with light and dark shadows.
/// The consequence is that nothing can be emphasised: a button, a card and a
/// disabled control all sit at the same contrast, tap targets read as
/// decoration, and no amount of layout fixes it. The names are kept so the rest
/// of the app compiles unchanged; the values now describe a solid, high
/// contrast surface where importance can actually be expressed.
class AppColors {
  /// Page background. Cards sit on top of it in white, so the two are
  /// distinguishable without relying on shadow direction.
  static const base = Color(0xFFF4F6F8);
  static const bgGradientTop = Color(0xFFF4F6F8);
  static const bgGradientBottom = Color(0xFFF4F6F8);

  /// Raised surfaces.
  static const surface = Color(0xFFFFFFFF);

  /// Recessed surfaces: inputs, quiet information panels.
  static const surfaceSunken = Color(0xFFEFF2F5);

  /// Hairlines. Borders now carry the separation that shadows used to.
  static const border = Color(0xFFE3E8EE);
  static const shadowDark = Color(0xFFDFE4EA);
  static const shadowLight = Color(0xFFFFFFFF);

  /// Accent, strong enough for white text to pass contrast on it.
  static const accent = Color(0xFF4F46E5);
  static const accentLight = Color(0xFF6366F1);
  static const accentDark = Color(0xFF4338CA);
  static const accentWash = Color(0xFFEEF0FE);

  /// Text, on a real contrast ramp rather than six shades of the same grey.
  static const textDark = Color(0xFF111827);
  static const textMid = Color(0xFF1F2937);
  static const textSub = Color(0xFF374151);
  static const textMuted = Color(0xFF6B7280);
  static const textFaint = Color(0xFF6B7280);
  static const textHint = Color(0xFF9CA3AF);

  /// Status. Separate from the accent, so "good" and "interactive" never read
  /// as the same thing.
  static const green = Color(0xFF059669);
  static const greenWash = Color(0xFFE7F6F0);
  static const red = Color(0xFFDC2626);
  static const redWash = Color(0xFFFDECEC);
  static const amber = Color(0xFFD97706);
  static const amberWash = Color(0xFFFDF3E4);
}

/// Elevation.
///
/// The old raised/inset pair drew a light shadow up-left and a dark one
/// down-right to fake extrusion. These are ordinary soft drop shadows: subtle,
/// single-direction, and they no longer fight the content for attention. The
/// signatures are unchanged so callers keep working.
class AppShadows {
  static List<BoxShadow> raised({double blur = 12, double offset = 6}) => [
        BoxShadow(
          color: const Color(0xFF0F172A).withValues(alpha: 0.06),
          blurRadius: blur,
          offset: Offset(0, offset * 0.5),
        ),
        BoxShadow(
          color: const Color(0xFF0F172A).withValues(alpha: 0.04),
          blurRadius: 2,
          offset: const Offset(0, 1),
        ),
      ];

  /// Sunken surfaces are drawn with a border and fill now, so this is empty
  /// rather than removed - the callers still ask for it.
  static List<BoxShadow> inset({double blur = 8, double offset = 4}) =>
      const <BoxShadow>[];

  static List<BoxShadow> accent({double blur = 15, double offset = 6}) => [
        BoxShadow(
          color: AppColors.accent.withValues(alpha: 0.28),
          blurRadius: blur,
          offset: Offset(0, offset * 0.6),
        ),
      ];
}

class AppTheme {
  static ThemeData get theme => ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: AppColors.base,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.accent,
          surface: AppColors.surface,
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
            fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.textSub,
          ),
          labelSmall: GoogleFonts.plusJakartaSans(
            fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textMuted,
            letterSpacing: 0.04,
          ),
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: AppColors.base,
          elevation: 0,
          titleTextStyle: GoogleFonts.plusJakartaSans(
            fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.textDark,
          ),
        ),
      );
}
