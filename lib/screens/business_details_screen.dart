import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../providers/app_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/apex_widgets.dart';

/// The name, logo, services, address and phone printed on every graphic.
///
/// Filled from the Google listing the first time, then kept as the owner
/// leaves it. Changing something here never changes the listing itself.
class BusinessDetailsScreen extends StatefulWidget {
  const BusinessDetailsScreen({super.key});

  @override
  State<BusinessDetailsScreen> createState() => _BusinessDetailsScreenState();
}

class _BusinessDetailsScreenState extends State<BusinessDetailsScreen> {
  static const _colours = ['#5b4be8', '#1d4ed8', '#0a7083', '#0e6b57', '#c4402b', '#8a1f5e', '#f2a71b', '#14171c'];

  final _fields = {for (final k in ['name', 'tagline', 'phone', 'address', 'services']) k: TextEditingController()};
  Map<String, dynamic>? _profile;
  String _colour = _colours.first;
  String? _busy; // 'google', 'logo' or 'save'
  String? _error;
  late final AppProvider _app;
  late final String? _id;

  @override
  void initState() {
    super.initState();
    _app = context.read<AppProvider>();
    _id = _app.selectedLocation?['id'] as String?;
    for (final c in _fields.values) {
      c.addListener(() => setState(() {}));
    }
    _open();
  }

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _open() async {
    if (_id == null) return;
    setState(() => _error = null);
    try {
      final p = _app.business ?? await ApiService.getBusinessProfile(_id);
      if (!mounted) return;
      _show(p);
      if (p['gbp_connected'] == true && p['google_synced'] != true) _fetch(quiet: true);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    }
  }

  void _show(Map<String, dynamic> p, {bool fields = true}) {
    if (fields) {
      for (final k in ['name', 'tagline', 'phone', 'address']) {
        _fields[k]!.text = '${p[k] ?? ''}';
      }
      _fields['services']!.text = (p['services'] as List? ?? const []).join(', ');
      _colour = '${p['brand_color'] ?? _colours.first}'.toLowerCase();
    }
    setState(() => _profile = p);
    WidgetsBinding.instance.addPostFrameCallback((_) => _app.setBusiness(p));
  }

  Future<void> _run(String what, Future<void> Function() work) async {
    if (_busy != null) return;
    setState(() => _busy = what);
    try {
      await work();
    } catch (e) {
      if (mounted) showNote(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _fetch({bool quiet = false}) => _run('google', () async {
        try {
          final r = await ApiService.importBusinessProfile(_id!);
          if (!mounted) return;
          _show(Map<String, dynamic>.from(r['profile'] as Map));
          final found = (r['found'] as List? ?? const []).join(', ');
          if (!quiet) showNote(context, found.isEmpty ? 'Google has no details for this business yet' : 'Fetched your $found');
        } catch (_) {
          if (!quiet) rethrow;
        }
      });

  Future<void> _logo() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1200, maxHeight: 1200);
    if (file == null) return;
    await _run('logo', () async {
      final p = await ApiService.uploadBusinessLogo(_id!, await file.readAsBytes(), file.name);
      if (!mounted) return;
      // Only the logo changed: whatever is half-typed stays as it is.
      _show(p, fields: false);
      showNote(context, 'Logo added');
    });
  }

  Future<void> _removeLogo() => _run('logo', () async {
        final p = await ApiService.deleteBusinessLogo(_id!);
        if (mounted) _show(p, fields: false);
      });

  List<String> get _services =>
      _fields['services']!.text.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).take(12).toList();

  Future<void> _save() => _run('save', () async {
        final p = await ApiService.saveBusinessProfile(_id!, {
          for (final k in ['name', 'tagline', 'phone', 'address']) k: _fields[k]!.text.trim(),
          'services': _services,
          'brand_color': _colour,
        });
        if (!mounted) return;
        _app.setBusiness(p);
        showNote(context, 'Saved. Your next graphic will use these.');
        Navigator.pop(context);
      });

  @override
  Widget build(BuildContext context) {
    final p = _profile;
    final draft = {
      ...?p,
      for (final k in ['name', 'tagline', 'phone', 'address']) k: _fields[k]!.text.trim(),
      'services': _services,
      'brand_color': _colour,
    };

    return Scaffold(
      backgroundColor: AppColors.base,
      appBar: const ApexBar(),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 28),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            const PageTitle('Business details'),
            const SizedBox(height: 5),
            Text('These go on every graphic you make. Fill them once.',
                style: TextStyle(fontSize: 14, height: 1.45, fontWeight: FontWeight.w500, color: AppColors.textSub)),
            const SizedBox(height: 14),
            if (_error != null)
              EmptyNote(icon: Icons.cloud_off_rounded, title: 'Details could not load', body: _error!, action: 'Try again', onAction: _open)
            else if (p == null)
              ...const [LoadingBlock(230), LoadingBlock(320)]
            else ...[
              Rise(child: GraphicPreview(business: draft)),
              const SizedBox(height: 12),
              if (p['gbp_connected'] == true) ...[
                ApexButton(_busy == 'google' ? 'Fetching from Google…' : 'Fetch from Google',
                    kind: ApexButtonKind.quiet,
                    expand: true,
                    icon: Icons.refresh_rounded,
                    loading: _busy == 'google',
                    onTap: _busy == null ? _fetch : null),
                const SizedBox(height: 12),
              ],
              ApexCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    BusinessMark(business: draft, size: 48),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Logo', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: AppColors.textDark)),
                        if (p['logo_url'] == null)
                          Text('Until then your first letter is used',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: AppColors.textMuted))
                        else
                          GestureDetector(
                            onTap: _busy == null ? _removeLogo : null,
                            child: Text('Remove',
                                style: TextStyle(fontSize: 13, height: 1.6, fontWeight: FontWeight.w700, color: AppColors.red)),
                          ),
                      ]),
                    ),
                    ApexButton(p['logo_url'] == null ? 'Upload' : 'Change',
                        kind: ApexButtonKind.quiet, loading: _busy == 'logo', onTap: _busy == null ? _logo : null),
                  ]),
                  const SizedBox(height: 16),
                  _field('name', 'Business name', 'e.g. Maveric Dental Care', 80, words: true),
                  _field('tagline', 'Line under the name (optional)', 'e.g. Dental clinic in Kothrud', 80),
                  _field('phone', 'Phone number', 'e.g. 020 2545 1180', 30, keyboard: TextInputType.phone),
                  _field('address', 'Address', 'Shop, road, area, city', 200, words: true),
                  _field('services', 'Services, separated by commas', 'e.g. Braces, Root canal', 400),
                  Text('Colour', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textMuted)),
                  const SizedBox(height: 8),
                  ColourDots(
                      colours: [if (!_colours.contains(_colour)) _colour, ..._colours],
                      value: _colour,
                      onChanged: (c) => setState(() => _colour = c)),
                  if (RegExp(r'[^\u0000-ɏ‐-…₹]').hasMatch('${draft['name']}${draft['address']}'))
                    Padding(
                      padding: const EdgeInsets.only(top: 13),
                      child: Text('Please use English letters for the name and address. Other scripts cannot be printed on graphics yet.',
                          style: TextStyle(fontSize: 13, height: 1.4, fontWeight: FontWeight.w600, color: AppColors.red)),
                    ),
                  const SizedBox(height: 18),
                  ApexButton(_busy == 'save' ? 'Saving…' : 'Save details',
                      expand: true, loading: _busy == 'save', onTap: _busy == null ? _save : null),
                ]),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _field(String key, String label, String hint, int max, {TextInputType? keyboard, bool words = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 13),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textMuted)),
          const SizedBox(height: 5),
          Semantics(
            label: label,
            child: TextField(
                controller: _fields[key],
                maxLength: max,
                minLines: 1,
                maxLines: key == 'address' || key == 'services' ? 3 : 1,
                keyboardType: keyboard,
                textCapitalization: words ? TextCapitalization.words : TextCapitalization.none,
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: AppColors.textDark),
                decoration: fieldStyle(hint)),
          ),
        ]),
      );
}

Color _brand(Map<String, dynamic> b) => AppPalette.parseHex(b['brand_color'] as String?) ?? AppColors.accent;
Color _onBrand(Color c) => c.computeLuminance() > .42 ? const Color(0xFF111827) : Colors.white;

/// The logo, or the first letter in the business's colour.
class BusinessMark extends StatelessWidget {
  final Map<String, dynamic> business;
  final double size;
  const BusinessMark({super.key, required this.business, required this.size});

  @override
  Widget build(BuildContext context) {
    final url = business['logo_url'] as String?;
    final name = '${business['name'] ?? ''}'.trim();
    final colour = _brand(business);
    final letter = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: colour, borderRadius: BorderRadius.circular(size * .26)),
      child: Text(name.isEmpty ? '?' : name.characters.first.toUpperCase(),
          style: TextStyle(fontSize: size * .48, height: 1.1, fontWeight: FontWeight.w800, color: _onBrand(colour))),
    );
    if (url == null) return letter;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: size * 2, maxHeight: size, minWidth: size),
      child: CachedNetworkImage(
          imageUrl: url,
          cacheKey: 'logo-${Uri.parse(url).path}',
          height: size,
          memCacheHeight: 200,
          fit: BoxFit.contain,
          errorWidget: (_, __, ___) => letter),
    );
  }
}

/// The header and footer the server prints, so the owner sees the result as they type.
class GraphicPreview extends StatelessWidget {
  final Map<String, dynamic> business;
  const GraphicPreview({super.key, required this.business});

  @override
  Widget build(BuildContext context) {
    final colour = _brand(business), on = _onBrand(colour);
    final services = (business['services'] as List? ?? const []).take(5).join('   •   ');
    String text(String key, String empty) => '${business[key] ?? ''}'.trim().isEmpty ? empty : '${business[key]}';
    final tagline = text('tagline', '');

    return Semantics(
      label: 'How your graphics will look',
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
            color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: AppColors.border)),
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 12, 15, 11),
            child: Row(children: [
              BusinessMark(business: business, size: 40),
              const SizedBox(width: 11),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(text('name', 'Your business name'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: Color(0xFF111827))),
                  if (tagline.isNotEmpty)
                    Text(tagline,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: Color(0xFF5B6370))),
                ]),
              ),
            ]),
          ),
          Container(height: 3, color: colour),
          Container(
            height: 84,
            color: AppColors.surfaceSunken,
            alignment: Alignment.center,
            child: Text('Your picture and offer go here',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textMuted)),
          ),
          if (services.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Text(services,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
            ),
          Container(
            color: colour,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(children: [
              Icon(Icons.location_on_rounded, size: 16, color: on),
              const SizedBox(width: 6),
              Expanded(
                child: Text(text('address', 'Your address'),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, height: 1.35, fontWeight: FontWeight.w500, color: on)),
              ),
              const SizedBox(width: 12),
              Icon(Icons.call_rounded, size: 15, color: on),
              const SizedBox(width: 5),
              Text(text('phone', 'Your phone'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: on)),
            ]),
          ),
        ]),
      ),
    );
  }
}
