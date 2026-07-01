import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../widgets/neu_widgets.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  int _locTab = 0;
  static const _locations = ['Downtown', 'Riverside'];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Business profile', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.textDark)),
          const SizedBox(height: 13),

          // Location tabs
          NeuInset(
            borderRadius: 16,
            padding: const EdgeInsets.all(6),
            child: Row(
              children: [
                ..._locations.asMap().entries.map((e) {
                  final active = e.key == _locTab;
                  return Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _locTab = e.key),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(11),
                          gradient: active ? const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF7D84E0), Color(0xFF6A72D8)]) : null,
                          boxShadow: active ? [BoxShadow(color: AppColors.accent.withOpacity(0.4), blurRadius: 6, offset: const Offset(0, 2))] : null,
                        ),
                        child: Column(children: [
                          Text('Maveric InfoTech', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: active ? Colors.white : AppColors.textMuted)),
                          Text(e.value, style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: active ? Colors.white70 : AppColors.textHint)),
                        ]),
                      ),
                    ),
                  );
                }),
                const SizedBox(width: 4),
                NeuCard(
                  padding: const EdgeInsets.all(8),
                  borderRadius: 10,
                  blurRadius: 7,
                  offset: 3,
                  child: const Text('+', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.accent)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          const Text('NAME · ADDRESS · PHONE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textMuted, letterSpacing: 0.04)),
          const SizedBox(height: 10),

          _napField('BUSINESS NAME', 'Maveric InfoTech', showBadge: false),
          const SizedBox(height: 12),
          _napField('ADDRESS', 'Baner Road, Pune - 411045', showBadge: false),
          const SizedBox(height: 12),
          _napField('PHONE', '+91 98765 43210', showBadge: true),
          const SizedBox(height: 13),

          // Hours row
          NeuCard(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
            borderRadius: 16,
            blurRadius: 11,
            offset: 5,
            child: Row(
              children: [
                NeuCard(
                  padding: const EdgeInsets.all(10),
                  borderRadius: 11,
                  blurRadius: 6,
                  offset: 3,
                  child: const Icon(Icons.access_time_rounded, size: 14, color: AppColors.accent),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: const [
                    Text('Hours & special days', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.textMid)),
                    Text('Open now · closes 7:00 PM', style: TextStyle(fontSize: 10.5, color: AppColors.textFaint, fontWeight: FontWeight.w600)),
                  ]),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppColors.textHint),
              ],
            ),
          ),
          const SizedBox(height: 13),

          // SEO description
          NeuInset(
            borderRadius: 14,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text('DESCRIPTION', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: AppColors.textHint)),
                SizedBox(height: 4),
                Text('Premium IT services including websites, mobile apps, and digital marketing for Indian businesses.', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.textMid, height: 1.5)),
              ],
            ),
          ),
          const SizedBox(height: 20),

          NeuButton(
            label: 'Sync to Google',
            onTap: () {},
          ),
        ],
      ),
    );
  }

  Widget _napField(String label, String value, {required bool showBadge}) {
    return NeuInset(
      borderRadius: 14,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      child: Row(
        children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: AppColors.textHint)),
              const SizedBox(height: 2),
              Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textMid)),
            ]),
          ),
          if (showBadge)
            NeuCard(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              borderRadius: 8,
              blurRadius: 5,
              offset: 2,
              child: const Text('NAP ✓', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: AppColors.green)),
            ),
        ],
      ),
    );
  }
}
