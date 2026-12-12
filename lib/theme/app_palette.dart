import 'package:flutter/material.dart';

/// One colour theme.
///
/// Five colours make a theme and the rest are mixed from them, so any colour a
/// person picks still gives readable text and matching backgrounds. The
/// original theme spells every shade out, because it must stay exactly as it
/// was before themes existed.
@immutable
class AppPalette {
  final String id;
  final String name;
  final String tag;

  /// Anything that can be tapped.
  final Color accent;

  /// The owner's own position, and star ratings.
  final Color highlight;

  /// Text, and dark panels.
  final Color ink;

  /// The page behind the cards.
  final Color paper;

  final Color red;
  final Color accentLight, accentDark, accentWash;
  final Color textMid, textSub, textMuted, textHint;
  final Color shellLight, onShellMuted;
  final Color surfaceSunken, border, shadowDark;

  const AppPalette._({
    required this.id,
    required this.name,
    required this.tag,
    required this.accent,
    required this.highlight,
    required this.ink,
    required this.paper,
    required this.red,
    required this.accentLight,
    required this.accentDark,
    required this.accentWash,
    required this.textMid,
    required this.textSub,
    required this.textMuted,
    required this.textHint,
    required this.shellLight,
    required this.onShellMuted,
    required this.surfaceSunken,
    required this.border,
    required this.shadowDark,
  });

  /// The colours the app has always had. Everyone starts with these.
  static const original = AppPalette._(
    id: 'original',
    name: 'LocalApex',
    tag: 'Original',
    accent: Color(0xFF5B4BE8),
    highlight: Color(0xFFFBB324),
    ink: Color(0xFF0F1729),
    paper: Color(0xFFF7F8FA),
    red: Color(0xFFE02424),
    accentLight: Color(0xFF7C6BF5),
    accentDark: Color(0xFF4436C8),
    accentWash: Color(0xFFEEECFE),
    textMid: Color(0xFF1E293B),
    textSub: Color(0xFF334155),
    textMuted: Color(0xFF64748B),
    textHint: Color(0xFF94A3B8),
    shellLight: Color(0xFF232C48),
    onShellMuted: Color(0xFF9AA4C2),
    surfaceSunken: Color(0xFFF1F3F7),
    border: Color(0xFFE4E8EF),
    shadowDark: Color(0xFFDDE2EA),
  );

  factory AppPalette.from({
    required String id,
    required String name,
    required String tag,
    required Color accent,
    required Color highlight,
    required Color ink,
    required Color paper,
    Color red = const Color(0xFFC9301F),
  }) {
    const white = Color(0xFFFFFFFF);
    const black = Color(0xFF000000);
    return AppPalette._(
      id: id,
      name: name,
      tag: tag,
      accent: accent,
      highlight: highlight,
      ink: ink,
      paper: paper,
      red: red,
      accentLight: mix(accent, white, .80),
      accentDark: mix(accent, black, .78),
      accentWash: mix(accent, white, .11),
      textMid: mix(ink, white, .94),
      textSub: mix(ink, white, .85),
      textMuted: mix(ink, white, .68),
      textHint: mix(ink, white, .50),
      shellLight: mix(ink, white, .88),
      onShellMuted: mix(white, ink, .68),
      surfaceSunken: mix(ink, paper, .04),
      border: mix(ink, paper, .10),
      shadowDark: mix(ink, paper, .14),
    );
  }

  static final blue = AppPalette.from(
      id: 'blue', name: 'Map blue', tag: 'Familiar',
      accent: const Color(0xFF1560D4), highlight: const Color(0xFFFF8F40),
      ink: const Color(0xFF0D2140), paper: const Color(0xFFEDF3FC));
  static final teal = AppPalette.from(
      id: 'teal', name: 'Teal', tag: 'Fresh',
      accent: const Color(0xFF0A7083), highlight: const Color(0xFFFF8260),
      ink: const Color(0xFF0B2930), paper: const Color(0xFFEBF5F7));
  static final plum = AppPalette.from(
      id: 'plum', name: 'Plum', tag: 'Premium',
      accent: const Color(0xFF8A1F5E), highlight: const Color(0xFFFFB938),
      ink: const Color(0xFF2C0F22), paper: const Color(0xFFFAF1F6));
  // Alerts are a deeper red here, so they still stand apart from buttons.
  static final orange = AppPalette.from(
      id: 'orange', name: 'Orange', tag: 'Energetic',
      accent: const Color(0xFFBF4009), highlight: const Color(0xFFFFC42E),
      ink: const Color(0xFF2E160B), paper: const Color(0xFFFCF2EC), red: const Color(0xFFA8123A));
  static final graphite = AppPalette.from(
      id: 'graphite', name: 'Graphite', tag: 'Neutral',
      accent: const Color(0xFF2A2F38), highlight: const Color(0xFFFFB800),
      ink: const Color(0xFF14171C), paper: const Color(0xFFF3F4F6));
  static final green = AppPalette.from(
      id: 'green', name: 'Green', tag: 'Natural',
      accent: const Color(0xFF0E6B57), highlight: const Color(0xFFF2A71B),
      ink: const Color(0xFF12261F), paper: const Color(0xFFE9EFE6));

  static final presets = [original, blue, teal, plum, orange, graphite, green];

  /// A theme built from one colour, such as the business's own.
  ///
  /// A colour too pale for white words on a button is darkened until they can
  /// be read, and kept as the highlight instead.
  factory AppPalette.custom(Color colour, {required String id, required String name, required String tag}) {
    final accent = readable(colour);
    final pale = colour.computeLuminance() > .42;
    return AppPalette.from(
      id: id,
      name: name,
      tag: tag,
      accent: accent,
      highlight: pale ? colour : const Color(0xFFFBB324),
      ink: mix(accent, const Color(0xFF0B0C12), .24),
      paper: mix(accent, const Color(0xFFFFFFFF), .06),
    );
  }

  static Color readable(Color colour) {
    var c = colour.withValues(alpha: 1);
    for (var i = 0; i < 24 && contrast(c, const Color(0xFFFFFFFF)) < 4.5; i++) {
      c = mix(c, const Color(0xFF000000), .92);
    }
    return c;
  }

  static double contrast(Color a, Color b) {
    final x = a.computeLuminance(), y = b.computeLuminance();
    return (x > y ? x + .05 : y + .05) / (x > y ? y + .05 : x + .05);
  }

  /// [t] of [a] and the rest of [b].
  static Color mix(Color a, Color b, double t) => Color.lerp(b, a, t)!;

  static Color? parseHex(String? hex) {
    final h = hex?.replaceFirst('#', '') ?? '';
    return RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(h) ? Color(0xFF000000 | int.parse(h, radix: 16)) : null;
  }

  static String toHex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
}
