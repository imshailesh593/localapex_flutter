import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../theme/app_theme.dart';
import '../widgets/neu_widgets.dart';

class InsightsScreen extends StatefulWidget {
  const InsightsScreen({super.key});
  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen> {
  int _period = 1; // 0=7d, 1=30d, 2=90d
  static const _periods = ['7d', '30d', '90d'];

  final _barData = [38, 52, 44, 66, 58, 80, 100];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(child: Text('Insights', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.textDark))),
              NeuInset(
                borderRadius: 12,
                padding: const EdgeInsets.all(3),
                child: Row(
                  children: List.generate(_periods.length, (i) {
                    final active = i == _period;
                    return GestureDetector(
                      onTap: () => setState(() => _period = i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(9),
                          gradient: active ? const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF7D84E0), Color(0xFF6A72D8)]) : null,
                          boxShadow: active ? [BoxShadow(color: AppColors.accent.withOpacity(0.4), blurRadius: 5, offset: const Offset(0, 2))] : null,
                        ),
                        child: Text(_periods[i], style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: active ? Colors.white : AppColors.textFaint)),
                      ),
                    );
                  }),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Profile views chart card
          NeuCard(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            borderRadius: 24,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(child: Text('PROFILE VIEWS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textFaint, letterSpacing: 0.04))),
                    const Text('▲18%', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: AppColors.green)),
                  ],
                ),
                const SizedBox(height: 1),
                const Text('12,418', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.textDark)),
                const SizedBox(height: 12),
                SizedBox(
                  height: 78,
                  child: BarChart(
                    BarChartData(
                      borderData: FlBorderData(show: false),
                      gridData: const FlGridData(show: false),
                      titlesData: const FlTitlesData(show: false),
                      barTouchData: BarTouchData(enabled: false),
                      barGroups: _barData.asMap().entries.map((e) {
                        final isAccent = e.key >= 5;
                        return BarChartGroupData(x: e.key, barRods: [
                          BarChartRodData(
                            toY: e.value.toDouble(),
                            width: 22,
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(5), bottom: Radius.circular(3)),
                            color: isAccent ? null : const Color(0xFFD2D7E2),
                            gradient: isAccent ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF7D84E0), Color(0xFF6A72D8)]) : null,
                          ),
                        ]);
                      }).toList(),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          const Text('HOW CUSTOMERS FOUND YOU', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textMuted, letterSpacing: 0.04)),
          const SizedBox(height: 10),
          _findRow('Discovery search', 'category & keyword', '5,940', '72%'),
          const SizedBox(height: 11),
          _findRow('Direct search', 'your business name', '2,260', '28%'),
          const SizedBox(height: 11),

          Row(
            children: const [
              NeuStatChip(label: 'CALLS', value: '684'),
              SizedBox(width: 11),
              NeuStatChip(label: 'DIRECTIONS', value: '912'),
              SizedBox(width: 11),
              NeuStatChip(label: 'WEBSITE', value: '331'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _findRow(String title, String sub, String count, String pct) {
    return NeuCard(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      borderRadius: 16,
      blurRadius: 11,
      offset: 5,
      child: Row(
        children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.textMid)),
              Text(sub, style: const TextStyle(fontSize: 10.5, color: AppColors.textFaint, fontWeight: FontWeight.w600)),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(count, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.textDark)),
            Text(pct, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.textFaint)),
          ]),
        ],
      ),
    );
  }
}
