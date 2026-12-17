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
/// Managed businesses come first and can be switched to straight away. The
/// rest of the connected Google account's businesses follow, marked as not
/// managed yet: right after connecting, none are managed, and a sheet with
/// only "Manage businesses" in it hid the very list the owner came to pick
/// from. Tapping one of those opens Manage businesses with it ticked, so the
/// plan limit and the one-way choice are still handled in one place.
void showBusinessSwitcher(BuildContext context, AppProvider app) {
  final managed = app.managedLocations;
  final others = app.lockedLocations;

  void manage(BuildContext sheetContext, String? id) {
    Navigator.pop(sheetContext);
    Navigator.push(context, MaterialPageRoute(builder: (_) => ManageBusinessesScreen(preselect: id)));
  }

  Widget heading(String text, {String? hint}) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(text, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.textDark)),
            if (hint != null) ...[
              const SizedBox(height: 3),
              Text(hint, style: TextStyle(fontSize: 11.5, color: AppColors.textFaint, fontWeight: FontWeight.w500)),
            ],
          ]),
        ),
      );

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
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                if (managed.isNotEmpty) heading('Show data for'),
                for (final loc in managed)
                  _row(
                    loc,
                    active: loc['id'] == app.selectedLocation?['id'],
                    onTap: () {
                      app.selectLocation(loc['id'] as String);
                      Navigator.pop(sheetContext);
                    },
                  ),
                if (others.isNotEmpty)
                  heading(
                    managed.isEmpty ? 'Choose a business' : 'Your other businesses',
                    hint: managed.isEmpty
                        ? 'Pick the one LocalApex should look after.'
                        : 'Not managed yet. Tap one to add it.',
                  ),
                for (final loc in others)
                  _row(loc, managed: false, onTap: () => manage(sheetContext, loc['id'] as String?)),
              ],
            ),
          ),
          const Divider(height: 20),
          ListTile(
            dense: true,
            leading: Icon(Icons.tune_rounded, size: 19, color: AppColors.textMuted),
            title: Text('Manage businesses',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
            onTap: () => manage(sheetContext, null),
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}

Widget _row(dynamic loc, {bool active = false, bool managed = true, required VoidCallback onTap}) {
  final city = loc['city'];
  return ListTile(
    dense: true,
    leading: Icon(
      managed
          ? (active ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded)
          : Icons.add_circle_outline_rounded,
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
        color: managed ? AppColors.textMid : AppColors.textMuted,
      ),
    ),
    subtitle: city != null || !managed
        ? Text(
            [if (city != null) '$city', if (!managed) 'Not managed yet'].join(' · '),
            style: TextStyle(fontSize: 11, color: AppColors.textFaint, fontWeight: FontWeight.w500))
        : null,
    onTap: onTap,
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
            Icon(Icons.storefront_rounded, size: 16, color: AppColors.textFaint),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                selected != null ? '${selected['store_name'] ?? 'Business'}' : 'Choose a business',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: AppColors.textDark),
              ),
            ),
            Icon(Icons.expand_more_rounded, size: 18, color: AppColors.textFaint),
          ]),
        ),
      ),
    );
  }
}
