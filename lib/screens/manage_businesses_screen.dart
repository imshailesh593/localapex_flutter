import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/app_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/neu_widgets.dart';
import 'connect_gbp_screen.dart';
import '../app_nav.dart';
import '../widgets/error_dialog.dart';

/// Chooses which businesses the plan covers.
///
/// Connecting Google imports every listing on the account, which is deliberate:
/// the owner needs to see the whole list to choose from it, and an upgrade
/// should unlock businesses instantly rather than forcing a reconnect. What a
/// plan buys is how many of them are managed at once, so this is where that
/// choice is made. Nothing is ever deleted by picking a different set.
class ManageBusinessesScreen extends StatefulWidget {
  /// A business to tick on arrival, when the plan has room for it: the one
  /// the owner tapped in the business picker.
  final String? preselect;

  const ManageBusinessesScreen({super.key, this.preselect});

  @override
  State<ManageBusinessesScreen> createState() => _ManageBusinessesScreenState();
}

class _ManageBusinessesScreenState extends State<ManageBusinessesScreen> {
  late Set<String> _chosen;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final app = context.read<AppProvider>();
    _chosen = app.managedLocations.map((l) => l['id'] as String).toSet();
    final pick = widget.preselect;
    final room = app.hasUnlimitedLocations || _chosen.length < app.locationLimit;
    if (pick != null && room && app.locations.any((l) => l['id'] == pick)) _chosen.add(pick);
  }

  Future<void> _save() async {
    // Confirmed before the request, not after it. The owner cannot undo this -
    // support has to reopen the choice - so the last moment to warn them is
    // the moment before they commit.
    final locked = context.read<AppProvider>().locationsLocked;
    if (!locked) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.base,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text('This choice is final',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.textDark)),
          content: Text(
            'You can add more businesses later by upgrading, but you cannot swap '
            'one for another. If you pick the wrong branch you will need to '
            'contact support.',
            style: TextStyle(fontSize: 13, color: AppColors.textMuted, height: 1.5, fontWeight: FontWeight.w500),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('Go back', style: TextStyle(color: AppColors.textMuted)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text('Confirm', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.accent)),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }

    setState(() => _saving = true);

    try {
      await context.read<AppProvider>().setManagedLocations(_chosen.toList());
      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      // A popup here specifically, not the inline strip this used to be -
      // this is the one save action on the whole screen, so a missed error
      // mid-scroll left an owner thinking the save went through.
      await showErrorDialog(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Editing one business's own details: phone, website, and whether it is
  /// connected to Google.
  ///
  /// Used to live on the Profile tab, tied to whichever business happened to
  /// be in the first of two tabs there - a business a customer owns and has
  /// not even chosen to manage yet still deserves a correct phone number.
  /// Belongs here instead, next to the list every business already appears
  /// in.
  Future<void> _showEditDetails(BuildContext context, Map<String, dynamic> loc) async {
    final phoneCtrl = TextEditingController(text: loc['phone'] as String? ?? '');
    final websiteCtrl = TextEditingController(text: loc['website'] as String? ?? '');
    bool saving = false;
    String? error;

    await showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.base,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20,
              MediaQuery.of(sheetContext).viewInsets.bottom
                  + MediaQuery.of(sheetContext).padding.bottom + 24),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${loc['store_name'] ?? 'Business'}',
                  maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.textDark)),
              const SizedBox(height: 16),

              _napField('ADDRESS', (loc['address'] as String?) ?? '—'),
              const SizedBox(height: 12),
              FieldLabel('PHONE'),
              NeuTextField(hint: 'phone', controller: phoneCtrl, keyboardType: TextInputType.phone),
              const SizedBox(height: 12),
              const FieldLabel('WEBSITE'),
              NeuTextField(hint: 'website', controller: websiteCtrl, keyboardType: TextInputType.url),
              const SizedBox(height: 14),

              GestureDetector(
                onTap: () {
                  Navigator.pop(sheetContext);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const ConnectGBPScreen()));
                },
                child: NeuInset(
                  borderRadius: 14,
                  child: Row(children: [
                    Icon(Icons.link_rounded, size: 15,
                        color: loc['gbp_location_id'] != null ? AppColors.green : AppColors.textFaint),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        loc['gbp_location_id'] != null ? 'Connected to Google · synced' : 'Not connected to Google · tap to connect',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700,
                            color: loc['gbp_location_id'] != null ? AppColors.green : AppColors.textMuted),
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.textHint),
                  ]),
                ),
              ),

              if (error != null) ...[
                const SizedBox(height: 10),
                Text(error!, style: TextStyle(fontSize: 12, color: AppColors.red, fontWeight: FontWeight.w600)),
              ],
              const SizedBox(height: 18),
              NeuButton(
                label: saving ? 'Saving…' : 'Save changes',
                loading: saving,
                onTap: saving
                    ? null
                    : () async {
                        setSheetState(() { saving = true; error = null; });
                        try {
                          await ApiService.patch('/locations/${loc['id']}', {
                            'phone': phoneCtrl.text.trim(),
                            'website': websiteCtrl.text.trim(),
                          });
                          if (context.mounted) await context.read<AppProvider>().refresh();
                          if (sheetContext.mounted) Navigator.pop(sheetContext);
                        } catch (e) {
                          setSheetState(() { saving = false; error = e.toString().replaceAll('Exception: ', ''); });
                        }
                      },
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _napField(String label, String value) {
    return NeuInset(
      borderRadius: 14, padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: AppColors.textHint)),
        const SizedBox(height: 2),
        Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textMid)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final all = app.locations;
    final limit = app.locationLimit;
    final unlimited = app.hasUnlimitedLocations;
    final atCap = limit > 0 && !unlimited && _chosen.length >= limit;

    return NeuScaffold(
      scrollable: false,
      bottomNav: persistentBottomNav(context, currentIndex: 0),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              onTap: () => Navigator.pop(context),
              child: NeuCard(
                padding: const EdgeInsets.all(10),
                borderRadius: 13,
                child: Icon(Icons.arrow_back_ios_rounded, size: 18, color: AppColors.textMuted),
              ),
            ),
            const SizedBox(height: 18),
            Text('Your businesses',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.textDark)),
            const SizedBox(height: 6),
            Text(
              unlimited
                  ? 'Your ${app.planName} plan covers unlimited businesses. Choose which ones LocalApex manages.'
                  : limit > 0
                      ? 'Your ${app.planName} plan covers $limit ${limit == 1 ? 'business' : 'businesses'}. Choose which ones LocalApex manages.'
                      : 'Choose which businesses LocalApex manages.',
              style: TextStyle(
                  fontSize: 13, color: AppColors.textMuted, fontWeight: FontWeight.w500, height: 1.5),
            ),
            const SizedBox(height: 14),

            NeuInset(
              borderRadius: 13,
              child: Row(
                children: [
                  Text(
                    // The sentinel that means "no cap" is a real integer
                    // (9999) so the plan row can still be edited in a normal
                    // number field - showing it verbatim reads as a quota to
                    // an enterprise owner rather than as the unlimited plan
                    // they are paying for.
                    unlimited || limit <= 0
                        ? '${_chosen.length} selected'
                        : '${_chosen.length} of $limit selected',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: atCap ? AppColors.accent : AppColors.textMid,
                    ),
                  ),
                  const Spacer(),
                  Text('${all.length} found on Google',
                      style: TextStyle(
                          fontSize: 11, color: AppColors.textFaint, fontWeight: FontWeight.w600)),
                ],
              ),
            ),

            const SizedBox(height: 14),
            Expanded(
              child: ListView.builder(
                physics: const BouncingScrollPhysics(),
                itemCount: all.length,
                itemBuilder: (_, i) {
                  final loc = all[i];
                  final id = loc['id'] as String;
                  final picked = _chosen.contains(id);
                  // A business you have not picked is only tappable while
                  // there is room, so hitting the cap reads as a limit rather
                  // than as the app ignoring taps.
                  final selectable = picked || !atCap;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: GestureDetector(
                      onTap: selectable
                          ? () => setState(() {
                                picked ? _chosen.remove(id) : _chosen.add(id);
                              })
                          : null,
                      child: Opacity(
                        opacity: selectable ? 1 : 0.45,
                        child: NeuCard(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                          borderRadius: 16,
                          blurRadius: 11,
                          offset: 5,
                          child: Row(
                            children: [
                              Container(
                                width: 20,
                                height: 20,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(6),
                                  color: picked ? AppColors.accent : Colors.transparent,
                                  border: Border.all(
                                      color: picked ? AppColors.accent : AppColors.shadowDark,
                                      width: 1.6),
                                ),
                                child: picked
                                    ? const Icon(Icons.check_rounded, size: 14, color: Colors.white)
                                    : null,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${loc['store_name'] ?? 'Business'}',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textMid),
                                    ),
                                    if (loc['city'] != null)
                                      Text('${loc['city']}',
                                          style: TextStyle(
                                              fontSize: 11,
                                              color: AppColors.textFaint,
                                              fontWeight: FontWeight.w500)),
                                  ],
                                ),
                              ),
                              if (!selectable)
                                Icon(Icons.lock_rounded, size: 15, color: AppColors.textMuted)
                              else if (loc['gbp_location_id'] != null)
                                const Text('GBP ✓',
                                    style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.green)),
                              const SizedBox(width: 6),
                              // Its own tap target, nested inside the row's -
                              // Flutter resolves a tap on this to the inner
                              // detector, so editing details never also
                              // toggles the row's selection.
                              GestureDetector(
                                onTap: () => _showEditDetails(context, Map<String, dynamic>.from(loc)),
                                child: Padding(
                                  padding: EdgeInsets.all(4),
                                  child: Icon(Icons.edit_outlined, size: 16, color: AppColors.textHint),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            if (atCap && app.lockedLocations.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  'Upgrade to manage more than $limit.',
                  style: TextStyle(
                      fontSize: 11.5, color: AppColors.textFaint, fontWeight: FontWeight.w600),
                ),
              ),
            ],
            NeuButton(
              label: _saving ? 'Saving…' : 'Save',
              loading: _saving,
              onTap: _saving ? null : _save,
            ),
          ],
        ),
      ),
    );
  }
}
