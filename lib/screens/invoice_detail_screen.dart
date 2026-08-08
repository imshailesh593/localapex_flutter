import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/neu_widgets.dart';
import 'raise_ticket_screen.dart';

class InvoiceDetailScreen extends StatefulWidget {
  final String invoiceId;
  const InvoiceDetailScreen({super.key, required this.invoiceId});

  @override
  State<InvoiceDetailScreen> createState() => _InvoiceDetailScreenState();
}

class _InvoiceDetailScreenState extends State<InvoiceDetailScreen> {
  Map<String, dynamic>? _inv;
  bool _loading = true;
  bool _resending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final inv = await ApiService.getInvoice(widget.invoiceId);
      if (!mounted) return;
      setState(() { _inv = inv; _loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : 'Could not load invoice';
        _loading = false;
      });
    }
  }

  Future<void> _resend() async {
    setState(() => _resending = true);
    try {
      final r = await ApiService.resendInvoice(widget.invoiceId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(r['detail']?.toString() ?? 'Invoice emailed')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e is ApiException ? e.message : 'Could not send email')),
      );
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return NeuScaffold(
      body: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: const Icon(Icons.arrow_back_ios_new, size: 18, color: AppColors.textMid),
                ),
                const SizedBox(width: 14),
                const Text('Invoice',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.textDark)),
              ],
            ),
            const SizedBox(height: 20),

            if (_loading)
              const Padding(
                padding: EdgeInsets.only(top: 80),
                child: Center(child: CircularProgressIndicator(color: AppColors.accent)),
              )
            else if (_error != null)
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(top: 60),
                  child: Text(_error!, style: const TextStyle(color: AppColors.textSub)),
                ),
              )
            else
              ..._content(),
          ],
        ),
      ),
    );
  }

  List<Widget> _content() {
    final inv = _inv!;
    final paid = inv['status'] == 'paid';
    final hasTax = (inv['tax_amount'] as int? ?? 0) > 0;

    return [
      NeuCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text((inv['invoice_number'] ?? '') as String,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textMid)),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: paid ? const Color(0xFFDCFCE7) : const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    ((inv['status'] ?? '') as String).toUpperCase(),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: paid ? const Color(0xFF16A34A) : const Color(0xFFB45309),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text((inv['total_display'] ?? '') as String,
                style: const TextStyle(
                    fontSize: 32, fontWeight: FontWeight.w800, color: AppColors.textDark)),
            const SizedBox(height: 4),
            Text((inv['plan_name'] ?? '') as String,
                style: const TextStyle(fontSize: 14, color: AppColors.textSub)),
          ],
        ),
      ),
      const SizedBox(height: 16),

      NeuCard(
        child: Column(
          children: [
            _row('Invoice date', _fmtDate(inv['issued_at'] as String?)),
            _row('Billing period',
                '${_fmtDate(inv['period_start'] as String?)} – ${_fmtDate(inv['period_end'] as String?)}'),
            if (inv['billed_to_name'] != null) _row('Billed to', inv['billed_to_name'] as String),
            if (inv['billed_to_email'] != null) _row('Email', inv['billed_to_email'] as String),
            if (hasTax) _row((inv['tax_label'] ?? 'Tax') as String, _paise(inv['tax_amount'] as int)),
            _row('Total', (inv['total_display'] ?? '') as String, bold: true),
          ],
        ),
      ),
      const SizedBox(height: 20),

      NeuButtonSecondary(
        label: _resending ? 'Sending…' : 'Email me this invoice',
        onTap: _resending ? () {} : _resend,
      ),
      const SizedBox(height: 12),

      NeuButton(
        label: 'Raise a dispute',
        onTap: () async {
          await Navigator.push(context, MaterialPageRoute(
            builder: (_) => RaiseTicketScreen(
              invoiceId: inv['id'] as String,
              invoiceNumber: inv['invoice_number'] as String?,
            ),
          ));
          if (mounted) Navigator.pop(context);
        },
      ),
      const SizedBox(height: 12),
      const Text(
        'Something wrong with this charge? Raise a dispute and our team will look into it.',
        style: TextStyle(fontSize: 12, color: AppColors.textMuted, height: 1.5),
      ),
    ];
  }

  Widget _row(String label, String value, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
            const Spacer(),
            Flexible(
              child: Text(
                value,
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                  color: AppColors.textDark,
                ),
              ),
            ),
          ],
        ),
      );

  static String _paise(int p) => '₹${(p / 100).toStringAsFixed(2)}';

  static String _fmtDate(String? iso) {
    if (iso == null) return '—';
    final d = DateTime.tryParse(iso);
    if (d == null) return '—';
    const months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }
}
