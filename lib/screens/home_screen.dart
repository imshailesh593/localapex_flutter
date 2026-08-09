import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme/app_theme.dart';
import '../widgets/neu_widgets.dart';
import '../providers/auth_provider.dart';
import '../providers/app_provider.dart';
import 'insights_screen.dart';
import 'autopilot_screen.dart';
import 'review_requests_screen.dart';
import 'citations_screen.dart';
import 'qa_screen.dart';
import 'reviews_screen.dart';
import 'rankings_screen.dart';
import 'profile_screen.dart';
import 'connect_gbp_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await context.read<AppProvider>().loadDashboard();
      if (mounted) _promptForGbpIfNeeded();
    });
  }

  /// Asked once per launch, because without a linked Google listing the product
  /// cannot do the thing it is sold on, and an owner who skips setup will
  /// otherwise sit on an empty dashboard wondering what they bought.
  bool _gbpPromptShown = false;

  void _promptForGbpIfNeeded() {
    final app = context.read<AppProvider>();
    if (_gbpPromptShown || app.loadingDashboard || app.hasGbpConnected) return;
    _gbpPromptShown = true;

    showModalBottomSheet<void>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: AppColors.base,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 26, 24, 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🔗', style: TextStyle(fontSize: 38)),
            const SizedBox(height: 14),
            const Text('Connect your Google listing',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.textDark)),
            const SizedBox(height: 8),
            const Text(
              'We answer your reviews, keep your profile complete and track your '
              'ranking. None of it can start until your Google Business Profile '
              'is linked. It takes about a minute.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 13,
                  color: AppColors.textMuted,
                  fontWeight: FontWeight.w500,
                  height: 1.55),
            ),
            const SizedBox(height: 22),
            NeuButton(
              label: 'Connect Google',
              onTap: () {
                Navigator.pop(sheetContext);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ConnectGBPScreen()),
                );
              },
            ),
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () => Navigator.pop(sheetContext),
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Text('I will do this later',
                    style: TextStyle(
                        fontSize: 13, color: AppColors.textMuted, fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _switchTab(int idx) => setState(() => _tab = idx);

  @override
  Widget build(BuildContext context) {
    final screens = [
      _DashboardTab(onTabSwitch: _switchTab),
      const ReviewsScreen(),
      const RankingsScreen(),
      const ProfileScreen(),
    ];
    return NeuScaffold(
      scrollable: false,
      body: IndexedStack(index: _tab, children: screens),
      bottomNav: NeuBottomNav(currentIndex: _tab, onTap: (i) => setState(() => _tab = i)),
    );
  }
}

class _DashboardTab extends StatelessWidget {
  final void Function(int) onTabSwitch;
  const _DashboardTab({required this.onTabSwitch});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final app = context.watch<AppProvider>();
    final stats = app.reviewStats;

    final totalReviews = stats?['total'] ?? 0;
    final avgRating = (stats?['avg_rating'] ?? 0.0).toStringAsFixed(1);
    final unread = stats?['unread'] ?? 0;
    final routed = stats?['routed'] ?? 0;

    final report = app.report;
    final locations = app.locations;

    return RefreshIndicator(
      color: AppColors.accent,
      backgroundColor: AppColors.base,
      onRefresh: app.refresh,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Good morning', style: TextStyle(fontSize: 11, color: AppColors.textFaint, fontWeight: FontWeight.w600)),
                Text(auth.userName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textDark)),
              ])),
              GestureDetector(
                onTap: () => _showLogout(context, auth),
                child: NeuCard(
                  padding: EdgeInsets.zero, borderRadius: 100, blurRadius: 11, offset: 5,
                  child: Container(width: 44, height: 44,
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.base),
                    child: Center(child: Text(auth.userInitial, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.accent, fontSize: 16))),
                  ),
                ),
              ),
            ]),
            const SizedBox(height: 13),

            // Business chip
            NeuCard(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
              borderRadius: 16, blurRadius: 11, offset: 5,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 8, height: 8, decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.accent)),
                const SizedBox(width: 8),
                Text(
                  '${auth.tenantName}${locations.isNotEmpty ? ' · ${locations.first['city'] ?? ''}' : ''}  ∨',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSub),
                ),
              ]),
            ),
            const SizedBox(height: 15),

            // Review Funnel card
            NeuCard(
              padding: const EdgeInsets.all(20), borderRadius: 26,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('REVIEW FUNNEL', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textFaint, letterSpacing: 0.04)),
                const SizedBox(height: 2),
                Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                  Text(avgRating, style: const TextStyle(fontSize: 50, fontWeight: FontWeight.w800, height: 1, color: AppColors.textDark)),
                  const SizedBox(width: 10),
                  NeuInset(
                    borderRadius: 12, padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    child: Text('★ $totalReviews reviews', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textMid)),
                  ),
                ]),
                if (routed > 0) ...[
                  const SizedBox(height: 11),
                  Text('$routed routed to Google', style: const TextStyle(fontSize: 12, color: AppColors.green, fontWeight: FontWeight.w700)),
                ],
                if (unread > 0) ...[
                  const SizedBox(height: 4),
                  Text('$unread new reviews awaiting response', style: const TextStyle(fontSize: 11, color: AppColors.accent, fontWeight: FontWeight.w600)),
                ],
              ]),
            ),
            const SizedBox(height: 15),

            // Stats from report
            if (report != null) ...[
              Row(children: [
                NeuStatChip(label: 'REVIEWS', value: '${report['total_reviews'] ?? 0}'),
                const SizedBox(width: 11),
                NeuStatChip(label: 'LOCATIONS', value: '${locations.length}'),
                const SizedBox(width: 11),
                NeuStatChip(label: 'AVG RATING', value: avgRating),
              ]),
              const SizedBox(height: 15),
            ] else if (app.loadingDashboard) ...[
              const Center(child: Padding(
                padding: EdgeInsets.all(20),
                child: CircularProgressIndicator(color: AppColors.accent, strokeWidth: 2),
              )),
            ],

            // Locations overview
            if (locations.isNotEmpty) ...[
              Row(children: [
                const Expanded(child: Text('Locations', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.textDark))),
                Text('${locations.length} total', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.textFaint)),
              ]),
              const SizedBox(height: 10),
              ...locations.take(3).map((loc) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: NeuCard(
                  padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
                  borderRadius: 16, blurRadius: 11, offset: 5,
                  child: Row(children: [
                    Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: loc['gbp_location_id'] != null ? AppColors.green : AppColors.textHint)),
                    const SizedBox(width: 10),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(loc['store_name'] ?? '', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textMid)),
                      if (loc['city'] != null) Text(loc['city'], style: const TextStyle(fontSize: 11, color: AppColors.textFaint, fontWeight: FontWeight.w500)),
                    ])),
                    if (loc['gbp_location_id'] != null)
                      const Text('GBP ✓', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: AppColors.green)),
                  ]),
                ),
              )),
            ],

            // Quick actions
            const SizedBox(height: 5),
            NeuCard(
              padding: const EdgeInsets.all(15), borderRadius: 20,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Quick actions', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.textDark)),
                const SizedBox(height: 12),
                Row(children: [
                  _quickLink(context, '🤖', 'Autopilot', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AutopilotScreen()))),
                  _quickLink(context, '💬', 'Ask reviews', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ReviewRequestsScreen()))),
                  _quickLink(context, '⭐', 'Reviews', () => onTabSwitch(1)),
                  _quickLink(context, '📊', 'Insights', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const InsightsScreen()))),
                ]),
                const SizedBox(height: 14),
                Row(children: [
                  _quickLink(context, '🏆', 'Rankings', () => onTabSwitch(2)),
                  _quickLink(context, '📋', 'Citations', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CitationsScreen()))),
                  _quickLink(context, '❓', 'Q&A', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const QaScreen()))),
                  _quickLink(context, '✏️', 'Profile', () => onTabSwitch(3)),
                ]),
              ]),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _quickLink(BuildContext context, String icon, String label, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Column(children: [
          NeuCard(padding: const EdgeInsets.all(12), borderRadius: 14, blurRadius: 8, offset: 4,
              child: Text(icon, style: const TextStyle(fontSize: 20))),
          const SizedBox(height: 6),
          Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
        ]),
      ),
    );
  }

  void _showLogout(BuildContext context, AuthProvider auth) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.base,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(auth.userName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textDark)),
          Text(auth.tenantName, style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
          const SizedBox(height: 20),
          NeuButton(label: 'Sign out', onTap: () { Navigator.pop(context); auth.logout(); }),
        ]),
      ),
    );
  }
}
