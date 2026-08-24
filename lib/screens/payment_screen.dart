import 'package:flutter/material.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import '../theme/app_theme.dart';
import '../widgets/neu_widgets.dart';
import '../services/api_service.dart';
import 'home_screen.dart';

class PaymentScreen extends StatefulWidget {
  final String plan, price, planKey;
  final bool isAnnual;
  // The same list PlanScreen already reads from the real plan data (the
  // plans table via /billing/plans) - passed through rather than guessed
  // again here. This screen used to hardcode its own feature list keyed on
  // nothing but "is this Pro or not", so every tier showed the same wrong
  // four lines regardless of which plan was actually selected.
  final List<String> features;
  const PaymentScreen({
    super.key,
    required this.plan,
    required this.price,
    required this.planKey,
    required this.isAnnual,
    required this.features,
  });
  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  bool _loading = false;
  String? _error;
  late final Razorpay _razorpay;

  @override
  void initState() {
    super.initState();
    _razorpay = Razorpay();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _onSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _onError);
    _razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, _onWallet);
  }

  @override
  void dispose() {
    _razorpay.clear();
    super.dispose();
  }

  Future<void> _startPayment() async {
    setState(() { _loading = true; _error = null; });
    try {
      final sub = await ApiService.post('/billing/create-subscription', {'plan_key': widget.planKey});
      final options = {
        'key': sub['razorpay_key'],
        'subscription_id': sub['subscription_id'],
        'name': 'LocalApex',
        'description': '${widget.plan} Plan · ${widget.isAnnual ? 'Annual' : 'Monthly'}',
        'prefill': {'contact': '', 'email': ''},
        'theme': {'color': '#7D84E0'},
      };
      _razorpay.open(options);
    } catch (e) {
      if (mounted) setState(() { _error = e.toString().replaceAll('Exception: ', ''); _loading = false; });
    }
  }

  Future<void> _onSuccess(PaymentSuccessResponse response) async {
    try {
      await ApiService.post('/billing/verify-payment', {
        'razorpay_payment_id': response.paymentId ?? '',
        'razorpay_subscription_id': response.orderId ?? '',
        'razorpay_signature': response.signature ?? '',
        'plan_key': widget.planKey,
      });
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const HomeScreen()),
        (_) => false,
      );
    } catch (e) {
      if (mounted) setState(() { _error = 'Payment recorded but verification failed. Contact support.'; _loading = false; });
    }
  }

  void _onError(PaymentFailureResponse response) {
    setState(() { _error = response.message ?? 'Payment failed. Please try again.'; _loading = false; });
  }

  void _onWallet(ExternalWalletResponse response) {
    setState(() { _loading = false; });
  }

  @override
  Widget build(BuildContext context) {
    return NeuScaffold(
      body: Padding(
        padding: const EdgeInsets.fromLTRB(24, 6, 24, 0),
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
            const SizedBox(height: 18),
            const Text('Review & Pay', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: AppColors.textDark)),
            const SizedBox(height: 14),

            // Order summary
            NeuInset(
              borderRadius: 16,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
              child: Row(
                children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(
                        '${widget.plan} · ${widget.isAnnual ? 'Annual' : 'Monthly'}',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.textMid),
                      ),
                      const SizedBox(height: 2),
                      const Text('Billed immediately. Cancel any time.', style: TextStyle(fontSize: 11, color: AppColors.textMuted, fontWeight: FontWeight.w500)),
                    ]),
                  ),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(widget.price, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.accent)),
                    const Text('/mo', style: TextStyle(fontSize: 10, color: AppColors.textFaint, fontWeight: FontWeight.w600)),
                  ]),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // What's included
            const Text('WHAT\'S INCLUDED', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.textMuted, letterSpacing: 0.06)),
            const SizedBox(height: 10),
            ...widget.features.map((f) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(children: [
                Container(
                  width: 18, height: 18,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.green.withOpacity(0.12),
                  ),
                  child: const Center(child: Icon(Icons.check_rounded, size: 12, color: AppColors.green)),
                ),
                const SizedBox(width: 10),
                Text(f, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textSub)),
              ]),
            )),

            if (_error != null) ...[
              const SizedBox(height: 16),
              NeuCard(
                padding: const EdgeInsets.all(14),
                borderRadius: 12,
                child: Row(children: [
                  const Icon(Icons.warning_amber_rounded, size: 16, color: AppColors.amber),
                  const SizedBox(width: 10),
                  Expanded(child: Text(_error!, style: const TextStyle(fontSize: 12, color: AppColors.textMuted, fontWeight: FontWeight.w600))),
                ]),
              ),
            ],
          ],
        ),
      ),
      bottomNav: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 9, height: 9,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.green,
                    boxShadow: [BoxShadow(color: AppColors.green.withOpacity(0.3), blurRadius: 0, spreadRadius: 3)],
                  ),
                ),
                const SizedBox(width: 7),
                const Text('Secured by Razorpay · PCI-DSS compliant', style: TextStyle(fontSize: 11, color: AppColors.textFaint, fontWeight: FontWeight.w600)),
              ],
            ),
            const SizedBox(height: 13),
            NeuButton(
              label: _loading ? 'Connecting…' : 'Subscribe to ${widget.plan}',
              loading: _loading,
              onTap: _loading ? null : _startPayment,
            ),
          ],
        ),
      ),
    );
  }
}
