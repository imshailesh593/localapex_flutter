import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme/app_theme.dart';
import '../utils/wire.dart';
import '../widgets/apex_widgets.dart';
import '../widgets/neu_widgets.dart';
import '../widgets/business_switcher.dart';
import '../providers/app_provider.dart';
import '../services/api_service.dart';
import '../widgets/upgrade_prompt.dart';
import 'plan_screen.dart';
import 'find_competitors_screen.dart';
import 'business_audit_screen.dart';
import 'review_requests_screen.dart';

// Bayesian prior: a 5.0 from three people should not outrank a 4.8 from three
// hundred. Few reviews pull toward the prior mean; many let the rating speak.
// Mirrors frontend/src/lib/localRank.ts exactly - the two screens must never
// rank the same business differently because the constants drifted apart.
const double _priorWeight = 10;
const double _priorMean = 3.8;

double _credibilityScore(double rating, int reviews) {
  final n = reviews.toDouble();
  return (n / (n + _priorWeight)) * rating +
      (_priorWeight / (n + _priorWeight)) * _priorMean;
}

/// The comparison, opened from Ranking.
class RankingsPage extends StatelessWidget {
  const RankingsPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.base,
        appBar: const ApexBar(),
        body: const SafeArea(top: false, child: RankingsScreen()),
      );
}

/// Where a business stands, and how it compares to what is nearby.
///
/// Used to answer for whichever business happened to be first in the list,
/// tenant-wide review totals averaged across every business the account owns,
/// and a competitor leaderboard with no business filter at all - a shop in
/// Pune and a shop in Pandharpur owned by the same account were scored
/// against one leaderboard built for whichever one imported first. A
/// competitor is only a competitor relative to a specific address, so every
/// figure here now follows the same selected business the rest of the app
/// reports on, and switching it is the first thing this screen offers.
class RankingsScreen extends StatefulWidget {
  const RankingsScreen({super.key});
  @override
  State<RankingsScreen> createState() => _RankingsScreenState();
}

class _RankingsScreenState extends State<RankingsScreen> {
  bool _loading = false;
  List<dynamic> _competitors = [];
  String? _error;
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

  /// Refetches when the business in focus changes, not on every provider
  /// notification - AppProvider notifies for plenty that has nothing to do
  /// with competitors, and refetching on all of it would refire this
  /// constantly.
  void _loadIfNeeded() {
    final id = context.read<AppProvider>().selectedLocation?['id'] as String?;
    if (id != _loadedFor) _load();
  }

  Future<void> _load() async {
    final id = context.read<AppProvider>().selectedLocation?['id'] as String?;
    _loadedFor = id;

    if (id == null) {
      setState(() {
        _competitors = [];
        _loading = false;
        _error = null;
        _locked = false;
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
      _locked = false;
    });
    try {
      final result = await ApiService.getCompetitors(locationId: id);
      if (mounted && _loadedFor == id)
        setState(() {
          _competitors = result;
        });
    } on ApiException catch (e) {
      // 402 is "not on your plan", which is an offer rather than a fault.
      if (mounted && _loadedFor == id)
        setState(() {
          _locked = e.needsUpgrade;
          _error = e.needsUpgrade ? null : e.message;
        });
    } catch (e) {
      if (mounted && _loadedFor == id)
        setState(() {
          _error = e.toString().replaceAll('Exception: ', '');
        });
    } finally {
      if (mounted && _loadedFor == id)
        setState(() {
          _loading = false;
        });
    }
  }

  Future<void> _openFinder() async {
    final id = context.read<AppProvider>().selectedLocation?['id'] as String?;
    if (id == null) return;
    final added = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const FindCompetitorsScreen()),
    );
    if (added == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final selected = app.selectedLocation;

    // Google's rating where there is one, ours only as a fallback - the same
    // precedence the dashboard uses, so the two never disagree about the same
    // business.
    final googleRating = asDouble(selected?['google_rating']);
    final googleCount = asDouble(selected?['google_review_count']).toInt();
    final myRating = googleRating > 0
        ? googleRating
        : asDouble(selected?['avg_rating']);
    final myReviews = googleCount > 0 ? googleCount : asInt(selected?['total']);
    final myName = (selected?['store_name'] as String?) ?? 'Your business';

    // Build combined leaderboard: this business + its competitors, ranked by
    // credibility score rather than raw rating - see _credibilityScore below.
    // A naive sort by rating alone put a 5.0 from three reviews above a 4.3
    // from five hundred, which is not how anyone actually reads "who's ahead"
    // and disagreed with the same ranking on the web dashboard.
    final List<Map<String, dynamic>> board = [];
    if (myRating > 0 || myReviews > 0) {
      board.add({
        'name': myName,
        'rating': myRating,
        'reviews': myReviews,
        'isYou': true,
        'score': _credibilityScore(myRating, myReviews),
      });
    }
    for (final c in _competitors) {
      final rating = asDouble(c['current_rating']);
      final reviews = asInt(c['review_count']);
      board.add({
        'name': c['competitor_name'] ?? 'Unknown',
        'rating': rating,
        'reviews': reviews,
        'isYou': false,
        'score': _credibilityScore(rating, reviews),
      });
    }
    board.sort(
      (a, b) => (b['score'] as double).compareTo(a['score'] as double),
    );

    final myRank = board.indexWhere((e) => e['isYou'] == true) + 1;

    return RefreshIndicator(
      color: AppColors.accent,
      backgroundColor: AppColors.base,
      onRefresh: _load,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const PageTitle('Competitors'),
            const SizedBox(height: 12),

            BusinessSwitcherChip(app: app),

            if (app.managedLocations.isEmpty) ...[
              // Nothing to show a leaderboard for until a business is chosen -
              // this used to fall through to reading locations.first, which
              // silently showed one business's data with no indication that
              // was what had happened.
              NeuCard(
                padding: const EdgeInsets.all(24),
                borderRadius: 20,
                child: Column(
                  children: [
                    Icon(
                      Icons.storefront_rounded,
                      size: 34,
                      color: AppColors.textHint,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Choose a business first',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Ranking is measured per business - select one to see where it stands.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textMuted,
                        fontWeight: FontWeight.w500,
                        height: 1.45,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 18),
                    NeuButton(
                      label: 'Choose a business',
                      onTap: () => showBusinessSwitcher(context, app),
                    ),
                  ],
                ),
              ),
            ] else ...[
              GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const BusinessAuditScreen(),
                  ),
                ),
                child: NeuCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  borderRadius: 16,
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: AppColors.accentWash,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.fact_check_rounded,
                          size: 18,
                          color: AppColors.accent,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Business audit',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textDark,
                              ),
                            ),
                            Text(
                              'See what to fix to rank better',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.textMuted,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: AppColors.textHint,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Every managed business at a glance, from figures already
              // fetched for the dashboard - no extra request per business.
              // Competitors below are still scoped to one at a time: a
              // leaderboard is a per-business comparison and does not
              // meaningfully combine across several addresses.
              if (app.managedLocations.length > 1) ...[
                Text(
                  'ALL BUSINESSES',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textMuted,
                    letterSpacing: 0.04,
                  ),
                ),
                const SizedBox(height: 10),
                ...app.managedLocations.map((loc) {
                  final id = loc['id'] as String;
                  final overview = app.overviewFor(id);
                  final isSelected = id == selected?['id'];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _businessOverviewRow(
                      name: (loc['store_name'] as String?) ?? 'Business',
                      city: loc['city'] as String?,
                      rank: overview?['rank_position'],
                      reviews: overview?['total_reviews'],
                      selected: isSelected,
                      onTap: () => app.selectLocation(id),
                    ),
                  );
                }),
                const SizedBox(height: 18),
              ],

              if (_loading) ...[
                Center(
                  child: Padding(
                    padding: EdgeInsets.all(40),
                    child: CircularProgressIndicator(
                      color: AppColors.accent,
                      strokeWidth: 2,
                    ),
                  ),
                ),
              ] else if (_locked) ...[
                UpgradePrompt(
                  icon: Icons.trending_up_rounded,
                  title: 'See how you compare',
                  body:
                      'Track the businesses competing with you, watch their ratings, '
                      'and get told what to fix to overtake them.',
                  plan: 'Growth',
                  price: '₹399',
                  onUpgrade: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const PlanScreen()),
                  ),
                ),
              ] else if (_error != null) ...[
                NeuCard(
                  padding: const EdgeInsets.all(20),
                  borderRadius: 18,
                  child: Row(
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        size: 19,
                        color: AppColors.amber,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _error!,
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else if (board.isEmpty) ...[
                // Sending the owner to the website was never an answer, only an
                // admission. Discovery works from here now.
                NeuCard(
                  padding: const EdgeInsets.all(24),
                  borderRadius: 20,
                  child: Column(
                    children: [
                      const Icon(
                        Icons.emoji_events_rounded,
                        size: 37,
                        color: AppColors.amber,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'No competitors yet',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textDark,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'See how ${myName == 'Your business' ? 'this business' : myName} compares with businesses like it nearby.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textMuted,
                          fontWeight: FontWeight.w500,
                          height: 1.45,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 18),
                      NeuButton(label: 'Find competitors', onTap: _openFinder),
                    ],
                  ),
                ),
              ] else ...[
                // Your position card - the one figure this whole screen exists
                // to answer, so it carries the boldest colour on the page
                // rather than reading as just another white card in the list.
                if (myRank > 0) ...[
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: myRank == 1
                          ? AppGradients.emerald
                          : AppGradients.violet,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: AppShadows.glow(
                        myRank == 1 ? AppColors.green : AppColors.accent,
                        blur: 18,
                        offset: 8,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'YOUR POSITION',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Colors.white.withValues(alpha: 0.75),
                                letterSpacing: 0.04,
                              ),
                            ),
                            if (myRank == 1) ...[
                              const SizedBox(width: 6),
                              const Icon(
                                Icons.emoji_events_rounded,
                                size: 13,
                                color: Colors.white,
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              '#$myRank',
                              style: const TextStyle(
                                fontSize: 42,
                                fontWeight: FontWeight.w800,
                                height: 1,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Container(
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              child: Text(
                                'of ${board.length}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 11),
                        // Position bar
                        Row(
                          children: List.generate(
                            board.length > 5 ? 5 : board.length,
                            (i) {
                              final isYou = i == myRank - 1;
                              return Expanded(
                                child: Container(
                                  margin: EdgeInsets.only(
                                    right: i < board.length - 1 ? 4 : 0,
                                  ),
                                  height: 24,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(7),
                                    color: isYou
                                        ? Colors.white
                                        : Colors.white.withValues(alpha: 0.16),
                                    border: isYou
                                        ? null
                                        : Border.all(
                                            color: Colors.white.withValues(
                                              alpha: 0.3,
                                            ),
                                          ),
                                  ),
                                  child: isYou
                                      ? Center(
                                          child: Text(
                                            '$myRank',
                                            style: TextStyle(
                                              color: myRank == 1
                                                  ? AppColors.green
                                                  : AppColors.accent,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        )
                                      : null,
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],

                if (myRank > 1) ...[
                  _gapInsightCard(board: board, myRank: myRank),
                  const SizedBox(height: 14),
                ],

                Text(
                  'LEADERBOARD · ${myName == 'Your business' ? 'NEARBY' : myName.toUpperCase()}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textMuted,
                    letterSpacing: 0.04,
                  ),
                ),
                const SizedBox(height: 10),
                ...board.asMap().entries.map(
                  (entry) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _competitorRow(
                      rank: '${entry.key + 1}',
                      name: entry.value['name'],
                      sub:
                          '${(entry.value['rating'] as double).toStringAsFixed(1)} ★ · ${entry.value['reviews']} reviews',
                      isYou: entry.value['isYou'] == true,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                // The list is never finished: a new rival opens and the
                // leaderboard is quietly out of date, so adding more stays
                // reachable rather than being a one-time setup step.
                NeuButtonSecondary(
                  label: 'Find more competitors',
                  onTap: _openFinder,
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  /// Concrete reasons the business is behind, from the same rating/review
  /// numbers already on screen - not a guess, a comparison against whoever
  /// currently leads the board. Only meaningful gaps are surfaced: a rival
  /// one review or 0.1 star ahead is noise, not an explanation.
  List<String> _gapReasons(List<Map<String, dynamic>> board, int myRank) {
    final me = board.firstWhere(
      (e) => e['isYou'] == true,
      orElse: () => const {},
    );
    if (me.isEmpty) return [];

    final rival = board.first; // highest-scoring - the one actually leading.
    final myReviews = me['reviews'] as int;
    final myRating = me['rating'] as double;
    final rivalReviews = rival['reviews'] as int;
    final rivalRating = rival['rating'] as double;
    final rivalName = rival['name'] as String;

    final reviewGap = rivalReviews - myReviews;
    final ratingGap = rivalRating - myRating;

    final reasons = <String>[];
    if (reviewGap >= 5) {
      reasons.add(
        '$rivalName has $reviewGap more review${reviewGap == 1 ? '' : 's'} '
        'than you ($rivalReviews vs $myReviews).',
      );
    }
    if (ratingGap >= 0.15) {
      reasons.add(
        'Their average rating is ${rivalRating.toStringAsFixed(1)}★ vs '
        'your ${myRating.toStringAsFixed(1)}★.',
      );
    }
    if (reasons.isEmpty) {
      reasons.add(
        'The gap to $rivalName is small - a handful of new 5★ reviews '
        'could put you ahead.',
      );
    }
    return reasons;
  }

  Widget _gapInsightCard({
    required List<Map<String, dynamic>> board,
    required int myRank,
  }) {
    final reasons = _gapReasons(board, myRank);
    if (reasons.isEmpty) return const SizedBox.shrink();

    return NeuCard(
      padding: const EdgeInsets.all(16),
      borderRadius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: AppColors.amber.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(
                  Icons.insights_rounded,
                  size: 16,
                  color: AppColors.amber,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Why you\'re behind',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...reasons.map(
            (r) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: EdgeInsets.only(top: 5),
                    child: Icon(
                      Icons.circle,
                      size: 4,
                      color: AppColors.textHint,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      r,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textMuted,
                        fontWeight: FontWeight.w500,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          NeuButtonSecondary(
            label: 'Ask for more reviews',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ReviewRequestsScreen()),
            ),
          ),
        ],
      ),
    );
  }

  Widget _businessOverviewRow({
    required String name,
    String? city,
    dynamic rank,
    dynamic reviews,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final rankNum = rank is num ? rank.toInt() : null;
    final reviewNum = reviews is num ? reviews.toInt() : null;

    return GestureDetector(
      onTap: onTap,
      child: NeuCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        borderRadius: 16,
        blurRadius: 11,
        offset: 5,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textMid,
                          ),
                        ),
                      ),
                      if (selected) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.accentWash,
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            'VIEWING',
                            style: TextStyle(
                              fontSize: 8.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.accent,
                              letterSpacing: 0.03,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (city != null)
                    Text(
                      city,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: AppColors.textFaint,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),
            if (rankNum != null) ...[
              _MiniStat(value: '#$rankNum', label: 'local rank'),
              const SizedBox(width: 14),
            ],
            _MiniStat(value: '${reviewNum ?? 0}', label: 'reviews'),
            const SizedBox(width: 6),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: AppColors.textHint,
            ),
          ],
        ),
      ),
    );
  }

  Widget _competitorRow({
    required String rank,
    required String name,
    required String sub,
    required bool isYou,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isYou ? AppColors.accentWash : AppColors.base,
        borderRadius: BorderRadius.circular(16),
        border: isYou
            ? Border.all(
                color: AppColors.accent.withValues(alpha: 0.4),
                width: 1.5,
              )
            : null,
        boxShadow: isYou
            ? AppShadows.glow(AppColors.accent, blur: 10, offset: 4)
            : AppShadows.raised(blur: 11, offset: 5),
      ),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              gradient: isYou
                  ? LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [AppColors.accentLight, AppColors.accent],
                    )
                  : null,
              color: isYou ? null : AppColors.base,
              boxShadow: isYou
                  ? [
                      BoxShadow(
                        color: AppColors.accent.withValues(alpha: 0.4),
                        blurRadius: 5,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : AppShadows.inset(blur: 4, offset: 2),
            ),
            child: Center(
              child: Text(
                rank,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: isYou ? Colors.white : AppColors.textMuted,
                ),
              ),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: isYou ? AppColors.textDark : AppColors.textMid,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isYou)
                      Text(
                        ' · YOU',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: AppColors.accent,
                        ),
                      ),
                  ],
                ),
                Text(
                  sub,
                  style: TextStyle(
                    fontSize: 10,
                    color: AppColors.textFaint,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String value;
  final String label;
  const _MiniStat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: AppColors.textDark,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.w600,
            color: AppColors.textFaint,
          ),
        ),
      ],
    );
  }
}
