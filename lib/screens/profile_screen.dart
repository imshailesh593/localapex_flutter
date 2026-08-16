import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme/app_theme.dart';
import '../utils/wire.dart';
import '../widgets/neu_widgets.dart';
import '../providers/auth_provider.dart';
import '../providers/app_provider.dart';
import '../services/api_service.dart';
import 'connect_gbp_screen.dart';
import 'plan_screen.dart';
import 'purchases_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  List<dynamic> _locations = [];
  int _locTab = 0;
  bool _loading = true;
  bool _saving = false;

  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _websiteCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _locations = await ApiService.getLocations();
      if (_locations.isNotEmpty) {
        final loc = _locations[_locTab];
        _nameCtrl.text = loc['store_name'] ?? '';
        _phoneCtrl.text = loc['phone'] ?? '';
        _websiteCtrl.text = loc['website'] ?? '';
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    if (_loading) return const Center(child: CircularProgressIndicator(color: AppColors.accent, strokeWidth: 2));

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Business profile', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.textDark)),
        const SizedBox(height: 13),

        // Plan badge
        Row(children: [
          NeuCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            borderRadius: 10, blurRadius: 6, offset: 3,
            child: Text(auth.planType.toUpperCase(), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: AppColors.accent, letterSpacing: 0.04)),
          ),
          const SizedBox(width: 8),
          Text(auth.tenantName, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textMid)),
        ]),
        const SizedBox(height: 16),

        // The whole-account picture.
        //
        // This used to sit on the dashboard, where it competed with the single
        // business in focus: a rating averaged over fifteen shops answers no
        // question the owner of any one of them is asking. It belongs here,
        // where the subject genuinely is the account.
        Consumer<AppProvider>(
          builder: (_, app, __) {
            final locs = app.locations;
            final rated = locs.where((l) => asDouble(l['avg_rating']) > 0 || asDouble(l['google_rating']) > 0).toList();
            // Google's rating where there is one, ours only as a fallback -
            // the same precedence the dashboard uses, so the two agree.
            final avg = rated.isEmpty
                ? 0.0
                : rated.fold<double>(0, (s, l) {
                      final g = asDouble(l['google_rating']);
                      return s + (g > 0 ? g : asDouble(l['avg_rating']));
                    }) /
                    rated.length;
            final reviews = locs.fold<int>(0, (s, l) {
              final g = asInt(l['google_review_count']);
              return s + (g > 0 ? g : asInt(l['total']));
            });

            return NeuCard(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 20),
              child: IntrinsicHeight(
                child: Row(children: [
                  _AccountMetric(value: avg.toStringAsFixed(1), label: 'Avg rating'),
                  const _AccountDivider(),
                  _AccountMetric(value: '$reviews', label: 'Reviews'),
                  const _AccountDivider(),
                  _AccountMetric(
                    value: (app.locationLimit > 0 && !app.hasUnlimitedLocations)
                        ? '${app.locationsUsed}/${app.locationLimit}'
                        : '${app.managedLocations.length}',
                    label: 'Businesses',
                  ),
                ]),
              ),
            );
          },
        ),
        const SizedBox(height: 16),

        // Location tabs
        if (_locations.isNotEmpty) ...[
          NeuInset(
            borderRadius: 16, padding: const EdgeInsets.all(5),
            child: Row(children: [
              ..._locations.asMap().entries.take(2).map((e) {
                final active = e.key == _locTab;
                return Expanded(
                  child: GestureDetector(
                    onTap: () {
                      setState(() {
                        _locTab = e.key;
                        final loc = _locations[e.key];
                        _nameCtrl.text = loc['store_name'] ?? '';
                        _phoneCtrl.text = loc['phone'] ?? '';
                        _websiteCtrl.text = loc['website'] ?? '';
                      });
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(11),
                        gradient: active ? const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF7D84E0), Color(0xFF6A72D8)]) : null,
                        boxShadow: active ? [BoxShadow(color: AppColors.accent.withOpacity(0.4), blurRadius: 6, offset: const Offset(0, 2))] : null,
                      ),
                      child: Column(children: [
                        Text(e.value['store_name'] ?? 'Location', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: active ? Colors.white : AppColors.textMuted)),
                        Text(e.value['city'] ?? '', style: TextStyle(fontSize: 9, color: active ? Colors.white70 : AppColors.textHint, fontWeight: FontWeight.w500)),
                      ]),
                    ),
                  ),
                );
              }),
            ]),
          ),
          const SizedBox(height: 16),
        ],

        const Text('NAME · ADDRESS · PHONE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textMuted, letterSpacing: 0.04)),
        const SizedBox(height: 10),

        if (_locations.isNotEmpty) ...[
          _napField('BUSINESS NAME', (_locations[_locTab]['store_name'] ?? '—') as String),
          const SizedBox(height: 12),
          _napField('ADDRESS', (_locations[_locTab]['address'] ?? '—') as String),
          const SizedBox(height: 12),
          _editField('PHONE', _phoneCtrl),
          const SizedBox(height: 12),
          _editField('WEBSITE', _websiteCtrl),
          const SizedBox(height: 16),
        ],

        // GBP status
        GestureDetector(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ConnectGBPScreen())),
          child: NeuCard(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
            borderRadius: 16, blurRadius: 11, offset: 5,
            child: Row(children: [
              NeuCard(padding: const EdgeInsets.all(10), borderRadius: 11, blurRadius: 6, offset: 3,
                  child: const Icon(Icons.link_rounded, size: 14, color: AppColors.accent)),
              const SizedBox(width: 11),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Google Business Profile', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.textMid)),
                Text(
                  _locations.isNotEmpty && _locations[_locTab]['gbp_location_id'] != null
                      ? 'Connected · synced' : 'Not connected · tap to connect',
                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600,
                    color: _locations.isNotEmpty && _locations[_locTab]['gbp_location_id'] != null ? AppColors.green : AppColors.textFaint),
                ),
              ])),
              const Icon(Icons.chevron_right_rounded, color: AppColors.textHint),
            ]),
          ),
        ),
        const SizedBox(height: 12),

        // Plan & billing.
        //
        // PlanScreen existed but nothing in the app navigated to it, so it was
        // unreachable: which is why it went on offering Starter at 799 and Pro
        // at 1999, two repricings out of date, without anyone reporting it.
        GestureDetector(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PlanScreen())),
          child: NeuCard(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
            borderRadius: 16, blurRadius: 11, offset: 5,
            child: Row(children: [
              NeuCard(padding: const EdgeInsets.all(10), borderRadius: 11, blurRadius: 6, offset: 3,
                  child: const Icon(Icons.workspace_premium_rounded, size: 14, color: AppColors.accent)),
              const SizedBox(width: 11),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Plan & billing', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.textMid)),
                Text(
                  context.watch<AppProvider>().planName.isEmpty
                      ? 'Compare plans · upgrade'
                      : 'Your usage · compare plans',
                  style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: AppColors.textFaint),
                ),
              ])),
              const Icon(Icons.chevron_right_rounded, color: AppColors.textHint),
            ]),
          ),
        ),
        const SizedBox(height: 12),

        // Purchases & invoices
        GestureDetector(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PurchasesScreen())),
          child: NeuCard(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
            borderRadius: 16, blurRadius: 11, offset: 5,
            child: Row(children: [
              NeuCard(padding: const EdgeInsets.all(10), borderRadius: 11, blurRadius: 6, offset: 3,
                  child: const Icon(Icons.receipt_long_rounded, size: 14, color: AppColors.accent)),
              const SizedBox(width: 11),
              const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Purchases & Invoices', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.textMid)),
                Text('Billing history · raise a dispute',
                    style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: AppColors.textFaint)),
              ])),
              const Icon(Icons.chevron_right_rounded, color: AppColors.textHint),
            ]),
          ),
        ),
        const SizedBox(height: 20),

        NeuButton(
          label: _saving ? 'Saving…' : 'Save changes',
          loading: _saving,
          onTap: () async {
            if (_locations.isEmpty) return;
            setState(() => _saving = true);
            try {
              await ApiService.patch('/locations/${_locations[_locTab]['id']}', {
                'phone': _phoneCtrl.text.trim(),
                'website': _websiteCtrl.text.trim(),
              });
              await _load();
            } catch (_) {}
            setState(() => _saving = false);
          },
        ),
      ]),
    );
  }

  Widget _napField(String label, String value) {
    return NeuInset(
      borderRadius: 14, padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: AppColors.textHint)),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textMid)),
      ]),
    );
  }

  Widget _editField(String label, TextEditingController ctrl) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      FieldLabel(label),
      NeuTextField(hint: label.toLowerCase(), controller: ctrl),
    ]);
  }
}

/// One account-level number.
class _AccountMetric extends StatelessWidget {
  final String value;
  final String label;

  const _AccountMetric({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(children: [
        Text(value,
            maxLines: 1,
            style: const TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w800,
                color: AppColors.textDark,
                height: 1,
                letterSpacing: -1.2)),
        const SizedBox(height: 6),
        Text(label,
            style: const TextStyle(
                fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textMuted)),
      ]),
    );
  }
}

class _AccountDivider extends StatelessWidget {
  const _AccountDivider();

  @override
  Widget build(BuildContext context) =>
      Container(width: 1, color: AppColors.border, margin: const EdgeInsets.symmetric(vertical: 2));
}
