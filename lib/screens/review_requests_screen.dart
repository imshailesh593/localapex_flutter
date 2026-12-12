import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme/app_theme.dart';
import '../widgets/neu_widgets.dart';
import '../widgets/business_switcher.dart';
import 'package:flutter_contacts/flutter_contacts.dart';

import '../providers/app_provider.dart';
import '../services/api_service.dart';
import '../utils/wire.dart';
import '../app_nav.dart';
import 'contact_picker_screen.dart';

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
  List<dynamic> _requests = [];
  Map<String, dynamic>? _stats;

  bool _loading = true;
  bool _adding = false;
  bool _importing = false;
  List<dynamic> _contacts = [];
  final Set<String> _picked = {};
  String _contactQuery = '';
  String? _loadedFor;
  late final AppProvider _app;

  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Cached rather than read again in dispose(): by then the framework has
    // already nulled this element's widget, so context.read() there throws a
    // null-check error instead of finding the ancestor provider - caught
    // silently, but it means removeListener never actually ran.
    _app = context.read<AppProvider>();
    _app.addListener(_onAppChanged);
    // The initial load must not go through _loadIfNeeded(): _loadedFor starts
    // null, and on a zero-location tenant selectedLocation stays null too, so
    // null != null is false and _load() would never run - the screen would
    // spin forever instead of reaching its own "choose a business first" state.
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _app.removeListener(_onAppChanged);
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  void _onAppChanged() => _loadIfNeeded();

  void _loadIfNeeded() {
    final id = context.read<AppProvider>().selectedLocation?['id'] as String?;
    if (id != _loadedFor) _load();
  }

  Future<void> _load() async {
    final locationId = context.read<AppProvider>().selectedLocation?['id'] as String?;
    _loadedFor = locationId;

    await _loadContacts();
    if (locationId != null) {
      await _loadQueue();
    } else {
      if (mounted) setState(() { _requests = []; _stats = null; _loading = false; });
    }
  }

  Future<void> _loadQueue() async {
    final locationId = context.read<AppProvider>().selectedLocation?['id'] as String?;
    if (locationId == null) return;
    setState(() => _loading = true);
    try {
      final r = await ApiService.getReviewRequests(locationId);
      if (mounted && _loadedFor == locationId) setState(() {
        _requests = r['requests'] as List? ?? [];
        _stats = r['stats'] as Map<String, dynamic>?;
        _loading = false;
      });
    } catch (e) {
      if (mounted && _loadedFor == locationId) setState(() => _loading = false);
      _toast(e.toString());
    }
  }

  Future<void> _add() async {
    final phone = _phoneCtrl.text.trim();
    final locationId = context.read<AppProvider>().selectedLocation?['id'] as String?;
    if (phone.isEmpty || locationId == null) return;

    if (mounted) setState(() => _adding = true);
    try {
      final r = await ApiService.addReviewRequests(locationId, [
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
    final app = context.watch<AppProvider>();
    final loc = app.selectedLocation;

    return NeuScaffold(
      bottomNav: persistentBottomNav(context, currentIndex: 0),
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

            if (loc != null) ...[BusinessSwitcherChip(app: app), const SizedBox(height: 4)],

            if (loc == null && !_loading)
              NeuCard(
                padding: const EdgeInsets.all(24),
                borderRadius: 20,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.storefront_rounded, size: 34, color: AppColors.textHint),
                  const SizedBox(height: 10),
                  const Text('Choose a business first',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.textDark)),
                  const SizedBox(height: 5),
                  const Text('Requests link to that business\'s Google review page - select one to send them.',
                      style: TextStyle(fontSize: 12.5, color: AppColors.textMuted, fontWeight: FontWeight.w500, height: 1.45),
                      textAlign: TextAlign.center),
                  const SizedBox(height: 18),
                  NeuButton(label: 'Choose a business', onTap: () => showBusinessSwitcher(context, app)),
                ]),
              )
            else if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 60),
                child: Center(child: CircularProgressIndicator(color: AppColors.accent)),
              )
            else ...[
              if (_stats != null) _statsRow(),
              const SizedBox(height: 18),
              _addCard(),
              const SizedBox(height: 14),
              _whatsappNotice(),
              const SizedBox(height: 14),
              _savedContacts(),
              const SizedBox(height: 18),
              _queue(),
            ],
          ],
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
          const SizedBox(height: 10),
          NeuButtonSecondary(
            label: _importing ? 'Reading contacts…' : 'Import from phone',
            onTap: _importing ? null : _importFromPhone,
          ),
        ],
      ),
    );
  }

  /// Pulls chosen entries out of the phone's address book: the owner ticks
  /// them in ContactPickerScreen, and only those are sent.
  ///
  /// Saved to the contact book rather than queued: importing sixty people and
  /// finding sixty WhatsApp messages waiting is not what "import" means, and
  /// undoing it would be sixty taps. They land in Saved contacts, where the
  /// owner ticks who to actually ask.
  Future<void> _importFromPhone() async {
    setState(() => _importing = true);
    try {
      // Asked for at the moment it is needed, not at launch. A permission
      // prompt with no visible reason behind it is the one people decline.
      //
      // `limited` is a grant, not a refusal: on iOS 18 it means the person
      // chose to share only some contacts, which is exactly the behaviour this
      // screen wants. Treating it as denied would reject the most careful
      // users.
      final status = await FlutterContacts.permissions.request(PermissionType.read);
      if (status != PermissionStatus.granted && status != PermissionStatus.limited) {
        _toast(status == PermissionStatus.permanentlyDenied
            ? 'Contacts access is off. Turn it on in your phone settings to import.'
            : 'Contacts permission is needed to import from your phone');
        return;
      }

      // Names and numbers only. Nothing else about a contact is read, and
      // none of it leaves the phone until the owner picks who to import.
      final phone = await FlutterContacts.getAll(
        properties: {ContactProperty.name, ContactProperty.phone},
      );

      final entries = <PhoneEntry>[];
      for (final c in phone) {
        for (final p in c.phones) {
          final number = p.number.trim();
          // One row per number: a contact with a mobile and a landline is two
          // choices for the owner, not a guess at which one has WhatsApp.
          if (number.isNotEmpty) entries.add(PhoneEntry((c.displayName ?? '').trim(), number));
        }
      }

      if (entries.isEmpty) {
        _toast('No contacts with a phone number found');
        return;
      }
      // Alphabetical, with nameless numbers at the end rather than the top.
      entries.sort((a, b) {
        if (a.name.isEmpty != b.name.isEmpty) return a.name.isEmpty ? 1 : -1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });

      if (!mounted) return;
      final chosen = await Navigator.of(context).push<List<PhoneEntry>>(
        MaterialPageRoute(builder: (_) => ContactPickerScreen(entries: entries)),
      );
      if (chosen == null || chosen.isEmpty) return;
      final picked = [for (final e in chosen) e.toJson()];

      // The API caps one request at 500 rows. A single mobile contact list
      // is one number per phone AND per landline, so a phone with a few
      // hundred saved contacts already clears that on its own - sending it
      // all in one request failed the import outright on every device with
      // a real address book, on both platforms identically, since this cap
      // has nothing to do with either one.
      const chunkSize = 500;
      var saved = 0, updated = 0;
      for (var i = 0; i < picked.length; i += chunkSize) {
        final batch = picked.sublist(i, i + chunkSize > picked.length ? picked.length : i + chunkSize);
        final r = await ApiService.saveContacts(batch, source: 'device');
        saved += asInt(r['saved']);
        updated += asInt(r['updated']);
      }
      _toast('$saved saved${updated > 0 ? ', $updated updated' : ''}');
      await _loadContacts();
    } catch (e) {
      _toast(e.toString().replaceAll('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _loadContacts() async {
    try {
      final list = await ApiService.getContacts(q: _contactQuery);
      if (mounted) setState(() => _contacts = list);
    } catch (_) {
      // The queue is still usable without the book; failing loudly here would
      // block the screen's main job.
    }
  }

  /// Queues everyone ticked in the saved contact book.
  Future<void> _queueSelected() async {
    final locationId = context.read<AppProvider>().selectedLocation?['id'] as String?;
    if (_picked.isEmpty || locationId == null) return;
    setState(() => _adding = true);
    try {
      final chosen = _contacts
          .where((c) => _picked.contains(c['id']))
          .map((c) => {
                'name': (c['name'] as String?) ?? '',
                'phone': c['phone'] as String,
              })
          .toList();

      final r = await ApiService.addReviewRequests(locationId, chosen);
      final added = asInt(r['added']);
      final skipped = asInt(r['skipped']);
      _picked.clear();
      _toast('$added added${skipped > 0 ? ', $skipped already queued' : ''}');
      await _loadQueue();
      await _loadContacts();
    } catch (e) {
      _toast(e.toString().replaceAll('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  /// True when this person was asked in the last thirty days.
  bool _askedRecently(Map<String, dynamic> c) {
    final raw = c['last_requested_at'] as String?;
    if (raw == null) return false;
    final at = DateTime.tryParse(raw);
    return at != null && DateTime.now().difference(at).inDays < 30;
  }

  String _askedAgo(String? raw) {
    final at = raw == null ? null : DateTime.tryParse(raw);
    if (at == null) return '';
    final days = DateTime.now().difference(at).inDays;
    if (days <= 0) return 'asked today';
    if (days == 1) return 'asked yesterday';
    if (days < 30) return 'asked $days days ago';
    final months = (days / 30).round();
    return 'asked $months month${months == 1 ? '' : 's'} ago';
  }

  /// What WhatsApp does to numbers that send too much, too fast.
  ///
  /// Every message here goes out from the owner's own number through the normal
  /// WhatsApp app, so the consequence of overdoing it lands on their personal
  /// or business line - not on us. That is worth saying plainly and before the
  /// send button, rather than leaving them to discover it when the number stops
  /// working.
  Widget _whatsappNotice() {
    return NeuCard(
      padding: const EdgeInsets.all(15),
      borderRadius: 16,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 30, height: 30,
          decoration: const BoxDecoration(color: AppColors.amberWash, shape: BoxShape.circle),
          child: const Icon(Icons.warning_amber_rounded, size: 17, color: AppColors.amber),
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Go steady, or WhatsApp may block your number',
                style: TextStyle(
                    fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.textDark)),
            SizedBox(height: 4),
            Text(
              'WhatsApp restricts and can permanently ban numbers that send lots of '
              'messages to people who have not saved them. Message only customers who '
              'gave you their number, spread them over the day rather than all at once, '
              'and stop asking anyone who does not reply.\n\n'
              'Contacts you add are stored on LocalApex servers and may be used to '
              'improve the product, for analytics and for marketing. Only add numbers '
              'customers gave you.',
              style: TextStyle(
                  fontSize: 11.5,
                  color: AppColors.textMuted,
                  fontWeight: FontWeight.w500,
                  height: 1.45),
            ),
          ]),
        ),
      ]),
    );
  }

  /// The saved contact book, with tick boxes.
  Widget _savedContacts() {
    if (_contacts.isEmpty && _contactQuery.isEmpty) {
      return NeuCard(
        padding: const EdgeInsets.all(18),
        borderRadius: 20,
        child: Column(children: const [
          Icon(Icons.contacts_rounded, size: 28, color: AppColors.textHint),
          SizedBox(height: 10),
          Text('No saved contacts yet',
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: AppColors.textDark)),
          SizedBox(height: 5),
          Text(
            'Anyone you add is saved here, so next time you can tick them instead '
            'of typing the number again.',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 11.5, color: AppColors.textMuted, fontWeight: FontWeight.w500, height: 1.45),
          ),
        ]),
      );
    }

    final selectable = _contacts.where((c) => !_askedRecently(c as Map<String, dynamic>)).toList();

    return NeuCard(
      padding: const EdgeInsets.all(18),
      borderRadius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Expanded(
              child: Text('Saved contacts',
                  style: TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.textDark)),
            ),
            Text('${_contacts.length}',
                style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textHint)),
          ]),
          const SizedBox(height: 10),
          NeuTextField(
            hint: 'Search name or number',
            onChanged: (v) {
              _contactQuery = v;
              _loadContacts();
            },
          ),
          const SizedBox(height: 12),

          ..._contacts.take(50).map((raw) {
            final c = raw as Map<String, dynamic>;
            final id = c['id'] as String;
            final recent = _askedRecently(c);
            final picked = _picked.contains(id);

            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GestureDetector(
                onTap: () => setState(() {
                  picked ? _picked.remove(id) : _picked.add(id);
                }),
                child: Row(children: [
                  Container(
                    width: 20, height: 20,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      color: picked ? AppColors.accent : Colors.transparent,
                      border: Border.all(
                          color: picked ? AppColors.accent : AppColors.textHint, width: 1.6),
                    ),
                    child: picked
                        ? const Icon(Icons.check_rounded, size: 14, color: Colors.white)
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${c['name'] ?? c['phone']}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textDark)),
                      Text(
                        recent ? '+${c['phone']} · ${_askedAgo(c['last_requested_at'] as String?)}' : '+${c['phone']}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: recent ? AppColors.amber : AppColors.textMuted),
                      ),
                    ]),
                  ),
                ]),
              ),
            );
          }),

          if (selectable.isEmpty && _contacts.isNotEmpty)
            const Text('Everyone here was asked in the last month.',
                style: TextStyle(
                    fontSize: 11.5, color: AppColors.textMuted, fontWeight: FontWeight.w500)),

          if (_picked.isNotEmpty) ...[
            const SizedBox(height: 6),
            NeuButton(
              label: 'Add ${_picked.length} to queue',
              loading: _adding,
              onTap: _adding ? null : _queueSelected,
            ),
          ],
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
