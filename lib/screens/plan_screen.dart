import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../providers/app_provider.dart';
import '../providers/auth_provider.dart';
import '../services/analytics_service.dart';
import '../services/api_service.dart';
import '../services/subscription_service.dart';
import '../theme/app_theme.dart';
import '../utils/wire.dart';
import '../widgets/apex_widgets.dart';

/// What this phone can do about the business's plan.
enum PlanControl {
  /// Nothing is being paid for: any plan can be bought.
  open,

  /// Paid through the store on this phone: it can be changed here.
  here,

  /// Paid through the other store, so only a phone with that store can change it.
  otherStore,

  /// Paid on the website, set up by our team, or given for free.
  elsewhere,
}

/// Decides who may be sold a plan. Getting this wrong charges a business twice.
PlanControl planControl({required String planType, required DateTime? validUntil, required String? provider, required String thisStore, DateTime? now}) {
  final running = planType != 'free' && (validUntil == null || validUntil.isAfter(now ?? DateTime.now()));
  if (!running) return PlanControl.open;
  if (provider == 'app_store' || provider == 'play_store') {
    return provider == thisStore ? PlanControl.here : PlanControl.otherStore;
  }
  return PlanControl.elsewhere;
}

/// The plans, and the one place to buy one.
///
/// Names and what each plan includes come from the server; prices come from
/// the App Store or Google Play, because those are what the buyer is charged.
class PlanScreen extends StatefulWidget {
  /// Shown as a tab rather than pushed, so without a back button.
  final bool embedded;

  /// The plan to open on, when they came from something that needs it.
  final String? tier;

  const PlanScreen({super.key, this.embedded = false, this.tier});

  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  List<Map<String, dynamic>> _plans = [];
  Map<String, dynamic>? _usage;
  StoreCatalog _store = const StoreCatalog({}, {});
  OwnedPlan? _owned;
  String? _picked;
  bool _yearly = false;
  bool _loading = true;
  bool _busy = false;
  String? _error;
  String? _storeError;

  @override
  void initState() {
    super.initState();
    SubscriptionService.paywallSeen(widget.tier);
    AnalyticsService.logPaywallShown(widget.tier ?? 'any');
    _load();
  }

  Future<void> _load() async {
    try {
      String? storeError;
      final results = await Future.wait<Object?>([
        ApiService.getAllPlans(),
        ApiService.getBillingUsage(),
        SubscriptionService.catalog(refresh: _store.plans.isEmpty).catchError((Object e) {
          storeError = errorText(e);
          return const StoreCatalog({}, {});
        }),
        SubscriptionService.owned(),
      ]);
      if (!mounted) return;
      setState(() {
        _plans = [
          for (final p in results[0]! as List<dynamic>)
            if (p is Map && SubscriptionService.tiers.contains(p['tier'])) Map<String, dynamic>.from(p),
        ];
        _usage = results[1] as Map<String, dynamic>?;
        _store = results[2]! as StoreCatalog;
        _storeError = storeError;
        _owned = results[3] as OwnedPlan?;
        _error = null;
        _loading = false;
        _picked ??= _firstPick();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = errorText(e);
      });
    }
  }

  /// The plan they came for, or the next one up from what they have.
  String _firstPick() {
    const tiers = SubscriptionService.tiers;
    if (tiers.contains(widget.tier)) return widget.tier!;
    final auth = context.read<AuthProvider>();
    if (_control(auth) == PlanControl.open) return 'growth';
    final now = tiers.indexOf(auth.planType);
    return tiers[(now + 1).clamp(0, tiers.length - 1)];
  }

  PlanControl _control(AuthProvider auth) => planControl(
      planType: auth.planType,
      validUntil: auth.planValidUntil,
      provider: auth.billingProvider,
      thisStore: SubscriptionService.thisStore);

  String _name(String? tier) =>
      _plans.where((p) => p['tier'] == tier).firstOrNull?['name'] as String? ??
      (tier == null || tier.isEmpty ? '' : '${tier[0].toUpperCase()}${tier.substring(1)}');

  // ── Buying ─────────────────────────────────────────────────────────────────

  Future<void> _buy(String tier) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final outcome = await SubscriptionService.buyPlan(tier, yearly: _yearly);
      if (!mounted) return;
      switch (outcome) {
        case PurchaseOutcome.cancelled:
          break;
        case PurchaseOutcome.pending:
          await _tell(Icons.schedule_rounded, 'Payment is on its way',
              'Your bank or ${SubscriptionService.storeName(SubscriptionService.thisStore)} is still confirming it. ${_name(tier)} switches on by itself as soon as it clears.');
        case PurchaseOutcome.startsLater:
          AnalyticsService.logSubscribed(tier);
          await context.read<AuthProvider>().syncStorePlan();
          await _tell(Icons.event_available_rounded, 'Change booked',
              'You keep your current plan until the time you have paid for runs out. Then your new plan starts.');
        case PurchaseOutcome.done:
          AnalyticsService.logSubscribed(tier);
          HapticFeedback.mediumImpact();
          await _unlock(tier);
      }
    } catch (e) {
      if (mounted) showNote(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// The store has the money; now the server has to hear about it. That is
  /// usually instant, so ask a few times before saying it will take a moment.
  Future<void> _unlock(String tier) async {
    final auth = context.read<AuthProvider>();
    final app = context.read<AppProvider>();
    var on = false;
    for (var i = 0; i < 4 && !on; i++) {
      if (i > 0) await Future<void>.delayed(Duration(seconds: i));
      on = await auth.syncStorePlan() && auth.planType == tier;
    }
    await app.refresh();
    await _load();
    if (!mounted) return;
    if (!on) {
      return _tell(Icons.schedule_rounded, 'Payment received',
          'Your plan is being switched on and will be ready in a few minutes. You don’t need to pay again.');
    }
    await _tell(Icons.check_rounded, 'You’re on ${_name(tier)}', 'Everything in your plan is ready to use.',
        good: true, features: _featuresOf(tier).take(5).toList());
  }

  Future<void> _restore() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final found = await SubscriptionService.restore();
      if (!mounted) return;
      if (found) {
        final ok = await context.read<AuthProvider>().syncStorePlan();
        if (!mounted) return;
        await context.read<AppProvider>().refresh();
        await _load();
        if (mounted) showNote(context, ok ? 'Purchases restored' : 'Found your plan. It will be back in a few minutes.');
      } else {
        showNote(context, 'No plan found on this ${SubscriptionService.isApple ? 'Apple ID' : 'Google account'}', error: true);
      }
    } catch (e) {
      if (mounted) showNote(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _tell(IconData icon, String title, String body, {bool good = false, List<String> features = const []}) async {
    if (!mounted) return;
    await showApexSheet<void>(context, title: title, subtitle: body, builder: (sheet) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (features.isNotEmpty) ...[
          for (final f in features) _Feature(f, colour: AppColors.greenDark),
          const SizedBox(height: 10),
        ],
        ApexButton(good ? 'Start using it' : 'OK', expand: true, onTap: () => Navigator.pop(sheet)),
      ]);
    });
    if (good && mounted && !widget.embedded && Navigator.canPop(context)) Navigator.pop(context);
  }

  List<String> _featuresOf(String? tier) =>
      [for (final f in (_plans.where((p) => p['tier'] == tier).firstOrNull?['features'] as List? ?? [])) '$f'];

  // ── Page ───────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final control = _control(auth);
    final body = Column(children: [
      Expanded(
        child: _loading
            ? ListView(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
                children: const [LoadingBlock(84), LoadingBlock(46), LoadingBlock(210), LoadingBlock(96), LoadingBlock(96)])
            : _error != null
                ? ListView(padding: const EdgeInsets.fromLTRB(18, 10, 18, 20), children: [
                    EmptyNote(
                        icon: Icons.cloud_off_rounded,
                        title: 'Plans didn’t load',
                        body: _error!,
                        action: 'Try again',
                        onAction: () {
                          setState(() => _loading = true);
                          _load();
                        })
                  ])
                : _list(auth, control),
      ),
      if (!_loading && _error == null) _checkout(auth, control),
    ]);

    if (widget.embedded) return SafeArea(bottom: false, child: body);
    return Scaffold(backgroundColor: AppColors.base, appBar: const ApexBar(), body: body);
  }

  Widget _list(AuthProvider auth, PlanControl control) {
    final saving = [for (final p in _store.plans.values) p.savingPct ?? 0].fold(0, (a, b) => a > b ? a : b);
    final hasYearly = _store.plans.values.any((p) => p.yearly != null) && _store.plans.values.any((p) => p.monthly != null);
    var i = 0;
    return ListView(
      padding: EdgeInsets.fromLTRB(18, widget.embedded ? 16 : 2, 18, 20),
      children: [
        Rise(
          index: i++,
          child: PageTitle(control == PlanControl.open ? 'Choose your plan' : 'Your plan'),
        ),
        const SizedBox(height: 6),
        if (control == PlanControl.open)
          Text(
            auth.planType == 'free'
                ? 'Connect Google, answer every review and see where you rank. Change or stop any time.'
                : 'Your ${_name(auth.planType)} plan has ended. Pick a plan to carry on where you left off.',
            style: TextStyle(fontSize: 15, height: 1.45, fontWeight: FontWeight.w500, color: AppColors.textMuted),
          )
        else
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Rise(
              index: i++,
              child: _Current(
                  name: _name(auth.planType),
                  until: auth.planValidUntil,
                  renews: control == PlanControl.here && _owned?.tier == auth.planType ? _owned?.renews : null,
                  control: control,
                  provider: auth.billingProvider,
                  onManage: control == PlanControl.here ? SubscriptionService.manage : null),
            ),
          ),
        const SizedBox(height: 18),
        if (hasYearly) ...[
          ApexSegments(
              labels: ['Monthly', saving > 0 ? 'Yearly · save $saving%' : 'Yearly'],
              index: _yearly ? 1 : 0,
              onChanged: (v) => setState(() => _yearly = v == 1)),
          const SizedBox(height: 14),
        ],
        for (final p in _plans)
          Rise(
            index: i++,
            child: _PlanCard(
              name: '${p['name']}',
              about: '${p['description'] ?? ''}',
              features: _featuresOf(p['tier'] as String?),
              offer: _store.plans[p['tier']]?.offer(yearly: _yearly),
              yearly: _yearly,
              picked: _picked == p['tier'],
              current: control != PlanControl.open && auth.planType == p['tier'],
              onTap: () {
                if (_picked == p['tier']) return;
                HapticFeedback.selectionClick();
                setState(() => _picked = p['tier'] as String);
              },
            ),
          ),
        if (_usage != null && control != PlanControl.open) ...[
          const SizedBox(height: 8),
          _UsageCard(usage: _usage!),
        ],
      ],
    );
  }

  Widget _checkout(AuthProvider auth, PlanControl control) {
    final tier = _picked;
    final offer = _store.plans[tier]?.offer(yearly: _yearly);
    final store = SubscriptionService.storeName(SubscriptionService.thisStore);
    const tiers = SubscriptionService.tiers;
    final current = control != PlanControl.open && auth.planType == tier;
    final every = _yearly ? 'year' : 'month';

    Widget button;
    String? small;
    if (control == PlanControl.otherStore) {
      final other = SubscriptionService.storeName(auth.billingProvider);
      button = const ApexButton('Change it where you bought it', expand: true, onTap: null);
      small = 'You pay for this plan through $other. Open LocalApex on that phone to change it, so you are never charged twice.';
    } else if (control == PlanControl.elsewhere) {
      button = const ApexButton('Your plan is already active', expand: true, onTap: null);
      small = 'It isn’t billed by $store, so it can’t be changed here.';
    } else if (offer == null) {
      button = ApexButton('Try again',
          expand: true,
          onTap: SubscriptionService.available
              ? () {
                  setState(() => _loading = true);
                  _load();
                }
              : null);
      small = _storeError ?? 'Plans can’t be bought on this phone right now. Please try again later.';
    } else if (current && (_owned?.tier != tier || _owned!.yearly == _yearly)) {
      button = const ApexButton('This is your plan', expand: true, onTap: null);
      small = _owned?.renews == false
          ? 'To keep it after it ends, tap Manage above and turn renewal back on.'
          : 'Pick another plan to change. To cancel, tap Manage above.';
    } else {
      final up = control == PlanControl.open || tiers.indexOf(tier!) > tiers.indexOf(auth.planType);
      button = ApexButton(
        _busy
            ? 'One moment…'
            : current
                ? 'Switch to paying by the $every'
                : '${control == PlanControl.open ? 'Get' : up ? 'Move up to' : 'Switch to'} ${_name(tier)} · ${offer.price}',
        expand: true,
        loading: _busy,
        onTap: () => _buy(tier!),
      );
      small = '${offer.price} every $every until you cancel. Cancel any time in $store.';
    }

    return DecoratedBox(
      decoration: BoxDecoration(
          color: AppColors.surface, border: Border(top: BorderSide(color: AppColors.border))),
      child: SafeArea(
        top: false,
        bottom: !widget.embedded,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 4),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            button,
            const SizedBox(height: 8),
            Text(small,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, height: 1.4, fontWeight: FontWeight.w500, color: AppColors.textMuted)),
            Wrap(alignment: WrapAlignment.center, children: [
              if (SubscriptionService.available) _link('Restore purchases', _busy ? null : _restore),
              _link('Terms', () => _open(SubscriptionService.termsUrl)),
              _link('Privacy', () => _open(SubscriptionService.privacyUrl)),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _link(String label, VoidCallback? onTap) => TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
            foregroundColor: AppColors.accentDark,
            minimumSize: const Size(44, 40),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            textStyle: const TextStyle(fontFamily: 'PlusJakartaSans', fontSize: 12.5, fontWeight: FontWeight.w700)),
        child: Text(label),
      );

  Future<void> _open(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.inAppBrowserView);
}

/// The plan they have, when it runs to, and who bills it.
class _Current extends StatelessWidget {
  final String name;
  final DateTime? until;

  /// Null when the store on this phone cannot say.
  final bool? renews;
  final PlanControl control;
  final String? provider;
  final VoidCallback? onManage;
  const _Current({required this.name, required this.until, this.renews, required this.control, required this.provider, this.onManage});

  @override
  Widget build(BuildContext context) {
    final date = until == null ? null : DateFormat('d MMM yyyy').format(until!.toLocal());
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 12, 16),
      decoration: BoxDecoration(color: AppColors.shell, borderRadius: BorderRadius.circular(20)),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name.toUpperCase(), style: AppText.display(32, color: Colors.white)),
            const SizedBox(height: 5),
            Text(
              [
                if (date != null)
                  '${switch (renews) { true => 'Renews on', false => 'Cancelled. Ends on', null => 'Paid until' }} $date'
                else 'Active, with no end date',
                if (control == PlanControl.here || control == PlanControl.otherStore)
                  'Billed by ${SubscriptionService.storeName(provider)}',
              ].join('\n'),
              style: TextStyle(fontSize: 13.5, height: 1.45, fontWeight: FontWeight.w500, color: AppColors.onShellMuted),
            ),
          ]),
        ),
        if (onManage != null)
          TextButton(
            onPressed: onManage,
            style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                backgroundColor: AppColors.shellLight,
                minimumSize: const Size(44, 44),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                textStyle: const TextStyle(fontFamily: 'PlusJakartaSans', fontSize: 13.5, fontWeight: FontWeight.w700)),
            child: const Text('Manage'),
          ),
      ]),
    );
  }
}

/// One plan. The picked one opens to show what it includes.
class _PlanCard extends StatelessWidget {
  final String name, about;
  final List<String> features;
  final StoreOffer? offer;
  final bool yearly, picked, current;
  final VoidCallback onTap;

  const _PlanCard({
    required this.name,
    required this.about,
    required this.features,
    required this.offer,
    required this.yearly,
    required this.picked,
    required this.current,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ms = reduceMotion(context) ? 0 : 240;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        selected: picked,
        child: Pressable(
          onTap: onTap,
          scale: .985,
          child: AnimatedContainer(
            duration: Duration(milliseconds: ms),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.fromLTRB(16, 15, 16, 15),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: picked ? AppColors.accent : AppColors.border, width: 2),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2, right: 12),
                  child: Icon(picked ? Icons.check_circle_rounded : Icons.circle_outlined,
                      size: 24, color: picked ? AppColors.accent : AppColors.textHint),
                ),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      Text(name, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textDark)),
                      if (current)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(color: AppColors.greenWash, borderRadius: BorderRadius.circular(8)),
                          child: const Text('Your plan',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.greenDark)),
                        ),
                    ]),
                    if (about.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(about,
                            style: TextStyle(
                                fontSize: 13, height: 1.35, fontWeight: FontWeight.w500, color: AppColors.textMuted)),
                      ),
                  ]),
                ),
                if (offer != null) ...[
                  const SizedBox(width: 10),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(offer!.price, style: AppText.display(27, color: AppColors.textDark)),
                    const SizedBox(height: 3),
                    Text(yearly ? 'a year' : 'a month',
                        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.textMuted)),
                    if (yearly && offer!.perMonth != null)
                      Text('${offer!.perMonth} a month',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.textMuted)),
                  ]),
                ],
              ]),
              AnimatedSize(
                duration: Duration(milliseconds: ms),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: picked && features.isNotEmpty
                    ? Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: Column(children: [for (final f in features) _Feature(f)]),
                      )
                    : const SizedBox(width: double.infinity),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Feature extends StatelessWidget {
  final String text;
  final Color? colour;
  const _Feature(this.text, {this.colour});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.only(top: 1, right: 10),
            child: Icon(Icons.check_rounded, size: 18, color: colour ?? AppColors.accent),
          ),
          Expanded(
            child: Text(text,
                style: TextStyle(fontSize: 14, height: 1.35, fontWeight: FontWeight.w600, color: AppColors.textMid)),
          ),
        ]),
      );
}

/// How much of the plan is used up, so "do I need a bigger one" has an answer.
class _UsageCard extends StatelessWidget {
  final Map<String, dynamic> usage;
  const _UsageCard({required this.usage});

  static const _rows = [
    ('locations', 'Businesses'),
    ('users', 'Team members'),
    ('reviews', 'Reviews this month'),
    ('ai_replies_per_month', 'AI replies this month'),
    ('graphics_per_month', 'Graphics this month'),
    ('video_scripts_per_month', 'Video scripts this month'),
  ];

  @override
  Widget build(BuildContext context) {
    final used = usage['usage'] as Map? ?? {}, limits = usage['limits'] as Map? ?? {};
    final rows = [
      for (final (key, label) in _rows)
        if (limits[key] is num && asInt(limits[key]) > 0) (label, asInt(used[key]), asInt(limits[key])),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return ApexCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SectionLabel('What you’ve used'),
        for (final (label, u, limit) in rows) _row(label, u, limit),
      ]),
    );
  }

  Widget _row(String label, int u, int limit) {
    final endless = limit >= 9999;
    final part = endless ? 0.0 : (u / limit).clamp(0.0, 1.0);
    final colour = part >= 1 ? AppColors.red : part >= .8 ? AppColors.amber : AppColors.accent;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 5, 2, 7),
      child: Column(children: [
        Row(children: [
          Expanded(
              child: Text(label,
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppColors.textMid))),
          Text(endless ? '${grouped(u)} · no limit' : '${grouped(u)} of ${grouped(limit)}',
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: part >= 1 ? AppColors.red : AppColors.textDark)),
        ]),
        if (!endless) ...[
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
                value: part, minHeight: 6, backgroundColor: AppColors.surfaceSunken, color: colour),
          ),
        ],
      ]),
    );
  }
}
