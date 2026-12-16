import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme/app_theme.dart';
import '../widgets/neu_widgets.dart';
import '../providers/app_provider.dart';
import '../services/api_service.dart';
import 'onboarding_reviews_step.dart';

/// Wizard step 3 of 4 - only ever pushed from main.dart's onboarding
/// deep-link continuation (see AuthProvider.onboardingInProgress), once a
/// real location exists to configure. Reuses AutopilotScreen's own switch
/// pattern and endpoint rather than inventing a second settings surface -
/// this is a curated two-toggle subset of that same screen, not a new one.
class OnboardingAutopilotStep extends StatefulWidget {
  const OnboardingAutopilotStep({super.key});
  @override
  State<OnboardingAutopilotStep> createState() => _OnboardingAutopilotStepState();
}

class _OnboardingAutopilotStepState extends State<OnboardingAutopilotStep> {
  bool _saving = false;
  bool _replyGood = true;
  bool _answerQuestions = true;

  /// Nothing is switched on until the owner taps Continue. This page opens
  /// from a link, and any app or website can open a link, so opening it must
  /// never change a business's settings by itself.
  Future<void> _continue() async {
    final locationId = context.read<AppProvider>().selectedLocation?['id'] as String?;
    if (locationId != null) {
      setState(() => _saving = true);
      try {
        await ApiService.updateAutopilot(locationId, {
          'auto_reply_positive': _replyGood,
          'auto_answer_qa': _answerQuestions,
        });
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('That did not save. You can turn these on later from Autopilot.')));
        }
      }
      if (!mounted) return;
      setState(() => _saving = false);
    }
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OnboardingReviewsStep()));
  }

  @override
  Widget build(BuildContext context) {
    return NeuScaffold(
      scrollable: false,
      body: Padding(
        padding: const EdgeInsets.fromLTRB(24, 6, 24, 30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Turn on the basics',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.textDark)),
            const SizedBox(height: 6),
            Text(
              "Two things Autopilot can start doing right away. You can change these, or add more, any time from Autopilot.",
              style: TextStyle(fontSize: 13, color: AppColors.textMuted, fontWeight: FontWeight.w500, height: 1.5),
            ),
            const SizedBox(height: 24),
              NeuCard(
                padding: const EdgeInsets.all(18),
                borderRadius: 20,
                child: Column(
                  children: [
                    _row(
                      'Reply to good reviews',
                      'Answered automatically, using the reviewer’s name.',
                      _replyGood,
                      (v) => setState(() => _replyGood = v),
                    ),
                    Divider(height: 22, color: AppColors.border),
                    _row(
                      'Answer questions',
                      'Replies to questions asked on your Google listing.',
                      _answerQuestions,
                      (v) => setState(() => _answerQuestions = v),
                    ),
                  ],
                ),
              ),
            const Spacer(),
            NeuButton(
              label: 'Continue',
              loading: _saving,
              onTap: _saving ? null : _continue,
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String title, String help, bool value, ValueChanged<bool> onChanged) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textDark)),
              const SizedBox(height: 2),
              Text(help, style: TextStyle(fontSize: 11, color: AppColors.textMuted, fontWeight: FontWeight.w500, height: 1.4)),
            ],
          ),
        ),
        Switch(value: value, activeThumbColor: AppColors.accent, onChanged: onChanged),
      ],
    );
  }
}
