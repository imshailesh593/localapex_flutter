import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../services/tour_service.dart';
import 'neu_widgets.dart';

class _TourStep {
  final IconData icon;
  final Gradient gradient;
  final Color glow;
  final String title;
  final String body;

  const _TourStep({
    required this.icon,
    required this.gradient,
    required this.glow,
    required this.title,
    required this.body,
  });
}

const _steps = <_TourStep>[
  _TourStep(
    icon: Icons.storefront_rounded,
    gradient: AppGradients.violet,
    glow: AppColors.accentLight,
    title: 'Switch businesses up top',
    body: 'Everything on screen - reviews, ranking, stats - follows whichever business '
        'is selected. Tap the business name at the top of Home or Reviews to switch.',
  ),
  _TourStep(
    icon: Icons.home_rounded,
    gradient: AppGradients.sky,
    glow: AppColors.sky,
    title: 'Home',
    body: 'What needs you today, then quick access to Autopilot, review requests, '
        'insights, citations, campaigns, reports and activity.',
  ),
  _TourStep(
    icon: Icons.star_rounded,
    gradient: AppGradients.amber,
    glow: AppColors.amber,
    title: 'Reviews',
    body: 'Every review for the selected business, and your printable review link '
        'and QR code to collect more of them.',
  ),
  _TourStep(
    icon: Icons.trending_up_rounded,
    gradient: AppGradients.emerald,
    glow: AppColors.green,
    title: 'Competition Tracker',
    body: 'Where you rank against nearby competitors, why you\'re behind if '
        'you are, and a full listing audit showing exactly what to fix.',
  ),
  _TourStep(
    icon: Icons.store_rounded,
    gradient: AppGradients.violet,
    glow: AppColors.accentLight,
    title: 'Profile',
    body: 'Your account, plan and billing, and every business you manage - '
        'add, edit or switch which ones are active from here.',
  ),
];

/// Shows the tour if it has never been seen, awaiting completion first - so a
/// caller that needs to sequence something after it (the GBP-connect prompt)
/// does not show both at once.
Future<void> maybeShowAppTour(BuildContext context) async {
  if (await TourService.hasSeenTour()) return;
  if (!context.mounted) return;
  await showAppTour(context);
}

Future<void> showAppTour(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isDismissible: false,
    enableDrag: false,
    isScrollControlled: true,
    backgroundColor: AppColors.base,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    builder: (_) => const _AppTourSheet(),
  ).then((_) => TourService.markSeen());
}

class _AppTourSheet extends StatefulWidget {
  const _AppTourSheet();

  @override
  State<_AppTourSheet> createState() => _AppTourSheetState();
}

class _AppTourSheetState extends State<_AppTourSheet> {
  final _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _next() {
    if (_page < _steps.length - 1) {
      _controller.nextPage(duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic);
    } else {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final last = _page == _steps.length - 1;

    return SafeArea(
      top: false,
      child: Padding(
      padding: const EdgeInsets.fromLTRB(0, 20, 0, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 0, 20, 0),
              child: GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Text(last ? '' : 'Skip',
                    style: const TextStyle(fontSize: 13, color: AppColors.textMuted, fontWeight: FontWeight.w700)),
              ),
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 300,
            child: PageView.builder(
              controller: _controller,
              itemCount: _steps.length,
              onPageChanged: (i) => setState(() => _page = i),
              itemBuilder: (_, i) => _stepView(_steps[i]),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(_steps.length, (i) {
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
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: NeuButton(label: last ? 'Got it' : 'Next', onTap: _next),
          ),
        ],
      ),
      ),
    );
  }

  Widget _stepView(_TourStep s) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 68, height: 68,
            decoration: BoxDecoration(
              gradient: s.gradient,
              borderRadius: BorderRadius.circular(22),
              boxShadow: AppShadows.glow(s.glow, blur: 18, offset: 7),
            ),
            child: Icon(s.icon, size: 31, color: Colors.white),
          ),
          const SizedBox(height: 22),
          Text(s.title,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: AppColors.textDark, height: 1.15)),
          const SizedBox(height: 10),
          Text(s.body,
              style: const TextStyle(fontSize: 13.5, color: AppColors.textMuted, fontWeight: FontWeight.w500, height: 1.55)),
        ],
      ),
    );
  }
}
