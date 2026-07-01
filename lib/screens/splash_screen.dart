import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../widgets/neu_widgets.dart';
import 'onboarding_screen.dart';
import 'login_screen.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return NeuScaffold(
      scrollable: false,
      body: Column(
        children: [
          // Logo
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: AppColors.base,
                    borderRadius: BorderRadius.circular(32),
                    boxShadow: AppShadows.raised(blur: 24, offset: 12),
                  ),
                  child: Center(
                    child: Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color: AppColors.base,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(color: AppColors.shadowDark, blurRadius: 10, offset: const Offset(5, 5), spreadRadius: -2),
                          BoxShadow(color: AppColors.shadowLight, blurRadius: 10, offset: const Offset(-5, -5), spreadRadius: -2),
                        ],
                      ),
                      child: Center(
                        child: Container(
                          width: 18,
                          height: 18,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Color(0xFF7D84E0), Color(0xFF6A72D8)],
                            ),
                            boxShadow: [BoxShadow(color: AppColors.accent.withOpacity(0.55), blurRadius: 8, offset: const Offset(0, 3))],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                const Text(
                  'LocalApex',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: AppColors.textDark, letterSpacing: -0.5),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Own your local search.\nRank higher on Google Maps.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13.5, color: AppColors.textMuted, fontWeight: FontWeight.w600, height: 1.5),
                ),
              ],
            ),
          ),

          // CTAs
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 30),
            child: Column(
              children: [
                NeuButton(
                  label: 'Get started',
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OnboardingScreen())),
                ),
                const SizedBox(height: 13),
                NeuButtonSecondary(
                  label: 'I already have an account',
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LoginScreen())),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
