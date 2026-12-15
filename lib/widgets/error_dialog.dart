import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../services/api_service.dart';
import '../screens/plan_screen.dart';

/// The one shared way to surface an error to the owner - a popup that has
/// to be dismissed, not a snackbar that can slide by unread while scrolling.
///
/// When [error] is an ApiException the backend marked as upgrade-worthy
/// (402 - the same signal RequiresPlanFeature and the location-limit check
/// both use), a second button opens the Plan screen directly, since the fix
/// for that class of error is a purchase, not a retry.
Future<void> showErrorDialog(BuildContext context, Object error, {String title = 'Something went wrong'}) {
  final needsUpgrade = error is ApiException && error.needsUpgrade;
  final message = error is ApiException
      ? error.message
      : error.toString().replaceAll('Exception: ', '');

  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: AppColors.base,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        needsUpgrade ? 'Upgrade needed' : title,
        style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.textDark),
      ),
      content: Text(
        message,
        style: TextStyle(color: AppColors.textMuted, fontSize: 13.5, height: 1.4),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text(needsUpgrade ? 'Not now' : 'OK',
              style: TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.w700)),
        ),
        if (needsUpgrade)
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              Navigator.push(context, MaterialPageRoute(builder: (_) => const PlanScreen()));
            },
            child: Text('Upgrade', style: TextStyle(color: AppColors.accent, fontWeight: FontWeight.w800)),
          ),
      ],
    ),
  );
}
