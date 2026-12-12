import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme/app_theme.dart';
import '../widgets/neu_widgets.dart';
import '../widgets/business_switcher.dart';
import '../providers/app_provider.dart';
import '../services/api_service.dart';
import '../app_nav.dart';

/// Questions asked on the Google listing, and the answers to them.
///
/// Worth doing even at low volume: if the owner does not answer, a competitor
/// or a passer-by can, and whatever they write sits on the profile as though it
/// were official.
class QaScreen extends StatefulWidget {
  const QaScreen({super.key});

  @override
  State<QaScreen> createState() => _QaScreenState();
}

class _QaScreenState extends State<QaScreen> {
  List<dynamic> _items = [];
  bool _loading = true;
  String? _busyId;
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
    final locationId = context.read<AppProvider>().selectedLocation?['id'] as String?;
    _loadedFor = locationId;

    if (locationId == null) {
      if (mounted) setState(() { _items = []; _loading = false; });
      return;
    }

    setState(() => _loading = true);
    try {
      final items = await ApiService.getQa(locationId: locationId);
      if (mounted && _loadedFor == locationId) setState(() {
        _items = items;
        _loading = false;
      });
    } catch (e) {
      if (mounted && _loadedFor == locationId) setState(() => _loading = false);
      _toast(e.toString());
    }
  }

  Future<void> _suggest(String id) async {
    setState(() => _busyId = id);
    try {
      final r = await ApiService.suggestQaAnswer(id);
      final answer = (r['answer'] ?? '') as String;
      if (answer.trim().isEmpty) {
        _toast('No answer could be generated. Check the AI key in Settings.');
      } else if (mounted) {
        await _editAnswer(id, answer);
      }
    } catch (e) {
      _toast(e.toString());
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  /// Drafted answers are always shown before they are saved. This text ends up
  /// on a public profile under the owner's name, so nothing posts unreviewed.
  Future<void> _editAnswer(String id, String draft) async {
    final ctrl = TextEditingController(text: draft);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.base,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 20, right: 20, top: 20,
          bottom: MediaQuery.of(ctx).viewInsets.bottom
              + MediaQuery.of(ctx).padding.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Review the answer',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.textDark)),
            const SizedBox(height: 4),
            const Text('This appears publicly on your listing. Edit anything that is not right.',
                style: TextStyle(fontSize: 12, color: AppColors.textMuted, fontWeight: FontWeight.w500)),
            const SizedBox(height: 16),
            NeuTextField(hint: 'Answer', controller: ctrl, maxLines: 5),
            const SizedBox(height: 16),
            NeuButton(
              label: 'Save answer',
              onTap: () async {
                try {
                  await ApiService.updateQa(id, {'answer': ctrl.text.trim()});
                  if (ctx.mounted) Navigator.pop(ctx);
                  await _load();
                  _toast('Answer saved');
                } catch (e) {
                  _toast(e.toString());
                }
              },
            ),
          ],
        ),
      ),
    );

    ctrl.dispose();
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final loc = app.selectedLocation;
    final unanswered = _items.where((q) => (q['answer'] as String?)?.isNotEmpty != true).length;

    return NeuScaffold(
      bottomNav: persistentBottomNav(context, currentIndex: 0),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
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
            const Text('Questions',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: AppColors.textDark)),
            const SizedBox(height: 4),
            const Text('Asked by people looking at your Google listing.',
                style: TextStyle(fontSize: 13, color: AppColors.textMuted, fontWeight: FontWeight.w500)),
            const SizedBox(height: 20),
            if (loc != null) ...[BusinessSwitcherChip(app: app), const SizedBox(height: 4)],
            if (loc == null)
              NeuCard(
                padding: const EdgeInsets.all(24),
                borderRadius: 20,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.storefront_rounded, size: 34, color: AppColors.textHint),
                  const SizedBox(height: 10),
                  const Text('Choose a business first',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.textDark)),
                  const SizedBox(height: 5),
                  const Text('Questions are asked on one business\'s listing at a time - select one to see them.',
                      style: TextStyle(fontSize: 12.5, color: AppColors.textMuted, fontWeight: FontWeight.w500, height: 1.45),
                      textAlign: TextAlign.center),
                  const SizedBox(height: 18),
                  NeuButton(label: 'Choose a business', onTap: () => showBusinessSwitcher(context, app)),
                ]),
              )
            else if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 60),
                child: Center(child: CircularProgressIndicator(color: AppColors.accent)),
              )
            else if (_items.isEmpty)
              NeuCard(
                padding: const EdgeInsets.all(24),
                borderRadius: 20,
                child: Column(
                  children: const [
                    Text('\u{2753}', style: TextStyle(fontSize: 34)),
                    SizedBox(height: 10),
                    Text('No questions yet',
                        style: TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.textDark)),
                    SizedBox(height: 6),
                    Text('Questions asked on your Google listing will appear here.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textMuted,
                            fontWeight: FontWeight.w500,
                            height: 1.5)),
                  ],
                ),
              )
            else ...[
              Row(
                children: [
                  NeuStatChip(label: 'Unanswered', value: '$unanswered'),
                  const SizedBox(width: 10),
                  NeuStatChip(label: 'Total', value: '${_items.length}'),
                ],
              ),
              const SizedBox(height: 18),
              ..._items.map(_card),
            ],
          ],
        ),
      ),
    );
  }

  Widget _card(dynamic raw) {
    final q = raw as Map<String, dynamic>;
    final id = q['id'] as String;
    final answer = (q['answer'] ?? '') as String;
    final answered = answer.trim().isNotEmpty;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: NeuCard(
        padding: const EdgeInsets.all(14),
        borderRadius: 16,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${q['question']}',
                style: const TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.textDark, height: 1.4)),
            if (answered) ...[
              const SizedBox(height: 8),
              NeuInset(
                borderRadius: 12,
                child: Text(answer,
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.textSub, fontWeight: FontWeight.w500, height: 1.5)),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                GestureDetector(
                  onTap: _busyId == id ? null : () => _suggest(id),
                  child: Text(
                    _busyId == id
                        ? 'Drafting…'
                        : answered
                            ? 'Redraft with AI'
                            : 'Draft an answer',
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.accent, fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: 16),
                GestureDetector(
                  onTap: () => _editAnswer(id, answer),
                  child: const Text('Write it myself',
                      style: TextStyle(
                          fontSize: 12, color: AppColors.textSub, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
