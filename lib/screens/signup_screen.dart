import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme/app_theme.dart';
import '../widgets/busy_overlay.dart';
import '../widgets/error_dialog.dart';
import '../widgets/neu_widgets.dart';
import '../providers/auth_provider.dart';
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
  bool _obscure = true, _loading = false;

  Future<void> _register() async {
    if (_name.text.isEmpty || _email.text.isEmpty || _password.text.isEmpty) {
      _fail('Enter your name, email and a password.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _loading = true);
    final auth = context.read<AuthProvider>();
    final err = await auth.register(_name.text.trim(), _email.text.trim(), _password.text);
    if (!mounted) return;
    setState(() => _loading = false);
    if (err != null) {
      _fail(err);
    } else {
      // The dashboard is already underneath. It welcomes them and offers to
      // connect Google from there. Opening that page here, on top of this
      // form, meant Back returned to the form as if sign-up had failed.
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  void _fail(String message) => showErrorDialog(context, message, title: 'Account not created');

  @override
  Widget build(BuildContext context) {
    return BusyOverlay(
      message: _loading ? 'Creating your account…' : null,
      child: NeuScaffold(
      body: Padding(
        padding: const EdgeInsets.fromLTRB(24, 6, 24, 30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              onTap: () => Navigator.pop(context),
              child: NeuCard(padding: const EdgeInsets.all(10), borderRadius: 13,
                  child: Icon(Icons.arrow_back_ios_rounded, size: 18, color: AppColors.textMuted)),
            ),
            const SizedBox(height: 20),
            Text('Create your account', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: AppColors.textDark)),
            const SizedBox(height: 6),
            Text('No card needed to get started.', style: TextStyle(fontSize: 13, color: AppColors.textMuted, fontWeight: FontWeight.w500)),
            const SizedBox(height: 24),
            const FieldLabel('FULL NAME'),
            NeuTextField(hint: 'Your name', controller: _name),
            const SizedBox(height: 14),
            const FieldLabel('EMAIL'),
            NeuTextField(hint: 'you@business.com', controller: _email, keyboardType: TextInputType.emailAddress),
            const SizedBox(height: 14),
            const FieldLabel('PASSWORD'),
            NeuTextField(hint: '••••••••••', controller: _password, obscure: _obscure,
              suffix: GestureDetector(
                onTap: () => setState(() => _obscure = !_obscure),
                child: Text(_obscure ? 'Show' : 'Hide', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.accent)),
              ),
            ),
            const SizedBox(height: 22),
            NeuButton(label: 'Create account', onTap: _loading ? null : _register),
            const SizedBox(height: 20),
            Center(
              child: GestureDetector(
                onTap: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const LoginScreen())),
                child: RichText(text: TextSpan(
                  text: 'Already have an account? ',
                  style: TextStyle(fontSize: 12, color: AppColors.textMuted, fontWeight: FontWeight.w500),
                  children: [TextSpan(text: 'Sign in', style: TextStyle(color: AppColors.accent, fontWeight: FontWeight.w800))],
                )),
              ),
            ),
          ],
        ),
      ),
    ),
    );
  }
}
