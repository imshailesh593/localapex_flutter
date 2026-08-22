import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/neu_widgets.dart';
import '../app_nav.dart';

/// Every recorded action across the account: reviews replied to, businesses
/// added, citations checked, competitors tracked. A shared owner-and-staff
/// audit trail that had an endpoint since launch but no screen calling it.
class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key});

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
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
      final items = await ApiService.getActivity(limit: 100);
      if (mounted) setState(() => _items = items);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString().replaceAll('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  static const _entityIcon = {
    'review': Icons.star_rounded,
    'location': Icons.storefront_rounded,
    'citation': Icons.fact_check_rounded,
    'competitor': Icons.trending_up_rounded,
    'qa': Icons.help_rounded,
    'media': Icons.image_rounded,
  };

  static String _timeAgo(String iso) {
    final t = DateTime.tryParse(iso);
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
            const Text('Activity',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.textDark)),
            const SizedBox(height: 6),
            const Text('Every action recorded across your account.',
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
    if (_items.isEmpty) {
      return Center(
        child: NeuCard(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.history_rounded, size: 30, color: AppColors.textHint),
            const SizedBox(height: 10),
            const Text('No activity yet',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.textDark)),
            const SizedBox(height: 5),
            const Text('Actions across your account will appear here.',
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
          final icon = _entityIcon[item['entity_type']] ?? Icons.notifications_rounded;
          final label = (item['entity_label'] as String?)?.trim();
          final text = (label != null && label.isNotEmpty) ? label : (item['action']?.toString() ?? '');
          final userName = item['user_name'] as String?;

          return NeuCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            borderRadius: 16,
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 30, height: 30,
                decoration: BoxDecoration(color: AppColors.accentWash, borderRadius: BorderRadius.circular(9)),
                child: Icon(icon, size: 15, color: AppColors.accent),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(text,
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textMid, height: 1.4)),
                    if (userName != null) ...[
                      const SizedBox(height: 2),
                      Text('by $userName',
                          style: const TextStyle(fontSize: 10.5, color: AppColors.textFaint, fontWeight: FontWeight.w600)),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(_timeAgo(item['created_at']?.toString() ?? ''),
                  style: const TextStyle(fontSize: 10.5, color: AppColors.textHint, fontWeight: FontWeight.w600)),
            ]),
          );
        },
      ),
    );
  }
}
