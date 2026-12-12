import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/app_provider.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/location_picker.dart';
import '../widgets/neu_widgets.dart';
import '../widgets/upgrade_prompt.dart';
import 'plan_screen.dart';
import '../app_nav.dart';

/// Scheduled, bulk review-request emails - the same job review_requests_screen
/// does one WhatsApp message at a time, batched and dated ahead for a list of
/// customer emails instead.
class CampaignsScreen extends StatefulWidget {
  const CampaignsScreen({super.key});

  @override
  State<CampaignsScreen> createState() => _CampaignsScreenState();
}

class _CampaignsScreenState extends State<CampaignsScreen> {
  List<dynamic> _campaigns = [];
  List<dynamic> _locations = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final results = await Future.wait([ApiService.getCampaigns(), ApiService.getLocations()]);
      if (mounted) setState(() {
        _campaigns = results[0];
        _locations = results[1];
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString().replaceAll('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _cancel(String id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Cancel this campaign?'),
        content: const Text('The scheduled emails will not be sent.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep it')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Cancel campaign')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ApiService.cancelCampaign(id);
      _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))));
    }
  }

  Future<void> _openCreateSheet() async {
    if (_locations.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Add a business first.')));
      return;
    }
    final selectedId = context.read<AppProvider>().selectedLocation?['id'] as String?;
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CreateCampaignSheet(locations: _locations, initialLocationId: selectedId),
    );
    if (created == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final needsPlan = context.watch<AuthProvider>().needsPlan;

    return Scaffold(
      backgroundColor: AppColors.bgGradientTop,
      // Lifted above the tab bar below - unpadded, it would float on top of it.
      floatingActionButton: needsPlan ? null : Padding(
        padding: const EdgeInsets.only(bottom: 80),
        child: FloatingActionButton(
          backgroundColor: AppColors.accent,
          onPressed: _openCreateSheet,
          child: const Icon(Icons.add_rounded, color: Colors.white),
        ),
      ),
      body: NeuScaffold(
      scrollable: false,
      bottomNav: persistentBottomNav(context, currentIndex: 0),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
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
            const Text('Campaigns',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.textDark)),
            const SizedBox(height: 6),
            const Text('Schedule bulk review-request emails to a list of customers.',
                style: TextStyle(fontSize: 13, color: AppColors.textMuted, fontWeight: FontWeight.w500, height: 1.5)),
            const SizedBox(height: 16),
            Expanded(child: needsPlan ? _upgrade() : _body()),
          ],
        ),
      ),
      ),
    );
  }

  Widget _upgrade() {
    return Center(
      child: UpgradePrompt(
        icon: Icons.campaign_rounded,
        title: 'Ask a whole customer list at once',
        body: 'Upload the emails of recent customers and schedule a review request '
            'to go out to all of them on a date you pick.',
        plan: 'Basic',
        price: '₹199',
        onUpgrade: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PlanScreen())),
      ),
    );
  }

  Widget _body() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: AppColors.accent, strokeWidth: 2));
    }
    if (_error != null) {
      return Center(
        child: NeuCard(
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.warning_amber_rounded, size: 26, color: AppColors.amber),
            const SizedBox(height: 10),
            Text(_error!, textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: AppColors.textSub, fontWeight: FontWeight.w600)),
            const SizedBox(height: 14),
            NeuButtonSecondary(label: 'Try again', onTap: _load),
          ]),
        ),
      );
    }
    if (_campaigns.isEmpty) {
      return Center(
        child: NeuCard(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.campaign_rounded, size: 30, color: AppColors.textHint),
            const SizedBox(height: 10),
            const Text('No campaigns yet',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.textDark)),
            const SizedBox(height: 5),
            const Text('Schedule your first one with the + button.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: AppColors.textMuted, fontWeight: FontWeight.w500)),
          ]),
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.accent,
      backgroundColor: AppColors.base,
      onRefresh: _load,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        itemCount: _campaigns.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (_, i) => _campaignCard(_campaigns[i] as Map<String, dynamic>),
      ),
    );
  }

  Widget _campaignCard(Map<String, dynamic> c) {
    final status = (c['status'] as String?) ?? 'pending';
    final color = status == 'sent' ? AppColors.green : status == 'failed' ? AppColors.red
        : status == 'cancelled' ? AppColors.textHint : AppColors.sky;
    final emails = (c['emails'] as List?) ?? [];
    final sentAt = c['sent_at'] as String?;
    final scheduledAt = c['scheduled_at'] as String?;
    final when = sentAt ?? scheduledAt;
    final loc = _locations.firstWhere((l) => l['id'] == c['location_id'], orElse: () => null);

    return NeuCard(
      padding: const EdgeInsets.all(15),
      borderRadius: 18,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${c['name'] ?? 'Campaign'}',
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: AppColors.textDark)),
                const SizedBox(height: 3),
                if (loc != null)
                  Text('${loc['store_name']}',
                      style: const TextStyle(fontSize: 11, color: AppColors.textFaint, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Text(
                  status == 'sent' ? '${c['sent_count'] ?? 0} sent' : '${emails.length} recipient${emails.length == 1 ? '' : 's'}',
                  style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted, fontWeight: FontWeight.w600),
                ),
                if (when != null) ...[
                  const SizedBox(height: 2),
                  Text(_formatDate(when),
                      style: const TextStyle(fontSize: 10.5, color: AppColors.textFaint, fontWeight: FontWeight.w500)),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
                child: Text(status[0].toUpperCase() + status.substring(1),
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: color)),
              ),
              if (status == 'pending') ...[
                const SizedBox(height: 8),
                GestureDetector(
                  onTap: () => _cancel(c['id'] as String),
                  child: const Text('Cancel',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.red)),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  static String _formatDate(String iso) {
    final t = DateTime.tryParse(iso);
    if (t == null) return '';
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final hour = t.hour % 12 == 0 ? 12 : t.hour % 12;
    final ampm = t.hour < 12 ? 'am' : 'pm';
    return '${t.day} ${months[t.month - 1]} · $hour:${t.minute.toString().padLeft(2, '0')}$ampm';
  }
}

class _CreateCampaignSheet extends StatefulWidget {
  final List<dynamic> locations;
  final String? initialLocationId;
  const _CreateCampaignSheet({required this.locations, this.initialLocationId});

  @override
  State<_CreateCampaignSheet> createState() => _CreateCampaignSheetState();
}

class _CreateCampaignSheetState extends State<_CreateCampaignSheet> {
  final _nameCtrl = TextEditingController();
  final _messageCtrl = TextEditingController();
  final _emailsCtrl = TextEditingController();
  String? _locationId;
  DateTime? _scheduledAt;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    // Defaults to whichever business the dashboard has in focus - the owner
    // is almost always creating a campaign for the shop they were just
    // looking at, not the first one in the list.
    _locationId = widget.initialLocationId ??
        (widget.locations.isNotEmpty ? widget.locations.first['id'] as String? : null);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _messageCtrl.dispose();
    _emailsCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 1)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.now());
    if (time == null) return;
    setState(() => _scheduledAt = DateTime(date.year, date.month, date.day, time.hour, time.minute));
  }

  Future<void> _submit() async {
    final emails = _emailsCtrl.text.split(RegExp(r'[\n,]+')).map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    if (_nameCtrl.text.trim().isEmpty || _locationId == null || _scheduledAt == null || emails.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Fill in a name, business, schedule and at least one email.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      await ApiService.createCampaign({
        'name': _nameCtrl.text.trim(),
        'location_id': _locationId,
        'emails': emails,
        'custom_message': _messageCtrl.text.trim().isEmpty ? null : _messageCtrl.text.trim(),
        'scheduled_at': _scheduledAt!.toUtc().toIso8601String(),
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e is ApiException ? e.message : 'Could not schedule the campaign.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom
            + MediaQuery.of(context).padding.bottom,
      ),
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.base,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(width: 36, height: 4,
                    decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2))),
              ),
              const SizedBox(height: 16),
              const Text('New campaign',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.textDark)),
              const SizedBox(height: 16),
              NeuTextField(hint: 'Campaign name, e.g. Post-purchase follow-up', controller: _nameCtrl),
              const SizedBox(height: 12),
              LocationPicker(
                locations: widget.locations,
                selectedId: _locationId,
                onChanged: (v) => setState(() => _locationId = v),
              ),
              GestureDetector(
                onTap: _pickDateTime,
                child: NeuInset(
                  child: Row(children: [
                    const Icon(Icons.event_rounded, size: 17, color: AppColors.textMuted),
                    const SizedBox(width: 10),
                    Text(
                      _scheduledAt == null ? 'Schedule date & time' : _CampaignsScreenState._formatDate(_scheduledAt!.toIso8601String()),
                      style: TextStyle(
                          fontSize: 13.5, fontWeight: FontWeight.w600,
                          color: _scheduledAt == null ? AppColors.textHint : AppColors.textMid),
                    ),
                  ]),
                ),
              ),
              const SizedBox(height: 12),
              NeuTextField(hint: 'Custom message (optional)', controller: _messageCtrl),
              const SizedBox(height: 12),
              NeuTextField(
                hint: 'Customer emails, one per line',
                controller: _emailsCtrl,
                maxLines: 4,
                keyboardType: TextInputType.multiline,
              ),
              const SizedBox(height: 18),
              NeuButton(
                label: _saving ? 'Scheduling…' : 'Schedule campaign',
                loading: _saving,
                onTap: _saving ? null : _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
