import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../widgets/neu_widgets.dart';
import 'signup_screen.dart';

class _Slide {
  final String title;
  final String subtitle;
  final Widget illustration;
  const _Slide({required this.title, required this.subtitle, required this.illustration});
}

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _page = 0;

  final _slides = [
    _Slide(
      title: 'Climb the Map Pack,\nweek after week',
      subtitle: 'Track your rank for every keyword and see exactly what moves you up the local 3-pack.',
      illustration: _RankIllustration(),
    ),
    _Slide(
      title: 'Every review works\nfor you',
      subtitle: 'Route 4–5★ customers to Google. Catch unhappy feedback privately before it goes public.',
      illustration: _ReviewIllustration(),
    ),
    _Slide(
      title: 'Full Google Profile\ncontrol',
      subtitle: 'Sync reviews, upload photos, edit hours, and track views, calls & clicks — all in one place.',
      illustration: _GBPIllustration(),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return NeuScaffold(
      scrollable: false,
      body: Column(
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 6, 22, 0),
              child: GestureDetector(
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SignupScreen())),
                child: const Text('Skip', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textFaint)),
              ),
            ),
          ),
          Expanded(
            child: PageView.builder(
              controller: _controller,
              onPageChanged: (i) => setState(() => _page = i),
              itemCount: _slides.length,
              itemBuilder: (_, i) {
                final s = _slides[i];
                return Padding(
                  padding: const EdgeInsets.fromLTRB(26, 10, 26, 0),
                  child: Column(
                    children: [
                      NeuInset(
                        borderRadius: 28,
                        padding: const EdgeInsets.all(20),
                        child: SizedBox(height: 200, child: Center(child: s.illustration)),
                      ),
                      const SizedBox(height: 30),
                      Text(s.title, textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: AppColors.textDark, height: 1.25)),
                      const SizedBox(height: 12),
                      Text(s.subtitle, textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 13, color: AppColors.textMuted, fontWeight: FontWeight.w500, height: 1.55)),
                    ],
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(26, 18, 26, 30),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(_slides.length, (i) {
                    final active = i == _page;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: active ? 22 : 7,
                      height: 7,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(4),
                        color: active ? AppColors.accent : null,
                        gradient: active ? const LinearGradient(colors: [Color(0xFF7D84E0), Color(0xFF6A72D8)]) : null,
                        boxShadow: active ? null : [
                          BoxShadow(color: AppColors.shadowDark, blurRadius: 4, offset: const Offset(2, 2)),
                          BoxShadow(color: AppColors.shadowLight, blurRadius: 4, offset: const Offset(-2, -2)),
                        ],
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 20),
                NeuButton(
                  label: _page == _slides.length - 1 ? 'Get started' : 'Next',
                  onTap: () {
                    if (_page < _slides.length - 1) {
                      _controller.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
                    } else {
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SignupScreen()));
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RankIllustration extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            _bar(34, false),
            const SizedBox(width: 9),
            _bar(50, false),
            const SizedBox(width: 9),
            _bar(72, true),
          ],
        ),
        const SizedBox(height: 14),
        const Text('rank-growth', style: TextStyle(fontFamily: 'SpaceMono', fontSize: 10, color: AppColors.textHint)),
      ],
    );
  }

  Widget _bar(double h, bool accent) => Container(
        width: 16,
        height: h,
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(6), bottom: Radius.circular(3)),
          gradient: accent ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF7D84E0), Color(0xFF6A72D8)]) : null,
          color: accent ? null : AppColors.shadowDark,
          boxShadow: accent ? [BoxShadow(color: AppColors.accent.withOpacity(0.5), blurRadius: 10, offset: const Offset(0, 4))] : null,
        ),
      );
}

class _ReviewIllustration extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Text('⭐⭐⭐⭐⭐', style: TextStyle(fontSize: 30)),
        const SizedBox(height: 12),
        NeuCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          borderRadius: 14,
          child: const Text('"Best experience ever!"', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textMid)),
        ),
      ],
    );
  }
}

class _GBPIllustration extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _metric('Views', '12.4k', '↑18%'),
            _metric('Calls', '684', '↑9%'),
            _metric('Clicks', '331', '↑24%'),
          ],
        ),
      ],
    );
  }

  Widget _metric(String label, String value, String change) => NeuCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        borderRadius: 14,
        child: Column(
          children: [
            Text(label, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: AppColors.textFaint)),
            const SizedBox(height: 4),
            Text(value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.textDark)),
            Text(change, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: AppColors.green)),
          ],
        ),
      );
}
