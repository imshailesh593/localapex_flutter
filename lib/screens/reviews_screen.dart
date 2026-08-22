import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme/app_theme.dart';
import '../widgets/neu_widgets.dart';
import '../widgets/business_switcher.dart';
import '../widgets/review_link_sheet.dart';
import '../providers/app_provider.dart';
import '../services/api_service.dart';

/// Reviews for one business.
///
/// Read every review and every rating on the account with no location filter
/// at all, so a shop with a 2.1 average sat in the same list as one at 4.8,
/// both shown under whichever total the tenant-wide query happened to add up
/// to. Now follows the same selected business the rest of the app reports on.
class ReviewsScreen extends StatefulWidget {
  const ReviewsScreen({super.key});
  @override
  State<ReviewsScreen> createState() => _ReviewsScreenState();
}

class _ReviewsScreenState extends State<ReviewsScreen> {
  List<dynamic> _reviews = [];
  Map<String, dynamic>? _stats;
  bool _loading = true;
  String _filter = 'all';
  String? _loadedFor;
  late final AppProvider _app;

  @override
  void initState() {
    super.initState();
    // Cached rather than read again in dispose(): by the time dispose() runs,
    // the framework has already nulled this element's widget, so a fresh
    // context.read() there throws a null-check error instead of finding the
    // ancestor provider - caught silently, but it means removeListener never
    // actually ran.
    _app = context.read<AppProvider>();
    _app.addListener(_onAppChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadIfNeeded());
  }

  @override
  void dispose() {
    _app.removeListener(_onAppChanged);
    super.dispose();
  }

  void _onAppChanged() => _loadIfNeeded();

  void _loadIfNeeded() {
    final id = context.read<AppProvider>().selectedLocation?['id'] as String?;
    if (id != _loadedFor) _load();
  }

  Future<void> _load() async {
    final id = context.read<AppProvider>().selectedLocation?['id'] as String?;
    _loadedFor = id;

    // No business selected means nothing to load - the alternative is
    // falling back to every review on the account, which is the exact
    // tenant-wide blending this screen was fixed to stop doing.
    if (id == null) {
      setState(() {
        _reviews = [];
        _stats = null;
        _loading = false;
      });
      return;
    }

    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        ApiService.getReviews(locationId: id),
        ApiService.getReviewStats(locationId: id),
      ]);
      if (mounted && _loadedFor == id)
        setState(() {
          _reviews = results[0] as List;
          _stats = results[1] as Map<String, dynamic>;
          _loading = false;
        });
    } catch (_) {
      if (mounted && _loadedFor == id) setState(() => _loading = false);
    }
  }

  List<dynamic> get _filtered {
    if (_filter == 'all') return _reviews;
    return _reviews.where((r) => r['sentiment'] == _filter).toList();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final avg = ((_stats?['avg_rating'] ?? 0.0) as num).toStringAsFixed(1);
    final total = _stats?['total'] ?? 0;
    final funnelSlug = app.selectedLocation?['funnel_slug'] as String?;

    return Stack(
      children: [
        _body(app, avg, total, funnelSlug),
        if (funnelSlug != null)
          Positioned(
            left: 0,
            right: 0,
            bottom: 18,
            child: Center(child: _getReviewsFab(app, funnelSlug)),
          ),
      ],
    );
  }

  Widget _getReviewsFab(AppProvider app, String funnelSlug) {
    return GestureDetector(
      onTap: () => showReviewLinkSheet(
        context,
        slug: funnelSlug,
        storeName:
            (app.selectedLocation!['store_name'] as String?) ?? 'Your business',
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
        decoration: BoxDecoration(
          gradient: AppGradients.emerald,
          borderRadius: BorderRadius.circular(28),
          boxShadow: AppShadows.glow(AppColors.green, blur: 16, offset: 8),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.qr_code_rounded, size: 18, color: Colors.white),
            SizedBox(width: 9),
            Text(
              'Get reviews & QR',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body(AppProvider app, String avg, dynamic total, String? funnelSlug) {
    return RefreshIndicator(
      color: AppColors.accent,
      backgroundColor: AppColors.base,
      onRefresh: _load,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: EdgeInsets.fromLTRB(18, 8, 18, funnelSlug != null ? 92 : 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Reviews',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.textDark,
              ),
            ),
            const SizedBox(height: 12),

            BusinessSwitcherChip(app: app),

            if (app.selectedLocation == null) ...[
              NeuCard(
                padding: const EdgeInsets.all(24),
                borderRadius: 20,
                child: Column(
                  children: [
                    const Icon(
                      Icons.storefront_rounded,
                      size: 34,
                      color: AppColors.textHint,
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Choose a business first',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 5),
                    const Text(
                      'Reviews are per business - select one to see what customers are saying.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textMuted,
                        fontWeight: FontWeight.w500,
                        height: 1.45,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 18),
                    NeuButton(
                      label: 'Choose a business',
                      onTap: () => showBusinessSwitcher(context, app),
                    ),
                  ],
                ),
              ),
            ] else ...[
              // Rating summary
              NeuCard(
                padding: const EdgeInsets.all(17),
                borderRadius: 24,
                child: Row(
                  children: [
                    Column(
                      children: [
                        Text(
                          avg,
                          style: const TextStyle(
                            fontSize: 34,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textDark,
                            height: 1,
                          ),
                        ),
                        const Text(
                          '★★★★★',
                          style: TextStyle(
                            color: AppColors.amber,
                            fontSize: 11,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$total total',
                          style: const TextStyle(
                            fontSize: 10,
                            color: AppColors.textFaint,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        children: [5, 4, 3, 2, 1].map((star) {
                          final count = _reviews
                              .where((r) => r['rating'] == star)
                              .length;
                          final fill = total > 0 ? count / total : 0.0;
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Row(
                              children: [
                                Text(
                                  '$star',
                                  style: const TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textFaint,
                                  ),
                                ),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: NeuInset(
                                    borderRadius: 6,
                                    padding: EdgeInsets.zero,
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(6),
                                      child: Stack(
                                        children: [
                                          Container(
                                            height: 6,
                                            color: AppColors.base,
                                          ),
                                          FractionallySizedBox(
                                            widthFactor: fill,
                                            child: Container(
                                              height: 6,
                                              decoration: BoxDecoration(
                                                borderRadius:
                                                    const BorderRadius.all(
                                                      Radius.circular(6),
                                                    ),
                                                color: fill > 0.5
                                                    ? AppColors.accent
                                                    : const Color(0xFFAEB4E8),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Sentiment filter chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final f in ['all', 'positive', 'neutral', 'negative'])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: GestureDetector(
                          onTap: () => setState(() => _filter = f),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              gradient: _filter == f
                                  ? const LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [
                                        Color(0xFF7D84E0),
                                        Color(0xFF6A72D8),
                                      ],
                                    )
                                  : null,
                              color: _filter == f ? null : AppColors.base,
                              border: _filter == f
                                  ? null
                                  : Border.all(color: AppColors.border),
                              boxShadow: _filter == f
                                  ? AppShadows.accent(blur: 8, offset: 3)
                                  : null,
                            ),
                            child: Text(
                              f[0].toUpperCase() + f.substring(1),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: _filter == f
                                    ? Colors.white
                                    : AppColors.textMuted,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 13),

              if (_loading)
                const Center(
                  child: CircularProgressIndicator(
                    color: AppColors.accent,
                    strokeWidth: 2,
                  ),
                )
              else if (_filtered.isEmpty)
                NeuCard(
                  padding: const EdgeInsets.all(20),
                  borderRadius: 18,
                  child: const Center(
                    child: Text(
                      'No reviews yet',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                )
              else
                ..._filtered.map(
                  (r) => Padding(
                    padding: const EdgeInsets.only(bottom: 11),
                    child: _ReviewCard(review: r, onReply: _load),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ReviewCard extends StatefulWidget {
  final Map<String, dynamic> review;
  final VoidCallback onReply;
  const _ReviewCard({required this.review, required this.onReply});
  @override
  State<_ReviewCard> createState() => _ReviewCardState();
}

class _ReviewCardState extends State<_ReviewCard> {
  bool _replyOpen = false;
  final _ctrl = TextEditingController();
  bool _generating = false, _sending = false;

  Map<String, dynamic> get r => widget.review;

  Future<void> _generate() async {
    setState(() => _generating = true);
    try {
      final result = await ApiService.generateReply(r['id']);
      _ctrl.text = result['ai_response'] ?? '';
      // Otherwise a successful draft lands in a TextField the collapsed
      // card never shows - AI looks like it did nothing even when it worked.
      if (mounted) setState(() => _replyOpen = true);
    } catch (e) {
      // Most commonly a 402: this tenant's plan does not include AI
      // replies. That message is already written for a customer to read
      // ("Upgrade to Growth to use it"), so show it rather than dropping it.
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
    if (mounted) setState(() => _generating = false);
  }

  Future<void> _send() async {
    if (_ctrl.text.isEmpty) return;
    if (mounted) setState(() => _sending = true);
    try {
      await ApiService.sendReply(r['id'], _ctrl.text);
      widget.onReply();
      if (mounted) setState(() => _replyOpen = false);
    } catch (e) {
      // A silently failed send read as a successful one - the box would
      // just sit there with nothing telling the owner Google rejected it.
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
    if (mounted) setState(() => _sending = false);
  }

  @override
  Widget build(BuildContext context) {
    final rating = r['rating'] as int? ?? 0;
    final name = r['reviewer_name'] ?? 'Anonymous';
    final comment = r['comment'] ?? r['body'] ?? '';
    final sentiment = r['sentiment'] as String?;
    final Color sentimentColor = sentiment == 'positive'
        ? AppColors.green
        : sentiment == 'negative'
        ? AppColors.red
        : AppColors.textFaint;

    return NeuCard(
      padding: const EdgeInsets.all(14),
      borderRadius: 18,
      blurRadius: 11,
      offset: 5,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              NeuCard(
                padding: EdgeInsets.zero,
                borderRadius: 100,
                blurRadius: 4,
                offset: 2,
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.base,
                  ),
                  child: Center(
                    child: Text(
                      (name.isNotEmpty ? name[0] : '?').toUpperCase(),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.accent,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textMid,
                      ),
                    ),
                    Text(
                      '${'★' * rating}${'☆' * (5 - rating)}',
                      style: const TextStyle(
                        color: AppColors.amber,
                        fontSize: 9,
                      ),
                    ),
                  ],
                ),
              ),
              if (sentiment != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    color: sentimentColor.withOpacity(0.12),
                  ),
                  child: Text(
                    sentiment,
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      color: sentimentColor,
                    ),
                  ),
                ),
            ],
          ),
          if (comment.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              comment,
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.textSub,
                height: 1.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              GestureDetector(
                onTap: () => setState(() => _replyOpen = !_replyOpen),
                child: NeuInset(
                  borderRadius: 10,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: Text(
                    _replyOpen ? 'Cancel' : 'Reply',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.accent,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: _generate,
                child: NeuInset(
                  borderRadius: 10,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: _generating
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 1.5,
                            color: AppColors.accent,
                          ),
                        )
                      : const Text(
                          'AI ✦',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.accent,
                          ),
                        ),
                ),
              ),
            ],
          ),
          if (_replyOpen) ...[
            const SizedBox(height: 10),
            NeuInset(
              borderRadius: 12,
              padding: const EdgeInsets.all(10),
              child: TextField(
                controller: _ctrl,
                maxLines: 3,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textMid,
                  fontWeight: FontWeight.w500,
                ),
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                  hintText: 'Write your reply…',
                  hintStyle: TextStyle(color: AppColors.textHint),
                ),
              ),
            ),
            const SizedBox(height: 8),
            NeuButton(
              label: _sending ? 'Sending…' : 'Send reply',
              onTap: _send,
              loading: _sending,
            ),
          ],
        ],
      ),
    );
  }
}
