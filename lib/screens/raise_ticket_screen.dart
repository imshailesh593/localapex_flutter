import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/neu_widgets.dart';

/// Create a support ticket. When [invoiceId] is supplied the ticket is filed as
/// a dispute against that purchase.
class RaiseTicketScreen extends StatefulWidget {
  final String? invoiceId;
  final String? invoiceNumber;
  const RaiseTicketScreen({super.key, this.invoiceId, this.invoiceNumber});

  @override
  State<RaiseTicketScreen> createState() => _RaiseTicketScreenState();
}

class _RaiseTicketScreenState extends State<RaiseTicketScreen> {
  final _subject = TextEditingController();
  final _message = TextEditingController();
  String _priority = 'normal';
  bool _saving = false;
  String? _error;

  bool get _isDispute => widget.invoiceId != null;

  @override
  void dispose() {
    _subject.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_subject.text.trim().isEmpty || _message.text.trim().isEmpty) {
      setState(() => _error = 'Please fill in both the subject and the details.');
      return;
    }
    setState(() { _saving = true; _error = null; });
    try {
      await ApiService.createTicket(
        subject: _subject.text.trim(),
        message: _message.text.trim(),
        type: _isDispute ? 'dispute' : 'support',
        invoiceId: widget.invoiceId,
        priority: _priority,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ticket raised — our team will get back to you.')),
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : 'Could not raise the ticket.';
        _saving = false;
      });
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
                Text(_isDispute ? 'Raise a dispute' : 'New ticket',
                    style: const TextStyle(
                        fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.textDark)),
              ],
            ),
            const SizedBox(height: 18),

            if (_isDispute) ...[
              NeuInset(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    const Icon(Icons.receipt_long_outlined, size: 18, color: AppColors.accent),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Disputing invoice ${widget.invoiceNumber ?? ''}',
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textMid),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
            ],

            const FieldLabel('Subject'),
            NeuTextField(
              controller: _subject,
              hint: _isDispute ? 'e.g. Charged twice for this plan' : 'Briefly, what do you need help with?',
            ),
            const SizedBox(height: 16),

            const FieldLabel('Details'),
            NeuTextField(
              controller: _message,
              hint: 'Tell us what happened, with any dates or amounts involved.',
              maxLines: 6,
            ),
            const SizedBox(height: 16),

            const FieldLabel('Priority'),
            NeuInset(
              padding: const EdgeInsets.all(4),
              child: Row(
                children: ['low', 'normal', 'high', 'urgent'].map((p) {
                  final active = _priority == p;
                  return Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _priority = p),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        decoration: BoxDecoration(
                          color: active ? AppColors.accent : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          p[0].toUpperCase() + p.substring(1),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: active ? Colors.white : AppColors.textMuted,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),

            if (_error != null) ...[
              const SizedBox(height: 16),
              Text(_error!, style: const TextStyle(color: Color(0xFFDC2626), fontSize: 13)),
            ],

            const SizedBox(height: 24),
            NeuButton(
              label: _saving ? 'Submitting…' : 'Submit ticket',
              onTap: _saving ? () {} : _submit,
            ),
          ],
        ),
      ),
    );
  }
}
