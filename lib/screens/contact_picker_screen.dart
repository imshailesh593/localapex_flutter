import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/neu_widgets.dart';

/// One phone number from the address book. A contact with a mobile and a
/// landline is two entries: two choices for the owner, not a guess at which
/// one has WhatsApp.
class PhoneEntry {
  final String name;
  final String phone;
  const PhoneEntry(this.name, this.phone);

  Map<String, String> toJson() => {'name': name, 'phone': phone};
}

/// Lets the owner tick which phone contacts to import.
///
/// The address book is read on the phone and shown here; nothing leaves the
/// device until the owner taps Import, and then only the ticked entries are
/// sent. Nothing starts ticked. Apple's guideline 5.1.2 and our privacy policy
/// both depend on that: uploading the whole address book is not allowed.
///
/// Pops with the chosen entries, or null if the owner backs out.
class ContactPickerScreen extends StatefulWidget {
  final List<PhoneEntry> entries;
  const ContactPickerScreen({super.key, required this.entries});

  @override
  State<ContactPickerScreen> createState() => _ContactPickerScreenState();
}

class _ContactPickerScreenState extends State<ContactPickerScreen> {
  final _searchCtrl = TextEditingController();
  final _chosen = <int>{};
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  /// Indexes into widget.entries that match the search, by name or digits.
  List<int> get _visible {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return List.generate(widget.entries.length, (i) => i);
    final digits = q.replaceAll(RegExp(r'\D'), '');
    return [
      for (var i = 0; i < widget.entries.length; i++)
        if (widget.entries[i].name.toLowerCase().contains(q) ||
            (digits.isNotEmpty &&
                widget.entries[i].phone.replaceAll(RegExp(r'\D'), '').contains(digits)))
          i,
    ];
  }

  void _toggle(int i) => setState(() => _chosen.contains(i) ? _chosen.remove(i) : _chosen.add(i));

  @override
  Widget build(BuildContext context) {
    final visible = _visible;
    final allVisibleChosen = visible.isNotEmpty && visible.every(_chosen.contains);

    return NeuScaffold(
      scrollable: false,
      bottomNav: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
        child: NeuButton(
          label: _chosen.isEmpty
              ? 'Choose contacts to import'
              : 'Import ${_chosen.length} ${_chosen.length == 1 ? 'contact' : 'contacts'}',
          onTap: _chosen.isEmpty
              ? null
              : () {
                  final picked = _chosen.toList()..sort();
                  Navigator.pop(context, [for (final i in picked) widget.entries[i]]);
                },
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              onTap: () => Navigator.pop(context),
              child: NeuCard(
                padding: const EdgeInsets.all(10),
                borderRadius: 13,
                child: const Icon(Icons.arrow_back_ios_rounded, size: 18, color: AppColors.textMuted),
              ),
            ),
            const SizedBox(height: 18),
            const Text('Choose contacts',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.textDark)),
            const SizedBox(height: 6),
            const Text(
              'Only the people you tick are saved to LocalApex. The rest of your address book stays on your phone.',
              style: TextStyle(fontSize: 13, color: AppColors.textMuted, fontWeight: FontWeight.w500, height: 1.4),
            ),
            const SizedBox(height: 14),
            NeuTextField(
              hint: 'Search name or number',
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${_chosen.length} of ${widget.entries.length} chosen',
                    style: const TextStyle(fontSize: 12, color: AppColors.textMuted, fontWeight: FontWeight.w600),
                  ),
                ),
                // Acts on what the search shows, so "search Sharma, select
                // all" picks the Sharmas and nobody else.
                if (visible.isNotEmpty)
                  TextButton(
                    onPressed: () => setState(() {
                      allVisibleChosen ? _chosen.removeAll(visible) : _chosen.addAll(visible);
                    }),
                    child: Text(
                      allVisibleChosen
                          ? 'Clear'
                          : (_query.trim().isEmpty ? 'Select all' : 'Select all ${visible.length} shown'),
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.accent),
                    ),
                  ),
              ],
            ),
            Expanded(
              child: visible.isEmpty
                  ? const Center(
                      child: Text('No contacts match',
                          style: TextStyle(fontSize: 13, color: AppColors.textMuted, fontWeight: FontWeight.w600)),
                    )
                  : ListView.builder(
                      itemCount: visible.length,
                      padding: const EdgeInsets.only(bottom: 8),
                      itemBuilder: (_, n) {
                        final i = visible[n];
                        final e = widget.entries[i];
                        final on = _chosen.contains(i);
                        return InkWell(
                          onTap: () => _toggle(i),
                          borderRadius: BorderRadius.circular(12),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                            child: Row(
                              children: [
                                Icon(
                                  on ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                                  size: 22,
                                  color: on ? AppColors.accent : AppColors.textHint,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        e.name.isEmpty ? 'No name' : e.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: e.name.isEmpty ? AppColors.textHint : AppColors.textDark,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(e.phone,
                                          style: const TextStyle(
                                              fontSize: 12, color: AppColors.textMuted, fontWeight: FontWeight.w500)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
