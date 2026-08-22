import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/app_provider.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../utils/wire.dart';
import '../widgets/business_switcher.dart';
import '../widgets/neu_widgets.dart';
import '../app_nav.dart';
import '../widgets/upgrade_prompt.dart';
import 'plan_screen.dart';

const _insightLabels = {
  'views': 'Profile views', 'searches': 'Searches', 'clicks': 'Website clicks',
  'calls': 'Phone calls', 'directions': 'Directions', 'bookings': 'Bookings',
};

/// The selected business's report: reviews, rating, listing health,
/// competitors tracked and GBP insights - the same figures every other
/// screen already follows the business switcher for. This used to compare
/// every business side by side instead, which read as empty the moment it
/// was scoped to one, and disagreed with what the rest of the app does.
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  Map<String, dynamic>? _report;
  bool _loading = true;
  bool _sending = false;
  String? _error;
  String? _loadedFor;
  late final AppProvider _app;

  @override
  void initState() {
    super.initState();
    // Cached rather than read again in dispose(): by then the framework has
    // already nulled this element's widget, so context.read() there throws a
    // null-check error instead of finding the ancestor provider - caught
    // silently, but it means removeListener never actually ran.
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

    if (id == null) {
      setState(() { _report = null; _loading = false; _error = null; });
      return;
    }

    setState(() { _loading = true; _error = null; });
    try {
      final report = await ApiService.getLocationReport(id);
      if (mounted && _loadedFor == id) setState(() => _report = report);
    } catch (e) {
      if (mounted && _loadedFor == id) {
        setState(() => _error = e is ApiException ? e.message : e.toString().replaceAll('Exception: ', ''));
      }
    } finally {
      if (mounted && _loadedFor == id) setState(() => _loading = false);
    }
  }

  Future<void> _sendDigest() async {
    setState(() => _sending = true);
    try {
      final r = await ApiService.sendReportDigest();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Digest for every business sent to ${r['email'] ?? 'your email'}.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e is ApiException ? e.message : 'Could not send the digest.')),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final needsPlan = context.watch<AuthProvider>().needsPlan;

    return NeuScaffold(
      scrollable: false,
      bottomNav: persistentBottomNav(context, currentIndex: 0),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              onTap: () => Navigator.pop(context),
              child: NeuCard(
                padding: const EdgeInsets.all(10),
                borderRadius: 13,
                child: const Icon(Icons.arrow_back_ios_rounded, size: 18, color: AppColors.textMuted),
              ),
            ),
            const SizedBox(height: 18),
            Row(children: [
              const Expanded(
                child: Text('Reports',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.textDark)),
              ),
              if (!needsPlan)
                GestureDetector(
                  onTap: _sending ? null : _sendDigest,
                  child: NeuCard(
                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
                    borderRadius: 12,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.mail_outline_rounded, size: 15, color: AppColors.accent),
                      const SizedBox(width: 6),
                      Text(_sending ? 'Sending…' : 'Email digest',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.accent)),
                    ]),
                  ),
                ),
            ]),
            const SizedBox(height: 6),
            const Text('How the selected business is doing.',
                style: TextStyle(fontSize: 13, color: AppColors.textMuted, fontWeight: FontWeight.w500, height: 1.5)),
            const SizedBox(height: 16),
            if (!needsPlan) ...[BusinessSwitcherChip(app: app), const SizedBox(height: 14)],
            Expanded(child: needsPlan ? _upgrade() : _body(app)),
          ],
        ),
      ),
    );
  }

  Widget _upgrade() {
    return Center(
      child: UpgradePrompt(
        icon: Icons.assessment_rounded,
        title: 'See how each business is doing',
        body: 'Reviews, rating, listing health and Google insights for every business you manage, '
            'and a weekly digest emailed to you.',
        plan: 'Basic',
        price: '₹199',
        onUpgrade: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PlanScreen())),
      ),
    );
  }

  Widget _body(AppProvider app) {
    if (app.selectedLocation == null) {
      return Center(
        child: NeuCard(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.storefront_rounded, size: 34, color: AppColors.textHint),
            const SizedBox(height: 10),
            const Text('Choose a business first',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.textDark)),
            const SizedBox(height: 5),
            const Text('The report is per business - select one to see how it is doing.',
                style: TextStyle(fontSize: 12.5, color: AppColors.textMuted, fontWeight: FontWeight.w500, height: 1.45),
                textAlign: TextAlign.center),
            const SizedBox(height: 18),
            NeuButton(label: 'Choose a business', onTap: () => showBusinessSwitcher(context, app)),
          ]),
        ),
      );
    }

    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: AppColors.accent, strokeWidth: 2));
    }
    if (_error != null) {
      return Center(
        child: NeuCard(
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.warning_amber_rounded, size: 26, color: AppColors.amber),
            const SizedBox(height: 10),
            Text(_error!, textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: AppColors.textSub, fontWeight: FontWeight.w600)),
            const SizedBox(height: 14),
            NeuButtonSecondary(label: 'Try again', onTap: _load),
          ]),
        ),
      );
    }

    final d = _report;
    if (d == null) return const SizedBox.shrink();

    final loc = (d['location'] as Map?)?.cast<String, dynamic>() ?? {};
    final reviews = (d['reviews'] as Map?)?.cast<String, dynamic>() ?? {};
    final citations = (d['citations'] as Map?)?.cast<String, dynamic>() ?? {};
    // Not `(d['insights'] as Map?)`: Laravel serializes an empty pluck()
    // result as a JSON array ([]), not an object ({}), whenever a location
    // has zero Insight rows yet - that `as Map?` throws on a non-null List,
    // which used to blow up build() before anything (even the back button)
    // painted, rendering this whole screen as a blank grey box.
    final insightsRaw = d['insights'];
    final insights = insightsRaw is Map ? insightsRaw.cast<String, dynamic>() : <String, dynamic>{};
    final competitors = asInt((d['competitors'] as Map?)?['total']);
    final rating = reviews['avg_rating'] == null ? null : asDouble(reviews['avg_rating']);
    final health = citations['health_pct'] == null ? null : asInt(citations['health_pct']);

    return RefreshIndicator(
      color: AppColors.accent,
      backgroundColor: AppColors.base,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        children: [
          NeuCard(
            padding: const EdgeInsets.all(16),
            borderRadius: 18,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${loc['store_name'] ?? app.selectedLocation?['store_name'] ?? 'Business'}',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.textDark)),
                if (loc['city'] != null)
                  Text('${loc['city']}',
                      style: const TextStyle(fontSize: 11, color: AppColors.textFaint, fontWeight: FontWeight.w600)),
                const SizedBox(height: 14),
                Row(children: [
                  _stat('${reviews['total'] ?? 0}', 'Reviews'),
                  _stat(rating != null ? '${rating.toStringAsFixed(1)}★' : '—', 'Rating',
                      color: rating == null ? null : (rating >= 4 ? AppColors.green : rating >= 3 ? AppColors.amber : AppColors.red)),
                  _stat('${citations['total'] ?? 0}', 'Citations'),
                  _stat(health != null ? '$health%' : '—', 'NAP health',
                      color: health == null ? null : (health >= 80 ? AppColors.green : health >= 50 ? AppColors.amber : AppColors.red)),
                ]),
                const SizedBox(height: 6),
                const Divider(height: 1, color: AppColors.border),
                const SizedBox(height: 12),
                Row(children: [
                  _stat('${asInt(reviews['routed_pct'])}%', 'Routed to Google'),
                  _stat('$competitors', 'Competitors tracked'),
                ]),
              ],
            ),
          ),
          if (insights.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Text('GBP INSIGHTS',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textMuted, letterSpacing: 0.04)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8, runSpacing: 8,
              children: insights.entries.map((e) => NeuInset(
                borderRadius: 10,
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                child: Text('${asInt(e.value)} ${_insightLabels[e.key] ?? e.key}',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textSub)),
              )).toList(),
            ),
          ],
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _stat(String value, String label, {Color? color}) {
    return Expanded(
      child: Column(children: [
        Text(value, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: color ?? AppColors.textDark)),
        Text(label, style: const TextStyle(fontSize: 9.5, color: AppColors.textFaint, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}
