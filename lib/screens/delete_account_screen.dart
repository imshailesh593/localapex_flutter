import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../services/analytics_service.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../services/subscription_service.dart';
import '../theme/app_theme.dart';
import '../widgets/neu_widgets.dart';

/// Deleting the account from inside the app, as App Store guideline 5.1.1(v)
/// requires of any app that lets people create one.
///
/// Says what will happen before it happens: the last owner of a business
/// deletes the whole business, anyone else removes only themselves, and a
/// subscription bought through Apple or Google keeps billing until it is
/// cancelled there, because deleting the account cannot stop it.
class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  final _confirmCtrl = TextEditingController();
  Map<String, dynamic>? _preview;
  String? _loadError;
  String? _error;
  bool _deleting = false;

  @override
  void initState() {
    super.initState();
    _confirmCtrl.addListener(() => setState(() {}));
    _loadPreview();
  }

  @override
  void dispose() {
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadPreview() async {
    try {
      final p = await ApiService.getAccountDeletionPreview();
      if (mounted) setState(() => _preview = p);
    } catch (e) {
      if (mounted) setState(() => _loadError = e.toString().replaceAll('Exception: ', ''));
    }
  }

  bool get _confirmed => _confirmCtrl.text.trim() == 'DELETE';

  Future<void> _delete() async {
    if (!_confirmed || _deleting) return;
    setState(() {
      _deleting = true;
      _error = null;
    });
    final auth = context.read<AuthProvider>();

    // Apple asks apps with Sign in with Apple to revoke its tokens when the
    // account goes. That needs the Apple sheet once more; backing out of it
    // stops here with nothing deleted.
    if (!await AuthService.revokeAppleBeforeDeletion()) {
      if (mounted) setState(() => _deleting = false);
      return;
    }

    try {
      await ApiService.deleteAccount();
      await AnalyticsService.logAccountDeleted();
    } on ApiException catch (e) {
      if (mounted) setState(() { _deleting = false; _error = e.message; });
      return;
    } catch (e) {
      if (mounted) setState(() { _deleting = false; _error = e.toString().replaceAll('Exception: ', ''); });
      return;
    }

    if (mounted) {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.base,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Account deleted',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.textDark)),
          content: Text(
            _storeName != null
                ? 'Your account has been deleted. Remember to cancel your subscription in $_storeName, or it will keep renewing.'
                : 'Your account has been deleted.',
            style: const TextStyle(fontSize: 13, color: AppColors.textMuted, height: 1.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      );
    }
    // The root widget swaps to the sign-in flow once the session is gone.
    if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    await auth.logout();
  }

  String? get _storeName => switch (_preview?['store_subscription']) {
        'app_store' => 'the App Store',
        'play_store' => 'Google Play',
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    final p = _preview;
    final deletesBusiness = p?['deletes_business'] == true;
    final business = (p?['business_name'] as String?) ?? 'your business';
    final others = (p?['other_members'] as num?)?.toInt() ?? 0;

    return Scaffold(
      backgroundColor: AppColors.base,
      appBar: AppBar(
        backgroundColor: AppColors.base,
        elevation: 0,
        foregroundColor: AppColors.textDark,
        title: const Text('Delete account',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        child: _loadError != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(_loadError!, textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.textMuted)),
                ),
              )
            : p == null
                ? const Center(child: CircularProgressIndicator(color: AppColors.accent))
                : ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                    children: [
                      Text(
                        deletesBusiness
                            ? 'This permanently deletes $business and everything in it.'
                            : 'This permanently deletes your account. $business stays as it is for the rest of the team.',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.textDark, height: 1.4),
                      ),
                      const SizedBox(height: 12),
                      if (deletesBusiness) ...[
                        const _Bullet('Every location, review, post, contact, report and upload'),
                        const _Bullet('Your Google Business Profile connection (your listing on Google is not affected)'),
                        if (others > 0)
                          _Bullet('Access for $others other team member${others == 1 ? '' : 's'}'),
                        const _Bullet('Any website subscription, which is cancelled so you are not charged again'),
                      ] else ...[
                        const _Bullet('Your name, email, phone number and sign-in'),
                        const _Bullet('Your notification settings and devices'),
                      ],
                      const SizedBox(height: 8),
                      const Text(
                        'Invoices are kept, as tax law requires. This cannot be undone.',
                        style: TextStyle(fontSize: 12.5, color: AppColors.textMuted, height: 1.5),
                      ),
                      if (_storeName != null) ...[
                        const SizedBox(height: 18),
                        NeuCard(
                          padding: const EdgeInsets.all(14),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(
                              'Your plan is billed by $_storeName',
                              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: AppColors.amber),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Deleting your account does not cancel it. Cancel it in $_storeName first, or it will keep renewing.',
                              style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted, height: 1.5),
                            ),
                            if (SubscriptionService.available) ...[
                              const SizedBox(height: 10),
                              NeuButton(
                                label: 'Manage subscription',
                                onTap: () => SubscriptionService.presentCustomerCenter(),
                              ),
                            ],
                          ]),
                        ),
                      ],
                      const SizedBox(height: 22),
                      const FieldLabel('TYPE DELETE TO CONFIRM'),
                      NeuTextField(hint: 'DELETE', controller: _confirmCtrl),
                      if (_error != null) ...[
                        const SizedBox(height: 10),
                        Text(_error!, style: const TextStyle(fontSize: 12.5, color: AppColors.red, fontWeight: FontWeight.w600)),
                      ],
                      const SizedBox(height: 18),
                      NeuButton(
                        label: _deleting ? 'Deleting…' : 'Delete permanently',
                        loading: _deleting,
                        onTap: _confirmed && !_deleting ? _delete : null,
                      ),
                    ],
                  ),
      ),
    );
  }
}

class _Bullet extends StatelessWidget {
  final String text;
  const _Bullet(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(
          padding: EdgeInsets.only(top: 2),
          child: Icon(Icons.remove_circle_outline_rounded, size: 14, color: AppColors.red),
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 12.5, color: AppColors.textSub, height: 1.4))),
      ]),
    );
  }
}
