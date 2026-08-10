import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'neu_widgets.dart';

/// Shown where a feature the plan does not include would have been.
///
/// The server answers 402 for these, and rendering that as an error message
/// wastes the one moment the owner is actually interested in the feature: they
/// went looking for it. This says what it does and what it costs instead.
class UpgradePrompt extends StatelessWidget {
  final IconData icon;

  /// What they were trying to reach, in their words rather than a feature key.
  final String title;

  /// Why it is worth having. One sentence, concrete.
  final String body;

  /// The plan that unlocks it, e.g. "Growth".
  final String plan;
  final String price;
  final VoidCallback? onUpgrade;

  const UpgradePrompt({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    required this.plan,
    required this.price,
    this.onUpgrade,
  });

  @override
  Widget build(BuildContext context) {
    return NeuCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              gradient: AppGradients.violet,
              borderRadius: BorderRadius.circular(19),
              boxShadow: AppShadows.glow(AppColors.accentLight, blur: 16, offset: 6),
            ),
            child: Icon(icon, size: 27, color: Colors.white),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
                fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.textDark),
          ),
          const SizedBox(height: 7),
          Text(
            body,
            textAlign: TextAlign.center,
            style: const TextStyle(
                fontSize: 13,
                color: AppColors.textMuted,
                fontWeight: FontWeight.w500,
                height: 1.5),
          ),
          const SizedBox(height: 18),
          NeuInset(
            borderRadius: 13,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('$plan · ',
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.textDark)),
                Text(price,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.accent)),
                const Text(' /month',
                    style: TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textMuted)),
              ],
            ),
          ),
          const SizedBox(height: 14),
          NeuButton(label: 'Upgrade to $plan', onTap: onUpgrade),
        ],
      ),
    );
  }
}
