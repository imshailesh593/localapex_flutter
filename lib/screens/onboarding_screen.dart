import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/neu_widgets.dart';
import 'login_screen.dart';

/// The pitch, in four screens.
///
/// Every claim here is something the product actually does today. Social
/// posting, webhooks and competitor history are deliberately absent: they are
/// not implemented, and promising them here would be found out in week one.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _Slide {
  final IconData icon;
  final Gradient gradient;
  final Color glow;
  final String title;
  final String body;
  final List<String> points;

  const _Slide({
    required this.icon,
    required this.gradient,
    required this.glow,
    required this.title,
    required this.body,
    required this.points,
  });
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _page = 0;

  static const _slides = <_Slide>[
    _Slide(
      icon: Icons.auto_awesome_rounded,
      gradient: AppGradients.violet,
      glow: AppColors.accentLight,
      title: 'We run your\nGoogle presence',
      body:
          'Connect your listing once. After that the work happens without you opening the app.',
      points: [
        'Reviews answered within hours',
        'Your profile kept complete',
        'Nothing for you to remember',
      ],
    ),
    _Slide(
      icon: Icons.star_rounded,
      gradient: AppGradients.amber,
      glow: AppColors.amber,
      title: 'Every review gets\na real reply',
      body:
          'Each answer uses the customer’s name and refers to what they actually said, so your profile never reads like a template.',
      points: [
        'Replies posted straight to Google',
        'Poor reviews wait for your approval',
        'You stay in control of the wording',
      ],
    ),
    _Slide(
      icon: Icons.forum_rounded,
      gradient: AppGradients.emerald,
      glow: AppColors.green,
      title: 'Ask for reviews\non WhatsApp',
      body:
          'Add a customer, tap once, and WhatsApp opens with the message written. More reviews is the single biggest thing that lifts local ranking.',
      points: [
        'Message written for you',
        'Indian numbers handled automatically',
        'See who has been asked already',
      ],
    ),
    _Slide(
      icon: Icons.trending_up_rounded,
      gradient: AppGradients.sky,
      glow: AppColors.sky,
      title: 'See where you\nactually stand',
      body:
          'Your rank against nearby competitors, what your reviews say, and which listings show the wrong address or phone number.',
      points: [
        'Rank tracked over time',
        'Competitors compared side by side',
        'Wrong listings flagged',
      ],
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _next() {
    if (_page < _slides.length - 1) {
      _controller.nextPage(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    } else {
      _openLogin();
    }
  }

  void _openLogin() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final last = _page == _slides.length - 1;

    return NeuScaffold(
      scrollable: false,
      body: Column(
        children: [
          SizedBox(
            height: 68,
            child: Stack(
              alignment: Alignment.center,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: EntranceFade(child: AppIconTile(size: 48)),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(0, 0, 20, 0),
                    child: GestureDetector(
                      onTap: _openLogin,
                      child: Text(
                        last ? '' : 'Skip',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textMuted,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: PageView.builder(
              controller: _controller,
              itemCount: _slides.length,
              onPageChanged: (i) => setState(() => _page = i),
              itemBuilder: (_, i) => _slideView(_slides[i]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(_slides.length, (i) {
                    final active = i == _page;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: active ? 20 : 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: active ? AppColors.accent : AppColors.shadowDark,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 22),
                NeuButton(label: last ? 'Get started' : 'Next', onTap: _next),
                if (last) ...[
                  const SizedBox(height: 12),
                  const Text(
                    'Free audit first. No card needed to see where you stand.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.textFaint,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _slideView(_Slide s) {
    // Plain Center, deliberately with no scrollable wrapper: nesting a
    // second Scrollable (SliverFillRemaining, ConstrainedBox+minHeight, all
    // tried first) inside PageView's own per-page viewport did not centre
    // reliably here the way the identical pattern does on LoginScreen's
    // plain Expanded - and this copy is short and fixed, not user content,
    // so the overflow safety net a scroll view exists for is not worth the
    // layout fragility it introduced.
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 12, 28, 12),
      child: Center(
        child: EntranceFade(
          key: ValueKey(s.title),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // A gradient tile rather than an emoji in a card: the same
              // reason as everywhere else, and it carries the slide's colour.
              Container(
                width: 74,
                height: 74,
                decoration: BoxDecoration(
                  gradient: s.gradient,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: AppShadows.glow(s.glow, blur: 20, offset: 8),
                ),
                child: Icon(s.icon, size: 34, color: Colors.white),
              ),
              const SizedBox(height: 26),
              Text(
                s.title,
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                  color: AppColors.textDark,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                s.body,
                style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.textMuted,
                  fontWeight: FontWeight.w500,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 22),
              ...s.points.map(
                (p) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        margin: const EdgeInsets.only(top: 5),
                        width: 16,
                        height: 16,
                        decoration: const BoxDecoration(
                          color: AppColors.accent,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check_rounded,
                          size: 11,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          p,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textSub,
                            fontWeight: FontWeight.w600,
                            height: 1.4,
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
      ),
    );
  }
}
