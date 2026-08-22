import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme/app_theme.dart';
import '../widgets/neu_widgets.dart';
import '../providers/app_provider.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';

/// Wizard step 4 of 4, and the last one - reuses the exact "add a customer"
/// form from ReviewRequestsScreen rather than a new one. Finishing (or
/// skipping) pops the whole wizard stack back to the root, which is already
/// HomeScreen underneath (auth.isLoggedIn has been true since signup), so
/// there's no second HomeScreen to construct.
class OnboardingReviewsStep extends StatefulWidget {
  const OnboardingReviewsStep({super.key});
  @override
  State<OnboardingReviewsStep> createState() => _OnboardingReviewsStepState();
}

class _OnboardingReviewsStepState extends State<OnboardingReviewsStep> {
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  bool _adding = false;
  int _added = 0;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final phone = _phoneCtrl.text.trim();
    final locationId = context.read<AppProvider>().selectedLocation?['id'] as String?;
    if (phone.isEmpty || locationId == null) return;

    setState(() => _adding = true);
    try {
      final r = await ApiService.addReviewRequests(locationId, [
        {'name': _nameCtrl.text.trim(), 'phone': phone},
      ]);
      final skipped = (r['skipped'] as int?) ?? 0;
      if (mounted) {
        _nameCtrl.clear();
        _phoneCtrl.clear();
        if (skipped == 0) setState(() => _added += 1);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(skipped > 0 ? 'Already queued or not a valid number' : 'Added to queue'),
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  void _finish() {
    context.read<AuthProvider>().onboardingInProgress = false;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    return NeuScaffold(
      body: Padding(
        padding: const EdgeInsets.fromLTRB(24, 6, 24, 30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Ask your first customers for a review',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.textDark)),
            const SizedBox(height: 6),
            const Text(
              "Add a few people you've worked with recently. You'll send each request on WhatsApp from the Ask for reviews tab whenever you're ready — nothing sends automatically.",
              style: TextStyle(fontSize: 13, color: AppColors.textMuted, fontWeight: FontWeight.w500, height: 1.5),
            ),
            const SizedBox(height: 24),
            NeuCard(
              padding: const EdgeInsets.all(18),
              borderRadius: 20,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const FieldLabel('NAME'),
                  NeuTextField(hint: 'Name (optional)', controller: _nameCtrl),
                  const SizedBox(height: 12),
                  const FieldLabel('PHONE'),
                  NeuTextField(hint: '98765 43210', controller: _phoneCtrl, keyboardType: TextInputType.phone),
                  const SizedBox(height: 16),
                  NeuButtonSecondary(label: _adding ? 'Adding…' : 'Add to queue', onTap: _adding ? null : _add),
                ],
              ),
            ),
            if (_added > 0) ...[
              const SizedBox(height: 14),
              Text('$_added added so far', style: const TextStyle(fontSize: 12, color: AppColors.textMuted, fontWeight: FontWeight.w600)),
            ],
            const SizedBox(height: 24),
            NeuButton(label: _added > 0 ? 'Finish setup' : 'Skip for now', onTap: _finish),
          ],
        ),
      ),
    );
  }
}
