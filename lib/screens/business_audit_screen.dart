import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/app_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../utils/wire.dart';
import '../widgets/neu_widgets.dart';
import '../app_nav.dart';

/// How complete and healthy the selected listing is, scored from data the app
/// already holds - name, address, phone, hours, reviews, photos, Q&A - with
/// what to fix first at the top.
///
/// The API method for this (getSeoAudit) existed but pointed at the wrong
/// endpoint and nothing ever called it, so there was no way to reach this from
/// the app at all even though the web dashboard has had it for a while.
class BusinessAuditScreen extends StatefulWidget {
  const BusinessAuditScreen({super.key});

  @override
  State<BusinessAuditScreen> createState() => _BusinessAuditScreenState();
}

class _BusinessAuditScreenState extends State<BusinessAuditScreen> {
  Map<String, dynamic>? _audit;
  bool _loading = true;
  bool _emailing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final id = context.read<AppProvider>().selectedLocation?['id'] as String?;
    if (id == null) {
      setState(() { _loading = false; _error = 'Choose a business first.'; });
      return;
    }

    setState(() { _loading = true; _error = null; });
    try {
      final result = await ApiService.getSeoAudit(id);
      if (mounted) setState(() => _audit = result);
    } catch (e) {
      if (mounted) {
        setState(() => _error = e is ApiException ? e.message : e.toString().replaceAll('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _emailReport() async {
    final id = context.read<AppProvider>().selectedLocation?['id'] as String?;
    if (id == null) return;

    setState(() => _emailing = true);
    try {
      final r = await ApiService.emailSeoAudit(id);
      if (!mounted) return;
      final sent = r['sent'] == true;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
        sent ? 'Report sent to ${r['to']}.' : (r['detail']?.toString() ?? 'Report queued - it will arrive shortly.'),
      )));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(e is ApiException ? e.message : 'Could not send the report.'),
      ));
    } finally {
      if (mounted) setState(() => _emailing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = context.watch<AppProvider>().selectedLocation;

    return NeuScaffold(
      scrollable: false,
      bottomNav: persistentBottomNav(context, currentIndex: 2),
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
            const Text('Business audit',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.textDark)),
            const SizedBox(height: 6),
            Text(
              loc != null
                  ? 'How complete and healthy ${loc['store_name']} looks to Google.'
                  : 'How complete and healthy your listing looks to Google.',
              style: const TextStyle(
                  fontSize: 13, color: AppColors.textMuted, fontWeight: FontWeight.w500, height: 1.5),
            ),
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
            Text(_error!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: AppColors.textSub, fontWeight: FontWeight.w600, height: 1.4)),
            const SizedBox(height: 14),
            NeuButtonSecondary(label: 'Try again', onTap: _load),
          ]),
        ),
      );
    }

    final audit = _audit;
    if (audit == null) return const SizedBox.shrink();

    final score = asInt(audit['score']);
    final grade = (audit['grade'] as String?) ?? '-';
    final categories = (audit['categories'] as Map?)?.cast<String, dynamic>() ?? {};
    final priority = (audit['priority_actions'] as List?) ?? [];

    return RefreshIndicator(
      color: AppColors.accent,
      backgroundColor: AppColors.base,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        children: [
          NeuCard(
            padding: const EdgeInsets.all(22),
            child: Column(children: [
              _ScoreRing(score: score, grade: grade),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _summaryChip('${audit['passed'] ?? 0}', 'passed', AppColors.green),
                  const SizedBox(width: 10),
                  _summaryChip('${audit['warnings'] ?? 0}', 'warnings', AppColors.amber),
                  const SizedBox(width: 10),
                  _summaryChip('${audit['failed'] ?? 0}', 'failed', AppColors.red),
                ],
              ),
            ]),
          ),
          const SizedBox(height: 18),

          if (categories.isNotEmpty) ...[
            const Text('CATEGORIES',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textMuted, letterSpacing: 0.04)),
            const SizedBox(height: 10),
            NeuCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: categories.entries.map((e) {
                  final data = (e.value as Map).cast<String, dynamic>();
                  final isLast = e.key == categories.keys.last;
                  return Padding(
                    padding: EdgeInsets.only(bottom: isLast ? 0 : 16),
                    child: _CategoryBar(name: e.key, pct: asInt(data['pct']), score: asInt(data['score']), max: asInt(data['max'])),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 18),
          ],

          if (priority.isNotEmpty) ...[
            const Text('FIX THESE FIRST',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textMuted, letterSpacing: 0.04)),
            const SizedBox(height: 10),
            ...priority.map((c) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _PriorityCard(check: (c as Map).cast<String, dynamic>()),
                )),
            const SizedBox(height: 8),
          ] else ...[
            NeuCard(
              padding: const EdgeInsets.all(20),
              child: Row(children: [
                const Icon(Icons.check_circle_rounded, size: 22, color: AppColors.green),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text('Nothing left to fix - this listing passes every check.',
                      style: TextStyle(fontSize: 12.5, color: AppColors.textSub, fontWeight: FontWeight.w600)),
                ),
              ]),
            ),
            const SizedBox(height: 8),
          ],

          NeuButtonSecondary(
            label: _emailing ? 'Sending…' : 'Email me this report',
            onTap: _emailing ? null : _emailReport,
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _summaryChip(String value, String label, Color color) {
    return NeuInset(
      borderRadius: 12,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Column(children: [
        Text(value, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: color)),
        Text(label, style: const TextStyle(fontSize: 9.5, color: AppColors.textFaint, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

class _ScoreRing extends StatelessWidget {
  final int score;
  final String grade;
  const _ScoreRing({required this.score, required this.grade});

  Color get _color => score >= 75
      ? AppColors.green
      : score >= 50
          ? AppColors.sky
          : score >= 30
              ? AppColors.amber
              : AppColors.red;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 128,
      height: 128,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: 128,
            height: 128,
            child: CircularProgressIndicator(
              value: score / 100,
              strokeWidth: 10,
              strokeCap: StrokeCap.round,
              backgroundColor: AppColors.surfaceSunken,
              valueColor: AlwaysStoppedAnimation(_color),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(grade, style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: _color, height: 1)),
              Text('$score/100', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
            ],
          ),
        ],
      ),
    );
  }
}

class _CategoryBar extends StatelessWidget {
  final String name;
  final int pct;
  final int score;
  final int max;
  const _CategoryBar({required this.name, required this.pct, required this.score, required this.max});

  Color get _color => pct >= 75 ? AppColors.green : (pct >= 50 ? AppColors.amber : AppColors.red);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(name, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textMid)),
            Text('$pct%', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: _color)),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: pct / 100,
            minHeight: 7,
            backgroundColor: AppColors.surfaceSunken,
            valueColor: AlwaysStoppedAnimation(_color),
          ),
        ),
        const SizedBox(height: 3),
        Text('$score/$max points', style: const TextStyle(fontSize: 10.5, color: AppColors.textFaint, fontWeight: FontWeight.w600)),
      ],
    );
  }
}

class _PriorityCard extends StatelessWidget {
  final Map<String, dynamic> check;
  const _PriorityCard({required this.check});

  @override
  Widget build(BuildContext context) {
    final status = check['status'] as String? ?? 'warn';
    final isFail = status == 'fail';
    final color = isFail ? AppColors.red : AppColors.amber;
    final icon = isFail ? Icons.close_rounded : Icons.priority_high_rounded;

    return NeuCard(
      padding: const EdgeInsets.all(15),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30, height: 30,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(9)),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(check['title']?.toString() ?? '',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.textDark)),
                const SizedBox(height: 3),
                Text(check['detail']?.toString() ?? '',
                    style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted, fontWeight: FontWeight.w500, height: 1.4)),
                if (check['action'] != null) ...[
                  const SizedBox(height: 6),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Icon(Icons.arrow_right_alt_rounded, size: 15, color: AppColors.accent),
                    const SizedBox(width: 3),
                    Expanded(
                      child: Text(check['action'].toString(),
                          style: const TextStyle(fontSize: 11.5, color: AppColors.accent, fontWeight: FontWeight.w700, height: 1.4)),
                    ),
                  ]),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
