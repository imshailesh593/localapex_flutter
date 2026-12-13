import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../services/subscription_service.dart';
import '../theme/app_theme.dart';
import '../utils/wire.dart';
import 'apex_widgets.dart';

enum PackKind { graphics, videos }

/// Whether this phone's store sells any pack of this kind.
bool packsForSale(PackKind kind) =>
    (SubscriptionService.known?.packs.keys ?? const <String>[])
        .any((k) => k.startsWith(kind == PackKind.videos ? 'video_' : 'graphic_'));

/// Extra graphics or videos on top of the plan. True when something was bought.
Future<bool> showCreditPacks(BuildContext context, PackKind kind) async =>
    await showApexSheet<bool>(
      context,
      title: kind == PackKind.videos ? 'Get more videos' : 'Get more graphics',
      subtitle: 'Pay once. They’re added on top of your plan and don’t run out with time.',
      builder: (_) => _Packs(kind),
    ) ??
    false;

class _Packs extends StatefulWidget {
  final PackKind kind;
  const _Packs(this.kind);

  @override
  State<_Packs> createState() => _PacksState();
}

class _PacksState extends State<_Packs> {
  List<Map<String, dynamic>>? _packs;
  String? _note;
  String? _buying;

  bool get _videos => widget.kind == PackKind.videos;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// How many each pack holds comes from the server, what it costs from the
  /// store, and only packs both know about are shown.
  Future<void> _load() async {
    try {
      final (server, store) =
          await (_videos ? ApiService.getVideoAddons() : ApiService.getGraphicPacks(), SubscriptionService.catalog()).wait;
      if (!mounted) return;
      setState(() => _packs = [
            for (final p in server['packs'] as List? ?? [])
              if (store.packs.containsKey((p as Map)['key'])) Map<String, dynamic>.from(p),
          ]);
    } catch (_) {
      if (mounted) setState(() => _note = 'Packs didn’t load. Check your internet and open this again.');
    }
  }

  Future<void> _buy(Map<String, dynamic> pack) async {
    if (_buying != null) return;
    final key = pack['key'] as String;
    setState(() {
      _buying = key;
      _note = null;
    });
    try {
      final outcome = await SubscriptionService.buyPack(key);
      if (!mounted) return;
      switch (outcome) {
        case PurchaseOutcome.cancelled:
          setState(() => _buying = null);
        case PurchaseOutcome.pending:
          setState(() {
            _buying = null;
            _note = 'Your payment is still being confirmed. They’ll be added as soon as it clears.';
          });
        case PurchaseOutcome.done || PurchaseOutcome.startsLater:
          HapticFeedback.mediumImpact();
          final added = await context.read<AuthProvider>().syncStorePlan();
          if (!mounted) return;
          final messenger = Navigator.of(context);
          showNote(context, added ? '${_holds(pack)} added' : 'Payment received. They’ll be added in a few minutes.');
          messenger.pop(true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _buying = null;
          _note = errorText(e);
        });
      }
    }
  }

  String _holds(Map<String, dynamic> p) =>
      _videos ? '${asInt(p['credits'])} videos' : '${asInt(p['graphics'])} graphics';

  @override
  Widget build(BuildContext context) {
    final packs = _packs;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (packs == null && _note == null) ...const [LoadingBlock(66), LoadingBlock(66), LoadingBlock(66)],
      if (packs != null && packs.isEmpty)
        Text('No packs are on sale right now.',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textMid)),
      for (final p in packs ?? const <Map<String, dynamic>>[])
        Padding(
          padding: const EdgeInsets.only(bottom: 9),
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
            decoration: BoxDecoration(color: AppColors.surfaceSunken, borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              Expanded(
                  child: Text(_holds(p),
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textDark))),
              ApexButton(SubscriptionService.known?.packs[p['key']]?.price ?? 'Buy',
                  loading: _buying == p['key'], onTap: _buying == null ? () => _buy(p) : null),
            ]),
          ),
        ),
      if (_note != null)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(_note!,
              style: TextStyle(fontSize: 13.5, height: 1.4, fontWeight: FontWeight.w600, color: AppColors.textMid)),
        ),
      const SizedBox(height: 6),
      Text('Paid once through ${SubscriptionService.storeName(SubscriptionService.thisStore)}.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: AppColors.textMuted)),
    ]);
  }
}
