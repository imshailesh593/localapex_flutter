import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../widgets/neu_widgets.dart';
import 'connect_gbp_screen.dart';
import 'login_screen.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});
  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  bool _loading = false;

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
              child: NeuCard(
                padding: const EdgeInsets.all(10),
                borderRadius: 13,
                child: const Icon(Icons.arrow_back_ios_rounded, size: 18, color: AppColors.textMuted),
              ),
            ),
            const SizedBox(height: 20),
            const Text('Create your account', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: AppColors.textDark)),
            const SizedBox(height: 6),
            const Text('Start your 14-day free trial. No card needed.', style: TextStyle(fontSize: 13, color: AppColors.textMuted, fontWeight: FontWeight.w500)),
            const SizedBox(height: 24),

            const FieldLabel('FULL NAME'),
            NeuTextField(hint: 'Asha Mehta', controller: _name),
            const SizedBox(height: 14),

            const FieldLabel('WORK EMAIL'),
            NeuTextField(hint: 'you@business.com', controller: _email, keyboardType: TextInputType.emailAddress),
            const SizedBox(height: 14),

            const FieldLabel('PASSWORD'),
            NeuTextField(
              hint: '••••••••••',
              controller: _password,
              obscure: _obscure,
              suffix: GestureDetector(
                onTap: () => setState(() => _obscure = !_obscure),
                child: Text(_obscure ? 'Show' : 'Hide',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.accent)),
              ),
            ),
            const SizedBox(height: 22),

            NeuButton(
              label: 'Create account',
              loading: _loading,
              onTap: () {
                setState(() => _loading = true);
                Future.delayed(const Duration(seconds: 1), () {
                  setState(() => _loading = false);
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ConnectGBPScreen()));
                });
              },
            ),
            const SizedBox(height: 18),

            Row(children: [
              const Expanded(child: Divider(color: Color(0xFFCDD2DE))),
              const Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: Text('or', style: TextStyle(fontSize: 11, color: AppColors.textHint, fontWeight: FontWeight.w600))),
              const Expanded(child: Divider(color: Color(0xFFCDD2DE))),
            ]),
            const SizedBox(height: 18),

            NeuCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              borderRadius: 16,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 18, height: 18,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: SweepGradient(colors: [Color(0xFFEA4335), Color(0xFFFBBC05), Color(0xFF34A853), Color(0xFF4285F4), Color(0xFFEA4335)]),
                    ),
                  ),
                  const SizedBox(width: 9),
                  const Text('Continue with Google', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textSub)),
                ],
              ),
            ),
            const SizedBox(height: 20),

            Center(
              child: GestureDetector(
                onTap: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const LoginScreen())),
                child: RichText(
                  text: const TextSpan(
                    text: 'Already have an account? ',
                    style: TextStyle(fontSize: 12, color: AppColors.textMuted, fontWeight: FontWeight.w500),
                    children: [TextSpan(text: 'Sign in', style: TextStyle(color: AppColors.accent, fontWeight: FontWeight.w800))],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
