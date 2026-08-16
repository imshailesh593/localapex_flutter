import 'package:flutter/material.dart';

import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../screens/manage_businesses_screen.dart';
import 'neu_widgets.dart';

/// The "Show data for" business picker.
///
/// Was private to the dashboard's hero band. Visibility needed the same
/// picker - competitors and rank are per business, and it was silently
/// reading whichever business happened to be first - so this is the one
/// place that owns it rather than a second copy drifting from the first.
///
/// Only managed businesses appear: an owner cannot focus a location their
/// plan does not cover, and offering it then refusing would be worse than not
/// offering it. The way to change that set is "Manage businesses" below.
void showBusinessSwitcher(BuildContext context, AppProvider app) {
  final managed = app.managedLocations;

  showModalBottomSheet(
    context: context,
    backgroundColor: AppColors.base,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 14),
          Container(
            width: 38, height: 4,
            decoration: BoxDecoration(
              color: AppColors.shadowDark,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 10),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('Show data for',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.textDark)),
            ),
          ),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: managed.length,
              itemBuilder: (_, i) {
                final loc = managed[i];
                final active = loc['id'] == app.selectedLocation?['id'];
                return ListTile(
                  dense: true,
                  leading: Icon(
                    active ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                    size: 19,
                    color: active ? AppColors.accent : AppColors.textHint,
                  ),
                  title: Text(
                    '${loc['store_name'] ?? 'Business'}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                      color: AppColors.textMid,
                    ),
                  ),
                  subtitle: loc['city'] != null
                      ? Text('${loc['city']}',
                          style: const TextStyle(
                              fontSize: 11, color: AppColors.textFaint, fontWeight: FontWeight.w500))
                      : null,
                  onTap: () {
                    app.selectLocation(loc['id'] as String);
                    Navigator.pop(sheetContext);
                  },
                );
              },
            ),
          ),
          const Divider(height: 20),
          ListTile(
            dense: true,
            leading: const Icon(Icons.tune_rounded, size: 19, color: AppColors.textMuted),
            title: const Text('Manage businesses',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
            onTap: () {
              Navigator.pop(sheetContext);
              Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const ManageBusinessesScreen()));
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}

/// The trigger chip for light-card screens.
///
/// The hero band's own chip is white-on-violet, built for the dark gradient
/// at the top of the dashboard; every other screen is light cards on a plain
/// background, so this is styled to match those instead of importing chrome
/// that would only look right in one place.
class BusinessSwitcherChip extends StatelessWidget {
  final AppProvider app;

  const BusinessSwitcherChip({super.key, required this.app});

  @override
  Widget build(BuildContext context) {
    final managed = app.managedLocations;
    if (managed.length <= 1) return const SizedBox.shrink();

    final selected = app.selectedLocation;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: GestureDetector(
        onTap: () => showBusinessSwitcher(context, app),
        child: NeuInset(
          borderRadius: 14,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(children: [
            const Icon(Icons.storefront_rounded, size: 16, color: AppColors.textFaint),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                selected != null ? '${selected['store_name'] ?? 'Business'}' : 'Choose a business',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: AppColors.textDark),
              ),
            ),
            const Icon(Icons.expand_more_rounded, size: 18, color: AppColors.textFaint),
          ]),
        ),
      ),
    );
  }
}
