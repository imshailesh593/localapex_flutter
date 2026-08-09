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
import 'manage_businesses_screen.dart';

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
            Container(
              width: 60, height: 60,
              decoration: BoxDecoration(
                gradient: AppGradients.violet,
                borderRadius: BorderRadius.circular(20),
                boxShadow: AppShadows.glow(AppColors.accentLight, blur: 16, offset: 6),
              ),
              child: const Icon(Icons.link_rounded, size: 28, color: Colors.white),
            ),
            const SizedBox(height: 16),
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

/// One thing that needs the owner, with the action attached to it.
///
/// The old dashboard reported numbers and left the owner to work out what to
/// do about them. Each of these states a fact and offers the single action that
/// resolves it, so the whole card is the tap target.
class _AttentionCard extends StatelessWidget {
  final IconData icon;
  final Color tint;
  final Color iconColor;
  final String title;
  final String action;
  final VoidCallback onTap;

  const _AttentionCard({
    required this.icon,
    required this.tint,
    required this.iconColor,
    required this.title,
    required this.action,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GestureDetector(
        onTap: onTap,
        child: NeuCard(
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(color: tint, shape: BoxShape.circle),
                child: Icon(icon, size: 19, color: iconColor),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textDark, height: 1.3)),
                    const SizedBox(height: 3),
                    Text(action,
                        style: const TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.accent)),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: AppColors.textHint),
            ],
          ),
        ),
      ),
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

    // Tenant-wide counts. Rating and review totals now come from the selected
    // business instead, so only the two that are genuinely account-level
    // survive here.
    final unread = stats?['unread'] ?? 0;
    final routed = stats?['routed'] ?? 0;

    final report = app.report;
    final locations = app.locations;

    // Everything below reports on one business. Aggregates across fourteen
    // shops told the owner nothing actionable about any single one of them.
    final selected = app.selectedLocation;
    final selectedReviews = selected?['total'] ?? 0;
    final selectedRating = ((selected?['avg_rating'] ?? 0) as num).toStringAsFixed(1);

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
            // Dark hero band: the chrome that makes the app read as a
            // product rather than a form. Content below stays light, because
            // that is what gets read standing in a shop doorway at noon.
            Container(
              margin: const EdgeInsets.only(bottom: 18),
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
              decoration: BoxDecoration(
                gradient: AppGradients.shell,
                borderRadius: BorderRadius.circular(24),
                boxShadow: AppShadows.glow(AppColors.shell, blur: 22, offset: 10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('Good morning',
                            style: TextStyle(
                                fontSize: 12, color: AppColors.onShellMuted, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 2),
                        Text(auth.userName,
                            style: const TextStyle(
                                fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.onShell)),
                      ]),
                    ),
                    GestureDetector(
                      onTap: () => _showLogout(context, auth),
                      child: Container(
                        width: 44, height: 44,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: AppGradients.violet,
                          boxShadow: AppShadows.glow(AppColors.accentLight, blur: 12, offset: 4),
                        ),
                        child: Center(
                          child: Text(auth.userInitial,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800, color: Colors.white, fontSize: 16)),
                        ),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 16),

                  // Which business everything below reports on.
                  GestureDetector(
                    onTap: () => _showBusinessSwitcher(context, app),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                      ),
                      child: Row(children: [
                        const Icon(Icons.storefront_rounded, size: 16, color: AppColors.onShellMuted),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            selected != null ? '${selected['store_name']}' : 'No business selected',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.onShell),
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(Icons.expand_more_rounded, size: 18, color: AppColors.onShellMuted),
                      ]),
                    ),
                  ),
                ],
              ),
            ),

            // What needs the owner, before anything else.
            //
            // The screen used to open with a 50pt average rating, which is a
            // number you look at once a month, while the reviews waiting for a
            // reply sat below the fold. Attention goes to the top.
            if (unread > 0 || routed > 0) ...[
              const Text('NEEDS YOU',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.textMuted, letterSpacing: 0.06)),
              const SizedBox(height: 9),
            ],
            if (unread > 0)
              _AttentionCard(
                icon: Icons.star_rounded,
                tint: AppColors.amberWash,
                iconColor: AppColors.amber,
                title: '$unread review${unread == 1 ? '' : 's'} awaiting a reply',
                action: 'Reply now',
                onTap: () => onTabSwitch(1),
              ),
            if (unread == 0 && routed == 0) ...[
              // Silence is a result too, and worth stating plainly rather than
              // leaving the owner to infer it from an absence of cards.
              NeuCard(
                padding: const EdgeInsets.all(16),
                child: Row(children: [
                  Container(
                    width: 34, height: 34,
                    decoration: const BoxDecoration(color: AppColors.greenWash, shape: BoxShape.circle),
                    child: const Icon(Icons.check_rounded, size: 19, color: AppColors.green),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text('Nothing needs you right now',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textDark)),
                  ),
                ]),
              ),
              const SizedBox(height: 16),
            ],

            // The numbers, secondary to the actions above.
            const Text('THIS BUSINESS',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.textMuted, letterSpacing: 0.06)),
            const SizedBox(height: 9),
            // Stats from report
            if (report != null) ...[
              Row(children: [
                GradientStat(
                  label: 'AVG RATING',
                  value: selectedRating,
                  gradient: AppGradients.amber,
                  glow: AppColors.amber,
                ),
                const SizedBox(width: 11),
                GradientStat(
                  label: 'REVIEWS',
                  value: '$selectedReviews',
                  gradient: AppGradients.emerald,
                  glow: AppColors.green,
                ),
                const SizedBox(width: 11),
                GradientStat(
                  label: 'BUSINESSES',
                  value: (app.locationLimit > 0 && !app.hasUnlimitedLocations)
                      ? '${app.locationsUsed}/${app.locationLimit}'
                      : '${app.managedLocations.length}',
                  gradient: AppGradients.sky,
                  glow: AppColors.sky,
                ),
              ]),
              const SizedBox(height: 15),
            ] else if (app.loadingDashboard) ...[
              const Center(child: Padding(
                padding: EdgeInsets.all(20),
                child: CircularProgressIndicator(color: AppColors.accent, strokeWidth: 2),
              )),
            ],

            // The full list of businesses used to live here. It has moved to
            // its own screen: on a fourteen-location account it pushed
            // everything that matters off the bottom of the dashboard, and it
            // is a settings decision, not something to re-read every morning.
            if (locations.isNotEmpty) ...[
              GestureDetector(
                onTap: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const ManageBusinessesScreen())),
                child: NeuCard(
                  padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
                  borderRadius: 16, blurRadius: 11, offset: 5,
                  child: Row(children: [
                    const Icon(Icons.storefront_rounded, size: 19, color: AppColors.textMuted),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Your businesses', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.textDark)),
                      Text(
                        app.needsLocationChoice
                            ? '${app.managedLocations.length} managed · ${app.lockedLocations.length} locked'
                            : '${app.managedLocations.length} managed',
                        style: const TextStyle(fontSize: 11, color: AppColors.textFaint, fontWeight: FontWeight.w600),
                      ),
                    ])),
                    const Icon(Icons.arrow_forward_ios_rounded, size: 13, color: AppColors.textFaint),
                  ]),
                ),
              ),
              const SizedBox(height: 10),
              // Only surfaced when there is genuinely something locked, so it
              // reads as a real choice rather than a permanent advert.
              if (app.needsLocationChoice)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: NeuInset(
                    borderRadius: 13,
                    child: Text(
                      '${app.lockedLocations.length} more ${app.lockedLocations.length == 1 ? 'business is' : 'businesses are'} waiting. Your ${app.planName} plan covers ${app.locationLimit}.',
                      style: const TextStyle(fontSize: 11.5, color: AppColors.textSub, fontWeight: FontWeight.w600, height: 1.45),
                    ),
                  ),
                ),
            ],

            // Quick actions
            const SizedBox(height: 5),
            NeuCard(
              padding: const EdgeInsets.all(15), borderRadius: 20,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Quick actions', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.textDark)),
                const SizedBox(height: 12),
                Row(children: [
                  _quickLink(context, Icons.auto_awesome_rounded, AppColors.accent, 'Autopilot', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AutopilotScreen()))),
                  _quickLink(context, Icons.forum_rounded, AppColors.green, 'Ask reviews', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ReviewRequestsScreen()))),
                  _quickLink(context, Icons.star_rounded, AppColors.amber, 'Reviews', () => onTabSwitch(1)),
                  _quickLink(context, Icons.insights_rounded, AppColors.sky, 'Insights', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const InsightsScreen()))),
                ]),
                const SizedBox(height: 14),
                Row(children: [
                  _quickLink(context, Icons.trending_up_rounded, AppColors.accent, 'Rankings', () => onTabSwitch(2)),
                  _quickLink(context, Icons.fact_check_rounded, AppColors.sky, 'Citations', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CitationsScreen()))),
                  _quickLink(context, Icons.help_rounded, AppColors.green, 'Q&A', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const QaScreen()))),
                  _quickLink(context, Icons.tune_rounded, AppColors.amber, 'Profile', () => onTabSwitch(3)),
                ]),
              ]),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  /// A quick action.
  ///
  /// These were emoji inside little cards. Emoji render as cartoon glyphs at
  /// inconsistent weights across devices and read as cheap in a paid product,
  /// and a card inside a card added a border for no information. A tinted round
  /// chip carrying a real icon costs less and looks deliberate.
  Widget _quickLink(BuildContext context, IconData icon, Color tint, String label, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: tint.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(icon, size: 21, color: tint),
          ),
          const SizedBox(height: 7),
          Text(label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
        ]),
      ),
    );
  }

  /// Switches which business the dashboard reports on.
  ///
  /// Only managed businesses appear: an owner cannot focus a location their
  /// plan does not cover, and offering it then refusing would be worse than
  /// not offering it. The way to change that set is the screen below.
  void _showBusinessSwitcher(BuildContext context, AppProvider app) {
    final managed = app.managedLocations;

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.base,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 14),
            Container(
              width: 38, height: 4,
              decoration: BoxDecoration(
                color: AppColors.shadowDark,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Show data for',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.textDark)),
              ),
            ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: managed.length,
                itemBuilder: (_, i) {
                  final loc = managed[i];
                  final active = loc['id'] == app.selectedLocation?['id'];
                  return ListTile(
                    dense: true,
                    leading: Icon(
                      active ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                      size: 19,
                      color: active ? AppColors.accent : AppColors.textHint,
                    ),
                    title: Text(
                      '${loc['store_name'] ?? 'Business'}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                        color: AppColors.textMid,
                      ),
                    ),
                    subtitle: loc['city'] != null
                        ? Text('${loc['city']}',
                            style: const TextStyle(
                                fontSize: 11, color: AppColors.textFaint, fontWeight: FontWeight.w500))
                        : null,
                    onTap: () {
                      app.selectLocation(loc['id'] as String);
                      Navigator.pop(sheetContext);
                    },
                  );
                },
              ),
            ),
            const Divider(height: 20),
            ListTile(
              dense: true,
              leading: const Icon(Icons.tune_rounded, size: 19, color: AppColors.textMuted),
              title: const Text('Manage businesses',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
              onTap: () {
                Navigator.pop(sheetContext);
                Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const ManageBusinessesScreen()));
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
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
