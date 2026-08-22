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
  bool _loading = true;
  bool _replyGood = true;
  bool _answerQuestions = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _applyDefaults());
  }

  Future<void> _applyDefaults() async {
    final locationId = context.read<AppProvider>().selectedLocation?['id'] as String?;
    if (locationId == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      // Set both defaults in one call so a user who taps Continue right away
      // still leaves with the basics genuinely turned on, not just displayed
      // as on.
      await ApiService.updateAutopilot(locationId, {
        'auto_reply_positive': true,
        'auto_answer_qa': true,
      });
    } catch (_) {
      // Non-fatal: the toggles below still let them set it manually, and
      // AutopilotScreen remains the durable place to fix this later.
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _toggle(String key, bool value, ValueChanged<bool> apply) async {
    final locationId = context.read<AppProvider>().selectedLocation?['id'] as String?;
    apply(value);
    if (locationId == null) return;
    try {
      await ApiService.updateAutopilot(locationId, {key: value});
    } catch (_) {
      apply(!value);
    }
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
            const Text('Turn on the basics',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.textDark)),
            const SizedBox(height: 6),
            const Text(
              "Two things Autopilot can start doing right away. You can change these, or add more, any time from Autopilot.",
              style: TextStyle(fontSize: 13, color: AppColors.textMuted, fontWeight: FontWeight.w500, height: 1.5),
            ),
            const SizedBox(height: 24),
            if (_loading)
              const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator(color: AppColors.accent)))
            else
              NeuCard(
                padding: const EdgeInsets.all(18),
                borderRadius: 20,
                child: Column(
                  children: [
                    _row(
                      'Reply to good reviews',
                      'Answered automatically, using the reviewer’s name.',
                      _replyGood,
                      (v) => _toggle('auto_reply_positive', v, (x) => setState(() => _replyGood = x)),
                    ),
                    const Divider(height: 22, color: AppColors.border),
                    _row(
                      'Answer questions',
                      'Replies to questions asked on your Google listing.',
                      _answerQuestions,
                      (v) => _toggle('auto_answer_qa', v, (x) => setState(() => _answerQuestions = x)),
                    ),
                  ],
                ),
              ),
            const Spacer(),
            NeuButton(
              label: 'Continue',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const OnboardingReviewsStep()),
              ),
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
              Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textDark)),
              const SizedBox(height: 2),
              Text(help, style: const TextStyle(fontSize: 11, color: AppColors.textMuted, fontWeight: FontWeight.w500, height: 1.4)),
            ],
          ),
        ),
        Switch(value: value, activeThumbColor: AppColors.accent, onChanged: onChanged),
      ],
    );
  }
}
