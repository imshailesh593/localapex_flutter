import 'package:flutter/material.dart';

/// Design tokens: dark chrome, light content, saturated colour.
///
/// Two earlier passes both failed for opposite reasons. Neumorphism made every
/// surface the page colour, so nothing could be emphasised. Replacing it with
/// white cards on grey fixed the contrast but produced the default admin-panel
/// look - legible and entirely forgettable.
///
/// This palette commits to colour. The shell is deep navy so the app reads as
/// a considered product the moment it opens, while the content area stays light
/// because a shop owner is often standing in daylight, and metric cards carry
/// saturated gradients so numbers register as information rather than as text.
class AppColors {
  /// Content background. Deliberately light: this is what gets read outdoors.
  static const base = Color(0xFFF7F8FA);
  static const bgGradientTop = Color(0xFFF7F8FA);
  static const bgGradientBottom = Color(0xFFF7F8FA);

  static const surface = Color(0xFFFFFFFF);
  static const surfaceSunken = Color(0xFFF1F3F7);

  /// Chrome: the hero band and bottom navigation.
  static const shell = Color(0xFF141A2E);
  static const shellLight = Color(0xFF232C48);
  static const onShell = Color(0xFFFFFFFF);
  static const onShellMuted = Color(0xFF9AA4C2);

  static const border = Color(0xFFE4E8EF);
  static const shadowDark = Color(0xFFDDE2EA);
  static const shadowLight = Color(0xFFFFFFFF);

  /// Accent, and the gradient used on primary actions.
  static const accent = Color(0xFF5B4BE8);
  static const accentLight = Color(0xFF7C6BF5);
  static const accentDark = Color(0xFF4436C8);
  static const accentWash = Color(0xFFEEECFE);

  static const textDark = Color(0xFF0F1729);
  static const textMid = Color(0xFF1E293B);
  static const textSub = Color(0xFF334155);
  static const textMuted = Color(0xFF64748B);
  static const textFaint = Color(0xFF64748B);
  static const textHint = Color(0xFF94A3B8);

  /// Status. Kept distinct from the accent so "good" never reads as "tappable".
  static const green = Color(0xFF0E9F6E);
  static const greenWash = Color(0xFFE3F7EF);
  static const red = Color(0xFFE02424);
  static const redWash = Color(0xFFFDEBEB);
  static const amber = Color(0xFFD97706);
  static const amberWash = Color(0xFFFEF3E2);
  static const sky = Color(0xFF0EA5E9);
  static const skyWash = Color(0xFFE5F5FE);
}

/// The gradients that carry the premium feel. Each metric owns one, so a tile
/// is recognisable by colour before its label is read.
class AppGradients {
  static const shell = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.shell, AppColors.shellLight],
  );

  static const primary = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF6D5CF0), Color(0xFF4436C8)],
  );

  static const violet = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF7C6BF5), Color(0xFF5B4BE8)],
  );

  static const emerald = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF34D399), Color(0xFF0E9F6E)],
  );

  static const amber = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFBBF24), Color(0xFFEA8A04)],
  );

  static const sky = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF38BDF8), Color(0xFF0284C7)],
  );
}

class AppShadows {
  static List<BoxShadow> raised({double blur = 12, double offset = 6}) => [
        BoxShadow(
          color: const Color(0xFF0F1729).withValues(alpha: 0.07),
          blurRadius: blur,
          offset: Offset(0, offset * 0.5),
        ),
        BoxShadow(
          color: const Color(0xFF0F1729).withValues(alpha: 0.04),
          blurRadius: 3,
          offset: const Offset(0, 1),
        ),
      ];

  /// Sunken surfaces use fill and border now, not shadow.
  static List<BoxShadow> inset({double blur = 8, double offset = 4}) =>
      const <BoxShadow>[];

  /// A coloured glow beneath a saturated surface, which is what stops a
  /// gradient card looking like a flat sticker.
  static List<BoxShadow> glow(Color color, {double blur = 18, double offset = 8}) => [
        BoxShadow(
          color: color.withValues(alpha: 0.32),
          blurRadius: blur,
          offset: Offset(0, offset),
        ),
      ];

  static List<BoxShadow> accent({double blur = 18, double offset = 8}) =>
      glow(AppColors.accent, blur: blur, offset: offset);
}

class AppTheme {
  static ThemeData get theme => ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: AppColors.base,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.accent,
          surface: AppColors.surface,
        ),
        // Bundled locally (see pubspec.yaml) rather than via GoogleFonts.*,
        // which fetches over the network on first use and crashed the app
        // when that fetch failed - see the comment there for the full story.
        textTheme: ThemeData.light().textTheme.apply(fontFamily: 'PlusJakartaSans').copyWith(
          displayLarge: const TextStyle(
            fontFamily: 'PlusJakartaSans', fontSize: 30, fontWeight: FontWeight.w800, color: AppColors.textDark,
          ),
          headlineMedium: const TextStyle(
            fontFamily: 'PlusJakartaSans', fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.textDark,
          ),
          titleLarge: const TextStyle(
            fontFamily: 'PlusJakartaSans', fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textDark,
          ),
          bodyMedium: const TextStyle(
            fontFamily: 'PlusJakartaSans', fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.textSub,
          ),
          labelSmall: const TextStyle(
            fontFamily: 'PlusJakartaSans', fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textMuted,
            letterSpacing: 0.04,
          ),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.base,
          elevation: 0,
          titleTextStyle: TextStyle(
            fontFamily: 'PlusJakartaSans', fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.textDark,
          ),
        ),
      );
}
