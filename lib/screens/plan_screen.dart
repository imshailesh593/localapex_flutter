import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../widgets/neu_widgets.dart';
import 'payment_screen.dart';

class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key});
  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  bool _annual = false;
  int _selected = 1; // 0 = Starter, 1 = Pro

  // Plan keys match backend PLANS dict in razorpay_service.py
  static const _plans = [
    _PlanData(
      name: 'Starter',
      planKeyMonthly: 'starter_monthly',
      planKeyAnnual: 'starter_annual',
      monthlyPrice: '₹799',
      annualPrice: '₹599',
      desc: '3 locations · unlimited reviews',
      chips: ['Citation tracking', 'Competitor tracking'],
      popular: false,
    ),
    _PlanData(
      name: 'Pro',
      planKeyMonthly: 'pro_monthly',
      planKeyAnnual: 'pro_annual',
      monthlyPrice: '₹1,999',
      annualPrice: '₹1,499',
      desc: '10 locations · AI responses · GBP sync',
      chips: ['AI review responder', 'GBP integration', 'Priority support'],
      popular: true,
    ),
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
                  child: NeuCard(
                    padding: const EdgeInsets.all(10),
                    borderRadius: 13,
                    child: const Icon(Icons.arrow_back_ios_rounded, size: 18, color: AppColors.textMuted),
                  ),
                ),
                const Spacer(),
                NeuInset(
                  borderRadius: 13,
                  padding: const EdgeInsets.all(4),
                  child: Row(
                    children: ['Monthly', 'Annual'].asMap().entries.map((e) {
                      final isAnnual = e.key == 1;
                      final active = _annual == isAnnual;
                      return GestureDetector(
                        onTap: () => setState(() => _annual = isAnnual),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            gradient: active ? const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF7D84E0), Color(0xFF6A72D8)]) : null,
                            boxShadow: active ? [BoxShadow(color: AppColors.accent.withOpacity(0.4), blurRadius: 5, offset: const Offset(0, 2))] : null,
                          ),
                          child: Row(
                            children: [
                              Text(e.value, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: active ? Colors.white : AppColors.textFaint)),
                              if (isAnnual && !active) ...[
                                const SizedBox(width: 5),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                  decoration: BoxDecoration(color: AppColors.green.withOpacity(0.15), borderRadius: BorderRadius.circular(4)),
                                  child: const Text('−25%', style: TextStyle(fontSize: 8, fontWeight: FontWeight.w800, color: AppColors.green)),
                                ),
                              ],
                            ],
                          ),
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
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _annual ? 'Billed annually. 25% off vs monthly.' : 'Switch to annual billing to save 25%.',
                style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted, fontWeight: FontWeight.w500),
              ),
            ),
          ),
          const SizedBox(height: 18),
          ...List.generate(_plans.length, (i) {
            final p = _plans[i];
            final sel = _selected == i;
            final price = _annual ? p.annualPrice : p.monthlyPrice;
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
                        border: sel ? Border.all(color: AppColors.accent.withOpacity(0.35), width: 1.5) : null,
                        boxShadow: sel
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
                                  Text(p.name, style: TextStyle(fontSize: p.popular ? 15 : 14, fontWeight: FontWeight.w800, color: sel ? AppColors.textDark : AppColors.textMid)),
                                  const SizedBox(height: 2),
                                  Text(p.desc, style: const TextStyle(fontSize: 11, color: AppColors.textMuted, fontWeight: FontWeight.w500)),
                                ]),
                              ),
                              RichText(text: TextSpan(
                                text: price,
                                style: TextStyle(fontSize: p.popular ? 22 : 18, fontWeight: FontWeight.w800, color: sel ? AppColors.accent : AppColors.textMid),
                                children: [TextSpan(text: '/mo', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.textFaint))],
                              )),
                            ],
                          ),
                          if (p.chips.isNotEmpty) ...[
                            const SizedBox(height: 11),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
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
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => PaymentScreen(
              plan: _plans[_selected].name,
              price: _annual ? _plans[_selected].annualPrice : _plans[_selected].monthlyPrice,
              planKey: _annual ? _plans[_selected].planKeyAnnual : _plans[_selected].planKeyMonthly,
              isAnnual: _annual,
            ),
          )),
        ),
      ),
    );
  }
}

class _PlanData {
  final String name, planKeyMonthly, planKeyAnnual, monthlyPrice, annualPrice, desc;
  final List<String> chips;
  final bool popular;
  const _PlanData({
    required this.name,
    required this.planKeyMonthly,
    required this.planKeyAnnual,
    required this.monthlyPrice,
    required this.annualPrice,
    required this.desc,
    this.chips = const [],
    this.popular = false,
  });
}
