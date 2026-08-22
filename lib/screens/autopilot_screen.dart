import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme/app_theme.dart';
import '../widgets/neu_widgets.dart';
import '../widgets/business_switcher.dart';
import '../providers/app_provider.dart';
import '../services/api_service.dart';
import '../app_nav.dart';

/// What the service actually did, and the switches that control it.
///
/// This is the screen that earns the subscription. The owner is paying not to
/// think about Google, so the one thing they need to see is evidence that work
/// happened without them: replies posted, profile updates published, gaps found.
///
/// Used to run its own location picker that defaulted to whichever business
/// happened to load first, independent of the business chosen on the
/// dashboard - so turning a switch here could silently be automating a
/// different shop than the one the owner was just looking at. Follows the
/// dashboard's selection now, like every other per-business screen.
class AutopilotScreen extends StatefulWidget {
  const AutopilotScreen({super.key});

  @override
  State<AutopilotScreen> createState() => _AutopilotScreenState();
}

class _AutopilotScreenState extends State<AutopilotScreen> {
  Map<String, dynamic>? _config;
  List<dynamic> _logs = [];
  List<dynamic> _suggestions = [];

  bool _loading = true;
  bool _running = false;
  final Set<String> _actingOn = {};
  // Suggestions that just got approved/rejected: kept in the list one more
  // frame so they can fade and collapse out, instead of vanishing the instant
  // _load() refetches - which, worse, used to also flip _loading and blank
  // the whole screen to a spinner for what should read as a small, local change.
  final Set<String> _fadingOut = {};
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
    // The initial load must not go through _loadIfNeeded(): _loadedFor starts
    // null, and on a zero-location tenant selectedLocation stays null too, so
    // null != null is false and _load() would never run - the screen would
    // spin forever instead of reaching its own "choose a business first" state.
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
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

  /// [silent] skips the full-screen loading spinner - used after an
  /// approve/reject, where the suggestion itself already gives its own
  /// fade-out feedback and a spinner blanking the status card and activity
  /// log too would read as a much bigger change than actually happened.
  Future<void> _load({bool silent = false}) async {
    final locationId =
        context.read<AppProvider>().selectedLocation?['id'] as String?;
    _loadedFor = locationId;

    if (locationId == null) {
      if (mounted)
        setState(() {
          _config = null;
          _logs = [];
          _suggestions = [];
          _loading = false;
        });
      return;
    }

    if (!silent) setState(() => _loading = true);
    try {
      final results = await Future.wait([
        ApiService.getAutopilot(locationId),
        ApiService.getAutopilotLogs(locationId),
      ]);

      // Kept out of the Future.wait above on purpose: a hiccup fetching
      // suggestions should not blank out the config and activity log that
      // did load fine - it just means nothing to approve shows up yet.
      List<dynamic> suggestions = [];
      try {
        suggestions = await ApiService.getAutopilotSuggestions(locationId);
      } catch (_) {}

      if (mounted && _loadedFor == locationId)
        setState(() {
          _config = results[0] as Map<String, dynamic>;
          _logs = results[1] as List;
          _suggestions = suggestions;
          _loading = false;
        });
    } catch (e) {
      if (mounted && _loadedFor == locationId) setState(() => _loading = false);
      _toast(e.toString());
    }
  }

  Future<void> _toggle(String key, bool value) async {
    final locationId =
        context.read<AppProvider>().selectedLocation?['id'] as String?;
    if (locationId == null) return;
    // Optimistic, so the switch does not lag behind the finger.
    if (mounted) setState(() => _config = {...?_config, key: value});
    try {
      final r = await ApiService.updateAutopilot(locationId, {key: value});
      if (mounted) setState(() => _config = r);
    } catch (e) {
      if (mounted) setState(() => _config = {...?_config, key: !value});
      _toast(e.toString());
    }
  }

  Future<void> _runNow() async {
    final locationId =
        context.read<AppProvider>().selectedLocation?['id'] as String?;
    if (locationId == null) return;
    if (mounted) setState(() => _running = true);
    try {
      final r = await ApiService.runAutopilotNow(locationId);
      final s = (r['stats'] as Map?) ?? {};
      _toast(
        'Replies ${s['replies'] ?? 0} · Posts ${s['posts'] ?? 0} · Answers ${s['answers'] ?? 0}',
      );
      await _load();
    } catch (e) {
      _toast(e.toString());
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  Future<void> _approve(String id) async {
    final locationId =
        context.read<AppProvider>().selectedLocation?['id'] as String?;
    if (locationId == null) return;
    setState(() => _actingOn.add(id));
    try {
      final r = await ApiService.approveAutopilotSuggestion(locationId, id);
      final queued = r['queued'] as int?;
      _toast(
        queued != null
            ? 'Queued $queued review request${queued == 1 ? '' : 's'}.'
            : 'Approved and posted.',
      );
      _dismiss(id);
      _load(silent: true);
    } catch (e) {
      _toast(e is ApiException ? e.message : e.toString());
    } finally {
      if (mounted) setState(() => _actingOn.remove(id));
    }
  }

  Future<void> _reject(String id) async {
    final locationId =
        context.read<AppProvider>().selectedLocation?['id'] as String?;
    if (locationId == null) return;
    setState(() => _actingOn.add(id));
    try {
      await ApiService.rejectAutopilotSuggestion(locationId, id);
      _dismiss(id);
      _load(silent: true);
    } catch (e) {
      _toast(e is ApiException ? e.message : e.toString());
    } finally {
      if (mounted) setState(() => _actingOn.remove(id));
    }
  }

  /// Fades and collapses one suggestion card, then drops it from the list -
  /// the visible confirmation that approving/rejecting actually did something,
  /// in place of the card just disappearing when the background refetch lands.
  void _dismiss(String id) {
    if (!mounted) return;
    setState(() => _fadingOut.add(id));
    Future.delayed(const Duration(milliseconds: 260), () {
      if (!mounted) return;
      setState(() {
        _suggestions.removeWhere((s) => s['id'] == id);
        _fadingOut.remove(id);
      });
    });
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final loc = app.selectedLocation;

    return NeuScaffold(
      bottomNav: persistentBottomNav(context, currentIndex: 0),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Autopilot',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: AppColors.textDark,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'We run your Google presence. Here is what has been done.',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textMuted,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 20),
            if (loc != null) ...[
              BusinessSwitcherChip(app: app),
              const SizedBox(height: 4),
            ],
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 60),
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.accent),
                ),
              )
            else if (loc == null)
              NeuCard(
                padding: const EdgeInsets.all(24),
                borderRadius: 20,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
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
                      'Autopilot runs per business - select one to see what it has done.',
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
              )
            else if (loc['gbp_location_id'] == null)
              const GbpPendingBanner(feature: 'Autopilot')
            else ...[
              _statusCard(),
              if (_suggestions.isNotEmpty) ...[
                const SizedBox(height: 18),
                _suggestionsSection(),
              ],
              const SizedBox(height: 18),
              _controls(),
              const SizedBox(height: 18),
              _activity(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _statusCard() {
    final on = (_config?['enabled'] as bool?) ?? false;
    final lastRun = _config?['last_run_at'] as String?;
    final done = _logs.where((l) => l['status'] == 'success').length;

    return NeuCard(
      padding: const EdgeInsets.all(18),
      borderRadius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: on ? AppColors.green : AppColors.textFaint,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                on ? 'Running' : 'Paused',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: AppColors.textDark,
                ),
              ),
              const Spacer(),
              Switch(
                value: on,
                activeThumbColor: AppColors.accent,
                onChanged: (v) => _toggle('enabled', v),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            lastRun != null ? 'Last checked ${_ago(lastRun)}' : 'Not run yet',
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              NeuStatChip(label: 'Actions taken', value: '$done'),
              const SizedBox(width: 10),
              NeuStatChip(label: 'Logged events', value: '${_logs.length}'),
            ],
          ),
          const SizedBox(height: 14),
          NeuButtonSecondary(
            label: _running ? 'Checking…' : 'Check now',
            onTap: _running ? null : _runNow,
          ),
        ],
      ),
    );
  }

  static const _suggestionMeta = {
    'review_reply': (Icons.reply_rounded, 'Review reply'),
    'post': (Icons.article_rounded, 'Profile post'),
    'qa_answer': (Icons.help_rounded, 'Q&A answer'),
    'review_push': (Icons.trending_up_rounded, 'Review push'),
  };

  Widget _suggestionsSection() {
    return NeuCard(
      padding: const EdgeInsets.all(18),
      borderRadius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.pending_actions_rounded,
                size: 17,
                color: AppColors.accent,
              ),
              const SizedBox(width: 8),
              Text(
                'Waiting for your approval (${_suggestions.length})',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ..._suggestions.map((raw) {
            final s = raw as Map<String, dynamic>;
            final id = s['id'] as String;
            final busy = _actingOn.contains(id);
            final fading = _fadingOut.contains(id);
            final (icon, label) =
                _suggestionMeta[s['type']] ??
                (Icons.auto_awesome_rounded, 'Suggestion');
            final content = s['content'] as String?;

            return AnimatedOpacity(
              key: ValueKey(id),
              opacity: fading ? 0 : 1,
              duration: const Duration(milliseconds: 200),
              child: AnimatedSize(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOut,
                child: fading
                    ? const SizedBox(width: double.infinity)
                    : Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: NeuInset(
                          borderRadius: 16,
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    icon,
                                    size: 15,
                                    color: AppColors.textMuted,
                                  ),
                                  const SizedBox(width: 7),
                                  Text(
                                    label,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${s['summary'] ?? ''}',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textDark,
                                  height: 1.35,
                                ),
                              ),
                              if (content != null && content.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  '"$content"',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSub,
                                    fontWeight: FontWeight.w500,
                                    height: 1.4,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: NeuButtonSecondary(
                                      label: 'Reject',
                                      onTap: busy ? null : () => _reject(id),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: NeuButton(
                                      label: busy ? '…' : 'Approve',
                                      loading: busy,
                                      onTap: busy ? null : () => _approve(id),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _controls() {
    return NeuCard(
      padding: const EdgeInsets.all(18),
      borderRadius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'What we handle',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 10),
          _switchRow(
            'Reply to good reviews',
            'auto_reply_positive',
            'Answered automatically, using the reviewer’s name.',
          ),
          _switchRow(
            'Reply to poor reviews',
            'auto_reply_negative',
            'Off by default. A clumsy reply to an unhappy customer does more harm than silence.',
          ),
          _switchRow(
            'Publish profile updates',
            'auto_post',
            'A short post to your listing on a schedule.',
          ),
          _switchRow(
            'Answer questions',
            'auto_answer_qa',
            'Replies to questions asked on your Google listing.',
          ),
          _switchRow(
            'Watch for profile gaps',
            'profile_monitor',
            'Flags missing hours, phone, website or category.',
          ),
          const SizedBox(height: 6),
          const Divider(height: 1, color: AppColors.border),
          const SizedBox(height: 6),
          const Text(
            'BEFORE IT GOES LIVE',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textFaint,
              letterSpacing: 0.04,
            ),
          ),
          const SizedBox(height: 6),
          _switchRow(
            'Require my approval',
            'require_approval',
            'Draft replies, posts and answers for you to approve, instead of publishing them straight to Google.',
          ),
          _switchRow(
            'Alert on competitor gap',
            'competitor_gap_alerts',
            'Suggest a review-request push when a tracked competitor pulls meaningfully ahead.',
          ),
        ],
      ),
    );
  }

  Widget _switchRow(String title, String key, String help) {
    final value = (_config?[key] as bool?) ?? false;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  help,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w500,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            activeThumbColor: AppColors.accent,
            onChanged: (v) => _toggle(key, v),
          ),
        ],
      ),
    );
  }

  Widget _activity() {
    if (_logs.isEmpty) {
      return NeuCard(
        padding: const EdgeInsets.all(24),
        borderRadius: 20,
        child: Column(
          children: const [
            Text('\u{1F916}', style: TextStyle(fontSize: 34)),
            SizedBox(height: 10),
            Text(
              'Nothing yet',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: AppColors.textDark,
              ),
            ),
            SizedBox(height: 6),
            Text(
              'Activity appears here after the next check.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: AppColors.textMuted,
                fontWeight: FontWeight.w500,
                height: 1.5,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Recent activity',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 10),
        ..._logs.take(30).map((raw) {
          final l = raw as Map<String, dynamic>;
          final status = (l['status'] ?? '') as String;
          final colour = status == 'success'
              ? AppColors.green
              : status == 'failed'
              ? AppColors.red
              : AppColors.amber;

          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: NeuCard(
              padding: const EdgeInsets.all(14),
              borderRadius: 14,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 4),
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: colour,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${l['summary'] ?? l['action']}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textDark,
                          ),
                        ),
                        if ((l['detail'] as String?)?.isNotEmpty == true) ...[
                          const SizedBox(height: 3),
                          Text(
                            '${l['detail']}',
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textMuted,
                              fontWeight: FontWeight.w500,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _ago(l['created_at'] as String?),
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppColors.textFaint,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  String _ago(String? iso) {
    if (iso == null) return '';
    final t = DateTime.tryParse(iso);
    if (t == null) return '';
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 60) return '${d.inMinutes}m ago';
    if (d.inHours < 24) return '${d.inHours}h ago';
    return '${d.inDays}d ago';
  }
}
