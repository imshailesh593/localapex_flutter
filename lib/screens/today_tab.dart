import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_nav.dart';
import '../providers/app_provider.dart';
import '../providers/auth_provider.dart';
import '../theme/app_theme.dart';
import '../utils/wire.dart';
import '../widgets/apex_widgets.dart';
import '../widgets/business_switcher.dart';
import '../widgets/free_preview.dart';
import '../widgets/rank_route.dart';
import 'autopilot_screen.dart';
import 'business_audit_screen.dart';
import 'business_details_screen.dart';
import 'campaigns_screen.dart';
import 'citations_screen.dart';
import 'connect_gbp_screen.dart';
import 'insights_screen.dart';
import 'keywords_screen.dart';
import 'manage_businesses_screen.dart';
import 'notifications_screen.dart';
import 'plan_screen.dart';
import 'profile_screen.dart';
import 'qa_screen.dart';
import 'reports_screen.dart';
import 'review_requests_screen.dart';

/// What needs the owner today, and where they stand on Google.
class TodayTab extends StatelessWidget {
  const TodayTab({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final auth = context.watch<AuthProvider>();
    void open(Widget page) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));

    final firstLoad = app.locations.isEmpty && app.loadingDashboard;
    final items = <Widget>[
      _Header(app: app, auth: auth),
      if (firstLoad) ...const [LoadingBlock(236), LoadingBlock(150), LoadingBlock(96)] else ...[
        // No plan but Google connected: a real look at their business, then
        // what a plan does about it. Before connecting, the banner and the
        // Connect Google button are the way in.
        if (auth.needsPlan && app.hasGbpConnected)
          FreePreview(onUpgrade: () => open(const PlanScreen()))
        else ...[
          if (auth.needsPlan)
            _Banner(
              icon: Icons.workspace_premium_rounded,
              title: 'Choose a plan to get started',
              body: 'Connect Google, reply to reviews and see where you rank.',
              onTap: () => open(const PlanScreen()),
            ),
          _Hero(app: app, locked: auth.needsPlan),
          _NeedsYou(app: app, open: open),
          if (app.insights != null) _Numbers(insights: app.insights!, onMore: () => open(const InsightsScreen())),
        ],
        _Tools(app: app, open: open, locked: auth.needsPlan),
        if (!auth.needsPlan && auth.planType != 'enterprise')
          _Banner(
            icon: Icons.trending_up_rounded,
            title: 'See what the next plan adds',
            body: 'More keywords, AI replies and graphics each month.',
            onTap: () => open(const PlanScreen()),
          ),
      ],
    ];

    return RefreshIndicator(
      color: AppColors.accent,
      backgroundColor: AppColors.surface,
      onRefresh: app.refresh,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
        itemCount: items.length,
        separatorBuilder: (_, i) => SizedBox(height: i == 0 ? 10 : 14),
        itemBuilder: (_, i) => i == 0 ? items[0] : Rise(index: i - 1, child: items[i]),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final AppProvider app;
  final AuthProvider auth;
  const _Header({required this.app, required this.auth});

  @override
  Widget build(BuildContext context) {
    final loc = app.selectedLocation;
    final rating = asDouble(loc?['google_rating']) > 0 ? asDouble(loc?['google_rating']) : asDouble(loc?['avg_rating']);
    final reviews = asInt(loc?['google_review_count']) > 0 ? asInt(loc?['google_review_count']) : asInt(loc?['total']);
    final sub = [
      if ((loc?['city'] as String?)?.isNotEmpty == true) loc['city'] as String,
      if (rating > 0) '${rating.toStringAsFixed(1)} ★ from ${grouped(reviews)}',
    ].join(' · ');

    return Row(children: [
      Expanded(
        child: Pressable(
          label: 'Switch business',
          onTap: () => showBusinessSwitcher(context, app),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(
                  child: Text(loc == null ? auth.tenantName : '${loc['store_name']}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 17, height: 1.25, fontWeight: FontWeight.w800, color: AppColors.textDark)),
                ),
                Icon(Icons.keyboard_arrow_down_rounded, size: 21, color: AppColors.textDark),
              ]),
              if (sub.isNotEmpty)
                Text(sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.textMuted)),
            ]),
          ),
        ),
      ),
      const SizedBox(width: 10),
      Pressable(
        label: app.unreadNotifications > 0 ? 'Notifications, ${app.unreadNotifications} new' : 'Notifications',
        onTap: () async {
          await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const NotificationsScreen()));
          app.loadUnreadCount();
        },
        child: Stack(clipBehavior: Clip.none, children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
                color: AppColors.surface, shape: BoxShape.circle, border: Border.all(color: AppColors.border)),
            child: Icon(Icons.notifications_none_rounded, size: 22, color: AppColors.textDark),
          ),
          if (app.unreadNotifications > 0) Positioned(top: -3, right: -4, child: CountBadge(app.unreadNotifications)),
        ]),
      ),
      const SizedBox(width: 9),
      Pressable(
        label: 'Your profile',
        onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const ProfileScreen())),
        child: CircleAvatar(
          radius: 21,
          backgroundColor: AppColors.accentDark,
          child: Text(auth.userInitial,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white)),
        ),
      ),
    ]);
  }
}

/// Position on Google for the best-placed keyword, as a route.
class _Hero extends StatelessWidget {
  final AppProvider app;
  final bool locked;
  const _Hero({required this.app, required this.locked});

  @override
  Widget build(BuildContext context) {
    final trackers = app.trackers;
    if (locked || trackers == null) return const SizedBox.shrink();

    if (trackers.isEmpty) {
      if (app.selectedLocation == null) return const SizedBox.shrink();
      return ApexCard(
        onTap: () => goHomeTab(HomeTab.ranking),
        child: Row(children: [
          CircleAvatar(
              radius: 24,
              backgroundColor: AppColors.accentWash,
              child: Icon(Icons.location_on_rounded, color: AppColors.accent)),
          const SizedBox(width: 13),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Where do you come up on Google?',
                  style: TextStyle(fontSize: 15.5, height: 1.3, fontWeight: FontWeight.w800, color: AppColors.textDark)),
              const SizedBox(height: 2),
              Text('Add a search like “dentist near me” and see your position every week.',
                  style: TextStyle(fontSize: 13, height: 1.4, fontWeight: FontWeight.w500, color: AppColors.textMuted)),
            ]),
          ),
          Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
        ]),
      );
    }

    // The keyword they do best on. One that is not found yet comes last.
    final best = [...trackers]
      ..sort((a, b) => (AppProvider.latestPosition(a) ?? 99).compareTo(AppProvider.latestPosition(b) ?? 99));
    final tracker = best.first;
    final position = AppProvider.latestPosition(tracker);
    final saved = app.positionsFor(tracker['id'] as String);
    final route = saved.isEmpty ? [position] : saved;

    return Pressable(
      label: position == null
          ? 'Not in the first 20 results for ${tracker['keyword']}. Open Ranking.'
          : 'Number $position for ${tracker['keyword']}. Open Ranking.',
      onTap: () => goHomeTab(HomeTab.ranking, trackerId: tracker['id'] as String),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
            color: AppColors.surface, borderRadius: BorderRadius.circular(22), border: Border.all(color: AppColors.border)),
        child: Column(children: [
          RankRoute(positions: route, compact: true),
          RankStrip(
            position: position,
            keyword: '${tracker['keyword']}',
            change: positionChange(route),
            trailing: const Padding(
              padding: EdgeInsets.only(left: 6),
              child: Icon(Icons.chevron_right_rounded, color: Colors.white),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Places gained since the check before, or null when there is nothing to compare.
int? positionChange(List<int?> route) {
  if (route.length < 2) return null;
  final now = route.last, before = route[route.length - 2];
  return now == null || before == null ? null : before - now;
}

class _Task {
  final IconData icon;
  final Color tint, color;
  final String title, body;
  final VoidCallback onTap;
  _Task(this.icon, this.tint, this.color, this.title, this.body, this.onTap);
}

class _NeedsYou extends StatelessWidget {
  final AppProvider app;
  final void Function(Widget) open;
  const _NeedsYou({required this.app, required this.open});

  @override
  Widget build(BuildContext context) {
    if (app.locations.isEmpty && app.reviewStats == null) return const SizedBox.shrink();
    final unread = asInt(app.reviewStats?['unread']);
    final approvals = app.totalPendingSuggestions;
    final fixes = (app.audit?['priority_actions'] as List?)?.length ?? 0;
    final missing = [...?(app.business?['missing'] as List?)].where((m) => m != 'services').toList();
    String s(int n) => n == 1 ? '' : 's';

    final tasks = [
      if (!app.hasGbpConnected)
        _Task(Icons.link_rounded, AppColors.redWash, AppColors.red, 'Connect your Google listing',
            'Nothing can update until this is done', () => open(const ConnectGBPScreen())),
      if (unread > 0)
        _Task(Icons.star_rounded, AppColors.highlightWash, AppColors.amber, 'Reply to $unread review${s(unread)}',
            'AI writes it, you check and post', () => goHomeTab(HomeTab.reviews, needsReply: true)),
      if (approvals > 0)
        _Task(Icons.bolt_rounded, AppColors.accentWash, AppColors.accent, 'Approve $approvals draft${s(approvals)}',
            'Autopilot is waiting for your OK', () => open(const AutopilotScreen())),
      if (fixes > 0)
        _Task(Icons.build_rounded, AppColors.accentWash, AppColors.accent, 'Fix $fixes thing${s(fixes)} on your listing',
            'Each one helps you show up more', () => open(const BusinessAuditScreen())),
      if (missing.isNotEmpty)
        _Task(Icons.badge_rounded, AppColors.surfaceSunken, AppColors.textSub, 'Finish your business details',
            'Add your ${missing.join(', ')} for graphics', () => open(const BusinessDetailsScreen())),
    ];

    if (tasks.isEmpty) {
      return ApexCard(
        child: Row(children: [
          const CircleAvatar(
              radius: 21, backgroundColor: AppColors.greenWash, child: Icon(Icons.check_rounded, color: AppColors.greenDark)),
          const SizedBox(width: 13),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('You’re all caught up',
                  style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: AppColors.textDark)),
              Text('We’ll tell you when a review or question comes in.',
                  style: TextStyle(fontSize: 13, height: 1.35, fontWeight: FontWeight.w500, color: AppColors.textMuted)),
            ]),
          ),
        ]),
      );
    }

    return ApexCard(
      padding: const EdgeInsets.only(top: 13, bottom: 3),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15),
          child: Text('Needs you · ${tasks.length}',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
        ),
        const SizedBox(height: 3),
        for (final (i, t) in tasks.indexed) ...[
          if (i > 0) Divider(height: 1, color: AppColors.border),
          Pressable(
            onTap: t.onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
              child: Row(children: [
                Container(
                    width: 39,
                    height: 39,
                    decoration: BoxDecoration(color: t.tint, borderRadius: BorderRadius.circular(12)),
                    child: Icon(t.icon, size: 20, color: t.color)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t.title,
                        style: TextStyle(
                            fontSize: 14.5, height: 1.3, fontWeight: FontWeight.w700, color: AppColors.textDark)),
                    Text(t.body,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: AppColors.textMuted)),
                  ]),
                ),
                Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.textMuted),
              ]),
            ),
          ),
        ],
      ]),
    );
  }
}

/// Google's numbers. Tapping one says what it means, in a sentence.
class _Numbers extends StatefulWidget {
  final Map<String, dynamic> insights;
  final VoidCallback onMore;
  const _Numbers({required this.insights, required this.onMore});

  @override
  State<_Numbers> createState() => _NumbersState();
}

class _NumbersState extends State<_Numbers> {
  static const _rows = [
    ('Views', 'total_views', 'views_change_pct', 'How many times your business showed up on Google Search and Maps.'),
    ('Searches', 'total_searches', 'searches_change_pct', 'Times people found you by searching on Google.'),
    ('Calls', 'total_calls', 'calls_change_pct', 'Taps on the Call button on your Google listing.'),
    ('Directions', 'total_directions', 'directions_change_pct', 'People who asked Google for directions to you.'),
  ];
  int? _open;

  @override
  Widget build(BuildContext context) => Column(children: [
        SectionLabel('Last 30 days on Google',
            trailing: Pressable(
              onTap: widget.onMore,
              child: Text('See more',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.accent)),
            )),
        ApexCard(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final (i, (label, key, pct, _)) in _rows.indexed) ...[
              if (i > 0) Container(width: 1, height: 58, color: AppColors.border),
              Expanded(
                child: Pressable(
                  onTap: () => setState(() => _open = _open == i ? null : i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(label,
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: _open == i ? AppColors.accent : AppColors.textMuted)),
                      ),
                      const SizedBox(height: 3),
                      FittedBox(
                          fit: BoxFit.scaleDown,
                          child: CountUp(asInt(widget.insights[key]), style: AppText.display(27, weight: 800))),
                      const SizedBox(height: 2),
                      _Change(asInt(widget.insights[pct])),
                    ]),
                  ),
                ),
              ),
            ],
          ]),
        ),
        AnimatedSize(
          duration: Duration(milliseconds: reduceMotion(context) ? 0 : 240),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _open == null
              ? const SizedBox(width: double.infinity)
              : Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  decoration: BoxDecoration(color: AppColors.shell, borderRadius: BorderRadius.circular(15)),
                  child: Text(_rows[_open!].$4,
                      style: const TextStyle(
                          fontSize: 13.5, height: 1.4, fontWeight: FontWeight.w600, color: Colors.white)),
                ),
        ),
      ]);
}

class _Change extends StatelessWidget {
  final int pct;
  const _Change(this.pct);

  @override
  Widget build(BuildContext context) => Text(pct == 0 ? 'same' : '${pct > 0 ? '+' : '−'}${pct.abs()}%',
      style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: pct > 0
              ? AppColors.greenDark
              : pct < 0
                  ? AppColors.red
                  : AppColors.textMuted));
}

class _Tools extends StatelessWidget {
  final AppProvider app;
  final void Function(Widget) open;

  /// No plan: every tool but the business list opens the plans instead.
  final bool locked;
  const _Tools({required this.app, required this.open, this.locked = false});

  @override
  Widget build(BuildContext context) {
    final tools = <(IconData, String, Widget)>[
      (Icons.forum_rounded, 'Ask for reviews', const ReviewRequestsScreen()),
      (Icons.bolt_rounded, 'Autopilot', const AutopilotScreen()),
      (Icons.bar_chart_rounded, 'Insights', const InsightsScreen()),
      (Icons.help_rounded, 'Questions', const QaScreen()),
      (Icons.fact_check_rounded, 'Listing check', const BusinessAuditScreen()),
      (Icons.search_rounded, 'What people search', const KeywordsScreen()),
      (Icons.campaign_rounded, 'Campaigns', const CampaignsScreen()),
      (Icons.public_rounded, 'Other listings', const CitationsScreen()),
      (Icons.description_rounded, 'Reports', const ReportsScreen()),
      (Icons.storefront_rounded, 'Your businesses', const ManageBusinessesScreen()),
    ];
    return Column(children: [
      const SectionLabel('Tools'),
      ApexCard(
        padding: const EdgeInsets.fromLTRB(6, 14, 6, 6),
        child: LayoutBuilder(builder: (context, box) {
          // Fewer per row when the person uses large text.
          final perRow = MediaQuery.textScalerOf(context).scale(10) > 13 ? 3 : 4;
          return Wrap(children: [
            for (final (icon, label, page) in tools)
              SizedBox(
                width: box.maxWidth / perRow,
                child: Pressable(
                  onTap: () => open(locked && page is! ManageBusinessesScreen ? const PlanScreen() : page),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                    child: Column(children: [
                      Stack(clipBehavior: Clip.none, children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(color: AppColors.accentWash, borderRadius: BorderRadius.circular(15)),
                          child: Icon(icon, size: 22, color: AppColors.accent),
                        ),
                        if (locked && page is! ManageBusinessesScreen)
                          Positioned(
                            right: -4,
                            top: -4,
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(color: AppColors.shell, shape: BoxShape.circle),
                              child: const Icon(Icons.lock_rounded, size: 11, color: Colors.white),
                            ),
                          ),
                      ]),
                      const SizedBox(height: 6),
                      Text(label,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 11.5, height: 1.25, fontWeight: FontWeight.w600, color: AppColors.textMid)),
                    ]),
                  ),
                ),
              ),
          ]);
        }),
      ),
    ]);
  }
}

class _Banner extends StatelessWidget {
  final IconData icon;
  final String title, body;
  final VoidCallback onTap;
  const _Banner({required this.icon, required this.title, required this.body, required this.onTap});

  @override
  Widget build(BuildContext context) => ApexCard(
        onTap: onTap,
        color: AppColors.shell,
        child: Row(children: [
          Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: AppColors.highlight, borderRadius: BorderRadius.circular(13)),
              child: Icon(icon, size: 21, color: AppColors.shell)),
          const SizedBox(width: 13),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Colors.white)),
              Text(body,
                  style: TextStyle(
                      fontSize: 13, height: 1.35, fontWeight: FontWeight.w500, color: Colors.white.withValues(alpha: .78))),
            ]),
          ),
          const Icon(Icons.chevron_right_rounded, color: Colors.white),
        ]),
      );
}
