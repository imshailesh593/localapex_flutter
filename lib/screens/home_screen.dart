import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app_nav.dart';
import '../providers/app_provider.dart';
import '../providers/auth_provider.dart';
import '../services/analytics_service.dart';
import '../theme/app_theme.dart';
import '../theme/theme_controller.dart';
import '../utils/wire.dart';
import '../widgets/app_tour_overlay.dart';
import '../widgets/neu_widgets.dart';
import 'autopilot_screen.dart';
import 'connect_gbp_screen.dart';
import 'creative_studio_screen.dart';
import 'plan_screen.dart';
import 'ranking_tab.dart';
import 'reviews_screen.dart';
import 'today_tab.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => HomeScreenState();
}

/// Public so main.dart's notification-tap handler can reach an already-
/// mounted HomeScreen (via a GlobalKey) to switch tabs or the selected
/// business - the tab content (ReviewsScreen, RankingsScreen) has no
/// standalone route of its own to push to instead.
class HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  int _tab = 0;

  /// Tabs built so far. All four used to be built together on the first
  /// frame, which is the moment the app has least time to spare. Now Today
  /// comes first and the rest follow one by one once it has settled.
  final _built = {HomeTab.today};

  late final _fade = AnimationController(vsync: this, duration: const Duration(milliseconds: 200), value: 1);
  late final AppProvider _app;
  late final ThemeController _colours;

  /// The "My brand" theme follows the business in focus.
  void _followBrand() =>
      _colours.setBrand(AppPalette.parseHex(_app.business?['brand_color'] as String?));

  Future<void> _buildOtherTabs() async {
    await Future<void>.delayed(const Duration(milliseconds: 900));
    for (final tab in [HomeTab.reviews, HomeTab.ranking, HomeTab.create]) {
      if (!mounted) return;
      if (_built.add(tab)) setState(() {});
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
  }

  @override
  void dispose() {
    _app.removeListener(_followBrand);
    _fade.dispose();
    super.dispose();
  }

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
    // Home is built afresh for every sign-in, whichever way the last one
    // ended: signed out, expired, or the account deleted.
    _app = context.read<AppProvider>()
      ..startSession()
      ..addListener(_followBrand);
    homeLink.value = null;
    _colours = context.read<ThemeController>();
    _logTab(_tab);
    _buildOtherTabs();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (context.read<AuthProvider>().takeJustSignedUp() && await _welcomeNewAccount()) return;
      if (!mounted) return;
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

  /// A new account sees that it worked, then its dashboard, and only then the
  /// page for connecting Google, which is optional: Back returns here, where
  /// they can look around or choose a plan.
  ///
  /// False when Google is already connected, which happens when someone from
  /// the website signs in here with Google or Apple for the first time.
  Future<bool> _welcomeNewAccount() async {
    final messenger = ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(
        duration: Duration(seconds: 5),
        content: Row(children: [
          Icon(Icons.check_circle_rounded, color: AppColors.green, size: 22),
          SizedBox(width: 12),
          Expanded(child: Text('Sign-up successful. Welcome to LocalApex!')),
        ]),
      ));
    final app = context.read<AppProvider>();
    await Future.wait([
      Future<void>.delayed(const Duration(seconds: 3)),
      app.loadDashboard().timeout(const Duration(seconds: 8), onTimeout: () {}),
    ]);
    if (!mounted) return true;
    if (app.hasGbpConnected) {
      // Nothing to set up: this business already has its own settings.
      context.read<AuthProvider>().onboardingInProgress = false;
      return false;
    }
    _gbpPromptShown = true;
    // Already tapped something: leave them to it. The dashboard keeps its own
    // Connect Google button.
    if (_tab != HomeTab.today || !(ModalRoute.of(context)?.isCurrent ?? false)) return true;
    // It would follow onto the next page and cover the buttons there.
    messenger.removeCurrentSnackBar();
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const ConnectGBPScreen()));
    return true;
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
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: AppColors.base,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: SingleChildScrollView(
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
            Text('Connect your Google listing',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.textDark)),
            const SizedBox(height: 8),
            Text(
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
              child: Padding(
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
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: AppColors.base,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: SingleChildScrollView(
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
              style: TextStyle(
                  fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.textDark),
            ),
            const SizedBox(height: 8),
            Text(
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
              child: Padding(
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
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: AppColors.base,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: SingleChildScrollView(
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
                style: TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.textDark)),
            const SizedBox(height: 8),
            Text(body,
                textAlign: TextAlign.center,
                style: TextStyle(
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
              child: Padding(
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

  /// Shows a tab. Callers outside Home want [goHomeTab], which also closes
  /// whatever is open on top of it.
  void switchTab(int idx) {
    if (idx == _tab) return;
    HapticFeedback.selectionClick();
    setState(() {
      _tab = idx;
      _built.add(idx);
    });
    if (!(MediaQuery.maybeDisableAnimationsOf(context) ?? false)) _fade.forward(from: .25);
    _logTab(idx);
  }

  /// The tabs live in an IndexedStack, not on the navigator, so the screen
  /// observer never sees them change.
  void _logTab(int idx) {
    const names = ['DashboardTab', 'ReviewsScreen', 'VisibilityTab', 'CreativeStudioScreen'];
    if (idx >= 0 && idx < names.length) AnalyticsService.logScreen(names[idx]);
  }

  /// Called from a notification tap when the alert is about a business other
  /// than the one currently selected, so the tab it switches to actually
  /// shows the right data instead of whatever was last in focus.
  void selectLocationById(String id) => context.read<AppProvider>().selectLocation(id);

  @override
  Widget build(BuildContext context) {
    // Only these three facts, so a change elsewhere does not rebuild the shell.
    final needsPlan = context.select<AuthProvider, bool>((a) => a.needsPlan);
    final connected = context.select<AppProvider, bool>((a) => a.hasGbpConnected || a.loadingDashboard);
    final waiting = context.select<AppProvider, int>((a) => asInt(a.reviewStats?['unread']));
    final tabs = [
      const TodayTab(),
      const ReviewsScreen(),
      needsPlan ? const PlanScreen(embedded: true) : const RankingTab(),
      const CreateTab(),
    ];

    return PopScope(
      // Android's back button returns to Today before it leaves the app.
      canPop: _tab == HomeTab.today,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) switchTab(HomeTab.today);
      },
      child: Scaffold(
        backgroundColor: AppColors.base,
        floatingActionButton: connected || _tab != HomeTab.today
            ? null
            : FloatingActionButton.extended(
                backgroundColor: AppColors.accent,
                elevation: 2,
                onPressed: _connectingGbp ? null : _connectFromFab,
                icon: _connectingGbp
                    ? const SizedBox(
                        width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Icon(Icons.link_rounded, color: Colors.white),
                label: Text(_connectingGbp ? 'Opening…' : 'Connect Google',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              ),
        body: SafeArea(
          bottom: false,
          child: FadeTransition(
            opacity: _fade,
            child: IndexedStack(index: _tab, children: [
              for (final (i, tab) in tabs.indexed) _built.contains(i) ? tab : const SizedBox.shrink(),
            ]),
          ),
        ),
        bottomNavigationBar: ColoredBox(
          color: AppColors.surface,
          child: SafeArea(
            top: false,
            child: NeuBottomNav(currentIndex: _tab, onTap: switchTab, needsPlan: needsPlan, waiting: waiting),
          ),
        ),
      ),
    );
  }
}
