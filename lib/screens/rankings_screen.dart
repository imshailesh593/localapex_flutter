import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../widgets/neu_widgets.dart';

class RankingsScreen extends StatelessWidget {
  const RankingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Rankings', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.textDark)),
          const SizedBox(height: 12),

          // Keyword chip
          NeuInset(
            borderRadius: 14,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: const [
                Icon(Icons.search_rounded, size: 13, color: AppColors.accent),
                SizedBox(width: 8),
                Text('"web development pune"  ∨', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSub)),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Your position card
          NeuCard(
            padding: const EdgeInsets.all(18),
            borderRadius: 24,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('YOUR POSITION', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textFaint, letterSpacing: 0.04)),
                const SizedBox(height: 2),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    const Text('#3', style: TextStyle(fontSize: 42, fontWeight: FontWeight.w800, height: 1, color: AppColors.textDark)),
                    const SizedBox(width: 10),
                    NeuInset(
                      borderRadius: 12,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      child: const Text('▲ 2 spots', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.green)),
                    ),
                  ],
                ),
                const SizedBox(height: 11),
                Row(
                  children: List.generate(3, (i) {
                    final isYou = i == 2;
                    return Expanded(
                      child: Container(
                        margin: EdgeInsets.only(right: i < 2 ? 5 : 0),
                        height: 24,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(7),
                          gradient: isYou ? const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF7D84E0), Color(0xFF6A72D8)]) : null,
                          boxShadow: isYou ? [BoxShadow(color: AppColors.accent.withOpacity(0.45), blurRadius: 7, offset: const Offset(0, 3))] : null,
                          color: isYou ? null : AppColors.base,
                          border: isYou ? null : Border.all(color: AppColors.shadowDark.withOpacity(0.3)),
                        ),
                        child: isYou ? const Center(child: Text('3', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800))) : null,
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 6),
                const Center(child: Text("Map 3-pack · you're in", style: TextStyle(fontSize: 10, color: AppColors.textFaint, fontWeight: FontWeight.w600))),
              ],
            ),
          ),
          const SizedBox(height: 14),

          const Text('LOCAL LEADERBOARD', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textMuted, letterSpacing: 0.04)),
          const SizedBox(height: 10),

          _competitor(rank: '1', name: 'Infosys Technologies', sub: '4.8 ★ · 540 reviews', change: '—', isYou: false),
          const SizedBox(height: 10),
          _competitor(rank: '2', name: 'TechMahindra Pune', sub: '4.5 ★ · 388 reviews', change: '▼1', isYou: false, down: true),
          const SizedBox(height: 10),
          _competitor(rank: '3', name: 'Maveric InfoTech', sub: '4.6 ★ · 312 reviews', change: '▲2', isYou: true),
        ],
      ),
    );
  }

  Widget _competitor({required String rank, required String name, required String sub, required String change, required bool isYou, bool down = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.base,
        borderRadius: BorderRadius.circular(16),
        border: isYou ? Border.all(color: AppColors.accent.withOpacity(0.3), width: 1.5) : null,
        boxShadow: isYou
            ? [BoxShadow(color: AppColors.shadowDark, blurRadius: 11, offset: const Offset(5, 5), spreadRadius: -2), BoxShadow(color: AppColors.shadowLight, blurRadius: 11, offset: const Offset(-5, -5), spreadRadius: -2)]
            : AppShadows.raised(blur: 11, offset: 5),
      ),
      child: Row(
        children: [
          Container(
            width: 24, height: 24,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              gradient: isYou ? const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF7D84E0), Color(0xFF6A72D8)]) : null,
              color: isYou ? null : AppColors.base,
              boxShadow: isYou ? [BoxShadow(color: AppColors.accent.withOpacity(0.4), blurRadius: 5, offset: const Offset(0, 2))] : AppShadows.inset(blur: 4, offset: 2),
            ),
            child: Center(child: Text(rank, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: isYou ? Colors.white : AppColors.textMuted))),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text(name, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: isYou ? AppColors.textDark : AppColors.textMid)),
                if (isYou) const Text(' · YOU', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: AppColors.accent)),
              ]),
              Text(sub, style: const TextStyle(fontSize: 10, color: AppColors.textFaint, fontWeight: FontWeight.w600)),
            ]),
          ),
          Text(change, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: isYou ? AppColors.green : down ? AppColors.red : AppColors.textFaint)),
        ],
      ),
    );
  }
}
