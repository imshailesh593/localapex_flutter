import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../widgets/neu_widgets.dart';
import 'insights_screen.dart';
import 'reviews_screen.dart';
import 'rankings_screen.dart';
import 'profile_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  final _screens = const [
    _DashboardTab(),
    ReviewsScreen(),
    RankingsScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return NeuScaffold(
      scrollable: false,
      body: IndexedStack(index: _tab, children: _screens),
      bottomNav: NeuBottomNav(currentIndex: _tab, onTap: (i) => setState(() => _tab = i)),
    );
  }
}

class _DashboardTab extends StatelessWidget {
  const _DashboardTab();

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: const [
                  Text('Good morning', style: TextStyle(fontSize: 11, color: AppColors.textFaint, fontWeight: FontWeight.w600)),
                  Text('Shailesh', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textDark)),
                ]),
              ),
              NeuCard(
                padding: EdgeInsets.zero,
                borderRadius: 100,
                blurRadius: 11,
                offset: 5,
                child: Container(
                  width: 44, height: 44,
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.base),
                  child: const Center(child: Text('S', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.accent, fontSize: 16))),
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),

          // Location chip
          NeuCard(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
            borderRadius: 16,
            blurRadius: 11,
            offset: 5,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: const [
                SizedBox(width: 8, height: 8, child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.accent))),
                SizedBox(width: 8),
                Text('Maveric InfoTech · Pune  ∨', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSub)),
              ],
            ),
          ),
          const SizedBox(height: 15),

          // Map pack rank card
          NeuCard(
            padding: const EdgeInsets.all(20),
            borderRadius: 26,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('MAP PACK RANK', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textFaint, letterSpacing: 0.04)),
                const SizedBox(height: 2),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    const Text('#3', style: TextStyle(fontSize: 50, fontWeight: FontWeight.w800, height: 1, color: AppColors.textDark)),
                    const SizedBox(width: 10),
                    NeuInset(
                      borderRadius: 12,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      child: const Text('▲ 2', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.green)),
                    ),
                  ],
                ),
                const SizedBox(height: 11),
                const Text('Local visibility · 78%', style: TextStyle(fontSize: 12, color: AppColors.textMuted, fontWeight: FontWeight.w600)),
                const SizedBox(height: 9),
                NeuInset(
                  borderRadius: 11,
                  padding: const EdgeInsets.all(2),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(9),
                    child: Stack(
                      children: [
                        Container(height: 11, color: AppColors.base),
                        FractionallySizedBox(
                          widthFactor: 0.78,
                          child: Container(
                            height: 11,
                            decoration: const BoxDecoration(
                              borderRadius: BorderRadius.all(Radius.circular(9)),
                              gradient: LinearGradient(colors: [Color(0xFF7D84E0), Color(0xFF6E76D6)]),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 15),

          // Stats row
          Row(
            children: const [
              NeuStatChip(label: 'VIEWS', value: '12.4k', change: '▲18%'),
              SizedBox(width: 11),
              NeuStatChip(label: 'SEARCH', value: '8.2k', change: '▲9%'),
              SizedBox(width: 11),
              NeuStatChip(label: 'ACTIONS', value: '1.9k', change: '▲24%'),
            ],
          ),
          const SizedBox(height: 15),

          // Review funnel card
          NeuCard(
            padding: const EdgeInsets.all(15),
            borderRadius: 22,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(child: Text('Review Funnel', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.textDark))),
                    const Text('8 routed ↗', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.accent)),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: const [
                    Text('4.6', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppColors.textDark)),
                    SizedBox(width: 8),
                    Text('★★★★★', style: TextStyle(color: AppColors.amber, fontSize: 14, letterSpacing: 1)),
                    Spacer(),
                    Text('312 reviews', style: TextStyle(fontSize: 11, color: AppColors.textFaint, fontWeight: FontWeight.w600)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Quick links
          NeuCard(
            padding: const EdgeInsets.all(15),
            borderRadius: 20,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Quick actions', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.textDark)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _quickLink(context, '⭐', 'Reviews', () {}),
                    _quickLink(context, '📊', 'Insights', () {}),
                    _quickLink(context, '🏆', 'Rankings', () {}),
                    _quickLink(context, '🖼️', 'Photos', () {}),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _quickLink(BuildContext context, String icon, String label, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          children: [
            NeuCard(
              padding: const EdgeInsets.all(12),
              borderRadius: 14,
              blurRadius: 8,
              offset: 4,
              child: Text(icon, style: const TextStyle(fontSize: 20)),
            ),
            const SizedBox(height: 6),
            Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
          ],
        ),
      ),
    );
  }
}
