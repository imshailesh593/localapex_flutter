import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/neu_widgets.dart';
import 'invoice_detail_screen.dart';
import 'ticket_detail_screen.dart';
import 'raise_ticket_screen.dart';
import '../app_nav.dart';

/// Purchases hub — invoice history on one tab, support/dispute tickets on the other.
class PurchasesScreen extends StatefulWidget {
  const PurchasesScreen({super.key});
  @override
  State<PurchasesScreen> createState() => _PurchasesScreenState();
}

class _PurchasesScreenState extends State<PurchasesScreen> {
  int _tab = 0;
  bool _loading = true;
  String? _error;
  List<dynamic> _invoices = [];
  List<dynamic> _tickets = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final results = await Future.wait([
        ApiService.getInvoices(),
        ApiService.getTickets(),
      ]);
      if (!mounted) return;
      setState(() {
        _invoices = results[0];
        _tickets = results[1];
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : 'Could not load purchases';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return NeuScaffold(
      scrollable: false,
      bottomNav: persistentBottomNav(context, currentIndex: 3),
      body: Column(
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: const Icon(Icons.arrow_back_ios_new, size: 18, color: AppColors.textMid),
                ),
                const SizedBox(width: 14),
                const Text('Purchases',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.textDark)),
                const Spacer(),
                GestureDetector(
                  onTap: _load,
                  child: const Icon(Icons.refresh, size: 20, color: AppColors.textMuted),
                ),
              ],
            ),
          ),

          // Tab switcher
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
            child: NeuInset(
              padding: const EdgeInsets.all(4),
              child: Row(
                children: [
                  _tabButton('Invoices', 0, _invoices.length),
                  _tabButton('Support', 1, _tickets.length),
                ],
              ),
            ),
          ),

          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: AppColors.accent))
                : _error != null
                    ? _errorState()
                    : RefreshIndicator(
                        onRefresh: _load,
                        color: AppColors.accent,
                        child: _tab == 0 ? _invoiceList() : _ticketList(),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _tabButton(String label, int index, int count) {
    final active = _tab == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _tab = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: active ? AppColors.accent : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            count > 0 ? '$label ($count)' : label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: active ? Colors.white : AppColors.textMuted,
            ),
          ),
        ),
      ),
    );
  }

  Widget _errorState() => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off, size: 40, color: AppColors.textMuted),
              const SizedBox(height: 12),
              Text(_error!, textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.textSub, fontSize: 13)),
              const SizedBox(height: 16),
              NeuButtonSecondary(label: 'Try again', onTap: _load),
            ],
          ),
        ),
      );

  // ── Invoices ───────────────────────────────────────────────────────────────

  Widget _invoiceList() {
    if (_invoices.isEmpty) {
      return _empty(
        icon: Icons.receipt_long_outlined,
        title: 'No purchases yet',
        body: 'Invoices for your plan payments will appear here, and a copy is emailed to you automatically.',
      );
    }
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      itemCount: _invoices.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, i) {
        final inv = _invoices[i] as Map<String, dynamic>;
        final paid = inv['status'] == 'paid';
        return GestureDetector(
          onTap: () async {
            await Navigator.push(context, MaterialPageRoute(
              builder: (_) => InvoiceDetailScreen(invoiceId: inv['id'] as String),
            ));
            _load();
          },
          child: NeuCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        (inv['plan_name'] ?? 'Plan') as String,
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textDark),
                      ),
                    ),
                    Text(
                      (inv['total_display'] ?? '') as String,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textDark),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Text(
                      (inv['invoice_number'] ?? '') as String,
                      style: const TextStyle(
                          fontSize: 11, color: AppColors.textMuted, fontFeatures: []),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: paid ? const Color(0xFFDCFCE7) : const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        ((inv['status'] ?? '') as String).toUpperCase(),
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: paid ? const Color(0xFF16A34A) : const Color(0xFFB45309),
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      _fmtDate(inv['issued_at'] as String?),
                      style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ── Tickets ────────────────────────────────────────────────────────────────

  Widget _ticketList() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: NeuButton(
            label: 'Raise a support ticket',
            onTap: () async {
              await Navigator.push(context, MaterialPageRoute(
                builder: (_) => const RaiseTicketScreen(),
              ));
              _load();
            },
          ),
        ),
        Expanded(
          child: _tickets.isEmpty
              ? _empty(
                  icon: Icons.support_agent_outlined,
                  title: 'No tickets yet',
                  body: 'Raise a ticket for billing questions, or open a dispute directly from an invoice.',
                )
              : ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                  itemCount: _tickets.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (_, i) {
                    final t = _tickets[i] as Map<String, dynamic>;
                    return GestureDetector(
                      onTap: () async {
                        await Navigator.push(context, MaterialPageRoute(
                          builder: (_) => TicketDetailScreen(ticketId: t['id'] as String),
                        ));
                        _load();
                      },
                      child: NeuCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    (t['subject'] ?? '') as String,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textDark),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                _statusChip((t['status'] ?? 'open') as String),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Text((t['ticket_number'] ?? '') as String,
                                    style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                                if (t['type'] == 'dispute') ...[
                                  const SizedBox(width: 8),
                                  const Text('DISPUTE',
                                      style: TextStyle(
                                          fontSize: 9, fontWeight: FontWeight.w800, color: Color(0xFFDC2626))),
                                ],
                                const Spacer(),
                                Text(_fmtDate(t['created_at'] as String?),
                                    style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _empty({required IconData icon, required String title, required String body}) => ListView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        children: [
          const SizedBox(height: 60),
          Icon(icon, size: 44, color: AppColors.textMuted),
          const SizedBox(height: 14),
          Text(title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textDark)),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 44),
            child: Text(body,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: AppColors.textMuted, height: 1.5)),
          ),
        ],
      );

  static Widget _statusChip(String status) {
    final map = {
      'open': [const Color(0xFFDBEAFE), const Color(0xFF2563EB)],
      'in_progress': [const Color(0xFFFEF3C7), const Color(0xFFB45309)],
      'awaiting_customer': [const Color(0xFFFEF3C7), const Color(0xFFB45309)],
      'resolved': [const Color(0xFFDCFCE7), const Color(0xFF16A34A)],
      'closed': [const Color(0xFFE5E7EB), const Color(0xFF6B7280)],
    };
    final c = map[status] ?? map['open']!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: c[0], borderRadius: BorderRadius.circular(20)),
      child: Text(
        status.replaceAll('_', ' ').toUpperCase(),
        style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: c[1]),
      ),
    );
  }

  static String _fmtDate(String? iso) {
    if (iso == null) return '';
    final d = DateTime.tryParse(iso);
    if (d == null) return '';
    const months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }
}
