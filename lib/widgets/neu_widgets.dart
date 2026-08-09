import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Raised neumorphic container
class NeuCard extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final EdgeInsets padding;
  final double blurRadius;
  final double offset;

  const NeuCard({
    super.key,
    required this.child,
    this.borderRadius = 20,
    this.padding = const EdgeInsets.all(16),
    this.blurRadius = 14,
    this.offset = 7,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.base,
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadowDark,
            blurRadius: blurRadius,
            offset: Offset(offset, offset),
          ),
          BoxShadow(
            color: AppColors.shadowLight,
            blurRadius: blurRadius,
            offset: Offset(-offset, -offset),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Inset (pressed) neumorphic container — for text fields, toggles
class NeuInset extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final EdgeInsets padding;

  const NeuInset({
    super.key,
    required this.child,
    this.borderRadius = 14,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.base,
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadowDark,
            blurRadius: 8,
            offset: const Offset(4, 4),
            spreadRadius: -1,
          ),
          BoxShadow(
            color: AppColors.shadowLight,
            blurRadius: 8,
            offset: const Offset(-4, -4),
            spreadRadius: -1,
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Gradient accent button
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
    this.borderRadius = 18,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(borderRadius),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF7D84E0), Color(0xFF6A72D8)],
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.shadowDark,
              blurRadius: 15,
              offset: const Offset(6, 6),
            ),
            BoxShadow(
              color: AppColors.shadowLight,
              blurRadius: 15,
              offset: const Offset(-6, -6),
            ),
          ],
        ),
        child: Center(
          child: loading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                )
              : Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 14.5,
                  ),
                ),
        ),
      ),
    );
  }
}

/// Secondary (outline) neumorphic button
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
          color: AppColors.base,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(color: AppColors.shadowDark, blurRadius: 12, offset: const Offset(5, 5)),
            BoxShadow(color: AppColors.shadowLight, blurRadius: 12, offset: const Offset(-5, -5)),
          ],
        ),
        child: Center(
          child: Text(
            label,
            style: const TextStyle(
              color: AppColors.textSub,
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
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
            Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.textFaint, letterSpacing: 0.04)),
            const SizedBox(height: 4),
            Text(value, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: AppColors.textDark)),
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
        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textMuted, letterSpacing: 0.04),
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

  const NeuTextField({
    super.key,
    required this.hint,
    this.obscure = false,
    this.controller,
    this.keyboardType,
    this.suffix,
    this.maxLines = 1,
  });

  @override
  Widget build(BuildContext context) {
    return NeuInset(
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              obscureText: obscure,
              keyboardType: maxLines > 1 ? TextInputType.multiline : keyboardType,
              maxLines: obscure ? 1 : maxLines,
              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppColors.textMid),
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: hint,
                hintStyle: const TextStyle(color: AppColors.textHint, fontWeight: FontWeight.w600),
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

/// Bottom nav bar
class NeuBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  static const _labels = ['Home', 'Reviews', 'Rank', 'Profile'];
  static const _icons = [Icons.home_rounded, Icons.star_rounded, Icons.bar_chart_rounded, Icons.store_rounded];

  const NeuBottomNav({super.key, required this.currentIndex, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
      child: NeuCard(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        borderRadius: 22,
        blurRadius: 12,
        offset: 5,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(4, (i) {
            final active = i == currentIndex;
            return GestureDetector(
              onTap: () => onTap(i),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _icons[i],
                    size: 20,
                    color: active ? AppColors.accent : AppColors.textHint,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _labels[i],
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: active ? FontWeight.w800 : FontWeight.w700,
                      color: active ? AppColors.accent : AppColors.textHint,
                    ),
                  ),
                ],
              ),
            );
          }),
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
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.bgGradientTop, AppColors.bgGradientBottom],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Expanded(
                child: scrollable
                    ? SingleChildScrollView(physics: const BouncingScrollPhysics(), child: body)
                    : body,
              ),
              if (bottomNav != null) SafeArea(top: false, child: bottomNav!),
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
        const Text('🔗', style: TextStyle(fontSize: 36)),
        const SizedBox(height: 12),
        Text('$feature requires Google Business Profile', textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.textDark)),
        const SizedBox(height: 8),
        const Text('Google API access has been requested and is pending approval (3-5 business days). Once approved, real data will appear here automatically.',
            textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: AppColors.textMuted, fontWeight: FontWeight.w500, height: 1.5)),
        const SizedBox(height: 16),
        NeuInset(
          borderRadius: 12,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: const Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.schedule_rounded, size: 14, color: AppColors.accent),
            SizedBox(width: 8),
            Text('Approval pending', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.accent)),
          ]),
        ),
      ]),
    );
  }
}
