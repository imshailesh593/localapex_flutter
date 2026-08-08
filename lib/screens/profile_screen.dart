import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme/app_theme.dart';
import '../widgets/neu_widgets.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import 'connect_gbp_screen.dart';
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
    setState(() => _loading = false);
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
