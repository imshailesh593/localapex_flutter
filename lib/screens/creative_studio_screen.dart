import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../providers/app_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../utils/wire.dart';
import '../widgets/neu_widgets.dart';
import '../widgets/upgrade_prompt.dart';
import 'plan_screen.dart';

class CreativeStudioScreen extends StatefulWidget {
  const CreativeStudioScreen({super.key});

  @override
  State<CreativeStudioScreen> createState() => _CreativeStudioScreenState();
}

class _CreativeStudioScreenState extends State<CreativeStudioScreen> {
  int _tab = 0; // 0 = Graphics, 1 = Scripts, 2 = Video Add-on
  bool _loading = true;
  bool _submitting = false;
  String? _error;
  List<dynamic> _assets = [];
  Map<String, dynamic> _quotas = {};
  Map<String, dynamic>? _businessContext;
  List<dynamic> _suggestions = [];

  // Graphics form
  String _gFormat = 'social_post';
  String _gAspect = '1:1';
  String _gStyle = 'Modern clean commercial design';
  final _gTitleCtrl = TextEditingController();
  final _gPromptCtrl = TextEditingController();
  final _gCtaCtrl = TextEditingController();

  // Scripts form
  String _sFormat = 'instagram_reel';
  int _sDuration = 30;
  String _sLanguage = 'English';
  String _sTone = 'energetic and trustworthy';
  final _sTitleCtrl = TextEditingController();
  final _sGoalCtrl = TextEditingController();
  final _sOfferCtrl = TextEditingController();
  final _sCtaCtrl = TextEditingController();

  // Video addon form
  String _vAspect = '9:16';
  int _vDuration = 8;
  String? _vScriptId;
  final _vTitleCtrl = TextEditingController();
  final _vPromptCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _gTitleCtrl.dispose();
    _gPromptCtrl.dispose();
    _gCtaCtrl.dispose();
    _sTitleCtrl.dispose();
    _sGoalCtrl.dispose();
    _sOfferCtrl.dispose();
    _sCtaCtrl.dispose();
    _vTitleCtrl.dispose();
    _vPromptCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final locId = context.read<AppProvider>().selectedLocation?['id'] as String?;
    setState(() => _error = null);
    try {
      final results = await Future.wait([
        ApiService.getCreatives(locationId: locId),
        ApiService.getCreativeSuggestions(locationId: locId).catchError((_) => <String, dynamic>{}),
      ]);
      final res = results[0];
      final sug = results[1];
      if (!mounted) return;
      setState(() {
        _assets = (res['assets'] as List?) ?? [];
        _quotas = (res['quotas'] as Map<String, dynamic>?) ?? {};
        _businessContext = sug['business_context'] as Map<String, dynamic>?;
        _suggestions = (sug['suggestions'] as List?) ?? [];
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  void _applySuggestion(Map<String, dynamic> s, {required bool forVideo}) {
    if (forVideo) {
      _sTitleCtrl.text = (s['title'] as String? ?? '');
      _sGoalCtrl.text = (s['video_goal'] as String? ?? '');
      _sCtaCtrl.text = (s['call_to_action'] as String? ?? '');
      final lang = _businessContext?['preferred_language'] as String?;
      if (lang != null && ['English', 'Hindi', 'Hinglish', 'Marathi'].contains(lang)) {
        _sLanguage = lang;
      }
      setState(() => _tab = 1);
    } else {
      _gFormat = (s['graphic_format'] as String?) ?? 'social_post';
      _gStyle = (s['graphic_style'] as String?) ?? _gStyle;
      _gTitleCtrl.text = (s['title'] as String? ?? '');
      _gPromptCtrl.text = (s['graphic_prompt'] as String? ?? '');
      _gCtaCtrl.text = (s['call_to_action'] as String? ?? '');
      setState(() => _tab = 0);
    }
  }

  Future<void> _showBusinessBriefSheet() async {
    final locId = context.read<AppProvider>().selectedLocation?['id'] as String?;
    if (locId == null) return;

    final catCtrl = TextEditingController(text: (_businessContext?['category'] as String?) ?? '');
    final offerCtrl = TextEditingController(text: (_businessContext?['key_offer'] as String?) ?? '');
    final tagCtrl = TextEditingController(text: (_businessContext?['tagline'] as String?) ?? '');
    String lang = (_businessContext?['preferred_language'] as String?) ?? 'English';

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Business Creative Info', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.textDark)),
              const SizedBox(height: 4),
              const Text(
                'We use your Google Business Profile + these details to tailor every graphic & video.',
                style: TextStyle(fontSize: 12, color: AppColors.textMuted),
              ),
              const SizedBox(height: 14),
              TextField(controller: catCtrl, decoration: const InputDecoration(labelText: 'Business Category (e.g. Restaurant, Salon)', isDense: true)),
              const SizedBox(height: 10),
              TextField(controller: offerCtrl, decoration: const InputDecoration(labelText: 'Key Offer / Specialty (e.g. 20% off weekend brunch)', isDense: true)),
              const SizedBox(height: 10),
              TextField(controller: tagCtrl, decoration: const InputDecoration(labelText: 'Tagline (optional)', isDense: true)),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: ['English', 'Hindi', 'Hinglish', 'Marathi'].contains(lang) ? lang : 'English',
                decoration: const InputDecoration(labelText: 'Preferred Language', isDense: true),
                items: const ['English', 'Hindi', 'Hinglish', 'Marathi']
                    .map((l) => DropdownMenuItem(value: l, child: Text(l)))
                    .toList(),
                onChanged: (v) => setSheet(() => lang = v ?? 'English'),
              ),
              const SizedBox(height: 16),
              NeuButton(
                label: 'Save & Update Suggestions',
                onTap: () async {
                  await ApiService.saveCreativeContext({
                    'location_id': locId,
                    'category': catCtrl.text.trim(),
                    'key_offer': offerCtrl.text.trim(),
                    'tagline': tagCtrl.text.trim(),
                    'preferred_language': lang,
                  });
                  if (ctx.mounted) Navigator.pop(ctx, true);
                },
              ),
            ],
          ),
        ),
      ),
    );

    if (saved == true) {
      await _load();
    }
  }

  void _snack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? AppColors.red : AppColors.green,
      ),
    );
  }

  Future<void> _generateGraphic() async {
    final locId = context.read<AppProvider>().selectedLocation?['id'] as String?;
    if (locId == null) {
      _snack('Please select a business first.', isError: true);
      return;
    }
    if (_gPromptCtrl.text.trim().isEmpty) {
      _snack('Describe what the graphic should show.', isError: true);
      return;
    }
    setState(() => _submitting = true);
    try {
      await ApiService.generateGraphic({
        'location_id': locId,
        if (_gTitleCtrl.text.trim().isNotEmpty) 'title': _gTitleCtrl.text.trim(),
        'prompt': _gPromptCtrl.text.trim(),
        'format': _gFormat,
        'style': _gStyle,
        'aspect_ratio': _gAspect,
        if (_gCtaCtrl.text.trim().isNotEmpty) 'call_to_action': _gCtaCtrl.text.trim(),
      });
      _gTitleCtrl.clear();
      _gPromptCtrl.clear();
      _gCtaCtrl.clear();
      _snack('Graphic generated and saved to Media Manager.');
      await _load();
    } catch (e) {
      _snack(e.toString().replaceAll('Exception: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _generateScript() async {
    final locId = context.read<AppProvider>().selectedLocation?['id'] as String?;
    if (locId == null) {
      _snack('Please select a business first.', isError: true);
      return;
    }
    if (_sGoalCtrl.text.trim().isEmpty) {
      _snack('Enter your campaign goal or topic.', isError: true);
      return;
    }
    setState(() => _submitting = true);
    try {
      await ApiService.generateVideoScript({
        'location_id': locId,
        if (_sTitleCtrl.text.trim().isNotEmpty) 'title': _sTitleCtrl.text.trim(),
        'goal': _sGoalCtrl.text.trim(),
        'format': _sFormat,
        'duration_seconds': _sDuration,
        'tone': _sTone,
        'language': _sLanguage,
        if (_sOfferCtrl.text.trim().isNotEmpty) 'offer': _sOfferCtrl.text.trim(),
        if (_sCtaCtrl.text.trim().isNotEmpty) 'call_to_action': _sCtaCtrl.text.trim(),
      });
      _sTitleCtrl.clear();
      _sGoalCtrl.clear();
      _sOfferCtrl.clear();
      _sCtaCtrl.clear();
      _snack('Promotional video script generated.');
      await _load();
    } catch (e) {
      _snack(e.toString().replaceAll('Exception: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _queueVideo() async {
    final locId = context.read<AppProvider>().selectedLocation?['id'] as String?;
    if (locId == null) {
      _snack('Please select a business first.', isError: true);
      return;
    }
    if (_vTitleCtrl.text.trim().isEmpty || _vPromptCtrl.text.trim().isEmpty) {
      _snack('Title and video brief are required.', isError: true);
      return;
    }
    setState(() => _submitting = true);
    try {
      await ApiService.requestVideoGeneration({
        'location_id': locId,
        'title': _vTitleCtrl.text.trim(),
        'prompt': _vPromptCtrl.text.trim(),
        if (_vScriptId != null) 'script_asset_id': _vScriptId,
        'aspect_ratio': _vAspect,
        'duration_seconds': _vDuration,
      });
      _vTitleCtrl.clear();
      _vPromptCtrl.clear();
      _vScriptId = null;
      _snack('Video is being made. It usually takes a few minutes.');
      await _load();
    } catch (e) {
      _snack(e.toString().replaceAll('Exception: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _deleteAsset(String id) async {
    try {
      await ApiService.deleteCreative(id);
      await _load();
    } catch (e) {
      _snack(e.toString().replaceAll('Exception: ', ''), isError: true);
    }
  }

  void _openPlans() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PlanScreen()),
    ).then((_) => _load());
  }

  String _fmtLimit(dynamic n) {
    final v = asInt(n);
    return v >= 9999 ? '∞' : '$v';
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final loc = app.selectedLocation;
    final videoCredits = asInt(_quotas['video_credits']);
    final graphicsEnabled = _quotas['graphic_generation'] == true || app.hasFeature('graphic_generation');
    final scriptsEnabled = _quotas['video_scripts'] == true || app.hasFeature('video_scripts');

    final graphics = _assets.where((a) => a['type'] == 'graphic').toList();
    final scripts = _assets.where((a) => a['type'] == 'video_script').toList();
    final videos = _assets.where((a) => a['type'] == 'video').toList();

    return NeuScaffold(
      scrollable: false,
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 8, 22, 32),
          children: [
            // Header
            Row(
              children: [
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: NeuCard(
                    padding: const EdgeInsets.all(10),
                    borderRadius: 13,
                    child: const Icon(Icons.arrow_back_ios_rounded, size: 18, color: AppColors.textMuted),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Creative Studio',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.textDark),
                      ),
                      if (loc != null)
                        Text(
                          loc['store_name'] as String? ?? '',
                          style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: _openPlans,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: AppColors.accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '$videoCredits credits',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.accent),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Quota summary
            if (_quotas.isNotEmpty) ...[
              Row(
                children: [
                  Expanded(
                    child: NeuCard(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('AI Graphics', style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
                          const SizedBox(height: 4),
                          Text(
                            '${asInt(_quotas['graphics_used'])} / ${_fmtLimit(_quotas['graphics_limit'])}',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textDark),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: NeuCard(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Video Scripts', style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
                          const SizedBox(height: 4),
                          Text(
                            '${asInt(_quotas['scripts_used'])} / ${_fmtLimit(_quotas['scripts_limit'])}',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textDark),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GestureDetector(
                      onTap: _openPlans,
                      child: NeuCard(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Video Add-on', style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
                            const SizedBox(height: 4),
                            Text(
                              '$videoCredits cr',
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.accent),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
            ],

            // Business Info & Upcoming Festival / Event Suggestions
            if (!_loading && _error == null && _businessContext != null) ...[
              NeuCard(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Text('Business Brief', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.textDark)),
                              if (_businessContext!['gbp_connected'] == true) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(color: AppColors.greenWash, borderRadius: BorderRadius.circular(8)),
                                  child: const Text('GBP Synced', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: AppColors.green)),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _businessContext!['needs_info'] == true
                                ? 'Add your specialty or offer for smarter graphics & videos'
                                : '${_businessContext!['category']} · ${(_businessContext!['key_offer'] ?? '').toString().isNotEmpty ? _businessContext!['key_offer'] : 'Ready to generate'}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: _showBusinessBriefSheet,
                      child: Text(_businessContext!['needs_info'] == true ? 'Add Info' : 'Edit'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],

            if (!_loading && _error == null && _suggestions.isNotEmpty) ...[
              const FieldLabel('RECOMMENDED FOR YOU'),
              SizedBox(
                height: 146,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _suggestions.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (_, idx) {
                    final s = Map<String, dynamic>.from(_suggestions[idx] as Map);
                    final isFestival = s['kind'] == 'festival';
                    return SizedBox(
                      width: 264,
                      child: NeuCard(
                        padding: const EdgeInsets.all(13),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: isFestival ? AppColors.amberWash : AppColors.accentWash,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    s['badge'] as String? ?? 'Suggested',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: isFestival ? AppColors.amber : AppColors.accent,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  s['title'] as String? ?? '',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: AppColors.textDark),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  s['subtitle'] as String? ?? '',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                                ),
                              ],
                            ),
                            Row(
                              children: [
                                Expanded(
                                  child: GestureDetector(
                                    onTap: () => _applySuggestion(s, forVideo: false),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(vertical: 6),
                                      decoration: BoxDecoration(
                                        color: AppColors.accentWash,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Text(
                                        'Make Graphic',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.accent),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: GestureDetector(
                                    onTap: () => _applySuggestion(s, forVideo: true),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(vertical: 6),
                                      decoration: BoxDecoration(
                                        color: AppColors.surfaceSunken,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: AppColors.border),
                                      ),
                                      child: const Text(
                                        'Promo Script',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textDark),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Segmented Tabs
            NeuInset(
              padding: const EdgeInsets.all(4),
              borderRadius: 14,
              child: Row(
                children: [
                  for (final entry in [(0, 'Graphics'), (1, 'Scripts'), (2, 'Video Add-on')])
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _tab = entry.$1),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: _tab == entry.$1 ? Colors.white : Colors.transparent,
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Text(
                            entry.$2,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: _tab == entry.$1 ? FontWeight.w700 : FontWeight.w500,
                              color: _tab == entry.$1 ? AppColors.textDark : AppColors.textMuted,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            if (_loading)
              const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()))
            else if (_error != null)
              NeuCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const Icon(Icons.cloud_off_rounded, size: 32, color: AppColors.textMuted),
                    const SizedBox(height: 10),
                    const Text('Creative Studio unavailable', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textDark)),
                    const SizedBox(height: 4),
                    Text(_error!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                    const SizedBox(height: 14),
                    NeuButton(label: 'Retry', onTap: _load),
                  ],
                ),
              )
            else if (_tab == 0)
              _buildGraphicsTab(graphicsEnabled, graphics)
            else if (_tab == 1)
              _buildScriptsTab(scriptsEnabled, scripts)
            else
              _buildVideosTab(videoCredits, videos),
          ],
        ),
      ),
    );
  }

  Widget _buildGraphicsTab(bool enabled, List<dynamic> graphics) {
    if (!enabled) {
      return UpgradePrompt(
        icon: Icons.auto_awesome_rounded,
        title: 'AI Business Graphics',
        body: 'Generate branded offer banners, festival posts, and GBP creatives automatically.',
        plan: 'Growth',
        price: '₹399/mo',
        onUpgrade: _openPlans,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        NeuCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const FieldLabel('CREATE BUSINESS GRAPHIC'),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _gFormat,
                      decoration: const InputDecoration(labelText: 'Format', isDense: true),
                      items: const [
                        DropdownMenuItem(value: 'social_post', child: Text('Social Post')),
                        DropdownMenuItem(value: 'offer_banner', child: Text('Offer Banner')),
                        DropdownMenuItem(value: 'festival_post', child: Text('Festival Post')),
                        DropdownMenuItem(value: 'gbp_update', child: Text('GBP Update')),
                      ],
                      onChanged: (v) => setState(() => _gFormat = v ?? 'social_post'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _gAspect,
                      decoration: const InputDecoration(labelText: 'Ratio', isDense: true),
                      items: const [
                        DropdownMenuItem(value: '1:1', child: Text('1:1 Square')),
                        DropdownMenuItem(value: '4:5', child: Text('4:5 Portrait')),
                        DropdownMenuItem(value: '9:16', child: Text('9:16 Story')),
                        DropdownMenuItem(value: '16:9', child: Text('16:9 Banner')),
                      ],
                      onChanged: (v) => setState(() => _gAspect = v ?? '1:1'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _gStyle,
                decoration: const InputDecoration(labelText: 'Style', isDense: true),
                items: const [
                  'Modern clean commercial design',
                  'Vibrant festive Indian retail',
                  'Warm inviting hospitality',
                  'Minimalist luxury studio',
                  'Bold high-contrast sale poster',
                ].map((s) => DropdownMenuItem(value: s, child: Text(s, overflow: TextOverflow.ellipsis))).toList(),
                onChanged: (v) => setState(() => _gStyle = v ?? _gStyle),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _gTitleCtrl,
                decoration: const InputDecoration(labelText: 'Title (optional)', isDense: true),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _gPromptCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'What should the graphic show?',
                  hintText: 'e.g. Flat 20% off on all weekend combos',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _gCtaCtrl,
                decoration: const InputDecoration(labelText: 'Call to action (optional)', isDense: true),
              ),
              const SizedBox(height: 14),
              NeuButton(
                label: _submitting ? 'Generating…' : 'Generate Graphic',
                onTap: _submitting ? null : _generateGraphic,
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const FieldLabel('GENERATED GRAPHICS'),
        if (graphics.isEmpty)
          const NeuCard(
            padding: EdgeInsets.all(20),
            child: Center(child: Text('No graphics generated yet.', style: TextStyle(color: AppColors.textMuted))),
          )
        else
          ...graphics.map((g) {
            final url = g['image_url'] as String?;
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: NeuCard(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (url != null)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: CachedNetworkImage(
                          imageUrl: url,
                          height: 220,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      ),
                    const SizedBox(height: 10),
                    Text(g['title'] as String? ?? 'Graphic', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                    const SizedBox(height: 4),
                    Text(g['prompt'] as String? ?? '', style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (url != null)
                          TextButton(
                            onPressed: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
                            child: const Text('Open / Save'),
                          ),
                        TextButton(
                          onPressed: () => _deleteAsset(g['id'] as String),
                          child: const Text('Delete', style: TextStyle(color: AppColors.red)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildScriptsTab(bool enabled, List<dynamic> scripts) {
    if (!enabled) {
      return UpgradePrompt(
        icon: Icons.movie_creation_rounded,
        title: 'Promo Video Script Generator',
        body: 'Generate scene-by-scene promotional video scripts with hooks, voiceovers, and captions.',
        plan: 'Growth',
        price: '₹399/mo',
        onUpgrade: _openPlans,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        NeuCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const FieldLabel('GENERATE PROMO VIDEO SCRIPT'),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _sFormat,
                      decoration: const InputDecoration(labelText: 'Platform', isDense: true),
                      items: const [
                        DropdownMenuItem(value: 'instagram_reel', child: Text('Instagram Reel')),
                        DropdownMenuItem(value: 'youtube_short', child: Text('YouTube Short')),
                        DropdownMenuItem(value: 'whatsapp_status', child: Text('WhatsApp Status')),
                        DropdownMenuItem(value: 'gbp_promo', child: Text('GBP Promo')),
                      ],
                      onChanged: (v) => setState(() => _sFormat = v ?? 'instagram_reel'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: _sDuration,
                      decoration: const InputDecoration(labelText: 'Duration', isDense: true),
                      items: const [15, 30, 45, 60]
                          .map((d) => DropdownMenuItem(value: d, child: Text('${d}s')))
                          .toList(),
                      onChanged: (v) => setState(() => _sDuration = v ?? 30),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _sLanguage,
                      decoration: const InputDecoration(labelText: 'Language', isDense: true),
                      items: const ['English', 'Hindi', 'Hinglish', 'Marathi']
                          .map((l) => DropdownMenuItem(value: l, child: Text(l)))
                          .toList(),
                      onChanged: (v) => setState(() => _sLanguage = v ?? 'English'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _sTone,
                      decoration: const InputDecoration(labelText: 'Tone', isDense: true),
                      items: const [
                        DropdownMenuItem(value: 'energetic and trustworthy', child: Text('Energetic')),
                        DropdownMenuItem(value: 'warm and friendly', child: Text('Friendly')),
                        DropdownMenuItem(value: 'luxury and refined', child: Text('Luxury')),
                        DropdownMenuItem(value: 'urgent promotional', child: Text('Urgent Promo')),
                      ],
                      onChanged: (v) => setState(() => _sTone = v ?? 'energetic and trustworthy'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(controller: _sTitleCtrl, decoration: const InputDecoration(labelText: 'Title (optional)', isDense: true)),
              const SizedBox(height: 10),
              TextField(
                controller: _sGoalCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Campaign goal / topic',
                  hintText: 'e.g. Promote our weekend brunch special',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              TextField(controller: _sOfferCtrl, decoration: const InputDecoration(labelText: 'Offer / Hook (optional)', isDense: true)),
              const SizedBox(height: 10),
              TextField(controller: _sCtaCtrl, decoration: const InputDecoration(labelText: 'Call to action (optional)', isDense: true)),
              const SizedBox(height: 14),
              NeuButton(
                label: _submitting ? 'Writing script…' : 'Generate Promo Script',
                onTap: _submitting ? null : _generateScript,
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const FieldLabel('GENERATED SCRIPTS'),
        if (scripts.isEmpty)
          const NeuCard(
            padding: EdgeInsets.all(20),
            child: Center(child: Text('No promo scripts generated yet.', style: TextStyle(color: AppColors.textMuted))),
          )
        else
          ...scripts.map((s) {
            final p = (s['parsed_content'] as Map<String, dynamic>?) ?? {};
            final scenes = (p['scenes'] as List?) ?? [];
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: NeuCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s['title'] as String? ?? 'Script', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                    const SizedBox(height: 2),
                    Text(
                      '${(s['format'] ?? '').toString().replaceAll('_', ' ')} · ${s['duration_seconds']}s · ${s['language']}',
                      style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                    ),
                    if ((p['hook'] ?? '').toString().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.amber.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text('HOOK: ${p['hook']}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                      ),
                    ],
                    const SizedBox(height: 8),
                    for (final sc in scenes)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: NeuInset(
                          padding: const EdgeInsets.all(10),
                          borderRadius: 10,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${sc['time'] ?? ''}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.accent)),
                              Text('Visual: ${sc['visual'] ?? ''}', style: const TextStyle(fontSize: 12)),
                              Text('Voiceover: ${sc['voiceover'] ?? ''}', style: const TextStyle(fontSize: 12)),
                            ],
                          ),
                        ),
                      ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        TextButton(
                          onPressed: () {
                            final text = [
                              s['title'],
                              if (p['hook'] != null) 'HOOK: ${p['hook']}',
                              ...scenes.map((sc) => '[${sc['time']}] ${sc['visual']} — "${sc['voiceover']}"'),
                              if (p['cta'] != null) 'CTA: ${p['cta']}',
                            ].join('\n');
                            Clipboard.setData(ClipboardData(text: text));
                            _snack('Script copied.');
                          },
                          child: const Text('Copy'),
                        ),
                        TextButton(
                          onPressed: () {
                            _vTitleCtrl.text = (s['title'] as String? ?? 'Promo Video').replaceAll('Promo Script', 'Promo Video');
                            _vPromptCtrl.text = scenes.map((sc) => '[${sc['time']}] ${sc['visual']} — "${sc['voiceover']}"').join('\n');
                            // One credit buys a clip of up to 8 seconds,
                            // so a 30s script is condensed, not matched.
                            _vDuration = 8;
                            _vScriptId = s['id'] as String?;
                            setState(() => _tab = 2);
                          },
                          child: const Text('Make Video (1 Credit)', style: TextStyle(color: AppColors.accent, fontWeight: FontWeight.w700)),
                        ),
                        TextButton(
                          onPressed: () => _deleteAsset(s['id'] as String),
                          child: const Text('Delete', style: TextStyle(color: AppColors.red)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildVideosTab(int credits, List<dynamic> videos) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (credits < 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: NeuCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('0 Video Generation Credits', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                  const SizedBox(height: 4),
                  const Text(
                    'Video generation is a credit-based add-on. Purchase a Video Credit Pack to queue promotional videos.',
                    style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                  ),
                  const SizedBox(height: 10),
                  NeuButton(label: 'Buy Video Credit Pack', onTap: _openPlans),
                ],
              ),
            ),
          ),
        NeuCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const FieldLabel('QUEUE PROMO VIDEO (1 CREDIT)'),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _vAspect,
                      decoration: const InputDecoration(labelText: 'Aspect Ratio', isDense: true),
                      items: const [
                        DropdownMenuItem(value: '9:16', child: Text('9:16 Vertical')),
                        DropdownMenuItem(value: '16:9', child: Text('16:9 Landscape')),
                      ],
                      onChanged: (v) => setState(() => _vAspect = v ?? '9:16'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: _vDuration,
                      decoration: const InputDecoration(labelText: 'Duration', isDense: true),
                      items: const [5, 8]
                          .map((d) => DropdownMenuItem(value: d, child: Text('$d seconds')))
                          .toList(),
                      onChanged: (v) => setState(() => _vDuration = v ?? 8),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(controller: _vTitleCtrl, decoration: const InputDecoration(labelText: 'Video Title', isDense: true)),
              const SizedBox(height: 10),
              TextField(
                controller: _vPromptCtrl,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Video Brief / Script',
                  hintText: 'Describe what the video should show…',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Videos are made with AI and take a few minutes. If one can\'t be made, your credit is returned.',
                style: TextStyle(fontSize: 11, color: AppColors.textMuted),
              ),
              const SizedBox(height: 14),
              NeuButton(
                label: _submitting ? 'Submitting…' : 'Make Video (1 Credit)',
                onTap: (_submitting || credits < 1) ? null : _queueVideo,
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const FieldLabel('VIDEO GENERATION JOBS'),
        if (videos.isEmpty)
          const NeuCard(
            padding: EdgeInsets.all(20),
            child: Center(child: Text('No video jobs queued yet.', style: TextStyle(color: AppColors.textMuted))),
          )
        else
          ...videos.map((v) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: NeuCard(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(v['title'] as String? ?? 'Video', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                            const SizedBox(height: 4),
                            Text(
                              '${v['aspect_ratio']} · ${v['duration_seconds']}s · ${_videoStatus(v['status'] as String?)}',
                              style: TextStyle(
                                fontSize: 11,
                                color: v['status'] == 'failed' ? AppColors.red : AppColors.amber,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (v['video_url'] is String)
                        IconButton(
                          tooltip: 'Watch or download',
                          icon: const Icon(Icons.play_circle_outline, color: AppColors.accent),
                          onPressed: () => launchUrl(Uri.parse(v['video_url'] as String), mode: LaunchMode.externalApplication),
                        ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, color: AppColors.red),
                        onPressed: () => _deleteAsset(v['id'] as String),
                      ),
                    ],
                  ),
                ),
              )),
      ],
    );
  }

  static String _videoStatus(String? status) {
    switch (status) {
      case 'processing':
        return 'MAKING…';
      case 'completed':
        return 'READY';
      case 'failed':
        return 'FAILED · CREDIT RETURNED';
      default:
        return 'WAITING';
    }
  }
}
