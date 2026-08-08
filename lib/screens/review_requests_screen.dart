import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme/app_theme.dart';
import '../widgets/neu_widgets.dart';
import '../services/api_service.dart';

/// Ask customers for a Google review over WhatsApp.
///
/// This belongs on the phone more than the web: WhatsApp has no send API, so a
/// human has to press send, and on mobile that is one tap into an app already
/// signed in rather than a QR-code dance through WhatsApp Web.
class ReviewRequestsScreen extends StatefulWidget {
  const ReviewRequestsScreen({super.key});

  @override
  State<ReviewRequestsScreen> createState() => _ReviewRequestsScreenState();
}

class _ReviewRequestsScreenState extends State<ReviewRequestsScreen> {
  List<dynamic> _locations = [];
  String? _locationId;

  List<dynamic> _requests = [];
  Map<String, dynamic>? _stats;

  bool _loading = true;
  bool _adding = false;

  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadLocations();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadLocations() async {
    try {
      final locs = await ApiService.getLocations();
      setState(() {
        _locations = locs;
        // Skip the picker entirely for the single-location businesses that are
        // most of the customer base.
        if (locs.length == 1) _locationId = locs.first['id'] as String?;
      });
      if (_locationId != null) {
        await _loadQueue();
      } else {
        setState(() => _loading = false);
      }
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  Future<void> _loadQueue() async {
    if (_locationId == null) return;
    setState(() => _loading = true);
    try {
      final r = await ApiService.getReviewRequests(_locationId!);
      setState(() {
        _requests = r['requests'] as List? ?? [];
        _stats = r['stats'] as Map<String, dynamic>?;
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      _toast(e.toString());
    }
  }

  Future<void> _add() async {
    final phone = _phoneCtrl.text.trim();
    if (phone.isEmpty || _locationId == null) return;

    setState(() => _adding = true);
    try {
      final r = await ApiService.addReviewRequests(_locationId!, [
        {'name': _nameCtrl.text.trim(), 'phone': phone},
      ]);
      _nameCtrl.clear();
      _phoneCtrl.clear();
      final skipped = (r['skipped'] as int?) ?? 0;
      _toast(skipped > 0 ? 'Already queued or not a valid number' : 'Added to queue');
      await _loadQueue();
    } catch (e) {
      _toast(e.toString());
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  /// Opens WhatsApp with the message pre-filled, then records it as sent.
  Future<void> _send(Map<String, dynamic> req) async {
    final url = req['wa_url'] as String?;
    if (url == null) return;

    final opened = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!opened) {
      _toast('Could not open WhatsApp');
      return;
    }

    // Marked sent on open, not on delivery: WhatsApp tells us nothing about
    // whether the message actually went, so this tracks who has been handled.
    try {
      await ApiService.markRequestSent(req['id'] as String, (req['message'] ?? '') as String);
      await _loadQueue();
    } catch (_) {
      // The message is already open in WhatsApp; a failed status update is not
      // worth interrupting the owner mid-send.
    }
  }

  Future<void> _skip(String id) async {
    try {
      await ApiService.skipRequest(id);
      await _loadQueue();
    } catch (e) {
      _toast(e.toString());
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return NeuScaffold(
      body: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Ask for reviews',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: AppColors.textDark)),
            const SizedBox(height: 4),
            const Text('Each message opens ready to send. Press send in WhatsApp.',
                style: TextStyle(fontSize: 13, color: AppColors.textMuted, fontWeight: FontWeight.w500)),
            const SizedBox(height: 20),

            if (_locations.length > 1) _locationPicker(),

            if (_locationId == null && !_loading)
              _empty('Choose a location', 'Requests link to that location’s Google review page.')
            else if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 60),
                child: Center(child: CircularProgressIndicator(color: AppColors.accent)),
              )
            else ...[
              if (_stats != null) _statsRow(),
              const SizedBox(height: 18),
              _addCard(),
              const SizedBox(height: 18),
              _queue(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _locationPicker() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: NeuInset(
        borderRadius: 14,
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: _locationId,
            isExpanded: true,
            hint: const Text('Choose a location',
                style: TextStyle(fontSize: 14, color: AppColors.textHint, fontWeight: FontWeight.w600)),
            style: const TextStyle(fontSize: 14, color: AppColors.textDark, fontWeight: FontWeight.w600),
            items: _locations
                .map((l) => DropdownMenuItem(
                      value: l['id'] as String,
                      child: Text('${l['store_name']}', overflow: TextOverflow.ellipsis),
                    ))
                .toList(),
            onChanged: (v) {
              setState(() => _locationId = v);
              _loadQueue();
            },
          ),
        ),
      ),
    );
  }

  Widget _statsRow() {
    final s = _stats!;
    return Row(
      children: [
        NeuStatChip(label: 'Waiting', value: '${s['pending'] ?? 0}'),
        const SizedBox(width: 10),
        NeuStatChip(label: 'Sent', value: '${s['sent'] ?? 0}'),
        const SizedBox(width: 10),
        NeuStatChip(label: 'Total', value: '${s['total'] ?? 0}'),
      ],
    );
  }

  Widget _addCard() {
    return NeuCard(
      padding: const EdgeInsets.all(18),
      borderRadius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Add a customer',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.textDark)),
          const SizedBox(height: 4),
          const Text('Indian numbers get +91 automatically.',
              style: TextStyle(fontSize: 11, color: AppColors.textMuted, fontWeight: FontWeight.w500)),
          const SizedBox(height: 14),
          NeuTextField(hint: 'Name (optional)', controller: _nameCtrl),
          const SizedBox(height: 10),
          NeuTextField(hint: '98765 43210', controller: _phoneCtrl, keyboardType: TextInputType.phone),
          const SizedBox(height: 14),
          NeuButton(label: 'Add to queue', loading: _adding, onTap: _adding ? null : _add),
        ],
      ),
    );
  }

  Widget _queue() {
    if (_requests.isEmpty) {
      return _empty('No one queued yet', 'Add a customer above to get started.');
    }

    return Column(
      children: _requests.map((raw) {
        final r = raw as Map<String, dynamic>;
        final status = (r['status'] ?? 'pending') as String;
        final pending = status == 'pending';

        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: NeuCard(
            padding: const EdgeInsets.all(14),
            borderRadius: 16,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (r['customer_name'] as String?)?.isNotEmpty == true
                            ? r['customer_name'] as String
                            : 'Customer',
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.textDark),
                      ),
                      const SizedBox(height: 2),
                      Text('+${r['phone']}',
                          style: const TextStyle(
                              fontSize: 12, color: AppColors.textMuted, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
                if (pending) ...[
                  GestureDetector(
                    onTap: () => _skip(r['id'] as String),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      child: Text('Skip',
                          style: TextStyle(
                              fontSize: 12, color: AppColors.textFaint, fontWeight: FontWeight.w600)),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => _send(r),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                      decoration: BoxDecoration(
                        color: const Color(0xFF25D366),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text('Send',
                          style: TextStyle(
                              fontSize: 12, color: Colors.white, fontWeight: FontWeight.w800)),
                    ),
                  ),
                ] else
                  Text(
                    status == 'sent' ? 'Sent' : status.replaceAll('_', ' '),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: status == 'sent' ? AppColors.green : AppColors.textFaint,
                    ),
                  ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _empty(String title, String body) {
    return Padding(
      padding: const EdgeInsets.only(top: 40),
      child: NeuCard(
        padding: const EdgeInsets.all(24),
        borderRadius: 20,
        child: Column(
          children: [
            const Text('\u{1F4AC}', style: TextStyle(fontSize: 34)),
            const SizedBox(height: 10),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.textDark)),
            const SizedBox(height: 6),
            Text(body,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 12, color: AppColors.textMuted, fontWeight: FontWeight.w500, height: 1.5)),
          ],
        ),
      ),
    );
  }
}
