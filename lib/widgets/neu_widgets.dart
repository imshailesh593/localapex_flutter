import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// The app icon itself - the same 1024x1024 artwork shipped as the real
/// launcher icon (ios/Runner/Assets.xcassets/AppIcon.appiconset), rounded to
/// match the rest of the app's tiles rather than left hard-cornered the way
/// an OS launcher grid would mask it. Distinct from AppLogoMark: that one is
/// the bare pin for contexts with their own background; this is the
/// self-contained square tile version for the onboarding walkthrough.
class AppIconTile extends StatelessWidget {
  final double size;
  final double borderRadiusFactor;
  const AppIconTile({super.key, this.size = 44, this.borderRadiusFactor = 0.28});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * borderRadiusFactor),
      child: Image.asset(
        'assets/images/app_icon.png',
        width: size,
        height: size,
        fit: BoxFit.cover,
      ),
    );
  }
}

/// The real LocalApex mark: a location pin with an upward chevron ("apex")
/// traced inside it, gradient-filled. This is the same artwork as the web
/// app's AnimatedLogo (frontend/src/components/brand/AnimatedLogo.tsx) - a
/// pin body drawn from SVG path `M20 48 L13.5 30.4 A14 14 0 1 1 26.5 30.4 Z`
/// on a 40x50 viewBox, hand-ported here since this app has no SVG renderer.
/// Kept as one shared widget so Splash/Login/Onboarding never drift into
/// three different approximations of the same brand mark.
class AppLogoMark extends StatelessWidget {
  final double size;
  const AppLogoMark({super.key, this.size = 96});

  @override
  Widget build(BuildContext context) {
    // The pin's viewBox is 40x50 - 4:5 - so height follows from width.
    return SizedBox(
      width: size,
      height: size * 1.25,
      child: CustomPaint(painter: _PinPainter()),
    );
  }
}

class _PinPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 40;
    final sy = size.height / 50;
    Offset p(double x, double y) => Offset(x * sx, y * sy);

    final pin = Path()
      ..moveTo(p(20, 48).dx, p(20, 48).dy)
      ..lineTo(p(13.5, 30.4).dx, p(13.5, 30.4).dy)
      ..arcToPoint(p(26.5, 30.4), radius: Radius.elliptical(14 * sx, 14 * sy), largeArc: true)
      ..close();

    // A soft shadow of the pin's own silhouette, not a generic box shadow -
    // matches how every raised surface elsewhere in the app gets its depth.
    canvas.drawPath(
      pin.shift(Offset(0, size.height * 0.035)),
      Paint()
        ..color = AppColors.accent.withValues(alpha: 0.28)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, size.width * 0.14),
    );

    final gradient = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF9098EA), Color(0xFF4E57BB)],
    );
    canvas.drawPath(
      pin,
      Paint()..shader = gradient.createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );

    final chevron = Path()
      ..moveTo(p(12, 23).dx, p(12, 23).dy)
      ..lineTo(p(20, 12).dx, p(20, 12).dy)
      ..lineTo(p(28, 23).dx, p(28, 23).dy);
    canvas.drawPath(
      chevron,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8 * sx
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _PinPainter oldDelegate) => false;
}

/// A gentle fade-and-rise entrance, so a first-run screen doesn't just
/// appear inert. Restarts automatically whenever the widget under it is
/// rebuilt fresh - the useful case being PageView discarding and recreating
/// off-screen pages, which makes each onboarding slide animate in again on
/// every visit rather than only the first.
class EntranceFade extends StatelessWidget {
  final Widget child;
  final Duration duration;

  const EntranceFade({super.key, required this.child, this.duration = const Duration(milliseconds: 480)});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, (1 - v) * 16), child: child),
      ),
      child: child,
    );
  }
}

/// A raised surface: white, hairline bordered, softly shadowed.
///
/// Was a neumorphic extrusion in the page colour. Cards now differ from the
/// background in lightness, so a group of them reads as a list of distinct
/// things rather than as texture.
class NeuCard extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final EdgeInsets padding;
  final double blurRadius;
  final double offset;

  const NeuCard({
    super.key,
    required this.child,
    this.borderRadius = 16,
    this.padding = const EdgeInsets.all(16),
    this.blurRadius = 6,
    this.offset = 2,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }
}

/// A recessed surface: inputs and quiet information panels.
class NeuInset extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final EdgeInsets padding;

  const NeuInset({
    super.key,
    required this.child,
    this.borderRadius = 12,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.surfaceSunken,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }
}

/// The primary action: gradient fill with a coloured glow beneath it.
class NeuButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool loading;
  final double borderRadius;

  const NeuButton({
    super.key,
    required this.label,
    this.onTap,
    this.loading = false,
    this.borderRadius = 15,
  });

  @override
  Widget build(BuildContext context) {
    // A disabled button that looks identical to an enabled one was the worst of
    // the neumorphic failures, so disabled drops both gradient and glow.
    final enabled = onTap != null && !loading;

    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 17),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(borderRadius),
          // Working keeps its colour: grey with a pale spinner read as dead.
          color: enabled || loading ? AppColors.accent : AppColors.textHint,
        ),
        child: Center(
          child: loading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                )
              : Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    letterSpacing: 0.1,
                  ),
                ),
        ),
      ),
    );
  }
}

/// The secondary action: bordered, never competing with the primary one.
class NeuButtonSecondary extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;

  const NeuButtonSecondary({super.key, required this.label, this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 15),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: AppColors.textSub,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
        ),
      ),
    );
  }
}

/// Stat chip for small metric boxes
class NeuStatChip extends StatelessWidget {
  final String label;
  final String value;
  final String? change;
  final bool up;

  const NeuStatChip({
    super.key,
    required this.label,
    required this.value,
    this.change,
    this.up = true,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: NeuCard(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 13),
        borderRadius: 20,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.textFaint, letterSpacing: 0.04)),
            const SizedBox(height: 4),
            Text(value, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: AppColors.textDark)),
            if (change != null) ...[
              const SizedBox(height: 2),
              Text(
                change!,
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: up ? AppColors.green : AppColors.red),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Neumorphic label above input
class FieldLabel extends StatelessWidget {
  final String text;
  const FieldLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 7),
      child: Text(
        text,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textMuted, letterSpacing: 0.04),
      ),
    );
  }
}

/// Neumorphic text input
class NeuTextField extends StatelessWidget {
  final String hint;
  final bool obscure;
  final TextEditingController? controller;
  final TextInputType? keyboardType;
  final Widget? suffix;
  final int maxLines;
  /// For inputs that filter a list as you type, where waiting for a submit
  /// would make the field feel broken.
  final ValueChanged<String>? onChanged;

  const NeuTextField({
    super.key,
    required this.hint,
    this.obscure = false,
    this.controller,
    this.keyboardType,
    this.suffix,
    this.maxLines = 1,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return NeuInset(
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              obscureText: obscure,
              keyboardType: maxLines > 1 ? TextInputType.multiline : keyboardType,
              maxLines: obscure ? 1 : maxLines,
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppColors.textMid),
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: hint,
                hintStyle: TextStyle(color: AppColors.textHint, fontWeight: FontWeight.w600),
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          if (suffix != null) suffix!,
        ],
      ),
    );
  }
}

/// The four things an owner does every day. Everything else is a tool on
/// Today, or behind the initials in its corner.
class NeuBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  /// Shows Plans in place of Ranking for an account without one. Ranking
  /// needs a plan, so that tab would only ever lead to the same offer.
  final bool needsPlan;

  /// Reviews waiting for a reply.
  final int waiting;

  const NeuBottomNav(
      {super.key, required this.currentIndex, required this.onTap, this.needsPlan = false, this.waiting = 0});

  @override
  Widget build(BuildContext context) {
    final items = [
      ('Today', Icons.home_outlined, Icons.home_rounded),
      ('Reviews', Icons.star_outline_rounded, Icons.star_rounded),
      needsPlan
          ? ('Plans', Icons.workspace_premium_outlined, Icons.workspace_premium_rounded)
          : ('Ranking', Icons.location_on_outlined, Icons.location_on_rounded),
      ('Create', Icons.auto_awesome_outlined, Icons.auto_awesome_rounded),
    ];
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 7, 8, 6),
        child: Stack(children: [
          // One pill that slides to the tab, rather than four that blink.
          Positioned.fill(
            child: AnimatedAlign(
              duration: Duration(milliseconds: still ? 0 : 340),
              curve: Curves.easeOutBack,
              alignment: Alignment(currentIndex / 3 * 2 - 1, -1),
              child: FractionallySizedBox(
                widthFactor: .25,
                child: Center(
                  heightFactor: 1,
                  child: Container(
                      width: 58,
                      height: 31,
                      decoration: BoxDecoration(color: AppColors.accentWash, borderRadius: BorderRadius.circular(16))),
                ),
              ),
            ),
          ),
          Row(children: [
            for (final (i, (label, icon, filled)) in items.indexed)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: i == currentIndex,
                  label: i == 1 && waiting > 0 ? '$label, $waiting waiting' : label,
                  excludeSemantics: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onTap(i),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      SizedBox(
                        height: 31,
                        child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
                          Icon(i == currentIndex ? filled : icon,
                              size: 23, color: i == currentIndex ? AppColors.accentDark : AppColors.textMuted),
                          if (i == 1 && waiting > 0)
                            Positioned(
                              top: -1,
                              left: 14,
                              child: Container(
                                constraints: const BoxConstraints(minWidth: 17),
                                height: 17,
                                padding: const EdgeInsets.symmetric(horizontal: 4),
                                alignment: Alignment.center,
                                decoration:
                                    BoxDecoration(color: AppColors.red, borderRadius: BorderRadius.circular(9)),
                                child: Text(waiting > 99 ? '99+' : '$waiting',
                                    style: const TextStyle(
                                        fontSize: 10.5, height: 1.1, fontWeight: FontWeight.w800, color: Colors.white)),
                              ),
                            ),
                        ]),
                      ),
                      const SizedBox(height: 3),
                      Text(label,
                          maxLines: 1,
                          textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
                          style: TextStyle(
                              fontSize: 12,
                              height: 1.35,
                              fontWeight: i == currentIndex ? FontWeight.w700 : FontWeight.w600,
                              color: i == currentIndex ? AppColors.accentDark : AppColors.textMuted)),
                    ]),
                  ),
                ),
              ),
          ]),
        ]),
      ),
    );
  }
}

/// A metric on a saturated gradient, white numerals on colour.
///
/// Grey-on-white stat boxes are where the previous pass looked most like an
/// admin panel. Each metric owns a gradient, so a tile is recognisable by
/// colour before its label is read.
class GradientStat extends StatelessWidget {
  final String label;
  final String value;
  final Gradient gradient;
  final Color glow;

  const GradientStat({
    super.key,
    required this.label,
    required this.value,
    required this.gradient,
    required this.glow,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.fromLTRB(15, 17, 15, 17),
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: BorderRadius.circular(22),
          boxShadow: AppShadows.glow(glow, blur: 16, offset: 7),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value,
                style: const TextStyle(
                    fontSize: 29,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    height: 1.05,
                    letterSpacing: -0.8)),
            const SizedBox(height: 3),
            Text(label,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.white.withValues(alpha: 0.88),
                  letterSpacing: 0.04,
                )),
          ],
        ),
      ),
    );
  }
}

/// Neumorphic screen scaffold with gradient background
class NeuScaffold extends StatelessWidget {
  final Widget body;
  final Widget? bottomNav;

  /// Whether to wrap [body] in a scroll view.
  ///
  /// Leave this false when [body] contains a flex child (Expanded, Flexible or
  /// Spacer). A scroll view gives its child unbounded height, a flex child
  /// cannot resolve against that, and the screen then renders completely blank
  /// with only a layout assertion in the log. This has caught us out three
  /// times: on the login screen, the autopilot stats row, and the GBP connect
  /// screen's Spacer.
  final bool scrollable;

  const NeuScaffold({super.key, required this.body, this.bottomNav, this.scrollable = true});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.bgGradientTop, AppColors.bgGradientBottom],
          ),
        ),
        // bottom: true (not false) - this is the one place that protects the
        // trailing edge of EVERY screen from a device's persistent 3-button
        // nav bar, whether that's NeuBottomNav, a screen's own bottomNav
        // widget (e.g. payment_screen.dart's checkout button), or a screen
        // with no bottomNav at all whose body ends in its own button
        // (signup_screen.dart, invoice_detail_screen.dart). NeuBottomNav
        // explicitly turns off its own bottom SafeArea so this is the only
        // place consuming the inset - two nested SafeAreas both claiming it
        // previously pushed the nav bar up with an empty gap beneath it.
        child: SafeArea(
          bottom: true,
          child: Column(
            children: [
              Expanded(
                child: scrollable
                    ? SingleChildScrollView(physics: const BouncingScrollPhysics(), child: body)
                    : body,
              ),
              if (bottomNav != null) bottomNav!,
            ],
          ),
        ),
      ),
    );
  }
}

/// GBP-pending banner — shown on features awaiting Google API approval
class GbpPendingBanner extends StatelessWidget {
  final String feature;
  const GbpPendingBanner({super.key, required this.feature});

  @override
  Widget build(BuildContext context) {
    return NeuCard(
      padding: const EdgeInsets.all(20),
      borderRadius: 20,
      child: Column(children: [
        Icon(Icons.link_rounded, size: 41, color: AppColors.accent),
        const SizedBox(height: 12),
        Text('$feature requires Google Business Profile', textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.textDark)),
        const SizedBox(height: 8),
        Text('Google API access has been requested and is pending approval (3-5 business days). Once approved, real data will appear here automatically.',
            textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: AppColors.textMuted, fontWeight: FontWeight.w500, height: 1.5)),
        const SizedBox(height: 16),
        NeuInset(
          borderRadius: 12,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.schedule_rounded, size: 14, color: AppColors.accent),
            SizedBox(width: 8),
            Text('Approval pending', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.accent)),
          ]),
        ),
      ]),
    );
  }
}
