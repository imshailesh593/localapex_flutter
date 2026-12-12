import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

/// Shared pieces of the redesigned screens.
///
/// Motion only ever moves, scales or fades a layer that is already painted,
/// so it stays inside the 8 ms a 120 Hz screen allows per frame. All of it is
/// skipped when the phone is set to reduce motion.

bool reduceMotion(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// A short message at the bottom, in the same words as the button that caused it.
void showNote(BuildContext context, String message, {String? action, VoidCallback? onAction, bool error = false}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      duration: Duration(seconds: action == null ? 3 : 5),
      content: Row(children: [
        Icon(error ? Icons.error_outline_rounded : Icons.check_circle_rounded,
            size: 20, color: error ? AppColors.highlight : const Color(0xFF4ADE9C)),
        const SizedBox(width: 10),
        Expanded(child: Text(message)),
      ]),
      action: action == null ? null : SnackBarAction(label: action, onPressed: onAction ?? () {}),
    ));
}

String errorText(Object e) => e.toString().replaceAll('Exception: ', '');

/// Screen title in the display face.
class PageTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const PageTitle(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
          child: Semantics(
            header: true,
            label: text,
            excludeSemantics: true,
            child: Text(text.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.display(36)),
          ),
        ),
        if (trailing != null) trailing!,
      ]);
}

class SectionLabel extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionLabel(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 0, 2, 8),
        child: Row(children: [
          Expanded(
            child: Text(text,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
          ),
          if (trailing != null) trailing!,
        ]),
      );
}

/// Shrinks slightly under the finger, so every tap is felt before it answers.
class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final String? label;
  final double scale;
  const Pressable({super.key, required this.child, required this.onTap, this.label, this.scale = .975});

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  void _set(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final on = widget.onTap != null;
    return Semantics(
      button: true,
      enabled: on,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: on ? (_) => _set(true) : null,
        onTapUp: on ? (_) => _set(false) : null,
        onTapCancel: on ? () => _set(false) : null,
        child: AnimatedScale(
          scale: _down && !reduceMotion(context) ? widget.scale : 1,
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          child: widget.child,
        ),
      ),
    );
  }
}

/// White surface everything sits on.
class ApexCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color? color;
  const ApexCard({super.key, required this.child, this.padding = const EdgeInsets.all(15), this.onTap, this.color});

  @override
  Widget build(BuildContext context) {
    final card = DecoratedBox(
      decoration: BoxDecoration(
        color: color ?? AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color == null ? AppColors.border : Colors.transparent),
      ),
      child: Padding(padding: padding, child: child),
    );
    return onTap == null ? card : Pressable(onTap: onTap, child: card);
  }
}

enum ApexButtonKind { primary, quiet, ghost }

class ApexButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool loading;
  final ApexButtonKind kind;
  final IconData? icon;
  final bool expand;

  const ApexButton(this.label,
      {super.key, required this.onTap, this.loading = false, this.kind = ApexButtonKind.primary, this.icon, this.expand = false});

  @override
  Widget build(BuildContext context) {
    final on = onTap != null && !loading;
    final primary = kind == ApexButtonKind.primary;
    final fg = primary ? Colors.white : AppColors.accentDark;
    final body = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (loading)
          Padding(
            padding: const EdgeInsets.only(right: 9),
            child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2.2, color: fg)),
          )
        else if (icon != null)
          Padding(padding: const EdgeInsets.only(right: 7), child: Icon(icon, size: 18, color: fg)),
        Flexible(
          child: Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 14.5, height: 1.2, fontWeight: FontWeight.w700, color: fg)),
        ),
      ],
    );
    return Opacity(
      opacity: on || loading ? 1 : .45,
      child: Pressable(
        onTap: on ? onTap : null,
        scale: .97,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: EdgeInsets.symmetric(horizontal: kind == ApexButtonKind.ghost ? 8 : 16, vertical: 11),
          decoration: BoxDecoration(
            color: switch (kind) {
              ApexButtonKind.primary => AppColors.accent,
              ApexButtonKind.quiet => AppColors.accentWash,
              ApexButtonKind.ghost => Colors.transparent,
            },
            borderRadius: BorderRadius.circular(14),
          ),
          child: body,
        ),
      ),
    );
  }
}

/// "Up 2 this week". Green is always good news, whatever the theme.
class DeltaPill extends StatelessWidget {
  final int change;
  final String unit;
  final String same;
  const DeltaPill(this.change, {super.key, this.unit = 'this week', this.same = 'Same as last week'});

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = change > 0
        ? (AppColors.greenWash, AppColors.greenDark)
        : change < 0
            ? (AppColors.redWash, AppColors.red)
            : (AppColors.surfaceSunken, AppColors.textSub);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (change != 0)
          Icon(change > 0 ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded, size: 13, color: fg),
        if (change != 0) const SizedBox(width: 2),
        Text(change == 0 ? same : '${change > 0 ? 'up' : 'down'} ${change.abs()} $unit',
            style: TextStyle(fontSize: 12.5, height: 1.2, fontWeight: FontWeight.w700, color: fg)),
      ]),
    );
  }
}

/// Filter chips that slide sideways when they do not fit.
class ApexChips<T> extends StatelessWidget {
  final List<(T, String, int)> items;
  final T value;
  final ValueChanged<T> onChanged;
  const ApexChips({super.key, required this.items, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        child: Row(children: [
          for (final (id, label, count) in items)
            Padding(
              padding: const EdgeInsets.only(right: 7),
              child: Semantics(
                selected: id == value,
                child: Pressable(
                  onTap: () => onChanged(id),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                    decoration: BoxDecoration(
                      color: id == value ? AppColors.shell : AppColors.surface,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: id == value ? AppColors.shell : AppColors.border),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text(label,
                          style: TextStyle(
                              fontSize: 13.5,
                              height: 1.2,
                              fontWeight: FontWeight.w700,
                              color: id == value ? Colors.white : AppColors.textMid)),
                      if (count > 0) ...[const SizedBox(width: 6), CountBadge(count, quiet: id == value)],
                    ]),
                  ),
                ),
              ),
            ),
        ]),
      );
}

class CountBadge extends StatelessWidget {
  final int count;
  final bool quiet;
  const CountBadge(this.count, {super.key, this.quiet = false});

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minWidth: 17),
        height: 17,
        padding: const EdgeInsets.symmetric(horizontal: 5),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: quiet ? AppColors.highlight : AppColors.red, borderRadius: BorderRadius.circular(9)),
        child: Text(count > 99 ? '99+' : '$count',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 11, height: 1.1, fontWeight: FontWeight.w800, color: quiet ? AppColors.textDark : Colors.white)),
      );
}

/// Two or three choices with a white thumb that slides between them.
class ApexSegments extends StatelessWidget {
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  const ApexSegments({super.key, required this.labels, required this.index, required this.onChanged});

  @override
  Widget build(BuildContext context) => Container(
        height: 46,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(15)),
        child: Stack(children: [
          AnimatedAlign(
            duration: Duration(milliseconds: reduceMotion(context) ? 0 : 320),
            curve: Curves.easeOutBack,
            alignment: Alignment(labels.length == 1 ? 0 : index / (labels.length - 1) * 2 - 1, 0),
            child: FractionallySizedBox(
              widthFactor: 1 / labels.length,
              heightFactor: 1,
              child: DecoratedBox(
                  decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12))),
            ),
          ),
          Row(children: [
            for (var i = 0; i < labels.length; i++)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: i == index,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      if (i != index) HapticFeedback.selectionClick();
                      onChanged(i);
                    },
                    child: Center(
                      child: Text(labels[i],
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: i == index ? AppColors.textDark : AppColors.textMuted)),
                    ),
                  ),
                ),
              ),
          ]),
        ]),
      );
}

/// Fades and lifts its child in once, a little later for each [index].
class Rise extends StatefulWidget {
  final Widget child;
  final int index;
  const Rise({super.key, required this.child, this.index = 0});

  @override
  State<Rise> createState() => _RiseState();
}

class _RiseState extends State<Rise> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
      vsync: this, duration: Duration(milliseconds: 380 + 45 * math.min(widget.index, 7)));
  late final Animation<double> _a = CurvedAnimation(
      parent: _c,
      curve: Interval((45 * math.min(widget.index, 7)) / (380 + 45 * math.min(widget.index, 7)), 1,
          curve: Curves.easeOutCubic));
  late final Animation<Offset> _slide =
      Tween(begin: const Offset(0, .06), end: Offset.zero).animate(_a);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    reduceMotion(context) ? _c.value = 1 : _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FadeTransition(opacity: _a, child: SlideTransition(position: _slide, child: widget.child));
}

/// A number that counts up when it first appears, and between changes.
class CountUp extends StatelessWidget {
  final int value;
  final TextStyle style;
  const CountUp(this.value, {super.key, required this.style});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.toDouble()),
        duration: Duration(milliseconds: reduceMotion(context) ? 0 : 750),
        curve: Curves.easeOutCubic,
        builder: (_, v, __) => Text(grouped(v.round()), maxLines: 1, style: style, semanticsLabel: grouped(value)),
      );
}

/// 1234567 as 12,34,567, the way numbers are written in India.
String grouped(int n) {
  final s = n.abs().toString();
  if (s.length <= 3) return '${n < 0 ? '-' : ''}$s';
  final head = s.substring(0, s.length - 3).replaceAllMapped(RegExp(r'\B(?=(\d{2})+$)'), (_) => ',');
  return '${n < 0 ? '-' : ''}$head,${s.substring(s.length - 3)}';
}

/// Placeholder shown while the first load is on its way.
class LoadingBlock extends StatelessWidget {
  final double height;
  const LoadingBlock(this.height, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        height: height,
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(color: AppColors.surfaceSunken, borderRadius: BorderRadius.circular(20)),
      );
}

/// Says what is here, or would be, and the one thing to do about it.
class EmptyNote extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  final String? action;
  final VoidCallback? onAction;
  final bool good;
  const EmptyNote(
      {super.key, required this.icon, required this.title, required this.body, this.action, this.onAction, this.good = false});

  @override
  Widget build(BuildContext context) => ApexCard(
        padding: const EdgeInsets.fromLTRB(22, 28, 22, 24),
        child: Column(children: [
          CircleAvatar(
              radius: 29,
              backgroundColor: good ? AppColors.greenWash : AppColors.accentWash,
              child: Icon(icon, size: 28, color: good ? AppColors.greenDark : AppColors.accent)),
          const SizedBox(height: 14),
          Text(title,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.textDark)),
          const SizedBox(height: 6),
          Text(body,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.5, height: 1.45, fontWeight: FontWeight.w500, color: AppColors.textMuted)),
          if (action != null) ...[const SizedBox(height: 18), ApexButton(action!, onTap: onAction)],
        ]),
      );
}

/// A bottom sheet with the shared shape, handle and keyboard padding.
Future<T?> showApexSheet<T>(BuildContext context, {required String title, String? subtitle, required WidgetBuilder builder}) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Semantics(header: true, child: Text(title.toUpperCase(), style: AppText.display(28))),
              if (subtitle != null)
                Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: Text(subtitle,
                      style: TextStyle(fontSize: 14, height: 1.4, fontWeight: FontWeight.w500, color: AppColors.textMuted)),
                ),
              const SizedBox(height: 16),
              builder(context),
            ]),
          ),
        ),
      ),
    );

/// The shared look of a text field on the new screens.
InputDecoration fieldStyle(String hint, {String? label}) {
  OutlineInputBorder border(Color c) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: c, width: 1.5));
  return InputDecoration(
    hintText: hint,
    labelText: label,
    hintStyle: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.textHint),
    counterText: '',
    filled: true,
    fillColor: AppColors.surfaceSunken,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    enabledBorder: border(Colors.transparent),
    focusedBorder: border(AppColors.accent),
    border: border(Colors.transparent),
  );
}

/// Back button and nothing else: the page's own title does the naming.
class ApexBar extends StatelessWidget implements PreferredSizeWidget {
  const ApexBar({super.key});

  @override
  Size get preferredSize => const Size.fromHeight(50);

  @override
  Widget build(BuildContext context) => AppBar(
        toolbarHeight: 50,
        backgroundColor: AppColors.base,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        foregroundColor: AppColors.accentDark,
      );
}

/// A row of colours to pick one from.
class ColourDots extends StatelessWidget {
  final List<String> colours;
  final String value;
  final ValueChanged<String> onChanged;
  const ColourDots({super.key, required this.colours, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) => Wrap(spacing: 3, runSpacing: 3, children: [
        for (final c in colours)
          Semantics(
            button: true,
            selected: c == value,
            label: 'Colour $c',
            child: Pressable(
              onTap: () => onChanged(c),
              scale: .9,
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 37,
                  height: 37,
                  decoration: BoxDecoration(
                    color: AppPalette.parseHex(c),
                    shape: BoxShape.circle,
                    border: Border.all(color: c == value ? AppColors.textDark : AppColors.surface, width: 3),
                    boxShadow: [BoxShadow(color: AppColors.border, spreadRadius: 1.2)],
                  ),
                  child: c == value ? const Icon(Icons.check_rounded, size: 19, color: Colors.white) : null,
                ),
              ),
            ),
          ),
      ]);
}
