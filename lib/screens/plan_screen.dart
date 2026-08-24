import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../providers/app_provider.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../utils/wire.dart';
import '../widgets/neu_widgets.dart';
import 'payment_screen.dart';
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
  bool _annual = false;
  String? _selectedTier;
  List<dynamic> _plans = [];
  Map<String, dynamic>? _usage;
  bool _loading = true;
  String? _error;

  /// Only the numeric allowances can be metered. The rest of a limits row is
  /// feature booleans, which would be nonsense as a progress bar.
  static const _metered = [
    ('locations', 'Locations'),
    ('users', 'Team members'),
    ('reviews', 'Reviews this month'),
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
      ]);
      final plans = results[0] as List<dynamic>;
      if (!mounted) return;
      setState(() {
        _plans = plans;
        _usage = results[1] as Map<String, dynamic>?;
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

  Map<String, dynamic>? get _selected {
    if (_selectedTier == null) return null;
    for (final p in _plans) {
      if (p['tier'] == _selectedTier)
        return Map<String, dynamic>.from(p as Map);
    }
    return null;
  }

  String _money(num v) {
    // 1,999 rather than 1999. Indian grouping past a thousand is 1,99,999, but
    // no plan reaches that, so the simple case is the honest one to implement.
    final s = v.toInt().toString();
    if (s.length <= 3) return s;
    return '${s.substring(0, s.length - 3)},${s.substring(s.length - 3)}';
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
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22),
          child: Align(
            alignment: Alignment.centerLeft,
            child: _billingSwitcher(),
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              _annual
                  ? 'Billed once a year. Two months free.'
                  : 'Switch to annual for two months free.',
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
              itemCount: _plans.length + 1,
              itemBuilder: (_, rawIndex) {
                if (rawIndex == 0) {
                  return _usage == null
                      ? const SizedBox.shrink()
                      : Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: _UsageCard(usage: _usage!, metered: _metered),
                        );
                }

                final i = rawIndex - 1;
                final p = Map<String, dynamic>.from(_plans[i] as Map);
                final tier = p['tier'] as String?;
                return _PlanCard(
                  plan: p,
                  annual: _annual,
                  selected: _selectedTier == tier,
                  isCurrent: currentPlan == tier,
                  money: _money,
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
              final isCurrent = currentPlan == sel['tier'];
              final quoteOnly = sel['quote_only'] == true;

              if (isCurrent) {
                return NeuButton(label: 'Your current plan', onTap: null);
              }

              // Enterprise has no self-serve price. Sending someone to a
              // checkout for a plan that is quoted would charge them zero.
              if (quoteOnly) {
                return NeuButton(
                  label: 'Talk to us about ${sel['name']}',
                  onTap: () => _showEnterpriseNote(context),
                );
              }

              // Direction matters. The plans arrive ordered by sort_order, so
              // position in the list is the ladder. Labelling a cheaper plan
              // "Continue with Pro" to a customer already on Enterprise
              // invites them to downgrade while believing they are buying up.
              final currentIdx = _plans.indexWhere(
                (p) => p['tier'] == currentPlan,
              );
              final selIdx = _plans.indexWhere((p) => p['tier'] == sel['tier']);
              final known = currentIdx >= 0 && selIdx >= 0;
              final label = !known
                  ? 'Subscribe to ${sel['name']}'
                  : selIdx > currentIdx
                  ? 'Upgrade to ${sel['name']}'
                  : 'Switch to ${sel['name']}';

              final price = asInt(
                _annual ? sel['price_yearly'] : sel['price_monthly'],
              );
              return NeuButton(
                label: label,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => PaymentScreen(
                      plan: sel['name'] as String? ?? '',
                      price: '₹${_money(price)}',
                      planKey:
                          '${sel['tier']}_${_annual ? 'annual' : 'monthly'}',
                      isAnnual: _annual,
                      features: ((sel['features'] as List?) ?? [])
                          .map((f) => f.toString())
                          .toList(),
                    ),
                  ),
                ),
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

  Widget _billingSwitcher() {
    return NeuInset(
      borderRadius: 13,
      padding: const EdgeInsets.all(4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: ['Monthly', 'Annual'].asMap().entries.map((e) {
          final isAnnual = e.key == 1;
          final active = _annual == isAnnual;
          return GestureDetector(
            onTap: () => setState(() => _annual = isAnnual),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                gradient: active ? AppGradients.violet : null,
                boxShadow: active
                    ? [
                        BoxShadow(
                          color: AppColors.accent.withValues(alpha: 0.4),
                          blurRadius: 5,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    e.value,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: active ? Colors.white : AppColors.textFaint,
                    ),
                  ),
                  // The old badge here read "−25%", which no plan offers:
                  // annual is twelve months for the price of ten, about 17%.
                  // Naming the terms avoids quoting a discount that does not
                  // exist.
                  if (isAnnual && !active) ...[
                    const SizedBox(width: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.greenWash,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text(
                        '2 months free',
                        style: TextStyle(
                          fontSize: 8,
                          fontWeight: FontWeight.w800,
                          color: AppColors.green,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        }).toList(),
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
      builder: (_) => Padding(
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
              'Enterprise is quoted',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.textDark,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Agencies and chains are priced on how many listings they run. '
              'Email sales@localapex.com and we will put a number together.',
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

class _PlanCard extends StatelessWidget {
  final Map<String, dynamic> plan;
  final bool annual;
  final bool selected;
  final bool isCurrent;
  final String Function(num) money;
  final VoidCallback onTap;

  const _PlanCard({
    required this.plan,
    required this.annual,
    required this.selected,
    required this.isCurrent,
    required this.money,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final quoteOnly = plan['quote_only'] == true;
    final price = asInt(annual ? plan['price_yearly'] : plan['price_monthly']);
    final monthly = asInt(plan['price_monthly']);
    final yearly = asInt(plan['price_yearly']);
    final features = (plan['features'] as List?) ?? [];
    final saving = monthly * 12 - yearly;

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
                        )
                      else
                        RichText(
                          text: TextSpan(
                            text: '₹${money(price)}',
                            style: TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                              color: selected
                                  ? AppColors.accent
                                  : AppColors.textMid,
                            ),
                            children: [
                              TextSpan(
                                text: annual ? '/yr' : '/mo',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textFaint,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),

                  if (!quoteOnly && annual && saving > 0) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Saves ₹${money(saving)} a year',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.green,
                      ),
                    ),
                  ],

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
