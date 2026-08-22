import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import '../theme/app_theme.dart';
import '../widgets/neu_widgets.dart';
import '../widgets/business_switcher.dart';
import '../providers/app_provider.dart';
import '../services/api_service.dart';
import '../app_nav.dart';

class InsightsScreen extends StatefulWidget {
  const InsightsScreen({super.key});
  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen> {
  int _period = 1; // 0=7d, 1=30d, 2=90d
  static const _periodDays = [7, 30, 90];
  static const _periods = ['7d', '30d', '90d'];

  bool _loading = false;
  Map<String, dynamic>? _data;
  String? _error;
  String? _currentLocationId;

  Future<void> _fetch(String locationId) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await ApiService.getGbpInsights(
        locationId,
        days: _periodDays[_period],
      );
      if (mounted)
        setState(() {
          _data = result;
        });
    } catch (e) {
      if (mounted)
        setState(() {
          _error = e.toString().replaceAll('Exception: ', '');
        });
    } finally {
      if (mounted)
        setState(() {
          _loading = false;
        });
    }
  }

  void _changePeriod(int idx) {
    setState(() => _period = idx);
    if (_currentLocationId != null) _fetch(_currentLocationId!);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final loc = app.selectedLocation;
    final locId = loc?['id'] as String?;
    if (locId != null && locId != _currentLocationId && !_loading) {
      _currentLocationId = locId;
      Future.microtask(() => _fetch(locId));
    }

    return Scaffold(
      backgroundColor: AppColors.base,
      appBar: AppBar(
        backgroundColor: AppColors.base,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: AppColors.textDark,
            size: 18,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Insights',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: AppColors.textDark,
          ),
        ),
      ),
      bottomNavigationBar: persistentBottomNav(context, currentIndex: 0),
      body: RefreshIndicator(
        color: AppColors.accent,
        backgroundColor: AppColors.base,
        onRefresh: () async {
          if (_currentLocationId != null) await _fetch(_currentLocationId!);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Period selector
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  NeuInset(
                    borderRadius: 12,
                    padding: const EdgeInsets.all(3),
                    child: Row(
                      children: List.generate(_periods.length, (i) {
                        final active = i == _period;
                        return GestureDetector(
                          onTap: () => _changePeriod(i),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(9),
                              gradient: active
                                  ? const LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [
                                        Color(0xFF7D84E0),
                                        Color(0xFF6A72D8),
                                      ],
                                    )
                                  : null,
                              boxShadow: active
                                  ? [
                                      BoxShadow(
                                        color: AppColors.accent.withOpacity(
                                          0.4,
                                        ),
                                        blurRadius: 5,
                                        offset: const Offset(0, 2),
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Text(
                              _periods[i],
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: active
                                    ? Colors.white
                                    : AppColors.textFaint,
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              if (loc != null) ...[
                BusinessSwitcherChip(app: app),
                const SizedBox(height: 4),
              ],

              if (loc == null) ...[
                _emptyCard(
                  '📍',
                  'No location found',
                  'Add a location from the web dashboard first.',
                ),
              ] else if (loc['gbp_location_id'] == null) ...[
                _emptyCard(
                  '🔗',
                  'GBP not connected',
                  'Connect your Google Business Profile to see insights.',
                ),
              ] else if (_loading) ...[
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(40),
                    child: CircularProgressIndicator(
                      color: AppColors.accent,
                      strokeWidth: 2,
                    ),
                  ),
                ),
              ] else if (_error != null) ...[
                _emptyCard('⚠️', 'Could not load insights', _error!),
              ] else if (_data != null) ...[
                _buildContent(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent() {
    final summary = (_data!['summary'] as Map<String, dynamic>?) ?? {};
    final totalViews = (summary['total_views'] as num?)?.toInt() ?? 0;
    final totalSearches = (summary['total_searches'] as num?)?.toInt() ?? 0;
    final totalMapViews = (summary['total_map_views'] as num?)?.toInt() ?? 0;
    final totalCalls = (summary['total_calls'] as num?)?.toInt() ?? 0;
    final totalWebsite =
        (summary['total_website_clicks'] as num?)?.toInt() ?? 0;
    final totalDirections = (summary['total_directions'] as num?)?.toInt() ?? 0;

    // The backend has always computed these - a prior-period comparison, not
    // just a raw count - the web dashboard already shows them and this screen
    // simply never read the fields.
    final viewsChange = (summary['views_change_pct'] as num?)?.toInt() ?? 0;
    final searchesChange =
        (summary['searches_change_pct'] as num?)?.toInt() ?? 0;
    final callsChange = (summary['calls_change_pct'] as num?)?.toInt() ?? 0;
    final directionsChange =
        (summary['directions_change_pct'] as num?)?.toInt() ?? 0;

    // Build bar chart from daily view data
    final metrics = (_data!['metrics'] as List<dynamic>?) ?? [];
    final viewMetric = metrics
        .where((m) => (m['metric'] as String?)?.contains('SEARCH') == true)
        .toList();
    List<int> barData = [];
    if (viewMetric.isNotEmpty) {
      final daily = (viewMetric.first['daily'] as List<dynamic>?) ?? [];
      barData = daily
          .map<int>((d) => (d['value'] as num?)?.toInt() ?? 0)
          .toList();
      if (barData.length > 7) {
        final step = barData.length ~/ 7;
        barData = List.generate(7, (i) => barData[i * step]);
      }
    }
    if (barData.isEmpty) barData = List.filled(7, 0);
    final maxBar = barData.reduce((a, b) => a > b ? a : b);

    final searchPct = totalViews > 0
        ? ((totalSearches / totalViews) * 100).round()
        : 0;
    final mapPct = totalViews > 0 ? 100 - searchPct : 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Profile views card
        NeuCard(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          borderRadius: 24,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: AppColors.skyWash,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.visibility_rounded,
                      size: 14,
                      color: AppColors.sky,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'PROFILE VIEWS',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textFaint,
                      letterSpacing: 0.04,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    _fmt(totalViews),
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textDark,
                    ),
                  ),
                  const SizedBox(width: 10),
                  _changeChip(viewsChange),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 78,
                child: BarChart(
                  BarChartData(
                    borderData: FlBorderData(show: false),
                    gridData: const FlGridData(show: false),
                    titlesData: const FlTitlesData(show: false),
                    barTouchData: BarTouchData(enabled: false),
                    maxY: maxBar > 0 ? maxBar.toDouble() * 1.2 : 10,
                    barGroups: barData.asMap().entries.map((e) {
                      final isAccent = e.key >= barData.length - 2;
                      return BarChartGroupData(
                        x: e.key,
                        barRods: [
                          BarChartRodData(
                            toY: e.value.toDouble(),
                            width: 22,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(5),
                              bottom: Radius.circular(3),
                            ),
                            color: isAccent ? null : const Color(0xFFD2D7E2),
                            gradient: isAccent
                                ? const LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Color(0xFF7D84E0),
                                      Color(0xFF6A72D8),
                                    ],
                                  )
                                : null,
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        if (totalViews > 0) ...[
          const Text(
            'HOW CUSTOMERS FOUND YOU',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppColors.textMuted,
              letterSpacing: 0.04,
            ),
          ),
          const SizedBox(height: 10),
          _findRow(
            Icons.search_rounded,
            AppColors.accent,
            AppColors.accentWash,
            'Search discovery',
            'keyword & category search',
            _fmt(totalSearches),
            '$searchPct%',
            change: searchesChange,
          ),
          const SizedBox(height: 11),
          _findRow(
            Icons.map_rounded,
            AppColors.sky,
            AppColors.skyWash,
            'Maps views',
            'Google Maps listing',
            _fmt(totalMapViews),
            '$mapPct%',
          ),
          const SizedBox(height: 16),
        ],

        const Text(
          'CUSTOMER ACTIONS',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: AppColors.textMuted,
            letterSpacing: 0.04,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            _colorStat(
              Icons.call_rounded,
              'CALLS',
              _fmt(totalCalls),
              AppGradients.emerald,
              AppColors.green,
              change: callsChange,
            ),
            const SizedBox(width: 11),
            _colorStat(
              Icons.directions_rounded,
              'DIRECTIONS',
              _fmt(totalDirections),
              const LinearGradient(
                colors: [Color(0xFFFB7185), Color(0xFFE11D48)],
              ),
              const Color(0xFFE11D48),
              change: directionsChange,
            ),
            const SizedBox(width: 11),
            _colorStat(
              Icons.language_rounded,
              'WEBSITE',
              _fmt(totalWebsite),
              AppGradients.amber,
              AppColors.amber,
            ),
          ],
        ),
      ],
    );
  }

  /// A small up/down badge for a period-over-period change - green rising,
  /// red falling, muted when there is nothing to compare against yet.
  Widget _changeChip(int pct) {
    if (pct == 0) {
      return const Text(
        'No change',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: AppColors.textHint,
        ),
      );
    }
    final up = pct > 0;
    final color = up ? AppColors.green : AppColors.red;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            up ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
            size: 11,
            color: color,
          ),
          const SizedBox(width: 2),
          Text(
            '${pct.abs()}%',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  /// A metric tile on a saturated gradient - growth should be felt at a
  /// glance, not read out of a grey number, so every customer-action metric
  /// gets its own colour rather than the same neutral chip as everything else.
  Widget _colorStat(
    IconData icon,
    String label,
    String value,
    Gradient gradient,
    Color glow, {
    int? change,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.fromLTRB(13, 14, 13, 14),
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: BorderRadius.circular(18),
          boxShadow: AppShadows.glow(glow, blur: 12, offset: 5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 16, color: Colors.white.withValues(alpha: 0.9)),
            const SizedBox(height: 8),
            Text(
              value,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                color: Colors.white.withValues(alpha: 0.85),
                letterSpacing: 0.04,
              ),
            ),
            if (change != null && change != 0) ...[
              const SizedBox(height: 5),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    change > 0
                        ? Icons.arrow_upward_rounded
                        : Icons.arrow_downward_rounded,
                    size: 10,
                    color: Colors.white,
                  ),
                  Text(
                    '${change.abs()}%',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _fmt(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return n.toString();
  }

  Widget _emptyCard(String icon, String title, String sub) {
    return NeuCard(
      padding: const EdgeInsets.all(24),
      borderRadius: 20,
      child: Column(
        children: [
          Text(icon, style: const TextStyle(fontSize: 32)),
          const SizedBox(height: 8),
          Text(
            title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: AppColors.textMid,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            sub,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textFaint,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _findRow(
    IconData icon,
    Color color,
    Color wash,
    String title,
    String sub,
    String count,
    String pct, {
    int? change,
  }) {
    return NeuCard(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      borderRadius: 16,
      blurRadius: 11,
      offset: 5,
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: wash,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 17, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textMid,
                  ),
                ),
                Text(
                  sub,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: AppColors.textFaint,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                count,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textDark,
                ),
              ),
              Text(
                pct,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textFaint,
                ),
              ),
            ],
          ),
          if (change != null && change != 0) ...[
            const SizedBox(width: 8),
            _changeChip(change),
          ],
        ],
      ),
    );
  }
}
