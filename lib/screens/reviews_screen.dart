import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_nav.dart';
import '../providers/app_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../utils/wire.dart';
import '../widgets/apex_widgets.dart';
import '../widgets/business_switcher.dart';
import '../widgets/review_link_sheet.dart';
import 'plan_screen.dart';

enum _Filter { needsReply, all, low, replied }

bool _answered(Map<String, dynamic> r) =>
    r['status'] == 'responded' || (r['google_reply'] as String?)?.trim().isNotEmpty == true;

class ReviewsScreen extends StatefulWidget {
  const ReviewsScreen({super.key});

  @override
  State<ReviewsScreen> createState() => _ReviewsScreenState();
}

class _ReviewsScreenState extends State<ReviewsScreen> {
  static const _pageSize = 50;

  final _scroll = ScrollController();
  List<Map<String, dynamic>> _reviews = [];
  Map<String, dynamic>? _stats;
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = false;
  int _page = 1;
  String? _error;
  _Filter _filter = _Filter.needsReply;
  String? _loadedFor;
  late final AppProvider _app;

  @override
  void initState() {
    super.initState();
    // Kept rather than read again in dispose(), where the context can no
    // longer find the provider and removeListener would silently never run.
    _app = context.read<AppProvider>()..addListener(_loadIfNeeded);
    homeLink.addListener(_follow);
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 900) _loadMore();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _follow();
      _loadIfNeeded();
    });
  }

  @override
  void dispose() {
    _app.removeListener(_loadIfNeeded);
    homeLink.removeListener(_follow);
    _scroll.dispose();
    super.dispose();
  }

  /// Arriving from an alert or from Today opens on what needs a reply, fresh.
  void _follow() {
    if (!mounted || homeLink.value?.tab != HomeTab.reviews || homeLink.value?.needsReply != true) return;
    setState(() => _filter = _Filter.needsReply);
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (_loadedFor != null) _load();
  }

  void _loadIfNeeded() {
    if (!mounted) return;
    final id = _app.selectedLocation?['id'] as String?;
    if (id != _loadedFor || (id == null && _loading && !_app.loadingDashboard)) _load();
  }

  Future<void> _load() async {
    final id = _app.selectedLocation?['id'] as String?;
    final switched = id != _loadedFor;
    _loadedFor = id;
    // Without a business the server answers for every one on the account,
    // blended together, which is the thing this screen must not show.
    if (id == null) {
      setState(() {
        _reviews = [];
        _stats = null;
        _loading = false;
        _hasMore = false;
      });
      return;
    }
    setState(() {
      _error = null;
      if (switched) {
        _reviews = [];
        _stats = null;
      }
      _loading = _reviews.isEmpty;
    });
    try {
      final results = await Future.wait([
        ApiService.getReviews(locationId: id, perPage: _pageSize),
        ApiService.getReviewStats(locationId: id),
      ]);
      if (!mounted || _loadedFor != id) return;
      final rows = results[0] as List;
      setState(() {
        _reviews = [for (final r in rows) Map<String, dynamic>.from(r as Map)];
        _stats = results[1] as Map<String, dynamic>;
        _page = 1;
        _hasMore = rows.length == _pageSize;
        _loading = false;
      });
    } catch (e) {
      if (mounted && _loadedFor == id) {
        setState(() {
          _loading = false;
          _error = errorText(e);
        });
      }
    }
  }

  Future<void> _loadMore() async {
    if (!_hasMore || _loadingMore || _loading) return;
    final id = _loadedFor;
    setState(() => _loadingMore = true);
    try {
      final rows = await ApiService.getReviews(locationId: id, page: _page + 1, perPage: _pageSize);
      if (!mounted || _loadedFor != id) return;
      final known = {for (final r in _reviews) r['id']};
      setState(() {
        _page++;
        _reviews.addAll([
          for (final r in rows)
            if (!known.contains((r as Map)['id'])) Map<String, dynamic>.from(r)
        ]);
        _hasMore = rows.length == _pageSize;
      });
    } catch (_) {
      // Scrolling again tries again.
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  List<Map<String, dynamic>> get _shown => switch (_filter) {
        _Filter.all => _reviews,
        _Filter.needsReply => _reviews.where((r) => !_answered(r)).toList(),
        _Filter.replied => _reviews.where(_answered).toList(),
        _Filter.low => _reviews.where((r) => asInt(r['rating']) <= 3).toList(),
      };

  void _replied(Map<String, dynamic> review, String text) {
    setState(() {
      review['status'] = 'responded';
      review['google_reply'] = text;
    });
    showNote(context, review['google_review_id'] != null ? 'Reply posted on Google' : 'Reply saved');
    // The count on Today and the tab badge follow.
    _app.refreshReviewStats();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final loc = app.selectedLocation;
    final slug = loc?['funnel_slug'] as String?;
    final rating = asDouble(loc?['google_rating']) > 0 ? asDouble(loc?['google_rating']) : asDouble(_stats?['avg_rating']);
    final count = asInt(loc?['google_review_count']) > 0 ? asInt(loc?['google_review_count']) : asInt(_stats?['total']);
    final shown = _shown;
    final waiting = _reviews.where((r) => !_answered(r)).length;

    void share() => showReviewLinkSheet(context, slug: slug!, storeName: (loc?['store_name'] as String?) ?? 'Your business');

    return RefreshIndicator(
      color: AppColors.accent,
      backgroundColor: AppColors.surface,
      onRefresh: _load,
      child: CustomScrollView(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            sliver: SliverList.list(children: [
              PageTitle('Reviews',
                  trailing: rating <= 0
                      ? null
                      : Semantics(
                          label: 'Rated ${rating.toStringAsFixed(1)} out of 5',
                          excludeSemantics: true,
                          child: Row(children: [
                            Text(rating.toStringAsFixed(1), style: AppText.display(36)),
                            const SizedBox(width: 4),
                            Icon(Icons.star_rounded, size: 27, color: AppColors.highlight),
                          ]),
                        )),
              if (count > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text('${grouped(count)} review${count == 1 ? '' : 's'} on Google',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textMuted)),
                ),
              const SizedBox(height: 13),
              BusinessSwitcherChip(app: app),
              if (loc != null) ...[
                if (slug != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 13),
                    child: ApexCard(
                      onTap: share,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                      child: Row(children: [
                        Icon(Icons.qr_code_2_rounded, size: 27, color: AppColors.accent),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text('Get more reviews with your link or QR code',
                              style: TextStyle(
                                  fontSize: 13.5, height: 1.3, fontWeight: FontWeight.w700, color: AppColors.textDark)),
                        ),
                        Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
                      ]),
                    ),
                  ),
                ApexChips<_Filter>(
                  value: _filter,
                  onChanged: (f) => setState(() => _filter = f),
                  items: [
                    (_Filter.needsReply, 'Needs reply', waiting),
                    (_Filter.all, 'All', 0),
                    (_Filter.low, '1–3 stars', 0),
                    (_Filter.replied, 'Replied', 0),
                  ],
                ),
                const SizedBox(height: 14),
              ],
            ]),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: loc == null
                ? SliverToBoxAdapter(
                    child: _loading && app.loadingDashboard
                        ? const Column(children: [LoadingBlock(180), LoadingBlock(180)])
                        : EmptyNote(
                            icon: Icons.storefront_rounded,
                            title: 'Choose a business first',
                            body: 'Reviews are shown for one business at a time.',
                            action: 'Choose a business',
                            onAction: () => showBusinessSwitcher(context, app)))
                : _loading
                    ? const SliverToBoxAdapter(
                        child: Column(children: [LoadingBlock(180), LoadingBlock(180), LoadingBlock(180)]))
                    : _error != null && _reviews.isEmpty
                        ? SliverToBoxAdapter(
                            child: EmptyNote(
                                icon: Icons.cloud_off_rounded,
                                title: 'Reviews could not load',
                                body: _error!,
                                action: 'Try again',
                                onAction: _load))
                        : shown.isEmpty
                            ? SliverToBoxAdapter(child: _empty(slug == null ? null : share))
                            // Only the cards on screen are built, however long the list.
                            : SliverList.builder(
                                itemCount: shown.length,
                                itemBuilder: (_, i) => Padding(
                                  key: ValueKey(shown[i]['id']),
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: _ReviewCard(review: shown[i], onReplied: (text) => _replied(shown[i], text)),
                                ),
                                findChildIndexCallback: (key) {
                                  final i = shown.indexWhere((r) => r['id'] == (key as ValueKey).value);
                                  return i < 0 ? null : i;
                                },
                              ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
                height: 60,
                child: _loadingMore
                    ? Center(
                        child: SizedBox(
                            width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: AppColors.accent)))
                    : null),
          ),
        ],
      ),
    );
  }

  Widget _empty(VoidCallback? share) => switch (_filter) {
        _ when _reviews.isEmpty => EmptyNote(
            icon: Icons.star_rounded,
            title: 'No reviews yet',
            body: 'Share your link with happy customers. Their reviews show up here.',
            action: share == null ? null : 'Share my review link',
            onAction: share),
        _Filter.needsReply => EmptyNote(
            good: true,
            icon: Icons.check_rounded,
            title: 'No reviews waiting',
            body: 'Every review here has a reply.',
            action: share == null ? null : 'Ask for more reviews',
            onAction: share),
        _Filter.low => const EmptyNote(
            good: true, icon: Icons.thumb_up_rounded, title: 'No low ratings', body: 'Nobody here gave 3 stars or less.'),
        _ => const EmptyNote(
            icon: Icons.reply_rounded, title: 'No replies yet', body: 'Reviews you answer move here.'),
      };
}

class _ReviewCard extends StatefulWidget {
  final Map<String, dynamic> review;
  final ValueChanged<String> onReplied;
  const _ReviewCard({required this.review, required this.onReplied});

  @override
  State<_ReviewCard> createState() => _ReviewCardState();
}

class _ReviewCardState extends State<_ReviewCard> with AutomaticKeepAliveClientMixin {
  final _text = TextEditingController();
  bool _open = false;
  bool _writing = false;
  bool _posting = false;

  Map<String, dynamic> get r => widget.review;

  /// A half-written reply survives being scrolled off the screen.
  @override
  bool get wantKeepAlive => _open || _writing || _posting;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _problem(Object e) {
    if (!mounted) return;
    final upgrade = e is ApiException && e.needsUpgrade;
    showNote(context, errorText(e),
        error: true,
        action: upgrade ? 'See plans' : null,
        onAction: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const PlanScreen())));
  }

  Future<void> _write() async {
    setState(() => _writing = true);
    updateKeepAlive();
    try {
      final result = await ApiService.generateReply(r['id'] as String);
      final text = (result['ai_response'] as String?)?.trim() ?? '';
      if (text.isEmpty) throw Exception('No reply came back. Try again.');
      if (mounted) {
        setState(() {
          _text.text = text;
          _open = true;
        });
      }
    } catch (e) {
      _problem(e);
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  Future<void> _post() async {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() => _posting = true);
    try {
      await ApiService.sendReply(r['id'] as String, text);
      if (!mounted) return;
      setState(() {
        _open = false;
        _posting = false;
      });
      updateKeepAlive();
      widget.onReplied(text);
    } catch (e) {
      _problem(e);
      if (mounted) setState(() => _posting = false);
    }
  }

  static String _when(dynamic iso) {
    final t = DateTime.tryParse('$iso');
    if (t == null) return '';
    final days = DateTime.now().difference(t).inDays;
    if (days < 1) return 'Today';
    if (days == 1) return 'Yesterday';
    if (days < 30) return '$days days ago';
    if (days < 365) return '${days ~/ 30} month${days ~/ 30 == 1 ? '' : 's'} ago';
    return '${days ~/ 365} year${days ~/ 365 == 1 ? '' : 's'} ago';
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final rating = asInt(r['rating']).clamp(0, 5);
    final low = rating <= 3;
    final name = (r['reviewer_name'] as String?)?.trim().isNotEmpty == true ? r['reviewer_name'] as String : 'Anonymous';
    final comment = ((r['comment'] ?? r['body']) as String?)?.trim() ?? '';
    final answered = _answered(r);
    final reply = (r['google_reply'] as String?)?.trim() ?? '';

    return ApexCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          CircleAvatar(
            radius: 19,
            backgroundColor: low ? AppColors.redWash : AppColors.highlightWash,
            child: Text(name.characters.first.toUpperCase(),
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.textDark)),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: AppColors.textDark)),
              Text(_when(r['google_created_at'] ?? r['created_at']),
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.textMuted)),
            ]),
          ),
          Semantics(
            label: '$rating out of 5 stars',
            excludeSemantics: true,
            child: Row(children: [
              for (var i = 0; i < 5; i++)
                Icon(Icons.star_rounded, size: 17, color: i < rating ? AppColors.highlight : AppColors.border),
            ]),
          ),
        ]),
        if (comment.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(comment,
              style: TextStyle(fontSize: 14, height: 1.5, fontWeight: FontWeight.w500, color: AppColors.textMid)),
        ],
        if (answered && reply.isNotEmpty) ...[
          const SizedBox(height: 11),
          _Quote(
              label: 'Your reply',
              color: AppColors.border,
              child: Text(reply,
                  style: TextStyle(fontSize: 13.5, height: 1.45, fontWeight: FontWeight.w500, color: AppColors.textSub))),
        ],
        if (!answered) ...[
          const SizedBox(height: 12),
          AnimatedSize(
            duration: Duration(milliseconds: reduceMotion(context) ? 0 : 260),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _open ? _editor(low) : _start(),
          ),
        ],
      ]),
    );
  }

  // Wraps onto a second line on a narrow phone or with large text.
  Widget _start() => SizedBox(
        width: double.infinity,
        child: Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          ApexButton(_writing ? 'Writing…' : 'Write a reply for me',
              icon: Icons.auto_awesome_rounded, loading: _writing, onTap: _write),
          ApexButton('Type my own', kind: ApexButtonKind.ghost, onTap: _writing ? null : () {
            setState(() => _open = true);
            updateKeepAlive();
          }),
        ]),
      );

  Widget _editor(bool low) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _Quote(
          label: low ? 'Your reply · low rating, read it before posting' : 'Your reply',
          color: low ? AppColors.red : AppColors.accent,
          child: TextField(
            controller: _text,
            minLines: 2,
            maxLines: 7,
            maxLength: 4000,
            enabled: !_posting && !_writing,
            onChanged: (_) => setState(() {}),
            style: TextStyle(fontSize: 14, height: 1.45, fontWeight: FontWeight.w500, color: AppColors.textMid),
            decoration: InputDecoration(
              isDense: true,
              counterText: '',
              border: InputBorder.none,
              contentPadding: EdgeInsets.zero,
              hintText: 'Write your reply',
              hintStyle: TextStyle(color: AppColors.textHint),
            ),
          ),
        ),
        const SizedBox(height: 11),
        Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          ApexButton(_posting ? 'Posting…' : 'Post reply',
              loading: _posting, onTap: _text.text.trim().isEmpty || _writing ? null : _post),
          ApexButton(_writing ? 'Writing…' : (_text.text.isEmpty ? 'Write it for me' : 'Try another'),
              kind: ApexButtonKind.quiet, loading: _writing, onTap: _posting ? null : _write),
          ApexButton('Cancel', kind: ApexButtonKind.ghost, onTap: _posting || _writing ? null : () {
            setState(() => _open = false);
            updateKeepAlive();
          }),
        ]),
      ]);
}

class _Quote extends StatelessWidget {
  final String label;
  final Color color;
  final Widget child;
  const _Quote({required this.label, required this.color, required this.child});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
        decoration: BoxDecoration(
          color: AppColors.surfaceSunken,
          border: Border(left: BorderSide(color: color, width: 3)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: color == AppColors.border ? AppColors.textMuted : color)),
          const SizedBox(height: 4),
          child,
        ]),
      );
}
