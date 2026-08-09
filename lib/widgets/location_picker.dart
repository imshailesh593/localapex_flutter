import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'neu_widgets.dart';

/// Chooses which location a screen is showing.
///
/// Several screens used to pick the first location silently, which is wrong the
/// moment a business has two: the owner sees one shop's data with nothing
/// indicating which, and no way to switch. Shown whenever there is a choice to
/// make, and reduced to a plain label when there is only one, so a
/// single-location owner is not asked to pick from a list of one.
class LocationPicker extends StatelessWidget {
  final List<dynamic> locations;
  final String? selectedId;
  final ValueChanged<String?> onChanged;

  /// Adds an "All locations" entry, for screens that can aggregate.
  final bool allowAll;

  const LocationPicker({
    super.key,
    required this.locations,
    required this.selectedId,
    required this.onChanged,
    this.allowAll = false,
  });

  @override
  Widget build(BuildContext context) {
    if (locations.isEmpty) return const SizedBox.shrink();

    if (locations.length == 1 && !allowAll) {
      final name = '${locations.first['store_name'] ?? 'Your location'}';
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(
          children: [
            const Icon(Icons.storefront_rounded, size: 15, color: AppColors.textFaint),
            const SizedBox(width: 7),
            Expanded(
              child: Text(name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: NeuInset(
        borderRadius: 14,
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String?>(
            value: selectedId,
            isExpanded: true,
            hint: const Text('Choose a location',
                style: TextStyle(
                    fontSize: 14, color: AppColors.textHint, fontWeight: FontWeight.w600)),
            style: const TextStyle(
                fontSize: 14, color: AppColors.textDark, fontWeight: FontWeight.w600),
            items: [
              if (allowAll)
                const DropdownMenuItem<String?>(value: null, child: Text('All locations')),
              ...locations.map((l) => DropdownMenuItem<String?>(
                    value: l['id'] as String,
                    child: Text(
                      '${l['store_name'] ?? 'Location'}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  )),
            ],
            onChanged: onChanged,
          ),
        ),
      ),
    );
  }
}
