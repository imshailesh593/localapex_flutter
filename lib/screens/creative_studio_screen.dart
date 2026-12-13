import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_nav.dart';
import '../providers/app_provider.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../services/subscription_service.dart';
import '../theme/app_theme.dart';
import '../utils/wire.dart';
import '../widgets/apex_widgets.dart';
import '../widgets/business_switcher.dart';
import '../widgets/credit_packs_sheet.dart';
import 'business_details_screen.dart';
import 'plan_screen.dart';

/// Graphics, scripts and short videos for the business in focus.
class CreateTab extends StatefulWidget {
  const CreateTab({super.key});

  @override
  State<CreateTab> createState() => _CreateTabState();
}

class _CreateTabState extends State<CreateTab> {
  static const _graphics = 0, _scripts = 1, _videos = 2;

  int _tab = _graphics;
  bool _loading = true;
  bool _busy = false;
  String? _error;
  List<Map<String, dynamic>> _assets = [];
  Map<String, dynamic> _quotas = {};
  List<Map<String, dynamic>> _ideas = [];
  String? _loadedFor;
  String? _highlight;
  Timer? _poll;
  late final AppProvider _app;

  final _gBrief = TextEditingController(), _gTitle = TextEditingController(), _gCta = TextEditingController();
  String _gShape = '1:1', _gStyle = 'Modern clean commercial design', _gFormat = 'social_post';

  final _sGoal = TextEditingController(), _sOffer = TextEditingController();
  String _sFormat = 'instagram_reel', _sLanguage = 'English';
  int _sSeconds = 30;

  final _vBrief = TextEditingController(), _vTitle = TextEditingController();
  String _vShape = '9:16';
  int _vSeconds = 8;
  String? _vScript;

  static const _styles = [
    ('Clean', 'Modern clean commercial design'),
    ('Festive', 'Vibrant festive Indian retail'),
    ('Warm', 'Warm inviting hospitality'),
    ('Luxury', 'Minimalist luxury studio'),
    ('Bold', 'Bold high-contrast sale poster'),
  ];

  @override
  void initState() {
    super.initState();
    _app = context.read<AppProvider>()..addListener(_loadIfNeeded);
    homeLink.addListener(_follow);
    // "Get more" appears once the store has said what it sells.
    SubscriptionService.catalog().then<void>((_) => mounted ? setState(() {}) : null, onError: (_) {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _follow();
      _loadIfNeeded();
    });
  }

  @override
  void dispose() {
    _app.removeListener(_loadIfNeeded);
    homeLink.removeListener(_follow);
    _poll?.cancel();
    for (final c in [_gBrief, _gTitle, _gCta, _sGoal, _sOffer, _vBrief, _vTitle]) {
      c.dispose();
    }
    super.dispose();
  }

  /// "Your video is ready" opens Videos, with that video marked.
  void _follow() {
    final link = homeLink.value;
    if (!mounted || link?.tab != HomeTab.create) return;
    setState(() {
      if (link!.section != null) _tab = link.section!;
      _highlight = link.assetId;
    });
    if (_loadedFor != null) _load(quiet: true);
  }

  String? get _locationId => _app.selectedLocation?['id'] as String?;

  void _loadIfNeeded() {
    if (!mounted || _locationId == _loadedFor) return;
    _load();
  }

  Future<void> _load({bool quiet = false}) async {
    final id = _locationId;
    if (id == null) {
      setState(() => _loading = false);
      return;
    }
    _loadedFor = id;
    if (!quiet) {
      setState(() {
        _loading = true;
        _error = null;
        _assets = [];
        _ideas = [];
      });
    }
    try {
      final results = await Future.wait([
        ApiService.getCreatives(locationId: id),
        // Ideas are a bonus. Without them the page still works.
        if (!quiet) ApiService.getCreativeSuggestions(locationId: id).catchError((_) => <String, dynamic>{}),
      ]);
      if (!mounted || _loadedFor != id) return;
      List<Map<String, dynamic>> rows(dynamic list) =>
          [for (final x in (list as List? ?? [])) Map<String, dynamic>.from(x as Map)];
      setState(() {
        _assets = rows(results[0]['assets']);
        _quotas = Map<String, dynamic>.from(results[0]['quotas'] as Map? ?? {});
        if (!quiet) _ideas = rows(results[1]['suggestions']);
        _loading = false;
        _error = null;
      });
      _watchVideos();
    } catch (e) {
      if (!mounted || _loadedFor != id) return;
      setState(() {
        _loading = false;
        if (!quiet) _error = errorText(e);
      });
    }
  }

  bool _waiting(Map<String, dynamic> a) => a['type'] == 'video' && (a['status'] == 'queued' || a['status'] == 'processing');

  /// A video takes a few minutes; look again until none is being made.
  void _watchVideos() {
    _poll?.cancel();
    if (_assets.any(_waiting)) _poll = Timer(const Duration(seconds: 20), () => mounted ? _load(quiet: true) : null);
  }

  void _problem(Object e) {
    if (!mounted) return;
    final upgrade = e is ApiException && e.needsUpgrade;
    showNote(context, errorText(e), error: true, action: upgrade ? 'See plans' : null, onAction: _plans);
  }

  void _plans([String? tier]) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => PlanScreen(tier: tier))).then((_) => _load(quiet: true));

  Future<void> _make(Future<void> Function(String id) request, String done, void Function() clear) async {
    final id = _locationId;
    if (id == null || _busy) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      await request(id);
      clear();
      if (mounted) showNote(context, done);
      await _load(quiet: true);
    } catch (e) {
      _problem(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _makeGraphic() => _make(
        (id) => ApiService.generateGraphic({
          'location_id': id,
          if (_gTitle.text.trim().isNotEmpty) 'title': _gTitle.text.trim(),
          'prompt': _gBrief.text.trim(),
          'format': _gFormat,
          'style': _gStyle,
          'aspect_ratio': _gShape,
          if (_gCta.text.trim().isNotEmpty) 'call_to_action': _gCta.text.trim(),
        }),
        'Your graphic is ready',
        () {
          _gBrief.clear();
          _gTitle.clear();
          _gCta.clear();
        },
      );

  void _makeScript() => _make(
        (id) => ApiService.generateVideoScript({
          'location_id': id,
          'goal': _sGoal.text.trim(),
          'format': _sFormat,
          'duration_seconds': _sSeconds,
          'tone': 'energetic and trustworthy',
          'language': _sLanguage,
          if (_sOffer.text.trim().isNotEmpty) 'offer': _sOffer.text.trim(),
        }),
        'Your script is ready',
        () {
          _sGoal.clear();
          _sOffer.clear();
        },
      );

  void _makeVideo() => _make(
        (id) => ApiService.requestVideoGeneration({
          'location_id': id,
          'title': _vTitle.text.trim().isEmpty ? _titleFrom(_vBrief.text) : _vTitle.text.trim(),
          'prompt': _vBrief.text.trim(),
          if (_vScript != null) 'script_asset_id': _vScript,
          'aspect_ratio': _vShape,
          'duration_seconds': _vSeconds,
        }),
        'Your video is being made. We’ll tell you when it’s ready.',
        () {
          _vBrief.clear();
          _vTitle.clear();
          _vScript = null;
        },
      );

  static String _titleFrom(String brief) {
    final words = brief.trim().split(RegExp(r'\s+')).take(6).join(' ').replaceAll(RegExp(r'[.,:;]+$'), '');
    return words.isEmpty ? 'Promo video' : words[0].toUpperCase() + words.substring(1);
  }

  Future<void> _remove(Map<String, dynamic> a) async {
    final waiting = a['type'] == 'video' && a['status'] == 'queued';
    final sure = await showApexSheet<bool>(
      context,
      title: 'Remove this?',
      subtitle: waiting
          ? '“${a['title']}” has not been started, so your credit comes back.'
          : '“${a['title']}” will be removed from Create. This cannot be undone.',
      builder: (context) => Row(children: [
        Expanded(child: ApexButton('Keep', kind: ApexButtonKind.quiet, expand: true, onTap: () => Navigator.pop(context, false))),
        const SizedBox(width: 10),
        Expanded(child: ApexButton('Remove', expand: true, onTap: () => Navigator.pop(context, true))),
      ]),
    );
    if (sure != true) return;
    try {
      await ApiService.deleteCreative(a['id'] as String);
      await _load(quiet: true);
    } catch (e) {
      _problem(e);
    }
  }

  void _useIdea(Map<String, dynamic> s) {
    setState(() {
      if (_tab == _scripts) {
        _sGoal.text = s['video_goal'] as String? ?? '';
      } else if (_tab == _videos) {
        _vBrief.text = s['video_goal'] as String? ?? '';
        _vTitle.text = s['title'] as String? ?? '';
      } else {
        _gBrief.text = s['graphic_prompt'] as String? ?? '';
        _gCta.text = s['call_to_action'] as String? ?? '';
        _gFormat = s['graphic_format'] as String? ?? _gFormat;
        final style = s['graphic_style'] as String?;
        if (_styles.any((x) => x.$2 == style)) _gStyle = style!;
      }
    });
    showNote(context, 'Added. Change anything, then make it.');
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final types = ['graphic', 'video_script', 'video'];
    final shown = _assets.where((a) => a['type'] == types[_tab]).toList();
    final children = <Widget>[
      const PageTitle('Create'),
      const SizedBox(height: 12),
      BusinessSwitcherChip(app: app),
    ];

    if (app.selectedLocation == null) {
      children.add(EmptyNote(
          icon: Icons.storefront_rounded,
          title: 'Choose a business first',
          body: 'Graphics and videos are made for one business at a time.',
          action: 'Choose a business',
          onAction: () => showBusinessSwitcher(context, app)));
    } else {
      children.addAll([
        ApexSegments(
            labels: const ['Graphics', 'Scripts', 'Videos'], index: _tab, onChanged: (i) => setState(() => _tab = i)),
        const SizedBox(height: 13),
        if (_loading)
          ...const [LoadingBlock(56), LoadingBlock(300)]
        else if (_error != null)
          EmptyNote(
              icon: Icons.cloud_off_rounded, title: 'Create could not load', body: _error!, action: 'Try again', onAction: _load)
        else ...[
          ...switch (_tab) { _graphics => _graphicsForm(app), _scripts => _scriptsForm(app), _ => _videosForm(app) },
          if (_ideas.isNotEmpty) _ideaRow(),
          const SizedBox(height: 4),
          if (shown.isNotEmpty) SectionLabel(const ['Your graphics', 'Your scripts', 'Your videos'][_tab]),
        ],
      ]);
    }

    return RefreshIndicator(
      color: AppColors.accent,
      backgroundColor: AppColors.surface,
      onRefresh: () => _load(quiet: _assets.isNotEmpty),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0), sliver: SliverToBoxAdapter(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children))),
          if (!_loading && _error == null)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
              sliver: _tab == _scripts
                  ? SliverList.separated(
                      itemCount: shown.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 11),
                      itemBuilder: (_, i) => _ScriptCard(
                          key: ValueKey(shown[i]['id']), script: shown[i], onVideo: () => _videoFrom(shown[i]), onRemove: () => _remove(shown[i])),
                    )
                  : SliverGrid.builder(
                      itemCount: shown.length,
                      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 260, mainAxisSpacing: 11, crossAxisSpacing: 11, childAspectRatio: .68),
                      itemBuilder: (_, i) => _Tile(
                          key: ValueKey(shown[i]['id']),
                          asset: shown[i],
                          marked: shown[i]['id'] == _highlight,
                          onRemove: () => _remove(shown[i])),
                    ),
            ),
        ],
      ),
    );
  }

  Future<void> _getMore(PackKind kind) async {
    if (await showCreditPacks(context, kind)) _load(quiet: true);
  }

  /// [pack] adds a way to buy more, where the store on this phone sells any.
  Widget _allowance(String amount, String label, {bool low = false, PackKind? pack}) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.fromLTRB(15, 7, 8, 7),
        constraints: const BoxConstraints(minHeight: 50),
        decoration: BoxDecoration(color: AppColors.highlightWash, borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          Text(amount, style: AppText.display(27, weight: 800)),
          const SizedBox(width: 7),
          Expanded(
              child: Text(label,
                  style: TextStyle(fontSize: 13.5, height: 1.3, fontWeight: FontWeight.w600, color: AppColors.textMid))),
          if (pack != null && packsForSale(pack) && !context.read<AuthProvider>().needsPlan)
            ApexButton('Get more', kind: ApexButtonKind.ghost, onTap: () => _getMore(pack))
          else if (low)
            ApexButton('See plans', kind: ApexButtonKind.ghost, onTap: _plans),
        ]),
      );

  Widget _locked(IconData icon, String title, String body, String plan) => EmptyNote(
      icon: icon, title: title, body: '$body Included from the $plan plan.', action: 'See plans', onAction: () => _plans(plan.toLowerCase()));

  List<Widget> _graphicsForm(AppProvider app) {
    if (_quotas['graphic_generation'] != true && !app.hasFeature('graphic_generation')) {
      return [
        _locked(Icons.auto_awesome_rounded, 'Graphics with your logo',
            'Offers and festival greetings with your logo, address and phone already on them.', 'Pro')
      ];
    }
    final used = asInt(_quotas['graphics_used']), limit = asInt(_quotas['graphics_limit']);
    final extra = asInt(_quotas['graphic_credits']);
    final left = (limit - used).clamp(0, 99999) + extra;
    final business = app.business;
    final ready = business == null || hasContact(business);

    return [
      _allowance(limit >= 9999 ? '∞' : '$left', 'graphic${left == 1 ? '' : 's'} left',
          low: left == 0, pack: limit >= 9999 ? null : PackKind.graphics),
      _DetailsCard(business: business),
      ApexCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _Question('What’s the graphic for?'),
          TextField(
              controller: _gBrief,
              minLines: 2,
              maxLines: 5,
              maxLength: 900,
              onChanged: (_) => setState(() {}),
              decoration: fieldStyle('e.g. Diwali offer: free check-up with every cleaning')),
          const SizedBox(height: 12),
          _Choices(
              label: 'Look',
              options: _styles,
              value: _gStyle,
              onChanged: (v) => setState(() => _gStyle = v)),
          _Choices(
              label: 'Shape',
              options: const [('Square', '1:1'), ('Portrait', '4:5'), ('Story', '9:16'), ('Wide', '16:9')],
              value: _gShape,
              onChanged: (v) => setState(() => _gShape = v)),
          TextField(controller: _gTitle, maxLength: 60, decoration: fieldStyle('Headline (optional, we can write it)')),
          const SizedBox(height: 9),
          TextField(controller: _gCta, maxLength: 40, decoration: fieldStyle('Button words (optional), e.g. Call to book')),
          const SizedBox(height: 14),
          ApexButton(_busy ? 'Making it… about 20 seconds' : 'Make graphic',
              expand: true,
              loading: _busy,
              onTap: _gBrief.text.trim().isEmpty || !ready || left == 0 ? null : _makeGraphic),
          if (!ready) _Hint('Add your phone number or address above first, so customers can reach you.'),
        ]),
      ),
      const SizedBox(height: 14),
    ];
  }

  List<Widget> _scriptsForm(AppProvider app) {
    if (_quotas['video_scripts'] != true && !app.hasFeature('video_scripts')) {
      return [
        _locked(Icons.movie_creation_rounded, 'Scripts for your reels',
            'What to show and what to say, scene by scene, in your language.', 'Growth')
      ];
    }
    final limit = asInt(_quotas['scripts_limit']);
    final left = (limit - asInt(_quotas['scripts_used'])).clamp(0, 99999);
    return [
      _allowance(limit >= 9999 ? '∞' : '$left', 'script${left == 1 ? '' : 's'} left this month', low: left == 0),
      ApexCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _Question('What’s the video about?'),
          TextField(
              controller: _sGoal,
              minLines: 2,
              maxLines: 4,
              maxLength: 550,
              onChanged: (_) => setState(() {}),
              decoration: fieldStyle('e.g. Show new patients that cleaning does not hurt')),
          const SizedBox(height: 9),
          TextField(controller: _sOffer, maxLength: 180, decoration: fieldStyle('Offer to mention (optional)')),
          const SizedBox(height: 12),
          _Choices(
              label: 'For',
              options: const [
                ('Instagram', 'instagram_reel'),
                ('YouTube', 'youtube_short'),
                ('WhatsApp', 'whatsapp_status'),
                ('Google', 'gbp_promo')
              ],
              value: _sFormat,
              onChanged: (v) => setState(() => _sFormat = v)),
          _Choices(
              label: 'Length',
              options: const [('15 sec', 15), ('30 sec', 30), ('45 sec', 45), ('60 sec', 60)],
              value: _sSeconds,
              onChanged: (v) => setState(() => _sSeconds = v)),
          _Choices(
              label: 'Language',
              options: const [('English', 'English'), ('Hindi', 'Hindi'), ('Hinglish', 'Hinglish'), ('Marathi', 'Marathi')],
              value: _sLanguage,
              onChanged: (v) => setState(() => _sLanguage = v)),
          ApexButton(_busy ? 'Writing…' : 'Write script',
              expand: true, loading: _busy, onTap: _sGoal.text.trim().isEmpty || left == 0 ? null : _makeScript),
        ]),
      ),
      const SizedBox(height: 14),
    ];
  }

  List<Widget> _videosForm(AppProvider app) {
    final credits = asInt(_quotas['video_credits']);
    return [
      _allowance('$credits', 'video credit${credits == 1 ? '' : 's'} left', pack: PackKind.videos),
      ApexCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _Question('What should the video show?'),
          TextField(
              controller: _vBrief,
              minLines: 3,
              maxLines: 6,
              maxLength: 1400,
              onChanged: (_) => setState(() {}),
              decoration: fieldStyle('e.g. A smiling patient in our chair, then our Diwali offer')),
          if (_vScript != null)
            _Hint('Based on your script. It is shortened to fit $_vSeconds seconds.'),
          const SizedBox(height: 12),
          _Choices(
              label: 'Shape',
              options: const [('Vertical', '9:16'), ('Wide', '16:9')],
              value: _vShape,
              onChanged: (v) => setState(() => _vShape = v)),
          _Choices(
              label: 'Length',
              options: const [('5 sec', 5), ('8 sec', 8)],
              value: _vSeconds,
              onChanged: (v) => setState(() => _vSeconds = v)),
          ApexButton(_busy ? 'Sending…' : 'Make video · 1 credit',
              expand: true, loading: _busy, onTap: _vBrief.text.trim().isEmpty || credits < 1 ? null : _makeVideo),
          _Hint(credits < 1
              ? (packsForSale(PackKind.videos) ? 'Each video uses 1 credit. Tap “Get more” above to add some.' : 'You have no video credits left.')
              : 'Takes a few minutes. We’ll tell you when it’s ready. If it can’t be made, your credit comes back.'),
        ]),
      ),
      const SizedBox(height: 14),
    ];
  }

  void _videoFrom(Map<String, dynamic> script) {
    final p = Map<String, dynamic>.from(script['parsed_content'] as Map? ?? {});
    final scenes = [for (final s in (p['scenes'] as List? ?? [])) '${(s as Map)['visual'] ?? ''}'].where((s) => s.isNotEmpty);
    setState(() {
      _tab = _videos;
      _vScript = script['id'] as String?;
      _vTitle.text = (script['title'] as String? ?? '').replaceAll('Script', 'Video');
      final text = scenes.take(4).join(', then ');
      _vBrief.text = text.length > 1300 ? text.substring(0, 1300) : text;
    });
    showNote(context, 'Script added to your video');
  }

  Widget _ideaRow() => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SectionLabel('Ideas for you'),
          SizedBox(
            height: 92 + MediaQuery.textScalerOf(context).scale(14) - 14,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: _ideas.length,
              separatorBuilder: (_, __) => const SizedBox(width: 9),
              itemBuilder: (_, i) {
                final s = _ideas[i];
                return SizedBox(
                  width: 208,
                  child: ApexCard(
                    onTap: () => _useIdea(s),
                    padding: const EdgeInsets.all(13),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('${s['title'] ?? ''}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 14, height: 1.25, fontWeight: FontWeight.w700, color: AppColors.textDark)),
                          Text('${s['badge'] ?? ''}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.accent)),
                        ]),
                  ),
                );
              },
            ),
          ),
        ]),
      );
}

/// Enough for a customer to reach them.
bool hasContact(Map<String, dynamic> business) {
  final missing = business['missing'] as List? ?? const [];
  return !missing.contains('name') && !(missing.contains('phone') && missing.contains('address'));
}

class _DetailsCard extends StatelessWidget {
  final Map<String, dynamic>? business;
  const _DetailsCard({required this.business});

  @override
  Widget build(BuildContext context) {
    final b = business;
    if (b == null) return const SizedBox.shrink();
    final missing = [...(b['missing'] as List? ?? const [])].where((m) => m != 'services').toList();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ApexCard(
        padding: const EdgeInsets.all(13),
        onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const BusinessDetailsScreen())),
        child: Row(children: [
          BusinessMark(business: b, size: 42),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(missing.isEmpty ? 'Your details are on every graphic' : 'Finish your business details',
                  style: TextStyle(fontSize: 14.5, height: 1.3, fontWeight: FontWeight.w700, color: AppColors.textDark)),
              Text(
                  missing.isEmpty
                      ? [b['phone'], b['address']].where((x) => '$x'.isNotEmpty).join(' · ')
                      : 'Add your ${missing.join(', ')}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: AppColors.textMuted)),
            ]),
          ),
          Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
        ]),
      ),
    );
  }
}

class _Question extends StatelessWidget {
  final String text;
  const _Question(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 9),
        child: Text(text, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: AppColors.textDark)),
      );
}

class _Hint extends StatelessWidget {
  final String text;
  const _Hint(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 9),
        child: Text(text,
            style: TextStyle(fontSize: 12.5, height: 1.4, fontWeight: FontWeight.w500, color: AppColors.textMuted)),
      );
}

class _Choices<T> extends StatelessWidget {
  final String label;
  final List<(String, T)> options;
  final T value;
  final ValueChanged<T> onChanged;
  const _Choices({required this.label, required this.options, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.textMuted)),
          const SizedBox(height: 6),
          Wrap(spacing: 7, runSpacing: 7, children: [
            for (final (name, v) in options)
              Semantics(
                selected: v == value,
                child: Pressable(
                  onTap: () => onChanged(v),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                    decoration: BoxDecoration(
                      color: v == value ? AppColors.accentWash : AppColors.surface,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: v == value ? AppColors.accent : AppColors.border, width: 1.4),
                    ),
                    child: Text(name,
                        style: TextStyle(
                            fontSize: 13.5,
                            height: 1.2,
                            fontWeight: FontWeight.w700,
                            color: v == value ? AppColors.accentDark : AppColors.textMid)),
                  ),
                ),
              ),
          ]),
        ]),
      );
}

/// A finished graphic, or a video at any stage.
class _Tile extends StatelessWidget {
  final Map<String, dynamic> asset;
  final bool marked;
  final VoidCallback onRemove;
  const _Tile({super.key, required this.asset, required this.marked, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    final video = asset['type'] == 'video';
    final url = (video ? asset['video_url'] : asset['image_url']) as String?;
    final status = asset['status'] as String?;
    final (label, bg, fg) = !video || status == 'completed'
        ? ('Ready', AppColors.greenWash, AppColors.greenDark)
        : status == 'failed'
            ? ('Not made, credit returned', AppColors.redWash, AppColors.red)
            : (status == 'processing' ? 'Being made' : 'In line', AppColors.surfaceSunken, AppColors.textSub);

    void open() {
      if (url == null) return;
      if (video) {
        launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      } else {
        showApexSheet<void>(context,
            title: 'Your graphic',
            subtitle: asset['title'] as String?,
            builder: (context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: ConstrainedBox(
                        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .58),
                        child: CachedNetworkImage(imageUrl: url, cacheKey: 'media-${asset['media_id']}', fit: BoxFit.contain)),
                  ),
                  const SizedBox(height: 14),
                  ApexButton('Open to save or share',
                      expand: true,
                      icon: Icons.ios_share_rounded,
                      onTap: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)),
                ]));
      }
    }

    return Semantics(
      label: '${asset['title']}, $label',
      child: Pressable(
        onTap: url == null ? null : open,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: marked ? AppColors.highlight : AppColors.border, width: marked ? 3 : 1)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(13),
                child: SizedBox.expand(
                  child: video
                      ? _VideoFace(ready: status == 'completed', failed: status == 'failed', seconds: asInt(asset['duration_seconds']))
                      : url == null
                          ? ColoredBox(color: AppColors.surfaceSunken)
                          : CachedNetworkImage(
                              imageUrl: url,
                              // The link is signed afresh on every load, so the
                              // picture is remembered by its own id instead of
                              // being downloaded again each time.
                              cacheKey: 'media-${asset['media_id']}',
                              memCacheWidth: 520,
                              fit: BoxFit.contain,
                              fadeInDuration: const Duration(milliseconds: 180),
                              placeholder: (_, __) => ColoredBox(color: AppColors.surfaceSunken),
                              errorWidget: (_, __, ___) =>
                                  Icon(Icons.image_not_supported_outlined, color: AppColors.textHint)),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(5, 7, 0, 2),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${asset['title'] ?? ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textDark)),
                    const SizedBox(height: 3),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
                      child: Text(label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg)),
                    ),
                  ]),
                ),
                SizedBox(
                  width: 34,
                  height: 40,
                  child: IconButton(
                      tooltip: 'Remove',
                      padding: EdgeInsets.zero,
                      onPressed: onRemove,
                      icon: Icon(Icons.close_rounded, size: 17, color: AppColors.textHint)),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _VideoFace extends StatelessWidget {
  final bool ready, failed;
  final int seconds;
  const _VideoFace({required this.ready, required this.failed, required this.seconds});

  @override
  Widget build(BuildContext context) {
    if (!ready) {
      return ColoredBox(
        color: AppColors.surfaceSunken,
        child: Center(
          child: failed
              ? Icon(Icons.videocam_off_rounded, size: 30, color: AppColors.textHint)
              : SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 3, color: AppColors.accent)),
        ),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [AppColors.accentLight, AppColors.shell])),
      child: Stack(children: [
        Center(
            child: CircleAvatar(
                radius: 23, backgroundColor: Colors.white, child: Icon(Icons.play_arrow_rounded, size: 29, color: AppColors.shell))),
        Positioned(
            right: 9,
            bottom: 7,
            child: Text('${seconds}s',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white))),
      ]),
    );
  }
}

class _ScriptCard extends StatefulWidget {
  final Map<String, dynamic> script;
  final VoidCallback onVideo, onRemove;
  const _ScriptCard({super.key, required this.script, required this.onVideo, required this.onRemove});

  @override
  State<_ScriptCard> createState() => _ScriptCardState();
}

class _ScriptCardState extends State<_ScriptCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final s = widget.script;
    final p = Map<String, dynamic>.from(s['parsed_content'] as Map? ?? {});
    final scenes = [for (final x in (p['scenes'] as List? ?? [])) Map<String, dynamic>.from(x as Map)];
    final hook = (p['hook'] as String?) ?? '';
    final body = TextStyle(fontSize: 13.5, height: 1.45, fontWeight: FontWeight.w500, color: AppColors.textSub);

    void copy() {
      Clipboard.setData(ClipboardData(
          text: [
        if (hook.isNotEmpty) 'Opening: $hook',
        for (final x in scenes) '[${x['time']}] ${x['visual']}\nSay: ${x['voiceover']}',
        if (p['cta'] != null) 'End with: ${p['cta']}',
        if (p['caption'] != null) 'Caption: ${p['caption']}',
      ].join('\n\n')));
      showNote(context, 'Script copied');
    }

    return ApexCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(hook.isEmpty ? '${s['title']}' : '“$hook”',
                  style: TextStyle(fontSize: 15, height: 1.35, fontWeight: FontWeight.w800, color: AppColors.textDark)),
              const SizedBox(height: 2),
              Text('${s['duration_seconds']} seconds · ${s['language']}',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: AppColors.textMuted)),
            ]),
          ),
          IconButton(
              tooltip: 'Remove', onPressed: widget.onRemove, icon: Icon(Icons.close_rounded, size: 18, color: AppColors.textHint)),
        ]),
        AnimatedSize(
          duration: Duration(milliseconds: reduceMotion(context) ? 0 : 260),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: !_open
              ? const SizedBox(width: double.infinity)
              : Column(children: [
                  for (final x in scenes)
                    Padding(
                      padding: const EdgeInsets.only(top: 11),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        SizedBox(
                            width: 58,
                            child: Text('${x['time'] ?? ''}',
                                style: TextStyle(fontSize: 12.5, height: 1.6, fontWeight: FontWeight.w700, color: AppColors.textMuted))),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${x['visual'] ?? ''}', style: body),
                            if ('${x['voiceover'] ?? ''}'.isNotEmpty)
                              Text('“${x['voiceover']}”',
                                  style: body.copyWith(color: AppColors.textDark, fontWeight: FontWeight.w600)),
                          ]),
                        ),
                      ]),
                    ),
                ]),
        ),
        const SizedBox(height: 11),
        Wrap(spacing: 8, runSpacing: 8, children: [
          ApexButton('Make a video', onTap: widget.onVideo),
          ApexButton(_open ? 'Hide' : 'Read it', kind: ApexButtonKind.quiet, onTap: () => setState(() => _open = !_open)),
          ApexButton('Copy', kind: ApexButtonKind.ghost, onTap: copy),
        ]),
      ]),
    );
  }
}
