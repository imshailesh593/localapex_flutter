import 'package:flutter/material.dart';

import '../screens/plan_screen.dart';
import '../services/subscription_service.dart';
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

  /// The smallest plan that includes it: starter, growth or pro.
  final String tier;

  const UpgradePrompt({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    required this.tier,
  });

  static const _names = {'starter': 'Basic', 'growth': 'Growth', 'pro': 'Pro'};
  String get _plan => _names[tier] ?? 'a bigger plan';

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
            style: TextStyle(
                fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.textDark),
          ),
          const SizedBox(height: 7),
          Text(
            body,
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 13,
                color: AppColors.textMuted,
                fontWeight: FontWeight.w500,
                height: 1.5),
          ),
          const SizedBox(height: 18),
          // The store's price, or none: the website's could differ from what
          // Apple or Google would charge.
          FutureBuilder<StoreCatalog>(
            future: SubscriptionService.catalog(),
            initialData: SubscriptionService.known,
            builder: (_, snap) {
              final price = snap.data?.plans[tier]?.monthly?.price;
              if (price == null) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Text('$price a month',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.textDark)),
              );
            },
          ),
          NeuButton(
            label: 'See the $_plan plan',
            onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => PlanScreen(tier: tier))),
          ),
        ],
      ),
    );
  }
}
