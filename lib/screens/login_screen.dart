import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme/app_theme.dart';
import '../widgets/neu_widgets.dart';
import '../providers/auth_provider.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  bool _loading = false;
  String? _error;

  Future<void> _login() async {
    setState(() { _loading = true; _error = null; });
    final auth = context.read<AuthProvider>();
    final err = await auth.login(_email.text.trim(), _password.text);
    if (!mounted) return;
    if (err != null) setState(() { _error = err; _loading = false; });
  }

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
              child: NeuCard(padding: const EdgeInsets.all(10), borderRadius: 13,
                  child: const Icon(Icons.arrow_back_ios_rounded, size: 18, color: AppColors.textMuted)),
            ),
            const SizedBox(height: 20),
            const Text('Welcome back', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: AppColors.textDark)),
            const SizedBox(height: 6),
            const Text('Sign in to your LocalApex account.', style: TextStyle(fontSize: 13, color: AppColors.textMuted, fontWeight: FontWeight.w500)),
            const SizedBox(height: 24),
            const FieldLabel('EMAIL'),
            NeuTextField(hint: 'you@business.com', controller: _email, keyboardType: TextInputType.emailAddress),
            const SizedBox(height: 14),
            const FieldLabel('PASSWORD'),
            NeuTextField(hint: '••••••••••', controller: _password, obscure: _obscure,
              suffix: GestureDetector(
                onTap: () => setState(() => _obscure = !_obscure),
                child: Text(_obscure ? 'Show' : 'Hide', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.accent)),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: const TextStyle(fontSize: 12, color: AppColors.red, fontWeight: FontWeight.w600)),
            ],
            const SizedBox(height: 22),
            NeuButton(label: 'Sign in', loading: _loading, onTap: _login),
          ],
        ),
      ),
    );
  }
}
