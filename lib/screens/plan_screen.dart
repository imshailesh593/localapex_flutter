import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../widgets/neu_widgets.dart';
import 'payment_screen.dart';

class _Plan {
  final String name, price, period, desc;
  final List<String> chips;
  final bool popular;
  const _Plan({required this.name, required this.price, required this.period, required this.desc, this.chips = const [], this.popular = false});
}

class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key});
  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  bool _annual = true;
  int _selected = 1;

  final _plans = const [
    _Plan(name: 'Starter', price: '₹799', period: '/mo', desc: '1 location · core tracking'),
    _Plan(name: 'Growth', price: '₹1,999', period: '/mo', desc: '3 locations · AI responder · funnel', chips: ['Competitor tracking', 'Citation audit'], popular: true),
    _Plan(name: 'Pro', price: '₹4,999', period: '/mo', desc: 'Unlimited · API · priority'),
  ];

  @override
  Widget build(BuildContext context) {
    return NeuScaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 6, 22, 0),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: NeuCard(padding: const EdgeInsets.all(10), borderRadius: 13,
                      child: const Icon(Icons.arrow_back_ios_rounded, size: 18, color: AppColors.textMuted)),
                ),
                const Spacer(),
                // Annual / Monthly toggle
                NeuInset(
                  borderRadius: 13,
                  padding: const EdgeInsets.all(4),
                  child: Row(
                    children: ['Annual', 'Monthly'].asMap().entries.map((e) {
                      final active = _annual == (e.key == 0);
                      return GestureDetector(
                        onTap: () => setState(() => _annual = e.key == 0),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            gradient: active ? const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF7D84E0), Color(0xFF6A72D8)]) : null,
                            boxShadow: active ? [BoxShadow(color: AppColors.accent.withOpacity(0.4), blurRadius: 5, offset: const Offset(0, 2))] : null,
                          ),
                          child: Text(e.value, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: active ? Colors.white : AppColors.textFaint)),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 22),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('Choose your plan', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: AppColors.textDark)),
            ),
          ),
          const SizedBox(height: 5),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 22),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('Save 20% billed annually. Cancel anytime.', style: TextStyle(fontSize: 12.5, color: AppColors.textMuted, fontWeight: FontWeight.w500)),
            ),
          ),
          const SizedBox(height: 18),
          ...List.generate(_plans.length, (i) {
            final p = _plans[i];
            final sel = _selected == i;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 6),
              child: GestureDetector(
                onTap: () => setState(() => _selected = i),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.base,
                        borderRadius: BorderRadius.circular(18),
                        border: sel && p.popular ? Border.all(color: AppColors.accent.withOpacity(0.35), width: 1.5) : null,
                        boxShadow: sel && p.popular
                            ? [BoxShadow(color: AppColors.shadowDark, blurRadius: 11, offset: const Offset(5, 5), spreadRadius: -2), BoxShadow(color: AppColors.shadowLight, blurRadius: 11, offset: const Offset(-5, -5), spreadRadius: -2)]
                            : AppShadows.raised(blur: 12, offset: 5),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(p.name, style: TextStyle(fontSize: p.popular ? 15 : 14, fontWeight: FontWeight.w800, color: p.popular && sel ? AppColors.textDark : AppColors.textMid)),
                                  const SizedBox(height: 2),
                                  Text(p.desc, style: const TextStyle(fontSize: 11, color: AppColors.textMuted, fontWeight: FontWeight.w500)),
                                ]),
                              ),
                              RichText(text: TextSpan(
                                text: p.price,
                                style: TextStyle(fontSize: p.popular ? 22 : 18, fontWeight: FontWeight.w800, color: p.popular && sel ? AppColors.accent : AppColors.textMid),
                                children: [TextSpan(text: p.period, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.textFaint))],
                              )),
                            ],
                          ),
                          if (p.chips.isNotEmpty) ...[
                            const SizedBox(height: 11),
                            Wrap(
                              spacing: 6,
                              children: p.chips.map((c) => NeuCard(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                borderRadius: 8,
                                blurRadius: 5,
                                offset: 2,
                                child: Text(c, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.textSub)),
                              )).toList(),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (p.popular)
                      Positioned(
                        top: -9,
                        right: 14,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(7),
                            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF7D84E0), Color(0xFF6A72D8)]),
                            boxShadow: [BoxShadow(color: AppColors.accent.withOpacity(0.5), blurRadius: 7, offset: const Offset(0, 3))],
                          ),
                          child: const Text('POPULAR', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: 0.04)),
                        ),
                      ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
      bottomNav: Padding(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 26),
        child: NeuButton(
          label: 'Continue with ${_plans[_selected].name}',
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PaymentScreen(plan: _plans[_selected].name, price: _plans[_selected].price))),
        ),
      ),
    );
  }
}
