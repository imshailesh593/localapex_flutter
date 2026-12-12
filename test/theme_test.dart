import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:localapex_app/theme/app_theme.dart';
import 'package:localapex_app/theme/theme_controller.dart';
import 'package:localapex_app/widgets/apex_widgets.dart';

void main() {
  tearDown(() => AppColors.palette = AppPalette.original);

  void expectReadable(AppPalette p) {
    const white = Colors.white;
    void check(String what, Color a, Color b) =>
        expect(AppPalette.contrast(a, b), greaterThanOrEqualTo(4.5), reason: '${p.name}: $what');
    check('white words on a button', white, p.accent);
    check('text on the page', p.ink, p.paper);
    check('quiet text on a card', p.textMuted, white);
    check('quiet text on the page', p.textMuted, AppPalette.mix(white, p.paper, .5));
    check('links on a tinted button', p.accentDark, p.accentWash);
    check('numbers on the highlight', p.ink, p.highlight);
    check('warnings on a card', p.red, white);
  }

  test('every theme is readable', () => AppPalette.presets.forEach(expectReadable));

  test('any business colour becomes a readable theme, even yellow and white', () {
    for (final hex in ['#ffff00', '#ffffff', '#000000', '#ff69b4', '#7fffd4', '#c4402b']) {
      expectReadable(AppPalette.custom(AppPalette.parseHex(hex)!, id: 'own', name: hex, tag: ''));
    }
  });

  test('the original theme keeps the colours the app always had', () {
    expect(AppColors.accent, const Color(0xFF5B4BE8));
    expect(AppColors.textDark, const Color(0xFF0F1729));
    expect(AppColors.base, const Color(0xFFF7F8FA));
    expect(AppColors.shell, const Color(0xFF141A2E));
  });

  test('a choice is remembered, and an unreadable one falls back to the original', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await ThemeController().choose(ThemeController.ownId, own: const Color(0xFF0A7083));
    final again = ThemeController();
    await again.load();
    expect(again.id, ThemeController.ownId);
    expect(AppColors.accent, const Color(0xFF0A7083));

    SharedPreferences.setMockInitialValues({'app_colours': 'gone|zzz'});
    final broken = ThemeController();
    await broken.load();
    expect(broken.id, 'original');
  });

  test('numbers are grouped the Indian way', () {
    expect([0, 999, 3412, 123456, 12345678].map(grouped), ['0', '999', '3,412', '1,23,456', '1,23,45,678']);
  });
}
