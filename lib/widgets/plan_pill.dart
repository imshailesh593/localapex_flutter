import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'neu_widgets.dart';

/// The plan tier, and how many days are left on it - the same red/amber/muted
/// thresholds the admin tenant list uses server-side, so a customer sees the
/// same urgency an admin would about their own renewal.
class PlanPill extends StatelessWidget {
  final String planType;

  /// Null means no fixed term (Enterprise is quote-only, a comped or trial
  /// account may carry no end date) - shown as just the plan name, since a
  /// missing date is not the same thing as an imminent expiry.
  final int? daysRemaining;

  const PlanPill({super.key, required this.planType, this.daysRemaining});

  @override
  Widget build(BuildContext context) {
    var color = AppColors.accent;
    String? suffix;
    final days = daysRemaining;

    if (days != null) {
      if (days < 0) {
        color = AppColors.red;
        suffix = 'EXPIRED';
      } else if (days == 0) {
        color = AppColors.amber;
        suffix = 'EXPIRES TODAY';
      } else {
        if (days <= 7) color = AppColors.amber;
        suffix = '$days DAY${days == 1 ? '' : 'S'} LEFT';
      }
    }

    return NeuCard(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      borderRadius: 10, blurRadius: 6, offset: 3,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Text(planType.toUpperCase(),
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: color, letterSpacing: 0.04)),
        if (suffix != null) ...[
          const SizedBox(width: 6),
          Container(width: 3, height: 3,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.5), shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text(suffix,
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: color, letterSpacing: 0.04)),
        ],
      ]),
    );
  }
}
