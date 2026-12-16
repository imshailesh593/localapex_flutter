import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme/app_theme.dart';
import '../widgets/neu_widgets.dart';
import '../providers/auth_provider.dart';
import '../app_nav.dart';
import 'plan_screen.dart';

class ConnectGBPScreen extends StatefulWidget {
  const ConnectGBPScreen({super.key});
  @override
  State<ConnectGBPScreen> createState() => _ConnectGBPScreenState();
}

class _ConnectGBPScreenState extends State<ConnectGBPScreen> {
  bool _launching = false;
  String? _error;

  Future<void> _openGBPConnect() async {
    setState(() { _launching = true; _error = null; });
    try {
      await openGbpConnectUrl();
    } catch (e) {
      if (mounted) setState(() { _error = e.toString().replaceAll('Exception: ', ''); });
    } finally {
      if (mounted) setState(() => _launching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    // scrollable: false because SliverFillRemaining does the scrolling: it keeps
    // the buttons at the bottom on a tall phone and scrolls on a short one.
    return NeuScaffold(
      scrollable: false,
      bottomNav: persistentBottomNav(context, currentIndex: 0),
      body: CustomScrollView(slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 6, 24, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              onTap: () => Navigator.pop(context),
              child: NeuCard(
                padding: const EdgeInsets.all(10),
                borderRadius: 13,
                child: Icon(Icons.arrow_back_ios_rounded, size: 18, color: AppColors.textMuted),
              ),
            ),
            const SizedBox(height: 20),
            Text('Connect Google Business', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.textDark)),
            const SizedBox(height: 6),
            Text(
              "Link your Google Business Profile to pull reviews, insights, and rankings directly into LocalApex.",
              style: TextStyle(fontSize: 13, color: AppColors.textMuted, fontWeight: FontWeight.w500, height: 1.5),
            ),
            const SizedBox(height: 24),

            // Steps
            _step('1', 'Sign in with Google', "Tap the button below — your browser will open Google's sign-in."),
            const SizedBox(height: 12),
            _step('2', 'Grant access', 'Allow LocalApex to read your Business Profile. We never post without your approval.'),
            const SizedBox(height: 12),
            _step('3', 'Come back here', 'Once connected on the web, refresh the app to see your live data.'),
            const SizedBox(height: 20),

            // Permissions note
            NeuInset(
              borderRadius: 14,
              padding: const EdgeInsets.all(13),
              child: Row(
                children: [
                  Icon(Icons.lock_rounded, size: 16, color: AppColors.textMuted),
                  SizedBox(width: 10),
                  Expanded(child: Text(
                    'Read-only access. LocalApex never posts or modifies anything without your explicit approval.',
                    style: TextStyle(fontSize: 11.5, color: AppColors.textSub, fontWeight: FontWeight.w500, height: 1.5),
                  )),
                ],
              ),
            ),

            if (_error != null) ...[
              const SizedBox(height: 16),
              NeuCard(
                padding: const EdgeInsets.all(14),
                borderRadius: 12,
                child: Row(children: [
                  const Icon(Icons.warning_amber_rounded, size: 16, color: AppColors.amber),
                  const SizedBox(width: 10),
                  Expanded(child: Text(_error!, style: TextStyle(fontSize: 12, color: AppColors.textMuted, fontWeight: FontWeight.w600))),
                ]),
              ),
            ],

            const SizedBox(height: 20),
            const Spacer(),
            Text(
              'Signed in as ${auth.userEmail}',
              style: TextStyle(fontSize: 11, color: AppColors.textHint, fontWeight: FontWeight.w500),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 14),
            NeuButton(
              label: _launching ? 'Opening…' : 'Connect with Google',
              loading: _launching,
              onTap: _launching ? null : _openGBPConnect,
            ),
            const SizedBox(height: 4),
            // Wraps rather than overflows when the phone uses large text.
            Center(child: Wrap(
              alignment: WrapAlignment.center,
              children: [
                _link('Do this later', () => Navigator.pop(context)),
                if (auth.needsPlan)
                  _link('See plans', () => Navigator.pushReplacement(
                      context, MaterialPageRoute<void>(builder: (_) => const PlanScreen()))),
              ],
            )),
          ],
        ),
      ),
        ),
      ]),
    );
  }

  Widget _link(String label, VoidCallback onTap) => TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(minimumSize: const Size(120, 46)),
        child: Text(label,
            style: TextStyle(fontSize: 13.5, color: AppColors.accent, fontWeight: FontWeight.w700)),
      );

  Widget _step(String num, String title, String sub) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 26, height: 26,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [AppColors.accentLight, AppColors.accent]),
            boxShadow: [BoxShadow(color: AppColors.accent.withOpacity(0.35), blurRadius: 6, offset: const Offset(0, 2))],
          ),
          child: Center(child: Text(num, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white))),
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.textMid)),
            const SizedBox(height: 2),
            Text(sub, style: TextStyle(fontSize: 11.5, color: AppColors.textFaint, fontWeight: FontWeight.w500, height: 1.45)),
          ]),
        ),
      ],
    );
  }
}
