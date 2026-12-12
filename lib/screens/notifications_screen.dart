import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/app_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/apex_widgets.dart';
import '../widgets/neu_widgets.dart';
import '../app_nav.dart';

/// The in-app inbox behind the backend's /notifications - it already wrote a
/// durable row for every alert this app has ever sent, but nothing showed
/// it: a push swiped away, missed while asleep, or sent before the device
/// even had a token registered was gone for good. This is the fallback.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<dynamic> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final items = [for (final n in await ApiService.getNotifications()) Map<String, dynamic>.from(n as Map)];
      if (mounted) setState(() => _items = items);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString().replaceAll('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _markAllRead() async {
    try {
      await ApiService.markAllRead();
      setState(() {
        _items = _items.map((n) {
          final m = Map<String, dynamic>.from(n as Map);
          m['is_read'] = true;
          return m;
        }).toList();
      });
      if (mounted) context.read<AppProvider>().loadUnreadCount();
    } catch (_) {}
  }

  Future<void> _openItem(Map<String, dynamic> item) async {
    final id = item['id']?.toString();
    final wasUnread = item['is_read'] != true;
    if (id != null && wasUnread) {
      setState(() => item['is_read'] = true);
      // Fire-and-forget: the row is already flipped in the list above, and a
      // failed mark-read shouldn't block navigating to what was tapped.
      final app = context.read<AppProvider>();
      ApiService.markNotificationRead(id).then((_) => app.loadUnreadCount()).catchError((_) {});
    }

    if (!mounted) return;
    var data = item['data'];
    // Some older rows stored this as text rather than as an object.
    if (data is String) {
      try {
        data = jsonDecode(data);
      } catch (_) {}
    }
    openNotificationTarget(Navigator.of(context), item['type'] as String?, data: data is Map ? data : const {});
  }

  static const _typeIcon = {
    'autopilot_pending': Icons.smart_toy_rounded,
    'new_review': Icons.star_rounded,
    'ranking_change': Icons.trending_up_rounded,
    'audit_change': Icons.fact_check_rounded,
    'weekly_report': Icons.insights_rounded,
    'marketing': Icons.campaign_rounded,
    'plan_upgrade': Icons.workspace_premium_rounded,
    'billing': Icons.receipt_long_rounded,
    'gbp_disconnected': Icons.link_off_rounded,
    'security_alert': Icons.shield_rounded,
    'campaign_sent': Icons.send_rounded,
    'review_reply': Icons.reply_rounded,
    'new_qa_question': Icons.help_rounded,
    'citation_issue': Icons.fact_check_outlined,
    'creative_ready': Icons.movie_creation_rounded,
  };

  static String _timeAgo(String? iso) {
    final t = iso == null ? null : DateTime.tryParse(iso);
    if (t == null) return '';
    final diff = DateTime.now().difference(t);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    final days = diff.inDays;
    return days == 1 ? 'yesterday' : '${days}d ago';
  }

  @override
  Widget build(BuildContext context) {
    final hasUnread = _items.any((n) => n is Map && n['is_read'] != true);

    return NeuScaffold(
      scrollable: false,
      bottomNav: persistentBottomNav(context, currentIndex: 0),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              GestureDetector(
                onTap: () => Navigator.pop(context),
                child: NeuCard(
                  padding: const EdgeInsets.all(10),
                  borderRadius: 13,
                  child: Icon(Icons.arrow_back_ios_rounded, size: 18, color: AppColors.textMuted),
                ),
              ),
              const Spacer(),
              if (hasUnread)
                GestureDetector(
                  onTap: _markAllRead,
                  child: Text('Mark all read',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.accent)),
                ),
            ]),
            const SizedBox(height: 18),
            const PageTitle('Notifications'),
            const SizedBox(height: 6),
            Text('Reviews, ranking, audits and account alerts.',
                style: TextStyle(
                    fontSize: 13, color: AppColors.textMuted, fontWeight: FontWeight.w500, height: 1.5)),
            const SizedBox(height: 16),
            Expanded(child: _body()),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    if (_loading) {
      return Center(child: CircularProgressIndicator(color: AppColors.accent, strokeWidth: 2));
    }
    if (_error != null) {
      return Center(
        child: NeuCard(
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.warning_amber_rounded, size: 26, color: AppColors.amber),
            const SizedBox(height: 10),
            Text(_error!, textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppColors.textSub, fontWeight: FontWeight.w600)),
            const SizedBox(height: 14),
            NeuButtonSecondary(label: 'Try again', onTap: _load),
          ]),
        ),
      );
    }
    if (_items.isEmpty) {
      return Center(
        child: NeuCard(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.notifications_none_rounded, size: 30, color: AppColors.textHint),
            const SizedBox(height: 10),
            Text("You're all caught up",
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.textDark)),
            const SizedBox(height: 5),
            Text('New reviews, ranking moves and account alerts will show up here.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: AppColors.textMuted, fontWeight: FontWeight.w500)),
          ]),
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.accent,
      backgroundColor: AppColors.base,
      onRefresh: _load,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        itemCount: _items.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (_, i) {
          final item = _items[i] as Map<String, dynamic>;
          final icon = _typeIcon[item['type']] ?? Icons.notifications_rounded;
          final unread = item['is_read'] != true;

          return GestureDetector(
            onTap: () => _openItem(item),
            child: NeuCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              borderRadius: 16,
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 30, height: 30,
                  decoration: BoxDecoration(
                    color: unread ? AppColors.accentWash : AppColors.base,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(icon, size: 15, color: unread ? AppColors.accent : AppColors.textFaint),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text((item['title'] as String?) ?? '',
                          style: TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w800,
                              color: unread ? AppColors.textDark : AppColors.textMid)),
                      if ((item['body'] as String?)?.isNotEmpty == true) ...[
                        const SizedBox(height: 3),
                        Text(item['body'] as String,
                            maxLines: 2, overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11.5, color: AppColors.textMuted, fontWeight: FontWeight.w500, height: 1.4)),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  if (unread)
                    Container(
                      width: 8, height: 8,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.accent),
                    ),
                  const SizedBox(height: 6),
                  Text(_timeAgo(item['created_at']?.toString()),
                      style: TextStyle(fontSize: 10.5, color: AppColors.textHint, fontWeight: FontWeight.w600)),
                ]),
              ]),
            ),
          );
        },
      ),
    );
  }
}
