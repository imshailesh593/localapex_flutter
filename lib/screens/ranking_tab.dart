import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_nav.dart';
import '../providers/app_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/apex_widgets.dart';
import '../widgets/business_switcher.dart';
import '../widgets/rank_route.dart';
import 'plan_screen.dart';
import 'rankings_screen.dart';
import 'today_tab.dart' show positionChange;

/// Where the business comes up on Google Maps for each search it tracks.
class RankingTab extends StatefulWidget {
  const RankingTab({super.key});

  @override
  State<RankingTab> createState() => _RankingTabState();
}

class _RankingTabState extends State<RankingTab> {
  String? _selected;
  bool _checking = false;
  bool _adding = false;

  @override
  void initState() {
    super.initState();
    homeLink.addListener(_follow);
    _follow();
  }

  @override
  void dispose() {
    homeLink.removeListener(_follow);
    super.dispose();
  }

  /// Opens on the keyword an alert was about.
  void _follow() {
    final link = homeLink.value;
    if (link?.tab != HomeTab.ranking || link?.trackerId == null) return;
    _selected = link!.trackerId;
    if (mounted) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? setState(() {}) : null);
  }

  void _problem(Object e) {
    if (!mounted) return;
    final upgrade = e is ApiException && e.needsUpgrade;
    showNote(context, errorText(e),
        error: true,
        action: upgrade ? 'See plans' : null,
        onAction: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const PlanScreen())));
  }

  Future<void> _check(Map<String, dynamic> tracker) async {
    final app = context.read<AppProvider>();
    setState(() => _checking = true);
    try {
      final r = await ApiService.checkRank(tracker['id'] as String);
      if (r['error'] != null) throw Exception('Google did not answer. Try again in a minute.');
      await app.loadRanks();
      final now = app.trackers?.where((t) => t['id'] == tracker['id']).map(AppProvider.latestPosition).firstOrNull;
      if (mounted) {
        showNote(context,
            now == null ? 'Checked. Not in the first 20 for “${tracker['keyword']}” yet.' : 'Checked. You’re #$now for “${tracker['keyword']}”.');
      }
    } catch (e) {
      _problem(e);
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _add() async {
    final app = context.read<AppProvider>();
    final loc = app.selectedLocation;
    if (loc == null) return;
    final text = TextEditingController();
    final city = (loc['city'] as String?)?.toLowerCase() ?? '';
    final category = (loc['category'] as String?)?.toLowerCase() ?? '';
    final ideas = [
      if (category.isNotEmpty) '$category near me',
      if (category.isNotEmpty && city.isNotEmpty) '$category in $city',
      if (category.isNotEmpty) 'best $category',
    ];
    final keyword = await showApexSheet<String>(
      context,
      title: 'Add a search',
      subtitle: 'What would a customer type into Google to find you?',
      builder: (context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextField(
          controller: text,
          autofocus: true,
          maxLength: 80,
          textInputAction: TextInputAction.done,
          onSubmitted: (v) => Navigator.pop(context, v),
          decoration: fieldStyle('e.g. ${ideas.firstOrNull ?? 'dentist near me'}'),
        ),
        if (ideas.isNotEmpty)
          Wrap(spacing: 7, runSpacing: 7, children: [
            for (final idea in ideas)
              ActionChip(
                  label: Text(idea),
                  backgroundColor: AppColors.surfaceSunken,
                  side: BorderSide.none,
                  shape: const StadiumBorder(),
                  onPressed: () => text.text = idea),
          ]),
        const SizedBox(height: 16),
        ApexButton('Add and check it', expand: true, onTap: () => Navigator.pop(context, text.text)),
      ]),
    );
    final clean = keyword?.trim() ?? '';
    if (clean.isEmpty || !mounted) return;

    setState(() => _adding = true);
    try {
      final t = await ApiService.addRankTracker(loc['id'] as String, clean);
      _selected = t['id'] as String?;
      await app.loadRanks();
      if (!mounted) return;
      final position = (t['latest_rank'] as Map?)?['rank_position'];
      showNote(
          context,
          t['latest_rank'] == null
              ? 'Added. It will be checked this week.'
              : position == null
                  ? 'Added. Not in the first 20 yet.'
                  : 'Added. You’re #$position right now.');
    } catch (e) {
      _problem(e);
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  Future<void> _remove(Map<String, dynamic> tracker) async {
    final app = context.read<AppProvider>();
    final sure = await showApexSheet<bool>(
      context,
      title: 'Stop tracking?',
      subtitle: '“${tracker['keyword']}” will no longer be checked. This frees one place in your plan.',
      builder: (context) => Row(children: [
        Expanded(
            child: ApexButton('Keep', kind: ApexButtonKind.quiet, expand: true, onTap: () => Navigator.pop(context, false))),
        const SizedBox(width: 10),
        Expanded(child: ApexButton('Stop tracking', expand: true, onTap: () => Navigator.pop(context, true))),
      ]),
    );
    if (sure != true) return;
    try {
      await ApiService.deleteRankTracker(tracker['id'] as String);
      await app.loadRanks();
    } catch (e) {
      _problem(e);
    }
  }

  void _explain(Map<String, dynamic> tracker, int? position) => showApexSheet<void>(
        context,
        title: 'How ranking works',
        builder: (context) {
          final style = TextStyle(fontSize: 15, height: 1.5, fontWeight: FontWeight.w500, color: AppColors.textSub);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(
                position == null
                    ? 'When someone near you searches “${tracker['keyword']}” on Google Maps, you are not in the first 20 results yet.'
                    : 'When someone near you searches “${tracker['keyword']}” on Google Maps, you are number $position in the list.',
                style: style),
            const SizedBox(height: 12),
            Text('We check every search once a week. Each dot is one check, and the pin is where you are now. Higher is better: #1 is the top of the list.',
                style: style),
            const SizedBox(height: 12),
            Text('Replying to reviews and posting regularly help you climb.', style: style),
            const SizedBox(height: 18),
            ApexButton('Got it', expand: true, onTap: () => Navigator.pop(context)),
          ]);
        },
      );

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final trackers = app.trackers;
    final tracker = trackers == null || trackers.isEmpty
        ? null
        : trackers.firstWhere((t) => t['id'] == _selected, orElse: () => trackers.first);
    final position = tracker == null ? null : AppProvider.latestPosition(tracker);
    final saved = tracker == null ? const <int?>[] : app.positionsFor(tracker['id'] as String);
    final route = saved.isEmpty ? [position] : saved;
    final limit = app.trackerLimit;

    return RefreshIndicator(
      color: AppColors.accent,
      backgroundColor: AppColors.surface,
      onRefresh: app.loadRanks,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
        children: [
          PageTitle('Ranking',
              trailing: tracker == null
                  ? null
                  : ApexButton('How this works',
                      kind: ApexButtonKind.ghost, icon: Icons.info_outline_rounded, onTap: () => _explain(tracker, position))),
          const SizedBox(height: 10),
          BusinessSwitcherChip(app: app),
          if (app.selectedLocation == null)
            EmptyNote(
                icon: Icons.storefront_rounded,
                title: 'Choose a business first',
                body: 'Ranking is measured for one business at a time.',
                action: 'Choose a business',
                onAction: () => showBusinessSwitcher(context, app))
          else if (trackers == null)
            ...const [LoadingBlock(52), LoadingBlock(260), LoadingBlock(140)]
          else if (tracker == null)
            EmptyNote(
                icon: Icons.location_on_rounded,
                title: 'See where you come up on Google',
                body: 'Add a search customers use, like “dentist near me”. We check your position every week.',
                action: _adding ? 'Adding…' : 'Add your first search',
                onAction: _adding ? null : _add)
          else ...[
            Rise(
              child: RankStrip(
                position: position,
                keyword: '${tracker['keyword']}',
                change: positionChange(route),
                unit: 'since last check',
                same: 'Same as last check',
                radius: BorderRadius.circular(20),
              ),
            ),
            const SizedBox(height: 12),
            Rise(
              index: 1,
              child: RankRoute(
                  key: ValueKey(tracker['id']),
                  positions: route,
                  startLabel: route.length > 1 ? '${route.length} checks' : ''),
            ),
            const SizedBox(height: 12),
            Rise(
              index: 2,
              child: ApexCard(
                padding: EdgeInsets.zero,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(19),
                  child: Column(children: [
                    for (final (i, t) in trackers.indexed) ...[
                      if (i > 0) Divider(height: 1, color: AppColors.border),
                      _KeywordRow(
                        tracker: t,
                        change: positionChange(app.positionsFor(t['id'] as String)),
                        selected: t['id'] == tracker['id'],
                        onTap: () => setState(() => _selected = t['id'] as String),
                        onRemove: () => _remove(t),
                      ),
                    ],
                  ]),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                  child: ApexButton(_checking ? 'Checking Google…' : 'Check now',
                      expand: true, loading: _checking, onTap: () => _check(tracker))),
              const SizedBox(width: 9),
              ApexButton('Add search',
                  kind: ApexButtonKind.quiet, icon: Icons.add_rounded, loading: _adding, onTap: _add),
            ]),
            const SizedBox(height: 9),
            Text(
                'Checked every week on its own.${limit > 0 ? ' Tracking ${app.trackerCount} of $limit searches in your plan.' : ''}',
                style: TextStyle(fontSize: 12.5, height: 1.4, fontWeight: FontWeight.w500, color: AppColors.textMuted)),
          ],
          if (app.selectedLocation != null) ...[
            const SizedBox(height: 16),
            ApexCard(
              onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const RankingsPage())),
              child: Row(children: [
                Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(color: AppColors.accentWash, borderRadius: BorderRadius.circular(13)),
                    child: Icon(Icons.groups_rounded, size: 21, color: AppColors.accent)),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Compare with competitors',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.textDark)),
                    Text('Ratings and reviews of businesses near you',
                        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: AppColors.textMuted)),
                  ]),
                ),
                Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
              ]),
            ),
          ],
        ],
      ),
    );
  }
}

class _KeywordRow extends StatelessWidget {
  final Map<String, dynamic> tracker;
  final int? change;
  final bool selected;
  final VoidCallback onTap, onRemove;
  const _KeywordRow(
      {required this.tracker, required this.change, required this.selected, required this.onTap, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    final position = AppProvider.latestPosition(tracker);
    final checked = tracker['latest_rank'] != null;
    return Semantics(
      selected: selected,
      child: Material(
        color: selected ? AppColors.highlightWash.withValues(alpha: .55) : Colors.transparent,
        child: InkWell(
          onTap: onTap,
          onLongPress: onRemove,
          child: Padding(
            padding: const EdgeInsets.only(left: 15, top: 5, bottom: 5),
            child: Row(children: [
              Expanded(
                child: Text('${tracker['keyword']}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14.5, height: 1.3, fontWeight: FontWeight.w600, color: AppColors.textDark)),
              ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                constraints: const BoxConstraints(minWidth: 46),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                    color: selected ? AppColors.highlight : AppColors.accentWash, borderRadius: BorderRadius.circular(9)),
                child: Text(
                    !checked
                        ? 'soon'
                        : position == null
                            ? '20+'
                            : '#$position',
                    style: AppText.display(checked ? 23 : 17,
                        weight: 800, color: selected ? AppColors.textDark : AppColors.accentDark)),
              ),
              SizedBox(
                width: 42,
                child: change == null || change == 0
                    ? null
                    : Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                        Icon(change! > 0 ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                            size: 14, color: change! > 0 ? AppColors.greenDark : AppColors.red),
                        Text('${change!.abs()}',
                            semanticsLabel: '${change! > 0 ? 'up' : 'down'} ${change!.abs()}',
                            style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: change! > 0 ? AppColors.greenDark : AppColors.red)),
                      ]),
              ),
              IconButton(
                  tooltip: 'Stop tracking',
                  onPressed: onRemove,
                  icon: Icon(Icons.close_rounded, size: 18, color: AppColors.textHint)),
            ]),
          ),
        ),
      ),
    );
  }
}
