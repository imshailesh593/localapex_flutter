import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/neu_widgets.dart';
import 'signup_screen.dart';

/// Sign in by phone, Google or (on iOS) Apple.
///
/// A shop owner arriving from an ad will abandon an email-and-password form,
/// and most do not remember which email their Google listing sits under. Email
/// stays available for existing accounts, but it is deliberately the third
/// option rather than the default.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

enum _Step { options, phone, otp, email }

class _LoginScreenState extends State<LoginScreen> {
  _Step _step = _Step.options;

  final _phoneCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  String _countryCode = '+91';
  String? _error;
  bool _busy = false;

  /// Which button started the current sign-in, so only that one says Opening.
  String? _opening;
  int _resendIn = 0;
  Timer? _resendTimer;

  @override
  void dispose() {
    _resendTimer?.cancel();
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  String get _e164 => '$_countryCode${_phoneCtrl.text.replaceAll(RegExp(r'\D'), '')}';

  void _startResendCountdown() {
    _resendTimer?.cancel();
    setState(() => _resendIn = 30);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _resendIn--);
      if (_resendIn <= 0) t.cancel();
    });
  }

  Future<void> _finish(AuthResult r) async {
    if (r.wasCancelled) return;
    if (!r.ok) {
      setState(() => _error = r.error);
      return;
    }
    try {
      await context
          .read<AuthProvider>()
          .adoptSession(r.token!, r.user!, method: r.method, isNewUser: r.isNewUser);
      // The root swaps to HomeScreen on its own, but this screen was pushed on
      // top of it from the splash screen, so it would keep covering the app and
      // look as though nothing happened. Clear back to the root.
      if (mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'Signed in, but loading your account failed: $e');
    }
  }

  Future<void> _google() async {
    setState(() {
      _busy = true;
      _opening = 'google';
      _error = null;
    });
    try {
      final r = await AuthService.signInWithGoogle();
      if (!mounted) return;
      await _finish(r);
    } catch (e) {
      if (mounted) setState(() => _error = 'Sign-in failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _apple() async {
    setState(() {
      _busy = true;
      _opening = 'apple';
      _error = null;
    });
    try {
      final r = await AuthService.signInWithApple();
      if (!mounted) return;
      await _finish(r);
    } catch (e) {
      if (mounted) setState(() => _error = 'Sign-in failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendOtp({bool resend = false}) async {
    final digits = _phoneCtrl.text.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 7) {
      setState(() => _error = 'Enter a valid mobile number.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    final err = await AuthService.sendOtp(
      _e164,
      resend: resend,
      onAutoVerified: () async {
        final r = await AuthService.finishAutoVerified();
        if (mounted) await _finish(r);
      },
    );

    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = err;
      if (err == null) _step = _Step.otp;
    });
    if (err == null) _startResendCountdown();
  }

  Future<void> _verifyOtp() async {
    if (_otpCtrl.text.trim().length < 6) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await AuthService.verifyOtp(_otpCtrl.text.trim());
      if (!mounted) return;
      await _finish(r);
    } catch (e) {
      if (mounted) setState(() => _error = 'Verification failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _emailLogin() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final err = await context
        .read<AuthProvider>()
        .login(_emailCtrl.text.trim(), _passwordCtrl.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = err;
    });
  }

  @override
  Widget build(BuildContext context) {
    print('[localapex.nav] ' + 'login step: ${_step.name}');
    // scrollable: false because this lays out with an Expanded, and NeuScaffold
    // otherwise wraps the body in a SingleChildScrollView, where a Column has
    // unbounded height and the Expanded cannot resolve. The screen then renders
    // nothing at all rather than failing loudly.
    return NeuScaffold(
      scrollable: false,
      body: SafeArea(
        child: Column(
          children: [
            // The back control stays pinned at a fixed spot rather than
            // travelling with the centred content below - a nav affordance
            // that moves with the page it navigates away from is confusing.
            SizedBox(
              height: 40,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                child: _step != _Step.options
                    ? Align(
                        alignment: Alignment.centerLeft,
                        child: GestureDetector(
                          onTap: () => setState(() {
                            _step = _step == _Step.otp ? _Step.phone : _Step.options;
                            _error = null;
                          }),
                          child: const Icon(Icons.arrow_back_ios_new_rounded,
                              size: 18, color: AppColors.textSub),
                        ),
                      )
                    : null,
              ),
            ),
            // Centred as a block, not pinned to the top: the strongest visual
            // weight and the easiest reach for a thumb both sit around the
            // screen's middle, not tucked under the status bar.
            //
            // SliverFillRemaining(hasScrollBody: false) is the one pattern
            // that reliably both centres content that fits and falls back to
            // an ordinary scroll for anything taller than the viewport (the
            // OTP/phone steps on a small phone with the keyboard up). The
            // ConstrainedBox+Column(mainAxisAlignment.center) version of this
            // looks right but silently does not centre - the inner Column's
            // own maxHeight stays unbounded, so it has no slack to
            // distribute even though the outer box was given a minHeight.
            Expanded(
              child: CustomScrollView(
                slivers: [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Center(child: EntranceFade(child: AppIconTile(size: 60))),
                            const SizedBox(height: 26),
                            Text(_title,
                                style: const TextStyle(
                                    fontSize: 28, fontWeight: FontWeight.w900, color: AppColors.textDark)),
                            const SizedBox(height: 6),
                            Text(_subtitle,
                                style: const TextStyle(
                                    fontSize: 14, color: AppColors.textMuted, fontWeight: FontWeight.w500, height: 1.5)),
                            const SizedBox(height: 28),
                            if (_error != null) ...[
                              NeuInset(
                                borderRadius: 12,
                                child: Text(_error!,
                                    style: const TextStyle(
                                        fontSize: 12, color: AppColors.red, fontWeight: FontWeight.w600)),
                              ),
                              const SizedBox(height: 16),
                            ],
                            _body(),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String get _title => switch (_step) {
        _Step.options => 'Sign in',
        _Step.phone => 'Your mobile number',
        _Step.otp => 'Check your phone',
        _Step.email => 'Sign in with email',
      };

  String get _subtitle => switch (_step) {
        _Step.options => 'No password needed. Use whichever is easier.',
        _Step.phone => 'We will text you a 6-digit code.',
        _Step.otp => 'Enter the code sent to $_countryCode ${_phoneCtrl.text}',
        _Step.email => 'For accounts created with a password.',
      };

  Widget _body() => switch (_step) {
        _Step.options => _options(),
        _Step.phone => _phone(),
        _Step.otp => _otp(),
        _Step.email => _email(),
      };

  Widget _options() {
    return Column(
      children: [
        _bigOption(
          icon: Icons.phone_iphone_rounded,
          label: 'Continue with mobile number',
          onTap: () => setState(() {
            _step = _Step.phone;
            _error = null;
          }),
        ),
        const SizedBox(height: 12),
        _bigOption(
          icon: Icons.g_mobiledata_rounded,
          label: _opening == 'google' && _busy ? 'Opening Google…' : 'Continue with Google',
          onTap: _busy ? null : _google,
        ),
        if (AuthService.appleAvailable) ...[
          const SizedBox(height: 12),
          _bigOption(
            icon: Icons.apple,
            label: _opening == 'apple' && _busy ? 'Opening Apple…' : 'Continue with Apple',
            onTap: _busy ? null : _apple,
          ),
        ],
        const SizedBox(height: 12),
        _bigOption(
          icon: Icons.alternate_email_rounded,
          label: 'Continue with email',
          onTap: () => setState(() {
            _step = _Step.email;
            _error = null;
          }),
        ),
        const SizedBox(height: 24),
        const Text(
          'By continuing you agree to our Terms and Privacy Policy.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, color: AppColors.textFaint, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }

  Widget _bigOption({required IconData icon, required String label, VoidCallback? onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: NeuCard(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
        borderRadius: 18,
        child: Row(
          children: [
            Icon(icon, size: 22, color: AppColors.accent),
            const SizedBox(width: 14),
            Expanded(
              child: Text(label,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textDark)),
            ),
            const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: AppColors.textFaint),
          ],
        ),
      ),
    );
  }

  Widget _phone() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const FieldLabel('MOBILE NUMBER'),
        Row(
          children: [
            SizedBox(
              width: 96,
              child: NeuInset(
                borderRadius: 14,
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _countryCode,
                    isExpanded: true,
                    style: const TextStyle(
                        fontSize: 14, color: AppColors.textDark, fontWeight: FontWeight.w700),
                    items: const [
                      DropdownMenuItem(value: '+91', child: Text('🇮🇳 +91')),
                      DropdownMenuItem(value: '+1', child: Text('🇺🇸 +1')),
                      DropdownMenuItem(value: '+44', child: Text('🇬🇧 +44')),
                      DropdownMenuItem(value: '+971', child: Text('🇦🇪 +971')),
                    ],
                    onChanged: (v) => setState(() => _countryCode = v ?? _countryCode),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: NeuTextField(
                hint: '98765 43210',
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        NeuButton(
          label: _busy ? 'Sending…' : 'Send code',
          loading: _busy,
          onTap: _busy ? null : () => _sendOtp(),
        ),
      ],
    );
  }

  Widget _otp() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const FieldLabel('6-DIGIT CODE'),
        NeuTextField(
          hint: '••••••',
          controller: _otpCtrl,
          keyboardType: TextInputType.number,
        ),
        const SizedBox(height: 20),
        NeuButton(
          label: _busy ? 'Verifying…' : 'Verify and continue',
          loading: _busy,
          onTap: _busy ? null : _verifyOtp,
        ),
        const SizedBox(height: 16),
        Center(
          child: _resendIn > 0
              ? Text('Resend in ${_resendIn}s',
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.textFaint, fontWeight: FontWeight.w600))
              : GestureDetector(
                  onTap: () => _sendOtp(resend: true),
                  child: const Text('Resend code',
                      style: TextStyle(
                          fontSize: 12, color: AppColors.accent, fontWeight: FontWeight.w700)),
                ),
        ),
      ],
    );
  }

  Widget _email() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const FieldLabel('EMAIL'),
        NeuTextField(
          hint: 'you@business.com',
          controller: _emailCtrl,
          keyboardType: TextInputType.emailAddress,
        ),
        const SizedBox(height: 14),
        const FieldLabel('PASSWORD'),
        NeuTextField(hint: '••••••••', controller: _passwordCtrl, obscure: true),
        const SizedBox(height: 20),
        NeuButton(
          label: _busy ? 'Signing in…' : 'Sign in',
          loading: _busy,
          onTap: _busy ? null : _emailLogin,
        ),
        const SizedBox(height: 18),
        Center(
          child: GestureDetector(
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SignupScreen())),
            child: RichText(text: const TextSpan(
              text: 'New to LocalApex? ',
              style: TextStyle(fontSize: 12, color: AppColors.textMuted, fontWeight: FontWeight.w500),
              children: [TextSpan(text: 'Create an account', style: TextStyle(color: AppColors.accent, fontWeight: FontWeight.w800))],
            )),
          ),
        ),
      ],
    );
  }
}
