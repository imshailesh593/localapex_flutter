import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../providers/app_provider.dart';
import '../providers/auth_provider.dart';
import '../services/analytics_service.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../utils/wire.dart';
import '../widgets/neu_widgets.dart';
import '../services/subscription_service.dart';
import '../app_nav.dart';

/// The plan ladder.
///
/// Every price, name and feature here used to be a hardcoded constant, and it
/// had drifted a full repricing behind the `plans` table: it offered Starter at
/// 799 and Pro at 1999 when they are 199 and 999, showed the annual figure with
/// a "/mo" suffix, and listed two of the four plans - Growth and Enterprise did
/// not exist on mobile at all. A comment pointed at razorpay_service.py, a
/// Python backend that has not existed for some time.
///
/// It now renders whatever the API returns, so a price can only be wrong in one
/// place instead of three.
class PlanScreen extends StatefulWidget {
  /// True when shown as the bottom-nav "Plans" tab rather than pushed as its
  /// own route: drops the scaffold and back arrow, since a tab is not
  /// something to navigate back out of, and moves the checkout bar inline so
  /// it stacks above the app's own tab bar instead of fighting it for the
  /// same slot.
  final bool embedded;

  const PlanScreen({super.key, this.embedded = false});

  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  String? _selectedTier;
  List<dynamic> _plans = [];
  Map<String, dynamic>? _usage;
  Map<String, StorePrices> _prices = {};
  int _videoCredits = 0;
  bool _loading = true;
  bool _purchasing = false;
  String? _error;

  /// Only the numeric allowances can be metered. The rest of a limits row is
  /// feature booleans, which would be nonsense as a progress bar.
  static const _metered = [
    ('locations', 'Locations'),
    ('users', 'Team members'),
    ('reviews', 'Reviews this month'),
    ('graphics_per_month', 'AI graphics this month'),
    ('video_scripts_per_month', 'Video scripts this month'),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait([
        ApiService.getAllPlans(),
        ApiService.getBillingUsage(),
        ApiService.getVideoAddons().catchError((_) => <String, dynamic>{}),
        SubscriptionService.storePrices(),
      ]);
      final plans = results[0] as List<dynamic>;
      final addons = results[2] as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _plans = plans;
        _usage = results[1] as Map<String, dynamic>?;
        _prices = results[3] as Map<String, StorePrices>;
        _videoCredits = asInt(addons['video_credits'] ?? _usage?['video_credits']);
        _loading = false;
        // Default to the plan the tenant is already on, so the screen opens on
        // something recognisable rather than on whatever we would like to sell.
        final current = context.read<AppProvider>().planName;
        _selectedTier = plans.any((p) => p['tier'] == current)
            ? current
            : (plans.length > 1
                  ? plans[1]['tier'] as String?
                  : plans.firstOrNull?['tier'] as String?);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  /// Opens the RevenueCat Paywall for [tier]. Apple and Google both require
  /// their own billing for a subscription bought inside the app, so this is
  /// the only way to buy here; the website keeps Razorpay.
  Future<void> _subscribe(String tier) async {
    if (_purchasing) return;
    setState(() => _purchasing = true);
    try {
      AnalyticsService.logPaywallShown(tier);
      final bought = await SubscriptionService.presentPaywall(tier);
      if (bought) {
        AnalyticsService.logSubscribed(tier);
        await _afterStoreChange('Your plan is active.');
      }
    } catch (e) {
      _snack(e.toString().replaceAll('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _purchasing = false);
    }
  }

  /// RevenueCat's Customer Center: change plan, cancel, restore, refunds.
  Future<void> _manageSubscription() async {
    await SubscriptionService.presentCustomerCenter();
    await _afterStoreChange(null);
  }

  /// Apple requires a way to restore purchases in any app that sells them.
  Future<void> _restore() async {
    if (_purchasing) return;
    setState(() => _purchasing = true);
    try {
      final restored = await SubscriptionService.restore();
      if (restored) {
        await _afterStoreChange('Purchases restored.');
      } else {
        _snack('No active subscription found for this store account.');
      }
    } catch (e) {
      _snack(e.toString().replaceAll('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _purchasing = false);
    }
  }

  /// The backend reads the subscription from RevenueCat and sets the plan;
  /// every screen showing the plan then reloads.
  Future<void> _afterStoreChange(String? message) async {
    if (!mounted) return;
    final auth = context.read<AuthProvider>();
    final app = context.read<AppProvider>();
    await auth.syncStorePlan();
    await app.refresh();
    await _load();
    if (message != null) _snack(message);
  }

  void _snack(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? AppColors.red : AppColors.green,
      ),
    );
  }

  /// Paying for a plan some other way (the website, Enterprise, a comped
  /// account). Selling a store subscription on top would charge the business
  /// twice; the backend refuses to apply it in that case too.
  bool _billedElsewhere(AuthProvider auth) {
    if (auth.billedByStore || auth.planType == 'free') return false;
    final until = auth.planValidUntil;
    return until == null || until.isAfter(DateTime.now());
  }

  Map<String, dynamic>? get _selected {
    if (_selectedTier == null) return null;
    for (final p in _plans) {
      if (p['tier'] == _selectedTier)
        return Map<String, dynamic>.from(p as Map);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final auth = context.watch<AuthProvider>();
    final currentPlan = app.planName;
    final sel = _selected;

    final content = Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 6, 22, 0),
          child: widget.embedded
              ? const Text(
                  'Plans',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textDark,
                  ),
                )
              : Align(
                  alignment: Alignment.centerLeft,
                  child: GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: NeuCard(
                      padding: const EdgeInsets.all(10),
                      borderRadius: 13,
                      child: const Icon(
                        Icons.arrow_back_ios_rounded,
                        size: 18,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                ),
        ),
        const SizedBox(height: 16),

        if (currentPlan.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: _currentPlanBanner(
              currentPlan,
              auth.planDaysRemaining,
              auth.planValidUntil,
            ),
          ),
          const SizedBox(height: 20),
        ],

        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 22),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Choose your plan',
              style: TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.w800,
                color: AppColors.textDark,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        // Store prices come from Apple or Google in the buyer's own currency;
        // quoting the website's rupee prices here would show a figure the
        // store does not charge.
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              _prices.isNotEmpty
                  ? 'Billed through ${Theme.of(context).platform == TargetPlatform.iOS ? 'your Apple ID' : 'Google Play'}. '
                      'Cancel any time in your store settings.'
                  : 'Monthly and yearly options, with prices from '
                      '${Theme.of(context).platform == TargetPlatform.iOS ? 'the App Store' : 'Google Play'}, '
                      'appear when you choose a plan.',
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textMuted,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),

        if (_loading)
          const Expanded(
            child: Center(
              child: CircularProgressIndicator(color: AppColors.accent),
            ),
          )
        else if (_error != null)
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 34),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.cloud_off_rounded,
                      size: 34,
                      color: AppColors.textHint,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textMuted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 14),
                    NeuButton(
                      label: 'Try again',
                      onTap: () {
                        setState(() {
                          _loading = true;
                          _error = null;
                        });
                        _load();
                      },
                    ),
                  ],
                ),
              ),
            ),
          )
        else
          Expanded(
            child: ListView.builder(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(22, 6, 22, 12),
              // One leading row for the usage card.
              itemCount: _plans.length + 2,
              itemBuilder: (_, rawIndex) {
                if (rawIndex == 0) {
                  return _usage == null
                      ? const SizedBox.shrink()
                      : Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: _UsageCard(usage: _usage!, metered: _metered),
                        );
                }

                if (rawIndex == _plans.length + 1) {
                  return _StoreFooter(
                    videoCredits: _videoCredits,
                    canRestore: SubscriptionService.available,
                    busy: _purchasing,
                    onRestore: _restore,
                  );
                }

                final i = rawIndex - 1;
                final p = Map<String, dynamic>.from(_plans[i] as Map);
                final tier = p['tier'] as String?;
                return _PlanCard(
                  plan: p,
                  prices: _prices[tier],
                  selected: _selectedTier == tier,
                  isCurrent: currentPlan == tier,
                  onTap: () => setState(() => _selectedTier = tier),
                );
              },
            ),
          ),
      ],
    );

    final checkoutBar = (_loading || _error != null || sel == null)
        ? null
        : Builder(
            builder: (_) {
              final tier = sel['tier'] as String?;
              final isCurrent = currentPlan == tier;

              if (isCurrent && auth.billedByStore) {
                return NeuButton(
                  label: 'Manage subscription',
                  onTap: _purchasing ? null : _manageSubscription,
                );
              }
              if (isCurrent) {
                return NeuButton(label: 'Your current plan', onTap: null);
              }

              // Enterprise is set up with the sales team, not sold in a store.
              if (sel['quote_only'] == true ||
                  !SubscriptionService.storeTiers.contains(tier)) {
                return NeuButton(
                  label: 'Talk to us about ${sel['name']}',
                  onTap: () => _showEnterpriseNote(context),
                );
              }

              if (_billedElsewhere(auth)) {
                return NeuButton(
                  label: 'Your plan is billed outside the app',
                  onTap: null,
                );
              }

              if (!SubscriptionService.available) {
                return NeuButton(
                  label: 'Purchases are unavailable on this device',
                  onTap: null,
                );
              }

              // Direction matters. The plans arrive ordered by sort_order, so
              // position in the list is the ladder. Labelling a cheaper plan
              // "Continue with Pro" to a customer already on Enterprise
              // invites them to downgrade while believing they are buying up.
              final currentIdx = _plans.indexWhere(
                (p) => p['tier'] == currentPlan,
              );
              final selIdx = _plans.indexWhere((p) => p['tier'] == tier);
              final known = currentIdx >= 0 && selIdx >= 0;
              final label = !known
                  ? 'Subscribe to ${sel['name']}'
                  : selIdx > currentIdx
                  ? 'Upgrade to ${sel['name']}'
                  : 'Switch to ${sel['name']}';

              return NeuButton(
                label: _purchasing ? 'Opening…' : label,
                onTap: _purchasing ? null : () => _subscribe(tier!),
              );
            },
          );

    if (widget.embedded) {
      // No second Scaffold: this already lives inside the app's own, whose
      // IndexedStack gives it the same bounded height a Scaffold body would.
      // The checkout bar moves from a bottomNav slot (which the app's own tab
      // bar already occupies) to sitting inline, right above it.
      return Column(
        children: [
          Expanded(child: content),
          if (checkoutBar != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 16),
              child: checkoutBar,
            ),
        ],
      );
    }

    return NeuScaffold(
      scrollable: false,
      body: content,
      // The checkout bar (when present) sits above the tab bar rather than
      // replacing it - same "inline, right above it" placement the embedded
      // case above already uses for the app's own tab bar.
      bottomNav: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (checkoutBar != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 16),
              child: checkoutBar,
            ),
          persistentBottomNav(context, currentIndex: 3),
        ],
      ),
    );
  }

  /// The tenant's active plan, up front and impossible to miss - a colour a
  /// customer already reads as urgency elsewhere in the app (amber inside a
  /// week of expiry, red once past it), rather than the same muted pill every
  /// other plan card uses.
  Widget _currentPlanBanner(
    String planName,
    int? daysRemaining,
    DateTime? validUntil,
  ) {
    Gradient gradient = AppGradients.violet;
    Color glow = AppColors.accent;
    String? status;

    if (daysRemaining != null) {
      if (daysRemaining < 0) {
        gradient = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.red, Color(0xFFB91C1C)],
        );
        glow = AppColors.red;
        status = 'Expired';
      } else if (daysRemaining <= 7) {
        gradient = AppGradients.amber;
        glow = AppColors.amber;
        status = daysRemaining == 0
            ? 'Expires today'
            : '$daysRemaining day${daysRemaining == 1 ? '' : 's'} left';
      } else {
        status = '$daysRemaining days left';
      }
    }

    final expiryText = validUntil != null
        ? DateFormat('d MMM yyyy').format(validUntil)
        : null;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppShadows.glow(glow, blur: 16, offset: 7),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.workspace_premium_rounded,
              color: Colors.white,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'CURRENT PLAN',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: Colors.white70,
                    letterSpacing: 0.06,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  planName,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                if (status != null || expiryText != null) ...[
                  const SizedBox(height: 4),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (status != null)
                        Text(
                          status,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      if (status != null && expiryText != null)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Container(
                            width: 3,
                            height: 3,
                            decoration: const BoxDecoration(
                              color: Colors.white54,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                      if (expiryText != null)
                        Text(
                          'Expires $expiryText',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.white70,
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showEnterpriseNote(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.base,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => SafeArea(
        top: false,
        child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 22, 24, 34),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: const BoxDecoration(
                color: AppColors.amberWash,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.apartment_rounded,
                size: 22,
                color: AppColors.amber,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Enterprise is set up with our team',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.textDark,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Agencies and chains are priced on how many listings they run. '
              'Email contact@mavericinfotech.in and we will put a number together.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textMuted,
                fontWeight: FontWeight.w500,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 18),
            NeuButton(label: 'Close', onTap: () => Navigator.pop(context)),
          ],
        ),
        ),
      ),
    );
  }
}

/// What the tenant is using against what the plan allows.
///
/// The website has carried this since the plan page was rebuilt; mobile showed
/// prices with no sense of whether the current plan was already full. A limit
/// with nothing to compare it against does not answer the only question an
/// owner has here, which is "am I close".
class _UsageCard extends StatelessWidget {
  final Map<String, dynamic> usage;
  final List<(String, String)> metered;

  const _UsageCard({required this.usage, required this.metered});

  static const _unlimited = 9999;

  @override
  Widget build(BuildContext context) {
    final used = (usage['usage'] as Map?) ?? {};
    final limits = (usage['limits'] as Map?) ?? {};

    return NeuCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Your usage',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 14),
          ...metered.map((m) {
            final key = m.$1;
            final label = m.$2;
            final u = asInt(used[key]);
            final raw = limits[key];
            // A missing or non-numeric allowance is unknown, not unlimited.
            final limit = raw is num ? raw.toInt() : null;
            final isUnlimited = limit != null && limit >= _unlimited;
            final pct = (limit == null || isUnlimited)
                ? 0.0
                : (u / (limit == 0 ? 1 : limit)).clamp(0.0, 1.0);
            final tight = pct >= 0.8;

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          label,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                      Text(
                        limit == null
                            ? '$u'
                            : isUnlimited
                            ? '$u / ∞'
                            : '$u / $limit',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: tight ? AppColors.red : AppColors.textDark,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: pct,
                      minHeight: 6,
                      backgroundColor: AppColors.surfaceSunken,
                      valueColor: AlwaysStoppedAnimation(
                        tight ? AppColors.red : AppColors.accent,
                      ),
                    ),
                  ),
                  if (tight) ...[
                    const SizedBox(height: 4),
                    Text(
                      limit != null && u >= limit
                          ? 'Limit reached'
                          : 'Nearly at your limit',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.red,
                      ),
                    ),
                  ],
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

/// What a plan includes, and its price as the store will charge it. The price
/// is the store's (its currency and formatting), never the website's rupees.
class _PlanCard extends StatelessWidget {
  final Map<String, dynamic> plan;
  final StorePrices? prices;
  final bool selected;
  final bool isCurrent;
  final VoidCallback onTap;

  const _PlanCard({
    required this.plan,
    this.prices,
    required this.selected,
    required this.isCurrent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final quoteOnly = plan['quote_only'] == true;
    final features = (plan['features'] as List?) ?? [];

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: GestureDetector(
        onTap: onTap,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.base,
                borderRadius: BorderRadius.circular(18),
                border: selected
                    ? Border.all(
                        color: AppColors.accent.withValues(alpha: 0.35),
                        width: 1.5,
                      )
                    : null,
                boxShadow: AppShadows.raised(blur: 12, offset: 5),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${plan['name']}',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: selected
                                    ? AppColors.textDark
                                    : AppColors.textMid,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${plan['description'] ?? ''}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textMuted,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      if (!quoteOnly && prices != null)
                        _PriceBlock(prices: prices!, selected: selected),
                      if (quoteOnly)
                        Text(
                          'Custom',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: selected
                                ? AppColors.accent
                                : AppColors.textMid,
                          ),
                        ),
                    ],
                  ),

                  // Every feature, not the first four. Truncating the list hid
                  // exactly the lines that justify the higher tiers - Pro's
                  // citation management and rank tracking both sat past the
                  // cut - so the more expensive plans looked like the cheaper
                  // ones at a glance. The website lists them all.
                  if (features.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    ...features.map(
                      (f) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 1.5),
                              child: Icon(
                                Icons.check_rounded,
                                size: 14,
                                color: selected
                                    ? AppColors.accent
                                    : AppColors.green,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '$f',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textSub,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (isCurrent)
              Positioned(
                top: -9,
                right: 14,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(7),
                    color: AppColors.green,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.green.withValues(alpha: 0.45),
                        blurRadius: 7,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: const Text(
                    'CURRENT',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      letterSpacing: 0.04,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PriceBlock extends StatelessWidget {
  final StorePrices prices;
  final bool selected;

  const _PriceBlock({required this.prices, required this.selected});

  @override
  Widget build(BuildContext context) {
    final main = prices.monthly ?? prices.yearly!;
    final per = prices.monthly != null ? '/mo' : '/yr';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: main,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: selected ? AppColors.accent : AppColors.textDark,
                ),
              ),
              TextSpan(
                text: per,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
        if (prices.monthly != null && prices.yearly != null) ...[
          const SizedBox(height: 2),
          Text(
            'or ${prices.yearly}/yr',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColors.textMuted,
            ),
          ),
          if (prices.yearlySavingsPct != null)
            Container(
              margin: const EdgeInsets.only(top: 4),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.green.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                'Save ${prices.yearlySavingsPct}% yearly',
                style: const TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.green,
                ),
              ),
            ),
        ],
      ],
    );
  }
}

/// Restore (Apple requires it wherever subscriptions are sold) and the video
/// credit balance. Credit packs are not sold in the app: like subscriptions,
/// they would need store billing.
class _StoreFooter extends StatelessWidget {
  final int videoCredits;
  final bool canRestore;
  final bool busy;
  final VoidCallback onRestore;

  const _StoreFooter({
    required this.videoCredits,
    required this.canRestore,
    required this.busy,
    required this.onRestore,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 16),
      child: Column(
        children: [
          if (videoCredits > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: NeuCard(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    const Icon(Icons.movie_creation_outlined, size: 18, color: AppColors.accent),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Video generation credits',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textDark),
                      ),
                    ),
                    Text(
                      '$videoCredits',
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.accent),
                    ),
                  ],
                ),
              ),
            ),
          if (canRestore)
            TextButton(
              onPressed: busy ? null : onRestore,
              child: const Text(
                'Restore purchases',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.accent),
              ),
            ),
        ],
      ),
    );
  }
}
