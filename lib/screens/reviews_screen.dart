import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../widgets/neu_widgets.dart';

class ReviewsScreen extends StatefulWidget {
  const ReviewsScreen({super.key});
  @override
  State<ReviewsScreen> createState() => _ReviewsScreenState();
}

class _ReviewsScreenState extends State<ReviewsScreen> {
  bool _funnelOn = true;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Reviews', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.textDark)),
          const SizedBox(height: 13),

          // Rating summary
          NeuCard(
            padding: const EdgeInsets.all(17),
            borderRadius: 24,
            child: Row(
              children: [
                Column(
                  children: const [
                    Text('4.6', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: AppColors.textDark, height: 1)),
                    Text('★★★★★', style: TextStyle(color: AppColors.amber, fontSize: 11, letterSpacing: 0.5)),
                    SizedBox(height: 2),
                    Text('312 total', style: TextStyle(fontSize: 10, color: AppColors.textFaint, fontWeight: FontWeight.w600)),
                  ],
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    children: [5, 4, 3, 2, 1].map((star) {
                      final fills = {5: 0.82, 4: 0.11, 3: 0.04, 2: 0.02, 1: 0.01};
                      final f = fills[star] ?? 0;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          children: [
                            Text('$star', style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: AppColors.textFaint)),
                            const SizedBox(width: 7),
                            Expanded(
                              child: NeuInset(
                                borderRadius: 6,
                                padding: EdgeInsets.zero,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: Stack(children: [
                                    Container(height: 6, color: AppColors.base),
                                    FractionallySizedBox(
                                      widthFactor: f,
                                      child: Container(
                                        height: 6,
                                        decoration: BoxDecoration(
                                          borderRadius: const BorderRadius.all(Radius.circular(6)),
                                          color: f > 0.5 ? AppColors.accent : const Color(0xFFAEB4E8),
                                        ),
                                      ),
                                    ),
                                  ]),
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
          const SizedBox(height: 13),

          // Smart funnel toggle
          NeuInset(
            borderRadius: 14,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: const [
                    Text('Smart funnel', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.textMid)),
                    Text('Route 4★+ to Google, catch the rest', style: TextStyle(fontSize: 10.5, color: AppColors.textMuted, fontWeight: FontWeight.w500)),
                  ]),
                ),
                GestureDetector(
                  onTap: () => setState(() => _funnelOn = !_funnelOn),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    width: 44, height: 26,
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      gradient: _funnelOn ? const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF7D84E0), Color(0xFF6A72D8)]) : null,
                      color: _funnelOn ? null : const Color(0xFFCDD2DE),
                    ),
                    child: AnimatedAlign(
                      duration: const Duration(milliseconds: 250),
                      alignment: _funnelOn ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        width: 20, height: 20,
                        decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white,
                            boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2))]),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 13),

          const Text('RECENT', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textMuted, letterSpacing: 0.04)),
          const SizedBox(height: 10),

          _ReviewCard(
            initial: 'M',
            name: 'Marcus T.',
            stars: 5,
            time: '2h ago',
            text: '"Best oat latte downtown, hands down. Staff remembered my order!"',
            aiReply: '"Thanks Marcus! See you for the next round"',
            posted: true,
          ),
          const SizedBox(height: 11),
          _ReviewCard(
            initial: 'P',
            name: 'Priya S.',
            stars: 4,
            time: '5h ago',
            text: '"Great ambiance, quick service. Will definitely come back!"',
            aiReply: null,
            posted: false,
          ),
          const SizedBox(height: 11),
          _ReviewCard(
            initial: 'R',
            name: 'Ravi K.',
            stars: 2,
            time: '1d ago',
            text: '"Long wait time, order was wrong."',
            aiReply: '"We sincerely apologise, Ravi. Please DM us."',
            posted: false,
          ),
        ],
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  final String initial, name, text;
  final int stars;
  final String time;
  final String? aiReply;
  final bool posted;

  const _ReviewCard({required this.initial, required this.name, required this.stars, required this.time, required this.text, this.aiReply, required this.posted});

  @override
  Widget build(BuildContext context) {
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
                  width: 30, height: 30,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.base),
                  child: Text(initial, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.accent)),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.textMid)),
                Text('★' * stars + '☆' * (5 - stars), style: const TextStyle(color: AppColors.amber, fontSize: 9)),
              ])),
              if (posted)
                NeuInset(
                  borderRadius: 8,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  child: const Text('Posted', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: AppColors.green)),
                ),
              const SizedBox(width: 6),
              Text(time, style: const TextStyle(fontSize: 9, color: AppColors.textHint, fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 8),
          Text(text, style: const TextStyle(fontSize: 11.5, color: AppColors.textSub, height: 1.5, fontWeight: FontWeight.w500)),
          if (aiReply != null) ...[
            const SizedBox(height: 9),
            NeuInset(
              borderRadius: 12,
              padding: const EdgeInsets.all(9),
              child: Row(
                children: [
                  const Text('AI', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: AppColors.accent)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(aiReply!, style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted, fontWeight: FontWeight.w500, height: 1.4))),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
