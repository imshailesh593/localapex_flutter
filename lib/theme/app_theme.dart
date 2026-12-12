import 'package:flutter/material.dart';

import 'app_palette.dart';

export 'app_palette.dart';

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
///
/// Every colour is read from the theme the person picked, so none of these can
/// be used inside a `const` expression. See [ThemeController].
class AppColors {
  static AppPalette palette = AppPalette.original;

  /// Content background. Deliberately light: this is what gets read outdoors.
  static Color get base => palette.paper;
  static Color get bgGradientTop => palette.paper;
  static Color get bgGradientBottom => palette.paper;

  static const surface = Color(0xFFFFFFFF);
  static Color get surfaceSunken => palette.surfaceSunken;

  /// Dark panels: announcements, the plan card, messages.
  static Color get shell => palette.id == AppPalette.original.id ? const Color(0xFF141A2E) : palette.ink;
  static Color get shellLight => palette.shellLight;
  static const onShell = Color(0xFFFFFFFF);
  static Color get onShellMuted => palette.onShellMuted;

  static Color get border => palette.border;
  static Color get shadowDark => palette.shadowDark;
  static const shadowLight = Color(0xFFFFFFFF);

  /// Accent, and the gradient used on primary actions.
  static Color get accent => palette.accent;
  static Color get accentLight => palette.accentLight;
  static Color get accentDark => palette.accentDark;
  static Color get accentWash => palette.accentWash;

  /// The owner's own position, and star ratings.
  static Color get highlight => palette.highlight;
  static Color get highlightWash => AppPalette.mix(palette.highlight, surface, .20);

  static Color get textDark => palette.ink;
  static Color get textMid => palette.textMid;
  static Color get textSub => palette.textSub;
  static Color get textMuted => palette.textMuted;
  static Color get textFaint => palette.textMuted;
  static Color get textHint => palette.textHint;

  /// Status. The same in every theme, so good news is always green and "good"
  /// never reads as "tappable". Only red moves, where a theme is close to it.
  static const green = Color(0xFF0E9F6E);
  static const greenDark = Color(0xFF0B7A4B);
  static const greenWash = Color(0xFFE3F7EF);
  static Color get red => palette.red;
  static const redWash = Color(0xFFFDEBEB);
  static const amber = Color(0xFFD97706);
  static const amberWash = Color(0xFFFEF3E2);
  static const sky = Color(0xFF0EA5E9);
  static const skyWash = Color(0xFFE5F5FE);
}

/// The gradients that carry the premium feel. Each metric owns one, so a tile
/// is recognisable by colour before its label is read.
class AppGradients {
  static LinearGradient get shell => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.shell, AppColors.shellLight],
  );

  static LinearGradient get primary => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [AppPalette.mix(AppColors.accentLight, AppColors.accent, .6), AppColors.accentDark],
      );

  static LinearGradient get violet => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [AppColors.accentLight, AppColors.accent],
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

class AppText {
  /// The tall face for screen titles, ranks and headline numbers. Never for
  /// anything longer than a few words.
  static TextStyle display(double size, {Color? color, int weight = 900}) => TextStyle(
        fontFamily: 'BigShouldersDisplay',
        fontSize: size,
        height: 1,
        letterSpacing: .2,
        fontWeight: FontWeight.values[weight ~/ 100 - 1],
        fontVariations: [FontVariation('wght', weight.toDouble())],
        fontFeatures: const [FontFeature.tabularFigures()],
        color: color ?? AppColors.textDark,
      );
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
          displayLarge: TextStyle(
            fontFamily: 'PlusJakartaSans', fontSize: 30, fontWeight: FontWeight.w800, color: AppColors.textDark,
          ),
          headlineMedium: TextStyle(
            fontFamily: 'PlusJakartaSans', fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.textDark,
          ),
          titleLarge: TextStyle(
            fontFamily: 'PlusJakartaSans', fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textDark,
          ),
          bodyMedium: TextStyle(
            fontFamily: 'PlusJakartaSans', fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.textSub,
          ),
          labelSmall: TextStyle(
            fontFamily: 'PlusJakartaSans', fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textMuted,
            letterSpacing: 0.04,
          ),
        ),
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.shell,
          actionTextColor: AppColors.highlight,
          elevation: 0,
          insetPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          contentTextStyle: const TextStyle(
              fontFamily: 'PlusJakartaSans', fontSize: 13.5, height: 1.35, fontWeight: FontWeight.w600, color: Colors.white),
        ),
        bottomSheetTheme: BottomSheetThemeData(
          backgroundColor: AppColors.surface,
          surfaceTintColor: Colors.transparent,
          dragHandleColor: AppColors.border,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: AppColors.base,
          elevation: 0,
          titleTextStyle: TextStyle(
            fontFamily: 'PlusJakartaSans', fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.textDark,
          ),
        ),
      );
}
