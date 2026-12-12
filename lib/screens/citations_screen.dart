import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme/app_theme.dart';
import '../widgets/neu_widgets.dart';
import '../widgets/business_switcher.dart';
import '../widgets/upgrade_prompt.dart';
import '../providers/app_provider.dart';
import '../services/api_service.dart';
import 'plan_screen.dart';
import '../app_nav.dart';

/// Where the business is listed elsewhere, and whether those listings agree.
///
/// A citation is recorded per platform, each with the link to that specific
/// listing and the name, address and phone that listing actually shows. Storing
/// one shared set of details would defeat the point: the mismatches are what
/// hurt local ranking, so they are the thing worth recording.
class CitationsScreen extends StatefulWidget {
  const CitationsScreen({super.key});

  @override
  State<CitationsScreen> createState() => _CitationsScreenState();
}

class _CitationsScreenState extends State<CitationsScreen> {
  static const _platforms = [
    'JustDial', 'IndiaMart', 'Sulekha', 'Yellow Pages', 'TradeIndia',
    'Facebook', 'Bing Places', 'Apple Maps', 'Yelp', 'MagicPin',
  ];

  List<dynamic> _citations = [];
  bool _loading = true;
  bool _saving = false;
  bool _locked = false;
  String? _loadedFor;
  late final AppProvider _app;

  @override
  void initState() {
    super.initState();
    // Cached rather than read again in dispose(): by then the framework has
    // already nulled this element's widget, so context.read() there throws a
    // null-check error instead of finding the ancestor provider - caught
    // silently, but it means removeListener never actually ran.
    _app = context.read<AppProvider>();
    _app.addListener(_onAppChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadIfNeeded());
  }

  @override
  void dispose() {
    _app.removeListener(_onAppChanged);
    super.dispose();
  }

  void _onAppChanged() => _loadIfNeeded();

  void _loadIfNeeded() {
    final id = context.read<AppProvider>().selectedLocation?['id'] as String?;
    if (id != _loadedFor) _load();
  }

  Future<void> _load() async {
    final locationId = context.read<AppProvider>().selectedLocation?['id'] as String?;
    _loadedFor = locationId;

    if (locationId == null) {
      if (mounted) setState(() { _citations = []; _loading = false; _locked = false; });
      return;
    }

    setState(() { _loading = true; _locked = false; });
    try {
      final cits = await ApiService.getCitations(locationId: locationId);
      if (mounted && _loadedFor == locationId) setState(() {
        _citations = cits;
        _loading = false;
      });
    } on ApiException catch (e) {
      // Citations are a Pro-plan feature, and this is the sales moment for
      // it rather than a fault - it used to surface as a bare error toast
      // over an empty list, which reads as broken rather than as an offer.
      if (mounted && _loadedFor == locationId) setState(() {
        _loading = false;
        _locked = e.needsUpgrade;
        if (!e.needsUpgrade) _toast(e.message);
      });
    } catch (e) {
      if (mounted && _loadedFor == locationId) setState(() => _loading = false);
      _toast(e.toString());
    }
  }

  Future<void> _check(String id) async {
    try {
      await ApiService.checkCitationNap(id);
      await _load();
    } catch (e) {
      _toast(e.toString());
    }
  }

  Future<void> _remove(String id) async {
    try {
      await ApiService.deleteCitation(id);
      await _load();
    } catch (e) {
      _toast(e.toString());
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _openAddSheet() async {
    final loc = context.read<AppProvider>().selectedLocation;
    final locationId = loc?['id'] as String?;
    if (locationId == null) {
      _toast('Choose a business first');
      return;
    }

    String platform = _platforms.first;
    final urlCtrl = TextEditingController();
    final nameCtrl = TextEditingController(text: '${loc?['store_name'] ?? ''}');
    final addrCtrl = TextEditingController(
      text: [loc?['address'], loc?['city'], loc?['state']].where((e) => e != null && '$e'.isNotEmpty).join(', '),
    );
    final phoneCtrl = TextEditingController(text: '${loc?['phone'] ?? ''}');

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.base,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(
          left: 20, right: 20, top: 20,
          // Keyboard inset when the field is focused, or the persistent
          // system nav bar's inset when it isn't - whichever applies.
          bottom: MediaQuery.of(sheetContext).viewInsets.bottom
              + MediaQuery.of(sheetContext).padding.bottom + 20,
        ),
        child: StatefulBuilder(
          builder: (ctx, setSheet) => SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Add a listing',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.textDark)),
                const SizedBox(height: 4),
                const Text('Paste the link to your page on that site, then correct anything it shows differently.',
                    style: TextStyle(fontSize: 12, color: AppColors.textMuted, fontWeight: FontWeight.w500)),
                const SizedBox(height: 16),
                const FieldLabel('Platform'),
                NeuInset(
                  borderRadius: 14,
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: platform,
                      isExpanded: true,
                      style: const TextStyle(
                          fontSize: 14, color: AppColors.textDark, fontWeight: FontWeight.w600),
                      items: _platforms
                          .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                          .toList(),
                      onChanged: (v) => setSheet(() => platform = v ?? platform),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const FieldLabel('Listing URL'),
                NeuTextField(hint: 'https://…', controller: urlCtrl, keyboardType: TextInputType.url),
                const SizedBox(height: 12),
                const FieldLabel('Listed name'),
                NeuTextField(hint: 'Name as shown there', controller: nameCtrl),
                const SizedBox(height: 12),
                const FieldLabel('Listed address'),
                NeuTextField(hint: 'Address as shown there', controller: addrCtrl),
                const SizedBox(height: 12),
                const FieldLabel('Listed phone'),
                NeuTextField(hint: 'Phone as shown there', controller: phoneCtrl, keyboardType: TextInputType.phone),
                const SizedBox(height: 18),
                NeuButton(
                  label: 'Save listing',
                  loading: _saving,
                  onTap: () async {
                    setSheet(() => _saving = true);
                    try {
                      await ApiService.createCitation({
                        'location_id': locationId,
                        'platform_name': platform,
                        'platform_url': _normaliseUrl(urlCtrl.text),
                        'listed_name': nameCtrl.text.trim(),
                        'listed_address': addrCtrl.text.trim(),
                        'listed_phone': phoneCtrl.text.trim(),
                      });
                      if (ctx.mounted) Navigator.pop(ctx);
                      await _load();
                      _toast('Listing saved');
                    } catch (e) {
                      _toast(e.toString());
                    } finally {
                      setSheet(() => _saving = false);
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );

    urlCtrl.dispose();
    nameCtrl.dispose();
    addrCtrl.dispose();
    phoneCtrl.dispose();
  }

  /// The API validates a real URL, so a bare host needs a scheme and an empty
  /// field must be sent as null rather than an empty string.
  static String? _normaliseUrl(String raw) {
    final v = raw.trim();
    if (v.isEmpty) return null;
    return v.startsWith(RegExp(r'https?://', caseSensitive: false)) ? v : 'https://$v';
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final loc = app.selectedLocation;
    final consistent = _citations.where((c) => c['status'] == 'consistent').length;
    final issues = _citations.where((c) => c['status'] == 'inconsistent').length;

    return Scaffold(
      backgroundColor: AppColors.bgGradientTop,
      // Lifted above the tab bar below - unpadded, it would float on top of it.
      floatingActionButton: _locked || loc == null ? null : Padding(
        padding: const EdgeInsets.only(bottom: 80),
        child: FloatingActionButton(
          backgroundColor: AppColors.accent,
          onPressed: _openAddSheet,
          child: const Icon(Icons.add_rounded, color: Colors.white),
        ),
      ),
      body: NeuScaffold(
        bottomNav: persistentBottomNav(context, currentIndex: 0),
        body: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 90),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Listings',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: AppColors.textDark)),
              const SizedBox(height: 4),
              const Text('Where else your business appears, and whether the details match.',
                  style: TextStyle(fontSize: 13, color: AppColors.textMuted, fontWeight: FontWeight.w500)),
              const SizedBox(height: 20),
              if (loc != null) ...[BusinessSwitcherChip(app: app), const SizedBox(height: 4)],
              if (loc == null)
                NeuCard(
                  padding: const EdgeInsets.all(24),
                  borderRadius: 20,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.storefront_rounded, size: 34, color: AppColors.textHint),
                    const SizedBox(height: 10),
                    const Text('Choose a business first',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.textDark)),
                    const SizedBox(height: 5),
                    const Text('Listings are tracked per business - select one to see them.',
                        style: TextStyle(fontSize: 12.5, color: AppColors.textMuted, fontWeight: FontWeight.w500, height: 1.45),
                        textAlign: TextAlign.center),
                    const SizedBox(height: 18),
                    NeuButton(label: 'Choose a business', onTap: () => showBusinessSwitcher(context, app)),
                  ]),
                )
              else if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 60),
                  child: Center(child: CircularProgressIndicator(color: AppColors.accent)),
                )
              else if (_locked)
                UpgradePrompt(
                  icon: Icons.fact_check_rounded,
                  title: 'Keep your listings consistent',
                  body: 'Track where your business is listed across the web and get told '
                      'when the name, address or phone stops matching your Google profile.',
                  plan: 'Pro',
                  price: '₹999',
                  onUpgrade: () => Navigator.push(
                      context, MaterialPageRoute(builder: (_) => const PlanScreen())),
                )
              else ...[
                Row(
                  children: [
                    NeuStatChip(label: 'Matching', value: '$consistent'),
                    const SizedBox(width: 10),
                    NeuStatChip(label: 'Mismatched', value: '$issues'),
                    const SizedBox(width: 10),
                    NeuStatChip(label: 'Tracked', value: '${_citations.length}'),
                  ],
                ),
                const SizedBox(height: 18),
                if (_citations.isEmpty)
                  NeuCard(
                    padding: const EdgeInsets.all(24),
                    borderRadius: 20,
                    child: Column(
                      children: const [
                        Text('\u{1F4CB}', style: TextStyle(fontSize: 34)),
                        SizedBox(height: 10),
                        Text('No listings tracked',
                            style: TextStyle(
                                fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.textDark)),
                        SizedBox(height: 6),
                        Text('Add the sites your business is listed on so mismatched details can be found.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textMuted,
                                fontWeight: FontWeight.w500,
                                height: 1.5)),
                      ],
                    ),
                  )
                else
                  ..._citations.map(_citationCard),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _citationCard(dynamic raw) {
    final c = raw as Map<String, dynamic>;
    final status = (c['status'] ?? 'unchecked') as String;
    final colour = status == 'consistent'
        ? AppColors.green
        : status == 'inconsistent'
            ? AppColors.red
            : AppColors.textFaint;
    final url = c['platform_url'] as String?;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: NeuCard(
        padding: const EdgeInsets.all(14),
        borderRadius: 16,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(color: colour, shape: BoxShape.circle),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('${c['platform_name']}',
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.textDark)),
                ),
                Text(status,
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: colour)),
              ],
            ),
            if ((c['listed_address'] as String?)?.isNotEmpty == true) ...[
              const SizedBox(height: 6),
              Text('${c['listed_address']}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 11, color: AppColors.textMuted, fontWeight: FontWeight.w500)),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                if (url != null && url.isNotEmpty)
                  GestureDetector(
                    onTap: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
                    child: const Padding(
                      padding: EdgeInsets.only(right: 16),
                      child: Text('Open listing',
                          style: TextStyle(
                              fontSize: 12, color: AppColors.accent, fontWeight: FontWeight.w700)),
                    ),
                  ),
                GestureDetector(
                  onTap: () => _check(c['id'] as String),
                  child: const Padding(
                    padding: EdgeInsets.only(right: 16),
                    child: Text('Check details',
                        style: TextStyle(
                            fontSize: 12, color: AppColors.textSub, fontWeight: FontWeight.w700)),
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: () => _remove(c['id'] as String),
                  child: const Text('Remove',
                      style: TextStyle(
                          fontSize: 12, color: AppColors.textFaint, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
