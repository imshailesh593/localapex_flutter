import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/analytics_service.dart';
import '../theme/app_theme.dart';
import '../utils/wire.dart';
import '../widgets/neu_widgets.dart';
import '../providers/auth_provider.dart';
import '../providers/app_provider.dart';
import 'insights_screen.dart';
import 'business_audit_screen.dart';
import 'autopilot_screen.dart';
import 'review_requests_screen.dart';
import 'citations_screen.dart';
import 'creative_studio_screen.dart';
import 'qa_screen.dart';
import 'reviews_screen.dart';
import 'rankings_screen.dart';
import 'plan_screen.dart';
import 'profile_screen.dart';
import 'connect_gbp_screen.dart';
import 'keywords_screen.dart';
import 'manage_businesses_screen.dart';
import 'activity_screen.dart';
import 'reports_screen.dart';
import 'campaigns_screen.dart';
import 'notifications_screen.dart';
import '../widgets/business_switcher.dart';
import '../widgets/app_tour_overlay.dart';
import '../app_nav.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => HomeScreenState();
}

/// Public so main.dart's notification-tap handler can reach an already-
/// mounted HomeScreen (via a GlobalKey) to switch tabs or the selected
/// business - the tab content (ReviewsScreen, RankingsScreen) has no
/// standalone route of its own to push to instead.
class HomeScreenState extends State<HomeScreen> {
  int _tab = 0;
  bool _connectingGbp = false;

  /// The floating "Connect Google Business" button's tap handler - stays on
  /// Home the whole time rather than pushing ConnectGBPScreen, so there's
  /// nothing to navigate back out of once main.dart's deep-link handler
  /// shows the "connected" toast.
  Future<void> _connectFromFab() async {
    setState(() => _connectingGbp = true);
    try {
      await openGbpConnectUrl();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _connectingGbp = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _logTab(_tab);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // A fresh signup already has the onboarding wizard (Signup ->
      // ConnectGBPScreen -> the two new setup steps) running on top of this
      // screen, which mounts underneath the moment auth.isLoggedIn flips
      // true - before this callback even runs. None of the four prompts
      // below should also fire while that wizard is on screen: each one
      // showed up stacked over whatever wizard step was current (the tour
      // first, then the GBP sheet, then the upgrade nudge - all three,
      // found by actually walking a fresh signup through it). Dashboard
      // data still loads either way; only the unsolicited prompts skip.
      if (context.read<AuthProvider>().onboardingInProgress) {
        await context.read<AppProvider>().loadDashboard();
        return;
      }
      // Each step only proceeds to the next if the one before it had
      // nothing to show - genuinely awaiting the sheet's own dismissal
      // (rather than firing showModalBottomSheet and moving on) is what
      // keeps these from ever stacking, in priority order: the tour, then
      // GBP connection (nothing else works without it), then approvals
      // waiting on the owner, then the softest ask last.
      await maybeShowAppTour(context);
      if (!mounted) return;
      await context.read<AppProvider>().loadDashboard();
      if (!mounted) return;
      if (await _promptForGbpIfNeeded()) return;
      if (!mounted) return;
      if (await _promptPendingApprovalsIfNeeded()) return;
      if (!mounted) return;
      await _promptUpgradeIfNeeded();
    });
  }

  /// Asked once per launch, because without a linked Google listing the product
  /// cannot do the thing it is sold on, and an owner who skips setup will
  /// otherwise sit on an empty dashboard wondering what they bought.
  bool _gbpPromptShown = false;

  Future<bool> _promptForGbpIfNeeded() async {
    final app = context.read<AppProvider>();
    if (_gbpPromptShown || app.loadingDashboard || app.hasGbpConnected) return false;
    _gbpPromptShown = true;

    await showModalBottomSheet<void>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: AppColors.base,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Padding(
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
      ),
    );
    return true;
  }

  /// Shown every launch there is something pending, deliberately not gated
  /// by a "seen once" flag the way the app tour is - someone is waiting on
  /// the owner, and that stays true until they act on it, not until they
  /// dismiss a popup once.
  bool _approvalsPromptShown = false;

  Future<bool> _promptPendingApprovalsIfNeeded() async {
    final app = context.read<AppProvider>();
    final count = app.totalPendingSuggestions;
    if (_approvalsPromptShown || count <= 0) return false;
    _approvalsPromptShown = true;

    await showModalBottomSheet<void>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: AppColors.base,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Padding(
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
              child: const Icon(Icons.auto_awesome_rounded, size: 28, color: Colors.white),
            ),
            const SizedBox(height: 16),
            Text(
              count == 1 ? '1 thing needs your approval' : '$count things need your approval',
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.textDark),
            ),
            const SizedBox(height: 8),
            const Text(
              'Autopilot has drafted replies, posts or a review push and is '
              'waiting on your review before any of it goes live.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 13,
                  color: AppColors.textMuted,
                  fontWeight: FontWeight.w500,
                  height: 1.55),
            ),
            const SizedBox(height: 22),
            NeuButton(
              label: 'Review now',
              onTap: () {
                Navigator.pop(sheetContext);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AutopilotScreen()),
                );
              },
            ),
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () => Navigator.pop(sheetContext),
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Text('Later',
                    style: TextStyle(
                        fontSize: 13, color: AppColors.textMuted, fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
        ),
      ),
    );
    return true;
  }

  /// The one popup that is meant to keep coming back - shown every launch a
  /// tenant is on the free tier or their paid plan has lapsed, per the
  /// explicit ask that this be a recurring nudge rather than a one-time one.
  bool _upgradePromptShown = false;

  Future<bool> _promptUpgradeIfNeeded() async {
    final auth = context.read<AuthProvider>();
    final daysRemaining = auth.planDaysRemaining;
    final lapsed = daysRemaining != null && daysRemaining < 0;
    if (_upgradePromptShown || (!auth.needsPlan && !lapsed)) return false;
    _upgradePromptShown = true;

    final title = lapsed ? 'Your plan has expired' : 'Unlock the full toolkit';
    final body = lapsed
        ? 'Renew to keep automatic replies, ranking checks and audits running for ${auth.tenantName}.'
        : 'Automatic review replies, ranking tracking and listing audits are ready to turn on.';

    await showModalBottomSheet<void>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: AppColors.base,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Padding(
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
              child: const Icon(Icons.workspace_premium_rounded, size: 28, color: Colors.white),
            ),
            const SizedBox(height: 16),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.textDark)),
            const SizedBox(height: 8),
            Text(body,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w500,
                    height: 1.55)),
            const SizedBox(height: 22),
            NeuButton(
              label: lapsed ? 'Renew now' : 'See plans',
              onTap: () {
                Navigator.pop(sheetContext);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const PlanScreen()),
                );
              },
            ),
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () => Navigator.pop(sheetContext),
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Text('Later',
                    style: TextStyle(
                        fontSize: 13, color: AppColors.textMuted, fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
        ),
      ),
    );
    return true;
  }

  /// Called from a notification tap (main.dart) to land on the reviews or
  /// rankings tab - neither has a standalone route of its own to push to.
  void switchTab(int idx) {
    setState(() => _tab = idx);
    _logTab(idx);
  }

  /// The tabs live in an IndexedStack, not on the navigator, so the screen
  /// observer never sees them change.
  void _logTab(int idx) {
    const names = ['DashboardTab', 'ReviewsScreen', 'VisibilityTab', 'ProfileScreen'];
    if (idx >= 0 && idx < names.length) AnalyticsService.logScreen(names[idx]);
  }

  /// Called from a notification tap when the alert is about a business other
  /// than the one currently selected, so the tab it switches to actually
  /// shows the right data instead of whatever was last in focus.
  void selectLocationById(String id) => context.read<AppProvider>().selectLocation(id);

  @override
  Widget build(BuildContext context) {
    final needsPlan = context.watch<AuthProvider>().needsPlan;
    final hasGbpConnected = context.watch<AppProvider>().hasGbpConnected;
    final screens = [
      _DashboardTab(onTabSwitch: switchTab),
      const ReviewsScreen(),
      // Visibility needs Growth or above, so a tenant with no plan tapping it
      // would only ever see that same upgrade prompt. Showing Plans directly
      // in its place is the destination, not another step in front of it.
      needsPlan ? const PlanScreen(embedded: true) : const RankingsScreen(),
      const ProfileScreen(),
    ];
    // Plain Scaffold wrapping NeuScaffold purely for the floatingActionButton
    // slot - same pattern citations_screen.dart and campaigns_screen.dart
    // already use, since NeuScaffold itself has no FAB support.
    return Scaffold(
      backgroundColor: AppColors.bgGradientTop,
      // Lifted above the tab bar below - unpadded, it would float on top of
      // it and swallow taps meant for Reviews/Profile (same fix already used
      // in citations_screen.dart and campaigns_screen.dart).
      floatingActionButton: (!hasGbpConnected && _tab == 0)
          ? Padding(
              padding: const EdgeInsets.only(bottom: 80),
              child: FloatingActionButton.extended(
                backgroundColor: AppColors.accent,
                onPressed: _connectingGbp ? null : _connectFromFab,
                icon: _connectingGbp
                    ? const SizedBox(
                        width: 18, height: 18,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                      )
                    : const Icon(Icons.link_rounded, color: Colors.white),
                label: Text(
                  _connectingGbp ? 'Opening…' : 'Connect Google Business',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                ),
              ),
            )
          : null,
      body: NeuScaffold(
        scrollable: false,
        body: IndexedStack(index: _tab, children: screens),
        bottomNav: NeuBottomNav(
          currentIndex: _tab,
          onTap: switchTab,
          needsPlan: needsPlan,
        ),
      ),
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

/// The nudge to actually subscribe, for an account still on the free tier.
///
/// Violet rather than _AttentionCard's neutral tint, on purpose: this is not
/// a task waiting on the owner the way an unread review is, it is the reason
/// nothing else on the dashboard has anything in it yet.
class _UpgradeBanner extends StatelessWidget {
  const _UpgradeBanner();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GestureDetector(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PlanScreen())),
        child: NeuCard(
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: const BoxDecoration(gradient: AppGradients.violet, shape: BoxShape.circle),
                child: const Icon(Icons.workspace_premium_rounded, size: 18, color: Colors.white),
              ),
              const SizedBox(width: 13),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Choose a plan to get started',
                        style: TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textDark, height: 1.3)),
                    SizedBox(height: 2),
                    Text('Connect Google, track reviews and see how you rank locally',
                        style: TextStyle(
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

/// A small fact on the dark hero band.
///
/// `sub` carries the keyword a rank was measured for. A bare "#3 locally" is
/// not a claim anyone can act on or check; "#3 locally · eye clinic pandharpur"
/// says which search it is true of.
class _ShellChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? sub;

  const _ShellChip({required this.icon, required this.label, this.sub});

  @override
  Widget build(BuildContext context) {
    return Flexible(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: AppColors.onShellMuted),
          const SizedBox(width: 6),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.onShell)),
                if (sub != null && sub!.isNotEmpty)
                  Text(sub!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.onShellMuted)),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}

/// One Google metric: the number, which way it moved, and what it is.
///
/// The direction is the point. A total tells an owner nothing about whether
/// paying for this is working; "up 23%" is the thing that decides whether they
/// renew. Colour is spent here rather than on decoration, because here it
/// carries meaning.
class _Insight extends StatelessWidget {
  final String value;
  final String label;
  final int changePct;

  const _Insight({required this.value, required this.label, this.changePct = 0});

  @override
  Widget build(BuildContext context) {
    final up = changePct > 0;
    final flat = changePct == 0;

    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value,
              maxLines: 1,
              style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textDark,
                  height: 1,
                  letterSpacing: -0.6)),
          const SizedBox(height: 4),
          Text(label,
              style: const TextStyle(
                  fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textMuted)),
          if (!flat) ...[
            const SizedBox(height: 5),
            Row(children: [
              Icon(up ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                  size: 11, color: up ? AppColors.green : AppColors.red),
              const SizedBox(width: 1),
              Text('${changePct.abs()}%',
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: up ? AppColors.green : AppColors.red)),
            ]),
          ],
        ],
      ),
    );
  }
}

/// A compact version of BusinessAuditScreen's score ring, sized for a
/// dashboard row rather than a full page.
class _AuditBadge extends StatelessWidget {
  final int score;
  final String grade;
  // 72 on Home (a hero-weight summary worth noticing at a glance, matching
  // how well this exact ring tested on the full Business Audit screen at
  // 128) rather than the original 44 - a badge that small read as a minor
  // icon, not the single clearest health signal in the app.
  final double size;
  const _AuditBadge({required this.score, required this.grade, this.size = 72});

  Color get _color => score >= 75
      ? AppColors.green
      : score >= 50
          ? AppColors.sky
          : score >= 30
              ? AppColors.amber
              : AppColors.red;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: size,
            height: size,
            child: CircularProgressIndicator(
              value: score / 100,
              strokeWidth: size >= 60 ? 7 : 4,
              strokeCap: StrokeCap.round,
              backgroundColor: AppColors.surfaceSunken,
              valueColor: AlwaysStoppedAnimation(_color),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(grade, style: TextStyle(fontSize: size >= 60 ? 20 : 15, fontWeight: FontWeight.w900, color: _color, height: 1)),
              if (size >= 60)
                Text('$score/100', style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
            ],
          ),
        ],
      ),
    );
  }
}

/// A destination in the Grow/Manage grid - icon, label, and a line saying
/// what is actually there, the same content _ActionRow used to show as a
/// full-width list row, laid out as a compact tile instead so the whole
/// section reads in less scroll.
class _StatTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String detail;
  final VoidCallback onTap;

  const _StatTile({
    required this.icon,
    required this.label,
    required this.detail,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: NeuCard(
        padding: const EdgeInsets.all(15),
        borderRadius: 18,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(children: [
              Icon(icon, size: 19, color: AppColors.accent),
              const Spacer(),
              const Icon(Icons.chevron_right_rounded, size: 16, color: AppColors.textHint),
            ]),
            const SizedBox(height: 13),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.textDark)),
            const SizedBox(height: 3),
            Text(detail,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 11.5, fontWeight: FontWeight.w500, color: AppColors.textMuted, height: 1.3)),
          ],
        ),
      ),
    );
  }
}

/// Two tiles per row, wrapping to as many rows as the list needs. Plain
/// Row/Column rather than GridView - nothing in this app uses GridView, and
/// a fixed aspect ratio fights the second line of detail text some tiles
/// carry and others don't.
Widget _tileGrid(List<Widget> tiles) {
  final rows = <Widget>[];
  for (var i = 0; i < tiles.length; i += 2) {
    rows.add(Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: tiles[i]),
        const SizedBox(width: 12),
        Expanded(child: i + 1 < tiles.length ? tiles[i + 1] : const SizedBox()),
      ],
    ));
    if (i + 2 < tiles.length) rows.add(const SizedBox(height: 12));
  }
  return Column(children: rows);
}

/// Thousands become "1.2k": four-digit counts wreck a four-column row on a
/// narrow phone, and the exact figure is a tap away on the Insights screen.
/// Tolerates an older API that has no change fields yet, which reads as flat
/// and simply hides the arrow rather than crashing the dashboard.
int _pct(dynamic raw) => asDouble(raw).toInt();


String _n(dynamic raw) {
  final v = (raw as num?)?.toInt() ?? 0;
  if (v < 1000) return '$v';
  final k = v / 1000;
  return '${k.toStringAsFixed(k < 10 ? 1 : 0)}k';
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


    // Everything below reports on one business. Aggregates across fourteen
    // shops told the owner nothing actionable about any single one of them.
    final selected = app.selectedLocation;
    final insights = app.insights;
    final audit = app.audit;
    final auditToFix = (audit?['priority_actions'] as List?)?.length ?? 0;

    // Google's rating, not ours.
    //
    // avg_rating and total come from review_funnels - feedback collected
    // through our own funnel - while google_rating is the business's public
    // standing. A shop rated 4.9 on Google with no funnel submissions was
    // being shown "0.0 · 0 reviews", which is both wrong and demoralising for
    // the one number an owner recognises. Funnel figures remain the fallback.
    final googleRating = asDouble(selected?['google_rating']);
    final googleCount = asDouble(selected?['google_review_count']).toInt();

    final selectedReviews =
        googleCount > 0 ? googleCount : asDouble(selected?['total']).toInt();
    final selectedRating =
        (googleRating > 0 ? googleRating : asDouble(selected?['avg_rating'])).toStringAsFixed(1);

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
            // Clean minimal light header
            Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 14),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(
                      auth.tenantName.isNotEmpty ? auth.tenantName : 'LocalApex',
                      style: const TextStyle(fontSize: 12, color: AppColors.textMuted, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Hi, ${auth.userName}',
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.textDark, letterSpacing: -0.4),
                    ),
                  ]),
                ),
                GestureDetector(
                  onTap: () async {
                    await Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen()));
                    if (context.mounted) context.read<AppProvider>().loadUnreadCount();
                  },
                  child: Container(
                    width: 40,
                    height: 40,
                    margin: const EdgeInsets.only(right: 10),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.surface,
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.center,
                      children: [
                        const Icon(Icons.notifications_none_rounded, size: 20, color: AppColors.textDark),
                        if (app.unreadNotifications > 0)
                          Positioned(
                            top: 8,
                            right: 9,
                            child: Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.red),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: () => _showLogout(context, auth),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.accent,
                    ),
                    child: Center(
                      child: Text(
                        auth.userInitial,
                        style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white, fontSize: 15),
                      ),
                    ),
                  ),
                ),
              ]),
            ),

            // Business switcher + key standing in one clean white card
            NeuCard(
              padding: const EdgeInsets.all(15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [

                  // Which business everything below reports on.
                  GestureDetector(
                    onTap: () => showBusinessSwitcher(context, app),
                    child: Row(children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: AppColors.accentWash,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.storefront_rounded, size: 18, color: AppColors.accent),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              selected != null ? '${selected['store_name']}' : 'No business selected',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 14.5, fontWeight: FontWeight.w800, color: AppColors.textDark),
                            ),
                            if (selected != null)
                              Text(
                                '★ $selectedRating · $selectedReviews review${selectedReviews == 1 ? '' : 's'}${selected['city'] != null ? ' · ${selected['city']}' : ''}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.textMuted),
                              ),
                          ],
                        ),
                      ),
                      const Icon(Icons.expand_more_rounded, size: 20, color: AppColors.textHint),
                    ]),
                  ),
                  if (selected != null && (app.selectedRank != null || app.selectedResponseRate != null)) ...[
                    const SizedBox(height: 12),
                    const Divider(height: 1, color: AppColors.border),
                    const SizedBox(height: 10),
                    Row(children: [
                      if (app.selectedRank != null)
                        Expanded(
                          child: Row(children: [
                            const Icon(Icons.trending_up_rounded, size: 15, color: AppColors.accent),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                '#${app.selectedRank} locally${app.selectedRankKeyword != null ? ' · ${app.selectedRankKeyword}' : ''}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textMid),
                              ),
                            ),
                          ]),
                        ),
                      if (app.selectedResponseRate != null)
                        Row(children: [
                          const Icon(Icons.reply_rounded, size: 15, color: AppColors.green),
                          const SizedBox(width: 5),
                          Text(
                            '${app.selectedResponseRate}% answered',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textMid),
                          ),
                        ]),
                    ]),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),

            // The first thing a new signup should see. The free tier grants
            // nothing at all - no managed location, no funnel, no insights -
            // so everything below this would otherwise be an unexplained
            // empty dashboard rather than a reason to subscribe.
            if (auth.needsPlan) const _UpgradeBanner(),

            // Score-first: how complete and healthy the listing looks to
            // Google, leading the dashboard instead of sitting below the
            // traffic numbers and attention cards - the one figure that
            // answers "how am I doing" before anything else does.
            if (audit != null)
              GestureDetector(
                onTap: () => Navigator.push(
                    context, MaterialPageRoute(builder: (_) => const BusinessAuditScreen())),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: NeuCard(
                    child: Row(children: [
                      _AuditBadge(score: asInt(audit['score']), grade: (audit['grade'] as String?) ?? '-'),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('Business audit',
                              style: TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.textDark)),
                          const SizedBox(height: 4),
                          Text(
                            auditToFix > 0
                                ? '$auditToFix thing${auditToFix == 1 ? '' : 's'} to fix on your listing'
                                : 'Nothing left to fix on your listing',
                            style: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.textMuted),
                          ),
                        ]),
                      ),
                      const Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.textHint),
                    ]),
                  ),
                ),
              ),

            // What needs the owner, before anything else.
            if (unread > 0)
              _AttentionCard(
                icon: Icons.star_rounded,
                tint: AppColors.amberWash,
                iconColor: AppColors.amber,
                title: '$unread review${unread == 1 ? '' : 's'} awaiting a reply',
                action: 'Reply now',
                onTap: () => onTabSwitch(1),
              ),

            if (app.totalPendingSuggestions > 0)
              _AttentionCard(
                icon: Icons.auto_awesome_rounded,
                tint: AppColors.amberWash,
                iconColor: AppColors.amber,
                title: app.totalPendingSuggestions == 1
                    ? '1 thing needs your approval'
                    : '${app.totalPendingSuggestions} things need your approval',
                action: 'Review now',
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AutopilotScreen())),
              ),

            // What Google itself saw this month. This is the number an owner
            // actually cares about - whether being found is turning into
            // someone walking in or picking up the phone.
            if (insights != null) ...[
              GestureDetector(
                onTap: () => Navigator.push(
                    context, MaterialPageRoute(builder: (_) => const InsightsScreen())),
                child: NeuCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        const Expanded(
                          child: Text('Last 30 days on Google',
                              style: TextStyle(
                                  fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textDark)),
                        ),
                        const Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.textHint),
                      ]),
                      const SizedBox(height: 16),
                      // Top-aligned: a metric with no change row is shorter
                      // than its neighbours, and centring dropped it half a
                      // line below them.
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        _Insight(
                          value: _n(insights['total_views']),
                          label: 'Views',
                          changePct: _pct(insights['views_change_pct']),
                        ),
                        _Insight(
                          value: _n(insights['total_searches']),
                          label: 'Searches',
                          changePct: _pct(insights['searches_change_pct']),
                        ),
                        _Insight(
                          value: _n(insights['total_calls']),
                          label: 'Calls',
                          changePct: _pct(insights['calls_change_pct']),
                        ),
                        _Insight(
                          value: _n(insights['total_directions']),
                          label: 'Directions',
                          changePct: _pct(insights['directions_change_pct']),
                        ),
                      ]),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],

            if (unread == 0 && routed == 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(children: [
                  Container(
                    width: 22, height: 22,
                    decoration: const BoxDecoration(color: AppColors.greenWash, shape: BoxShape.circle),
                    child: const Icon(Icons.check_rounded, size: 14, color: AppColors.green),
                  ),
                  const SizedBox(width: 10),
                  const Text('Everything is up to date',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppColors.textMuted)),
                ]),
              ),

            if (app.keywords != null) ...[
              GestureDetector(
                onTap: () => Navigator.push(
                    context, MaterialPageRoute(builder: (_) => const KeywordsScreen())),
                child: NeuCard(
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic, children: [
                          Text('${app.discoveryPct}%',
                              style: const TextStyle(
                                  fontSize: 27,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textDark,
                                  height: 1,
                                  letterSpacing: -1)),
                          const SizedBox(width: 8),
                          const Text('are new customers',
                              style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textDark)),
                        ]),
                        const SizedBox(height: 4),
                        Text(
                          'of the people who found you on Google',
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.textMuted),
                        ),
                      ]),
                    ),
                    const Icon(Icons.chevron_right_rounded, size: 22, color: AppColors.textHint),
                  ]),
                ),
              ),
              const SizedBox(height: 12),
            ],

            const FieldLabel('QUICK ACTIONS'),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.55,
              children: [
                _QuickCard(
                  icon: Icons.auto_awesome_rounded,
                  label: 'Creative Studio',
                  sub: 'Graphics & scripts',
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CreativeStudioScreen())),
                ),
                _QuickCard(
                  icon: Icons.forum_rounded,
                  label: 'Ask for reviews',
                  sub: 'WhatsApp request',
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ReviewRequestsScreen())),
                ),
                _QuickCard(
                  icon: Icons.bolt_rounded,
                  label: 'Autopilot',
                  sub: 'Replies & posts',
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AutopilotScreen())),
                ),
                _QuickCard(
                  icon: Icons.insights_rounded,
                  label: 'Insights',
                  sub: insights != null ? '${_n(insights['total_views'])} views' : 'Views & calls',
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const InsightsScreen())),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const FieldLabel('MORE TOOLS'),
            _tileGrid([
              _StatTile(
                icon: Icons.campaign_rounded,
                label: 'Campaigns',
                detail: 'Bulk review requests',
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CampaignsScreen())),
              ),
              _StatTile(
                icon: Icons.storefront_rounded,
                label: 'Your businesses',
                detail: app.needsLocationChoice
                    ? '${app.managedLocations.length} managed · ${app.lockedLocations.length} locked'
                    : '${app.managedLocations.length} managed',
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ManageBusinessesScreen())),
              ),
              _StatTile(
                icon: Icons.fact_check_rounded,
                label: 'Citations',
                detail: 'Directory listings',
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CitationsScreen())),
              ),
              _StatTile(
                icon: Icons.help_outline_rounded,
                label: 'Questions & answers',
                detail: 'Customer Q&A',
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const QaScreen())),
              ),
              _StatTile(
                icon: Icons.assessment_rounded,
                label: 'Reports & activity',
                detail: 'Performance & logs',
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ReportsScreen())),
              ),
            ]),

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

  void _showLogout(BuildContext context, AuthProvider auth) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.base,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => SafeArea(
        top: false,
        child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(auth.userName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textDark)),
          Text(auth.tenantName, style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
          const SizedBox(height: 20),
          NeuButton(label: 'Sign out', onTap: () { Navigator.pop(context); auth.logout(); }),
        ]),
        ),
      ),
    );
  }
}

class _QuickCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String sub;
  final VoidCallback onTap;

  const _QuickCard({
    required this.icon,
    required this.label,
    required this.sub,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: NeuCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppColors.accentWash,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 18, color: AppColors.accent),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.textDark),
                ),
                Text(
                  sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
