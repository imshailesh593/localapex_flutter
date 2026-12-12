import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_palette.dart';
import 'app_theme.dart';

/// The colour theme this person picked, kept on this phone.
///
/// It only changes how the app looks to them. Teammates keep their own, and
/// graphics always use the business's colour.
class ThemeController extends ChangeNotifier {
  static const _key = 'app_colours';
  static const brandId = 'brand';
  static const ownId = 'own';

  String _id = AppPalette.original.id;
  Color _own = AppPalette.original.accent;
  Color? _brand;

  String get id => _id;
  Color get own => _own;

  /// The business's colour, or null until its details have loaded.
  Color? get brand => _brand;

  /// Read before the first frame, so the app never opens in the wrong colours.
  Future<void> load() async {
    final saved = (await SharedPreferences.getInstance()).getString(_key)?.split('|') ?? const [];
    final colour = saved.length > 1 ? AppPalette.parseHex(saved[1]) : null;
    final id = saved.isEmpty ? '' : saved.first;
    if (id == ownId && colour != null) _own = colour;
    if (id == brandId) _brand = colour;
    if (_paletteFor(id) != null) _id = id;
    AppColors.palette = _paletteFor(_id)!;
  }

  Future<void> choose(String id, {Color? own}) async {
    if (own != null) _own = own;
    final palette = _paletteFor(id);
    if (palette == null) return;
    _id = id;
    _apply(palette);
    await _save();
  }

  /// Called when the business in focus, or its colour, changes.
  void setBrand(Color? colour) {
    if (colour == null || colour == _brand) return;
    _brand = colour;
    if (_id == brandId) {
      _apply(_paletteFor(brandId)!);
      _save();
    } else {
      notifyListeners();
    }
  }

  Future<void> _save() async {
    final colour = _id == ownId ? _own : (_id == brandId ? _brand : null);
    await (await SharedPreferences.getInstance())
        .setString(_key, [_id, if (colour != null) AppPalette.toHex(colour)].join('|'));
  }

  AppPalette? _paletteFor(String id) {
    if (id == ownId) return AppPalette.custom(_own, id: ownId, name: 'My colour', tag: 'Your choice');
    if (id == brandId) return brandPalette;
    for (final p in AppPalette.presets) {
      if (p.id == id) return p;
    }
    return null;
  }

  AppPalette? get brandPalette =>
      _brand == null ? null : AppPalette.custom(_brand!, id: brandId, name: 'My brand', tag: 'Yours');

  void _apply(AppPalette palette) {
    AppColors.palette = palette;
    notifyListeners();
    // Widgets read AppColors directly, and a const widget is skipped by a
    // normal rebuild. Marking every element keeps scroll positions, open
    // pages and half-typed text, which rebuilding the app from scratch loses.
    void mark(Element e) {
      e.markNeedsBuild();
      e.visitChildren(mark);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(mark);
  }
}
