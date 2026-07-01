import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../widgets/neu_widgets.dart';
import 'home_screen.dart';

class PaymentScreen extends StatefulWidget {
  final String plan, price;
  const PaymentScreen({super.key, required this.plan, required this.price});
  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  bool _loading = false;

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
              child: NeuCard(padding: const EdgeInsets.all(10), borderRadius: 13,
                  child: const Icon(Icons.arrow_back_ios_rounded, size: 18, color: AppColors.textMuted)),
            ),
            const SizedBox(height: 18),
            const Text('Payment', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: AppColors.textDark)),
            const SizedBox(height: 14),

            // Order summary
            NeuInset(
              borderRadius: 16,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
              child: Row(
                children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${widget.plan} · Annual', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.textMid)),
                      const SizedBox(height: 2),
                      const Text('14-day free trial included', style: TextStyle(fontSize: 11, color: AppColors.textMuted, fontWeight: FontWeight.w500)),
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

            const FieldLabel('CARD NUMBER'),
            const NeuTextField(hint: '4242 4242 4242 4242', keyboardType: TextInputType.number),
            const SizedBox(height: 13),
            Row(
              children: const [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [FieldLabel('EXPIRY'), NeuTextField(hint: 'MM / YY')])),
                SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [FieldLabel('CVC'), NeuTextField(hint: '•••', obscure: true)])),
              ],
            ),
            const SizedBox(height: 13),
            const FieldLabel('NAME ON CARD'),
            const NeuTextField(hint: 'Full name'),
            const SizedBox(height: 24),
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
                Container(width: 9, height: 9, decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.green, boxShadow: [BoxShadow(color: AppColors.green.withOpacity(0.3), blurRadius: 0, spreadRadius: 3)])),
                const SizedBox(width: 7),
                const Text('Secured by Razorpay · PCI-DSS compliant', style: TextStyle(fontSize: 11, color: AppColors.textFaint, fontWeight: FontWeight.w600)),
              ],
            ),
            const SizedBox(height: 13),
            NeuButton(
              label: 'Start free trial',
              loading: _loading,
              onTap: () {
                setState(() => _loading = true);
                Future.delayed(const Duration(seconds: 1), () {
                  setState(() => _loading = false);
                  Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const HomeScreen()), (_) => false);
                });
              },
            ),
          ],
        ),
      ),
    );
  }
}
