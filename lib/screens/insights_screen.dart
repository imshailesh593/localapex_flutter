import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../providers/app_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../utils/insights_math.dart';
import '../utils/wire.dart';
import '../widgets/apex_widgets.dart';
import '../widgets/business_switcher.dart';
import 'connect_gbp_screen.dart';

/// How people find the business on Google, and what they do next.
class InsightsScreen extends StatefulWidget {
  const InsightsScreen({super.key});

  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen> {
  static const _days = [7, 30, 90];

  int _period = 1;
  Map<String, dynamic>? _data;
  String? _error;
  bool _loading = true;
  int? _bar;

  /// What the answer on screen, or on its way, is for. An answer to an older
  /// question is dropped, so tapping quickly never shows the wrong period.
  String? _asked;

  /// Periods already fetched, so going back to one is instant.
  final _seen = <String, Map<String, dynamic>>{};
  late final AppProvider _app;

  @override
  void initState() {
    super.initState();
    _app = context.read<AppProvider>()..addListener(_loadIfNeeded);
    _load();
  }

  @override
  void dispose() {
    _app.removeListener(_loadIfNeeded);
    super.dispose();
  }

  String? get _key {
    final loc = _app.selectedLocation;
    return loc == null || loc['gbp_location_id'] == null ? null : '${loc['id']}|${_days[_period]}';
  }

  void _loadIfNeeded() {
    if (mounted && _key != _asked) _load();
  }

  Future<void> _load({bool fresh = false}) async {
    final key = _asked = _key;
    if (key == null) {
      setState(() => _loading = false);
      return;
    }
    final known = fresh ? null : _seen[key];
    setState(() {
      _bar = null;
      _error = null;
      _data = known ?? (fresh ? _data : null);
      _loading = _data == null;
    });
    if (known != null) return;
    try {
      final result = await ApiService.getGbpInsights(key.split('|').first, days: _days[_period]);
      if (!mounted || _asked != key) return;
      setState(() {
        _data = _seen[key] = result;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || _asked != key) return;
      setState(() {
        _loading = false;
        if (_data == null) _error = errorText(e);
      });
      if (_data != null) showNote(context, errorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final loc = app.selectedLocation;

    return Scaffold(
      backgroundColor: AppColors.base,
      appBar: const ApexBar(),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          color: AppColors.accent,
          backgroundColor: AppColors.surface,
          onRefresh: () => _load(fresh: true),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 28),
            children: [
              const PageTitle('Insights'),
              const SizedBox(height: 5),
              Text('How people find you on Google, and what they do next.',
                  style: TextStyle(fontSize: 14, height: 1.45, fontWeight: FontWeight.w500, color: AppColors.textSub)),
              const SizedBox(height: 14),
              BusinessSwitcherChip(app: app),
              if (loc == null)
                EmptyNote(
                    icon: Icons.storefront_rounded,
                    title: 'Choose a business first',
                    body: 'Insights are for one business at a time.',
                    action: 'Choose a business',
                    onAction: () => showBusinessSwitcher(context, app))
              else if (loc['gbp_location_id'] == null)
                EmptyNote(
                    icon: Icons.link_rounded,
                    title: 'Connect Google first',
                    body: 'These numbers come from your Google listing.',
                    action: 'Connect Google',
                    onAction: () =>
                        Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const ConnectGBPScreen())))
              else ...[
                ApexSegments(
                    labels: const ['7 days', '30 days', '3 months'],
                    index: _period,
                    onChanged: (i) {
                      if (i == _period) return;
                      _period = i;
                      _load();
                    }),
                const SizedBox(height: 13),
                if (_loading)
                  ...const [LoadingBlock(270), LoadingBlock(130), LoadingBlock(190)]
                else if (_error != null)
                  EmptyNote(
                      icon: Icons.cloud_off_rounded,
                      title: 'Insights could not load',
                      body: _error!,
                      action: 'Try again',
                      onAction: () => _load(fresh: true))
                else if (_data != null)
                  ..._content(_data!),
              ],
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _content(Map<String, dynamic> data) {
    final s = Map<String, dynamic>.from(data['summary'] as Map? ?? {});
    final search = asInt(s['total_searches']);
    final total = asInt(s['total_views']);
    // Views are Search plus Maps. An older answer may not carry the Maps part.
    final maps = s['total_map_views'] == null ? (total - search).clamp(0, total) : asInt(s['total_map_views']);
    final split = shares(search, maps);
    final bars = viewsBars(data['metrics'] as List? ?? const [], periodDays: _days[_period]);
    final quiet = TextStyle(fontSize: 13, height: 1.4, fontWeight: FontWeight.w500, color: AppColors.textMuted);

    if (total == 0 && bars.isEmpty) {
      return [
        EmptyNote(
            icon: Icons.bar_chart_rounded,
            title: 'No views in this time',
            body: 'Google has not counted anyone seeing your listing in the last ${_days[_period]} days. '
                'Google is usually two or three days behind.'),
      ];
    }

    return [
      ApexCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Times your business was seen',
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
          const SizedBox(height: 4),
          Row(children: [
            Flexible(
                child: FittedBox(
                    fit: BoxFit.scaleDown, child: CountUp(total, key: ValueKey(_asked), style: AppText.display(46)))),
            const SizedBox(width: 11),
            _Trend(asInt(s['views_change_pct'])),
          ]),
          if (bars.isNotEmpty) ...[
            const SizedBox(height: 14),
            _Chart(
                key: ValueKey('bars$_asked'),
                bars: bars,
                selected: _bar,
                onSelect: (i) => setState(() => _bar = _bar == i ? null : i)),
            const SizedBox(height: 9),
            Text(
                _bar == null
                    ? (bars.first.from == bars.first.to ? 'Each bar is one day. Tap one to see it.' : 'Each bar is one week. Tap one to see it.')
                    : '${_range(bars[_bar!])}: ${grouped(bars[_bar!].views)} views',
                style: _bar == null ? quiet : quiet.copyWith(color: AppColors.textDark, fontWeight: FontWeight.w700)),
          ],
        ]),
      ),
      if (split != null) ...[
        const SizedBox(height: 18),
        const SectionLabel('Where they saw you'),
        ApexCard(
          child: Column(children: [
            _Share('Google Search', search, split.$1, AppColors.accent),
            const SizedBox(height: 15),
            _Share('Google Maps', maps, split.$2, AppColors.highlight),
          ]),
        ),
      ],
      const SizedBox(height: 18),
      const SectionLabel('What they did next'),
      ApexCard(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Column(children: [
          _Action(Icons.call_rounded, 'Called you', 'Taps on the Call button', asInt(s['total_calls']), asInt(s['calls_change_pct'])),
          Divider(height: 1, color: AppColors.border),
          _Action(Icons.directions_rounded, 'Asked for directions', 'They may be on their way',
              asInt(s['total_directions']), asInt(s['directions_change_pct'])),
          Divider(height: 1, color: AppColors.border),
          _Action(Icons.language_rounded, 'Opened your website', 'From your Google listing', asInt(s['total_website_clicks']), null),
        ]),
      ),
      const SizedBox(height: 12),
      Text('From Google, which is usually two or three days behind.', style: quiet),
    ];
  }

  static String _range(ViewsBar b) {
    final f = DateFormat('d MMM');
    return b.from == b.to ? DateFormat('EEEE d MMM').format(b.from) : '${f.format(b.from)} to ${f.format(b.to)}';
  }
}

/// More or less than earlier in the same period, in words.
class _Trend extends StatelessWidget {
  final int pct;
  const _Trend(this.pct);

  @override
  Widget build(BuildContext context) {
    if (pct == 0) return const SizedBox.shrink();
    final up = pct > 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: up ? AppColors.greenWash : AppColors.redWash, borderRadius: BorderRadius.circular(8)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(up ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
            size: 14, color: up ? AppColors.greenDark : AppColors.red),
        const SizedBox(width: 3),
        Text('${pct.abs()}% ${up ? 'more' : 'fewer'}',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: up ? AppColors.greenDark : AppColors.red)),
      ]),
    );
  }
}

class _Chart extends StatelessWidget {
  final List<ViewsBar> bars;
  final int? selected;
  final ValueChanged<int> onSelect;
  const _Chart({super.key, required this.bars, required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final top = bars.map((b) => b.views).reduce((a, b) => a > b ? a : b);
    final daily = bars.first.from == bars.first.to;
    final many = bars.length > 8;
    final still = reduceMotion(context);

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: still ? 1 : 0, end: 1),
      duration: const Duration(milliseconds: 620),
      curve: Curves.easeOutCubic,
      builder: (context, grow, _) => Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (final (i, b) in bars.indexed)
          Expanded(
            child: Semantics(
              button: true,
              label: '${DateFormat('d MMMM').format(b.from)}, ${b.views} views',
              excludeSemantics: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onSelect(i),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (!many)
                    FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(grouped(b.views), style: AppText.display(15, weight: 800, color: AppColors.textSub))),
                  const SizedBox(height: 4),
                  Container(
                    height: top == 0 ? 3 : (132 * b.views / top * grow).clamp(3, 132),
                    margin: EdgeInsets.symmetric(horizontal: many ? 2.5 : 4.5),
                    decoration: BoxDecoration(
                        color: selected == i || (selected == null && i == bars.length - 1)
                            ? AppColors.highlight
                            : AppColors.accent,
                        borderRadius: BorderRadius.circular(many ? 5 : 8)),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 17,
                    // With twelve weeks there is room for every third date.
                    child: many && i % 3 != 0
                        ? null
                        : OverflowBox(
                            maxWidth: 60,
                            child: Text(DateFormat(daily ? 'EEE' : 'd MMM').format(b.from),
                                maxLines: 1,
                                textScaler: TextScaler.noScaling,
                                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textMuted))),
                  ),
                ]),
              ),
            ),
          ),
      ]),
    );
  }
}

class _Share extends StatelessWidget {
  final String label;
  final int views, percent;
  final Color color;
  const _Share(this.label, this.views, this.percent, this.color);

  @override
  Widget build(BuildContext context) => Column(children: [
        Row(children: [
          Expanded(
            child: Text(label, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: AppColors.textDark)),
          ),
          Text('${grouped(views)} views',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.textMuted)),
          const SizedBox(width: 10),
          SizedBox(
              width: 47,
              child: Text('$percent%', textAlign: TextAlign.right, style: AppText.display(22, weight: 800))),
        ]),
        const SizedBox(height: 7),
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: percent / 100),
            duration: Duration(milliseconds: reduceMotion(context) ? 0 : 700),
            curve: Curves.easeOutCubic,
            builder: (_, v, __) =>
                LinearProgressIndicator(value: v, minHeight: 9, color: color, backgroundColor: AppColors.surfaceSunken),
          ),
        ),
      ]);
}

class _Action extends StatelessWidget {
  final IconData icon;
  final String title, detail;
  final int count;
  final int? change;
  const _Action(this.icon, this.title, this.detail, this.count, this.change);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [
          Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: AppColors.accentWash, borderRadius: BorderRadius.circular(13)),
              child: Icon(icon, size: 20, color: AppColors.accent)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: AppColors.textDark)),
              Text(detail, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: AppColors.textMuted)),
            ]),
          ),
          const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            CountUp(count, style: AppText.display(27, weight: 800)),
            if (change != null && change != 0)
              Text('${change! > 0 ? '+' : '−'}${change!.abs()}%',
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: change! > 0 ? AppColors.greenDark : AppColors.red)),
          ]),
        ]),
      );
}
