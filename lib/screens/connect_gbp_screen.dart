import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../widgets/neu_widgets.dart';
import 'plan_screen.dart';

class ConnectGBPScreen extends StatefulWidget {
  const ConnectGBPScreen({super.key});
  @override
  State<ConnectGBPScreen> createState() => _ConnectGBPScreenState();
}

class _ConnectGBPScreenState extends State<ConnectGBPScreen> {
  bool _found = true;

  @override
  Widget build(BuildContext context) {
    return NeuScaffold(
      body: Padding(
        padding: const EdgeInsets.fromLTRB(24, 6, 24, 30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              onTap: () => Navigator.pop(context),
              child: NeuCard(padding: const EdgeInsets.all(10), borderRadius: 13,
                  child: const Icon(Icons.arrow_back_ios_rounded, size: 18, color: AppColors.textMuted)),
            ),
            const SizedBox(height: 20),
            const Text('Connect your business', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: AppColors.textDark)),
            const SizedBox(height: 6),
            const Text("We'll pull rankings, reviews & insights straight from your Google Business Profile.", style: TextStyle(fontSize: 13, color: AppColors.textMuted, fontWeight: FontWeight.w500, height: 1.5)),
            const SizedBox(height: 20),

            // Search field
            NeuInset(
              borderRadius: 14,
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
              child: Row(
                children: const [
                  Icon(Icons.search_rounded, size: 15, color: AppColors.textHint),
                  SizedBox(width: 10),
                  Text('Search your business name…', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textHint)),
                ],
              ),
            ),
            const SizedBox(height: 8),

            if (_found) ...[
              const Text('1 PROFILE FOUND', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textMuted, letterSpacing: 0.04)),
              const SizedBox(height: 10),
              NeuCard(
                padding: const EdgeInsets.all(16),
                borderRadius: 18,
                child: Row(
                  children: [
                    Container(
                      width: 46, height: 46,
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), color: AppColors.base,
                          boxShadow: [BoxShadow(color: AppColors.shadowDark, blurRadius: 7, offset: const Offset(3, 3), spreadRadius: -1), BoxShadow(color: AppColors.shadowLight, blurRadius: 7, offset: const Offset(-3, -3), spreadRadius: -1)]),
                      child: const Center(child: Text('M', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.accent, fontSize: 16))),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: const [
                        Text('Maveric InfoTech', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.textDark)),
                        SizedBox(height: 2),
                        Text('Pune, Maharashtra · IT Services', style: TextStyle(fontSize: 11.5, color: AppColors.textMuted, fontWeight: FontWeight.w500)),
                      ]),
                    ),
                    Container(
                      width: 26, height: 26,
                      decoration: BoxDecoration(shape: BoxShape.circle, gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF7D84E0), Color(0xFF6A72D8)]),
                          boxShadow: [BoxShadow(color: AppColors.accent.withOpacity(0.5), blurRadius: 7, offset: const Offset(0, 3))]),
                      child: const Center(child: Text('✓', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800))),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              NeuInset(
                borderRadius: 14,
                padding: const EdgeInsets.all(13),
                child: Row(
                  children: const [
                    Text('✓', style: TextStyle(color: AppColors.accent, fontSize: 14, fontWeight: FontWeight.w800)),
                    SizedBox(width: 10),
                    Expanded(child: Text('Read-only access. We never post or change anything without your approval.', style: TextStyle(fontSize: 11.5, color: AppColors.textSub, fontWeight: FontWeight.w500, height: 1.5))),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 20),
            NeuButton(
              label: 'Connect location',
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PlanScreen())),
            ),
          ],
        ),
      ),
    );
  }
}
