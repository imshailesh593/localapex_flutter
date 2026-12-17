import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../utils/wire.dart';
import 'apex_widgets.dart';
import 'rank_route.dart';

/// What an account with no plan sees on Today: a real, read-only look at one
/// of its businesses - where it ranks, its rating, and the last 30 days on
/// Google - and then, locked, what a plan would do about it.
///
/// The numbers are the owner's own and usually bigger than they expect, which
/// is the point: "86 people called you" makes the case for the plan better
/// than any list of features.
class FreePreview extends StatefulWidget {
  /// Opens the plans.
  final VoidCallback onUpgrade;

  /// For tests: replaces the network call.
  final Future<Map<String, dynamic>> Function(String? locationId)? load;

  const FreePreview({super.key, required this.onUpgrade, this.load});

  @override
  State<FreePreview> createState() => _FreePreviewState();
}

class _FreePreviewState extends State<FreePreview> {
  Map<String, dynamic>? _data;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch([String? locationId]) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = await (widget.load ?? (id) => ApiService.getPreview(locationId: id))(locationId);
      if (mounted) setState(() => _data = d);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not load your business. Pull down to try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _data == null) {
      return const Column(children: [LoadingBlock(150), SizedBox(height: 14), LoadingBlock(110)]);
    }
    if (_error != null && _data == null) {
      return ApexCard(child: Text(_error!, style: TextStyle(fontSize: 14, color: AppColors.textMuted)));
    }
    final d = _data!;
    if (d['choose'] == true) return _Choose(locations: d['locations'] as List? ?? const [], onPick: _fetch);
    return _Look(d: d, onUpgrade: widget.onUpgrade);
  }
}

/// More than one business on the account: the free look covers one of them.
class _Choose extends StatelessWidget {
  final List locations;
  final void Function(String id) onPick;
  const _Choose({required this.locations, required this.onPick});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Which business should we look at?', style: AppText.display(22, weight: 800)),
        const SizedBox(height: 4),
        Text('See how it is doing on Google, free. The free look covers one business.',
            style: TextStyle(fontSize: 13.5, height: 1.4, color: AppColors.textMuted, fontWeight: FontWeight.w500)),
        const SizedBox(height: 12),
        ApexCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: [
            for (final (i, l) in locations.indexed) ...[
              if (i > 0) Divider(height: 1, color: AppColors.border),
              ListTile(
                title: Text('${l['name']}', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.textDark)),
                subtitle: Text([l['category'], l['city']].whereType<String>().where((s) => s.isNotEmpty).join(' · '),
                    style: TextStyle(color: AppColors.textMuted)),
                trailing: Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
                onTap: () => onPick('${l['id']}'),
              ),
            ],
          ]),
        ),
      ]);
}

class _Look extends StatelessWidget {
  final Map<String, dynamic> d;
  final VoidCallback onUpgrade;
  const _Look({required this.d, required this.onUpgrade});

  @override
  Widget build(BuildContext context) {
    final b = (d['business'] as Map?) ?? const {};
    final rank = d['rank'] as Map?;
    final ins = d['insights'] as Map?;
    final rating = d['rating'];
    final reviews = d['review_count'];
    final unreplied = d['unreplied'];
    final calls = ins == null ? 0 : asInt(ins['calls']);
    final above = rank == null ? 0 : asInt(rank['above']);
    final others = asInt(d['other_businesses']);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Here’s ${b['name'] ?? 'your business'} on Google', style: AppText.display(24, weight: 800)),
      const SizedBox(height: 3),
      Text(
          [b['category'], b['city']].whereType<String>().where((s) => s.isNotEmpty).join(' · ') +
              (others > 0 ? '  ·  free look at 1 of ${others + 1} businesses' : ''),
          style: TextStyle(fontSize: 13, color: AppColors.textMuted, fontWeight: FontWeight.w600)),
      const SizedBox(height: 14),

      if (rank != null) ...[
        ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: RankStrip(
            position: rank['position'] == null ? null : asInt(rank['position']),
            keyword: '${rank['keyword']}',
            change: null,
            same: 'Checked just now',
          ),
        ),
        const SizedBox(height: 8),
        _Locked(
          icon: Icons.groups_rounded,
          title: above == 0
              ? 'You’re first. See who’s closing in'
              : '$above ${above == 1 ? 'business shows' : 'businesses show'} up before you',
          body: 'See who they are and what they do better.',
          onTap: onUpgrade,
        ),
        const SizedBox(height: 14),
      ],

      if (rating != null || reviews != null)
        ApexCard(
          child: Row(children: [
            Text(rating == null ? '–' : '$rating', style: AppText.display(40, weight: 800)),
            const SizedBox(width: 6),
            const Icon(Icons.star_rounded, color: Color(0xFFF5A623), size: 28),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${reviews ?? 0} reviews on Google',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.textDark)),
                if (unreplied != null && asInt(unreplied) > 0)
                  Text('${asInt(unreplied)} of your latest ${asInt(d['recent_reviews'])} have no reply',
                      style: TextStyle(fontSize: 13, color: AppColors.textMuted, fontWeight: FontWeight.w500)),
              ]),
            ),
          ]),
        ),
      if (unreplied != null && asInt(unreplied) > 0) ...[
        const SizedBox(height: 8),
        _Locked(
            icon: Icons.auto_awesome_rounded,
            title: 'Reply to all ${asInt(unreplied)} in one tap',
            body: 'AI writes each reply. You check it and post.',
            onTap: onUpgrade),
      ],
      const SizedBox(height: 14),

      if (ins != null) ...[
        const SectionLabel('Last 30 days on Google'),
        ApexCard(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final (i, (label, key)) in const [
              ('Views', 'views'),
              ('Searches', 'search'),
              ('Calls', 'calls'),
              ('Directions', 'directions'),
            ].indexed) ...[
              if (i > 0) Container(width: 1, height: 50, color: AppColors.border),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(label,
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textMuted)),
                    ),
                    const SizedBox(height: 3),
                    FittedBox(fit: BoxFit.scaleDown, child: CountUp(asInt(ins[key]), style: AppText.display(27, weight: 800))),
                  ]),
                ),
              ),
            ],
          ]),
        ),
        if (calls > 0) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(color: AppColors.shell, borderRadius: BorderRadius.circular(15)),
            child: Text(
                '$calls people tapped Call on your listing. That’s about ${(calls / 30).ceil()} a day you can grow.',
                style: const TextStyle(fontSize: 13.5, height: 1.4, fontWeight: FontWeight.w600, color: Colors.white)),
          ),
        ],
        const SizedBox(height: 14),
      ],

      const SectionLabel('With a plan'),
      _Locked(icon: Icons.bolt_rounded, title: 'Autopilot', body: 'Answers good reviews and posts updates for you.', onTap: onUpgrade),
      const SizedBox(height: 8),
      _Locked(
          icon: Icons.trending_up_rounded,
          title: 'Track your rank every week',
          body: 'For the searches your customers use.',
          onTap: onUpgrade),
      const SizedBox(height: 8),
      _Locked(
          icon: Icons.fact_check_rounded,
          title: 'Listing check',
          body: 'What Google wants fixed on your listing.',
          onTap: onUpgrade),
      const SizedBox(height: 14),
      ApexButton('See everything with a plan', icon: Icons.workspace_premium_rounded, onTap: onUpgrade),
    ]);
  }
}

/// A feature behind the plan, shown with what it would do for this business.
class _Locked extends StatelessWidget {
  final IconData icon;
  final String title, body;
  final VoidCallback onTap;
  const _Locked({required this.icon, required this.title, required this.body, required this.onTap});

  @override
  Widget build(BuildContext context) => ApexCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: AppColors.accentWash, borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, size: 20, color: AppColors.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: AppColors.textDark)),
              Text(body, style: TextStyle(fontSize: 12.5, height: 1.35, color: AppColors.textMuted, fontWeight: FontWeight.w500)),
            ]),
          ),
          Icon(Icons.lock_rounded, size: 18, color: AppColors.textFaint),
        ]),
      );
}
