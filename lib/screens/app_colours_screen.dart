import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../theme/app_theme.dart';
import '../theme/theme_controller.dart';
import '../widgets/apex_widgets.dart';

/// Lets each person choose how the app looks on their own phone.
class AppColoursScreen extends StatelessWidget {
  const AppColoursScreen({super.key});

  static const _own = [
    '#5b4be8', '#4f46e5', '#1d4ed8', '#0369a1', '#0a7083', '#0f766e', '#0e6b57', '#3f6212',
    '#92400e', '#bf4009', '#b91c1c', '#be123c', '#9d174d', '#8a1f5e', '#6b21a8', '#334155',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>();
    final brand = theme.brandPalette;
    final choices = [AppPalette.original, if (brand != null) brand, ...AppPalette.presets.skip(1)];

    void choose(String id, {Color? own}) {
      HapticFeedback.selectionClick();
      theme.choose(id, own: own);
    }

    return Scaffold(
      backgroundColor: AppColors.base,
      appBar: const ApexBar(),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 28),
          children: [
            const PageTitle('App colours'),
            const SizedBox(height: 5),
            Text('Only you see this. Your team keep their own, and your graphics keep your business colour.',
                style: TextStyle(fontSize: 14, height: 1.45, fontWeight: FontWeight.w500, color: AppColors.textSub)),
            const SizedBox(height: 16),
            ApexCard(
              padding: const EdgeInsets.fromLTRB(10, 16, 10, 6),
              child: LayoutBuilder(
                builder: (context, box) => Wrap(children: [
                  for (final p in choices)
                    SizedBox(
                      width: box.maxWidth / (box.maxWidth > 520 ? 6 : 4),
                      child: _Choice(palette: p, selected: theme.id == p.id, onTap: () => choose(p.id)),
                    ),
                ]),
              ),
            ),
            const SizedBox(height: 18),
            const SectionLabel('Or pick your own colour'),
            ApexCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                ColourDots(
                    colours: _own,
                    value: theme.id == ThemeController.ownId ? AppPalette.toHex(theme.own) : '',
                    onChanged: (c) => choose(ThemeController.ownId, own: AppPalette.parseHex(c))),
                const SizedBox(height: 12),
                Text('Backgrounds and text are matched to it, so everything stays easy to read.',
                    style: TextStyle(fontSize: 13, height: 1.4, fontWeight: FontWeight.w500, color: AppColors.textMuted)),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

/// A tiny phone screen in the theme's colours.
class _Choice extends StatelessWidget {
  final AppPalette palette;
  final bool selected;
  final VoidCallback onTap;
  const _Choice({required this.palette, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    Widget bar(Color c, double w, double h, double r) =>
        Container(width: w, height: h, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(r)));
    return Semantics(
      button: true,
      selected: selected,
      label: '${palette.name}, ${palette.tag}',
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        scale: .95,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(5, 0, 5, 13),
          child: Column(children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 66,
              height: 80,
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: palette.paper,
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: selected ? AppColors.textDark : AppColors.border, width: selected ? 2.6 : 1.3),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                bar(palette.ink, 27, 4, 2),
                const Spacer(),
                Container(
                  height: 34,
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(7)),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Expanded(child: bar(palette.accent, double.infinity, 3, 2)),
                    const SizedBox(width: 4),
                    Align(
                        alignment: Alignment.topCenter,
                        child: Icon(Icons.location_on_rounded, size: 15, color: palette.highlight)),
                  ]),
                ),
                const Spacer(),
                bar(palette.accent, double.infinity, 11, 5),
              ]),
            ),
            const SizedBox(height: 6),
            Text(palette.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textDark)),
            Text(palette.tag,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: AppColors.textMuted)),
          ]),
        ),
      ),
    );
  }
}
