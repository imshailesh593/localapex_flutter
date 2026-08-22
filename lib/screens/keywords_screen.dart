import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../utils/wire.dart';
import '../widgets/neu_widgets.dart';
import '../app_nav.dart';

/// What people typed into Google to find this business.
///
/// The raw list is interesting once. The number that matters is how much of it
/// came from people who did not already know the name, because that is the part
/// the product is supposed to grow, and it is the honest answer to "is paying
/// for this working".
class KeywordsScreen extends StatelessWidget {
  const KeywordsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final data = app.keywords;
    final split = data?['split'] as Map<String, dynamic>?;
    final list = (data?['keywords'] as List?) ?? [];

    final discovery = asInt(split?['discovery_pct']);
    final branded = asInt(split?['branded_pct']);

    // scrollable: false because the list below is an Expanded. NeuScaffold
    // otherwise wraps the body in a scroll view, where height is unbounded, the
    // flex child cannot resolve, and the screen renders entirely blank with
    // only an assertion in the log. Its own doc comment warns about this and
    // counts three previous victims; this was the fourth.
    return NeuScaffold(
      scrollable: false,
      bottomNav: persistentBottomNav(context, currentIndex: 0),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              onTap: () => Navigator.pop(context),
              child: NeuCard(
                padding: const EdgeInsets.all(10),
                borderRadius: 13,
                child: const Icon(Icons.arrow_back_ios_rounded,
                    size: 18, color: AppColors.textMuted),
              ),
            ),
            const SizedBox(height: 18),
            const Text('How people found you',
                style: TextStyle(
                    fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.textDark)),
            const SizedBox(height: 6),
            Text(
              data?['month'] != null
                  ? 'Searches on Google in ${data!['month']}'
                  : 'Searches on Google',
              style: const TextStyle(
                  fontSize: 13, color: AppColors.textMuted, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 18),

            if (data == null) ...[
              NeuCard(
                padding: const EdgeInsets.all(22),
                child: Column(children: [
                  const Icon(Icons.search_rounded, size: 32, color: AppColors.textHint),
                  const SizedBox(height: 12),
                  const Text('No keyword data yet',
                      style: TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.textDark)),
                  const SizedBox(height: 6),
                  const Text(
                    'Google publishes these once a month, and only after a listing '
                    'has been active for a while. It will appear here when ready.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textMuted,
                        fontWeight: FontWeight.w500,
                        height: 1.5),
                  ),
                ]),
              ),
            ] else ...[
              // The headline. Two bars rather than a pie: the comparison is
              // between two shares of one whole, and length reads faster than
              // angle.
              NeuCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text('$discovery%',
                            style: const TextStyle(
                                fontSize: 40,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textDark,
                                height: 1,
                                letterSpacing: -1.6)),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text('found you without\nknowing your name',
                              style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textMuted,
                                  height: 1.35)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    _ShareBar(
                      label: 'New customers',
                      sub: 'searched what you do',
                      pct: discovery,
                      color: AppColors.green,
                    ),
                    const SizedBox(height: 12),
                    _ShareBar(
                      label: 'Already knew you',
                      sub: 'searched your name',
                      pct: branded,
                      color: AppColors.textHint,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // What to actually do about it. A share without an action is a
              // statistic; this is the part an owner can act on today.
              if (((data['gaps'] as List?) ?? []).isNotEmpty) ...[
                const Text('WORTH ADDING TO YOUR PROFILE',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textMuted,
                        letterSpacing: 0.06)),
                const SizedBox(height: 10),
                ...((data['gaps'] as List).take(3)).map((g) {
                  final gap = g as Map<String, dynamic>;
                  final missing = (gap['missing'] as List?)?.join('", "') ?? '';
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: NeuCard(
                      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
                      borderRadius: 14,
                      child: Row(children: [
                        Container(
                          width: 34, height: 34,
                          decoration: const BoxDecoration(
                              color: AppColors.amberWash, shape: BoxShape.circle),
                          child: const Icon(Icons.lightbulb_rounded,
                              size: 17, color: AppColors.amber),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${gap['keyword']}',
                                  style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textDark)),
                              const SizedBox(height: 2),
                              Text('"$missing" is not in your profile',
                                  style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w500,
                                      color: AppColors.textMuted)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text('${asInt(gap['value'])}',
                            style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textDark)),
                      ]),
                    ),
                  );
                }),
                const SizedBox(height: 18),
              ],

              Row(children: [
                const Expanded(
                  child: Text('WHAT THEY SEARCHED',
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textMuted,
                          letterSpacing: 0.06)),
                ),
                Text('${list.length} terms',
                    style: const TextStyle(
                        fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.textHint)),
              ]),
              const SizedBox(height: 10),

              Expanded(
                child: ListView.separated(
                  physics: const BouncingScrollPhysics(),
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) => _KeywordRow(row: list[i] as Map<String, dynamic>),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ShareBar extends StatelessWidget {
  final String label;
  final String sub;
  final int pct;
  final Color color;

  const _ShareBar({
    required this.label,
    required this.sub,
    required this.pct,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Expanded(
            child: Text(label,
                style: const TextStyle(
                    fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.textDark)),
          ),
          Text('$pct%',
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: color)),
        ]),
        const SizedBox(height: 2),
        Text(sub,
            style: const TextStyle(
                fontSize: 11.5, fontWeight: FontWeight.w500, color: AppColors.textMuted)),
        const SizedBox(height: 7),
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: LinearProgressIndicator(
            value: pct / 100,
            minHeight: 9,
            backgroundColor: AppColors.surfaceSunken,
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
      ],
    );
  }
}

class _KeywordRow extends StatelessWidget {
  final Map<String, dynamic> row;

  const _KeywordRow({required this.row});

  @override
  Widget build(BuildContext context) {
    final branded = row['branded'] == true;
    final exact = row['exact'] == true;
    final value = asInt(row['value']);

    return NeuCard(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      borderRadius: 14,
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: branded ? AppColors.textHint : AppColors.green,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${row['keyword']}',
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textDark)),
                const SizedBox(height: 2),
                Text(branded ? 'Knew your name' : 'New customer',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: branded ? AppColors.textHint : AppColors.green)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          // Google reports small counts as "fewer than N" rather than a figure.
          // Rendering that as a precise number would be inventing data.
          Text(exact ? '$value' : '<$value',
              style: const TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.textDark)),
        ],
      ),
    );
  }
}
