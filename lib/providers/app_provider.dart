import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../utils/wire.dart';

class AppProvider extends ChangeNotifier {
  List<dynamic> _locations = [];
  Map<String, dynamic>? _reviewStats;
  Map<String, dynamic>? _report;
  Map<String, dynamic>? _allowance;
  bool _loadingDashboard = false;
  String? _selectedLocationId;
  int _unreadNotifications = 0;

  /// Goes up each time someone signs in. An answer to a question asked in an
  /// earlier session is dropped, however late it arrives.
  int _session = 0;

  /// Forgets everything about the last account. Called as Home opens for a
  /// session, before anything is drawn, so whoever signs in next on this phone
  /// never sees the previous person's business.
  void startSession() {
    _session++;
    _locations = [];
    _reviewStats = null;
    _report = null;
    _allowance = null;
    _loadingDashboard = false;
    _selectedLocationId = null;
    _unreadNotifications = 0;
    _insights = null;
    _keywords = null;
    _overview = {};
    _trackers = null;
    _positions.clear();
    _business = null;
    _audit = null;
  }

  List<dynamic> get locations => _locations;

  /// Puts businesses in place without the network, for widget tests.
  @visibleForTesting
  void debugSeed(List<dynamic> locations, [Map<String, dynamic>? allowance]) {
    _locations = locations;
    _allowance = allowance;
    notifyListeners();
  }
  Map<String, dynamic>? get reviewStats => _reviewStats;
  Map<String, dynamic>? get report => _report;
  bool get loadingDashboard => _loadingDashboard;
  int get unreadNotifications => _unreadNotifications;

  /// Locations the plan actually covers. Everything else is imported but held
  /// back, so the owner can see what they would get by upgrading.
  List<dynamic> get managedLocations =>
      _locations.where((l) => l['is_managed'] != false).toList();

  List<dynamic> get lockedLocations =>
      _locations.where((l) => l['is_managed'] == false).toList();

  int get locationLimit => (_allowance?['limit'] as int?) ?? 0;
  int get locationsUsed => (_allowance?['used'] as int?) ?? managedLocations.length;
  String get planName => (_allowance?['plan'] as String?) ?? '';
  bool hasFeature(String key) => _allowance?['features']?[key] == true;

  /// Whether the choice of managed businesses has already been confirmed.
  ///
  /// It is one-way: after confirming, the set can only grow, and only by
  /// upgrading. The picker uses this to warn before the first commit rather
  /// than after it, since the owner cannot undo it themselves.
  bool get locationsLocked => _allowance?['locked'] == true;

  /// The plans table uses 9999 to mean "no limit". Showing that verbatim gives
  /// an Enterprise owner "14/9999", which reads as a quota rather than as the
  /// unlimited plan they are paying for.
  static const int _unlimitedSentinel = 9999;
  bool get hasUnlimitedLocations => locationLimit >= _unlimitedSentinel;

  /// True when the owner has more listings than the plan covers, which is the
  /// moment to ask them to choose rather than picking for them.
  bool get needsLocationChoice => lockedLocations.isNotEmpty;

  /// The business every screen reports on.
  ///
  /// The dashboard used to show a list of every location with aggregate totals
  /// across all of them, which tells the owner of fourteen shops nothing about
  /// any one of them. One business is in focus at a time instead.
  String? get selectedLocationId => _selectedLocationId;

  dynamic get selectedLocation {
    final managed = managedLocations;
    if (managed.isEmpty) return null;
    return managed.firstWhere(
      (l) => l['id'] == _selectedLocationId,
      orElse: () => managed.first,
    );
  }

  void selectLocation(String? id) {
    if (_selectedLocationId == id) return;
    _selectedLocationId = id;
    // Insights and the audit score belong to one listing, so switching
    // business invalidates them. Clearing before the refetch stops the
    // previous shop's numbers sitting under the new shop's name while the
    // request is in flight.
    _insights = null;
    _keywords = null;
    _audit = null;
    _business = null;
    notifyListeners();
    loadInsights();
    loadAudit();
    loadBusiness();
    loadRanks();
  }

  Map<String, dynamic>? _insights;
  Map<String, dynamic>? get insights => _insights;

  Map<String, dynamic>? _keywords;
  Map<String, dynamic>? get keywords => _keywords;

  /// Visibility rows from /locations/overview, keyed by location id.
  Map<String, dynamic> _overview = {};

  /// The visibility figures for the business currently in focus.
  Map<String, dynamic>? get selectedOverview {
    final id = selectedLocation?['id'] as String?;
    return id == null ? null : _overview[id] as Map<String, dynamic>?;
  }

  /// Visibility figures for one specific business, regardless of which is
  /// currently in focus - what a screen showing every managed business at
  /// once needs, without firing a separate request per business.
  Map<String, dynamic>? overviewFor(String locationId) =>
      _overview[locationId] as Map<String, dynamic>?;

  /// Where this business comes up in local results, or null when nothing is
  /// tracking it. Null and "ranked badly" are different answers, and an owner
  /// shown a confident "#0" would rightly stop trusting the rest of the screen.
  int? get selectedRank {
    final v = selectedOverview?['rank_position'];
    return v is num ? v.toInt() : null;
  }

  String? get selectedRankKeyword => selectedOverview?['rank_keyword'] as String?;

  /// Share of reviews that have been answered. Zero reviews means there is
  /// nothing to answer, which is not the same as ignoring customers.
  int? get selectedResponseRate {
    final o = selectedOverview;
    if (o == null) return null;
    final total = asInt(o['total_reviews']);
    if (total == 0) return null;
    return asInt(o['response_rate']);
  }

  /// Drafted actions waiting on the owner, across every business - not just
  /// the one in focus, the same way the "reviews awaiting a reply" figure is
  /// account-wide rather than scoped to the selected business.
  int get totalPendingSuggestions => _overview.values
      .fold<int>(0, (sum, o) => sum + asInt((o as Map<String, dynamic>)['pending_suggestions']));

  /// The share of people who found this business without already knowing it.
  /// Growing this is what the product is for, so it is the headline figure.
  int get discoveryPct => (_keywords?['split']?['discovery_pct'] as int?) ?? 0;

  /// Google's own view of the listing: views, searches, calls, directions.
  ///
  /// Only meaningful for a location linked to a Google listing, so an unlinked
  /// one clears rather than showing zeros that look like bad performance.
  Future<void> loadInsights() async {
    final session = _session;
    final loc = selectedLocation;
    if (loc == null || loc['gbp_location_id'] == null) {
      _insights = null;
      _keywords = null;
      notifyListeners();
      return;
    }

    try {
      final r = await ApiService.getGbpInsights(loc['id'] as String, days: 30);
      if (session != _session) return;
      _insights = (r['summary'] as Map<String, dynamic>?) ?? {};
    } catch (_) {
      if (session != _session) return;
      _insights = null;
    }

    final keywords = await ApiService.getSearchKeywords(loc['id'] as String);
    if (session != _session) return;
    _keywords = keywords;
    notifyListeners();
  }

  // ---- Rank tracking --------------------------------------------------------

  List<Map<String, dynamic>>? _trackers;
  final Map<String, List<int?>> _positions = {};

  /// Keywords tracked for the business in focus, or null before the first
  /// answer. Null and "none" need different screens.
  List<Map<String, dynamic>>? get trackers {
    final id = selectedLocation?['id'];
    return _trackers?.where((t) => t['location_id'] == id).toList();
  }

  /// Keywords across every business, which is what the plan's limit counts.
  int get trackerCount => _trackers?.length ?? 0;
  int get trackerLimit => asInt(_allowance?['limits']?['rank_keywords']);

  /// One keyword's positions, oldest first. Null marks a check that did not
  /// find the business in the first 20 results.
  List<int?> positionsFor(String trackerId) => _positions[trackerId] ?? const [];

  static int? latestPosition(Map<String, dynamic> tracker) {
    final v = (tracker['latest_rank'] as Map?)?['rank_position'];
    return v == null ? null : asInt(v);
  }

  Future<void> loadRanks() async {
    final session = _session;
    try {
      final rows = await ApiService.getRankTrackers();
      if (session != _session) return;
      _trackers = [for (final t in rows) Map<String, dynamic>.from(t as Map)];
    } catch (_) {
      if (session != _session) return;
      // Keep what is on screen. A failed refresh must not read as "no keywords".
      _trackers ??= [];
    }
    notifyListeners();
    await Future.wait([for (final t in trackers ?? const []) loadPositions(t['id'] as String)]);
  }

  Future<void> loadPositions(String trackerId) async {
    final session = _session;
    try {
      final rows = await ApiService.getRankHistory(trackerId);
      if (session != _session) return;
      // Checked more than once in a day, only the last one is a stop on the route.
      final byDay = <String, int?>{};
      for (final r in rows.reversed) {
        final day = '${r['checked_at']}'.split('T').first;
        byDay.remove(day);
        byDay[day] = r['rank_position'] == null ? null : asInt(r['rank_position']);
      }
      final all = byDay.values.toList();
      _positions[trackerId] = all.length > 8 ? all.sublist(all.length - 8) : all;
      notifyListeners();
    } catch (_) {}
  }

  // ---- Business details ------------------------------------------------------

  Map<String, dynamic>? _business;

  /// Name, logo, services, address and phone printed on this business's graphics.
  Map<String, dynamic>? get business {
    final b = _business;
    return b != null && b['location_id'] == selectedLocation?['id'] ? b : null;
  }

  void setBusiness(Map<String, dynamic> profile) {
    if (profile['location_id'] != selectedLocation?['id']) return;
    _business = profile;
    notifyListeners();
  }

  Future<void> loadBusiness() async {
    final session = _session;
    final id = selectedLocation?['id'] as String?;
    if (id == null) return;
    try {
      final profile = await ApiService.getBusinessProfile(id);
      if (session != _session) return;
      setBusiness(profile);
    } catch (_) {}
  }

  Map<String, dynamic>? _audit;
  Map<String, dynamic>? get audit => _audit;

  /// How complete and healthy the selected listing looks to Google - the
  /// same score BusinessAuditScreen shows, kept centrally so the dashboard
  /// can surface it without a second screen-owned copy of the request.
  Future<void> loadAudit() async {
    final session = _session;
    final loc = selectedLocation;
    if (loc == null) {
      _audit = null;
      notifyListeners();
      return;
    }
    try {
      final audit = await ApiService.getSeoAudit(loc['id'] as String);
      if (session != _session) return;
      _audit = audit;
    } catch (_) {
      if (session != _session) return;
      _audit = null;
    }
    notifyListeners();
  }

  /// Whether any location is linked to a Google listing. Nothing the product
  /// promises works until this is true, so the dashboard prompts for it.
  bool get hasGbpConnected =>
      _locations.any((l) => l['gbp_location_id'] != null);

  Future<void> loadDashboard() async {
    final session = _session;
    if (_loadingDashboard) return;
    _loadingDashboard = true;
    notifyListeners();
    try {
      final results = await Future.wait([
        ApiService.getLocations(),
        ApiService.getReviewStats(),
        ApiService.getOverviewReport(),
        ApiService.getLocationAllowance(),
        ApiService.getLocationsOverview(),
      ]);
      if (session != _session) return;
      _locations = results[0] as List;
      _reviewStats = results[1] as Map<String, dynamic>;
      _report = results[2] as Map<String, dynamic>;
      _allowance = results[3] as Map<String, dynamic>?;

      // Keyed on arrival so every screen can look up one business in constant
      // time instead of scanning the list on each rebuild.
      _overview = {
        for (final row in (results[4] as List))
          if (row is Map && row['id'] != null)
            row['id'] as String: Map<String, dynamic>.from(row),
      };

      // A selection can outlive the location it points at, if the business was
      // unmanaged on another device or dropped from the plan. Fall back rather
      // than leaving every screen reporting on nothing.
      final managed = managedLocations;
      if (managed.isEmpty) {
        _selectedLocationId = null;
      } else if (!managed.any((l) => l['id'] == _selectedLocationId)) {
        _selectedLocationId = managed.first['id'] as String?;
      }
    } catch (_) {}
    if (session != _session) return;
    _loadingDashboard = false;
    notifyListeners();

    // After the selection settles, so both fetch for the right business.
    await Future.wait([loadInsights(), loadAudit(), loadUnreadCount(), loadRanks(), loadBusiness()]);
  }

  /// After a reply: the count of reviews still waiting, and nothing else.
  Future<void> refreshReviewStats() async {
    final session = _session;
    try {
      final stats = await ApiService.getReviewStats();
      if (session != _session) return;
      _reviewStats = stats;
      notifyListeners();
    } catch (_) {}
  }

  /// The bell badge on Home - kept separate from loadDashboard's own fields
  /// so the inbox screen can refresh just this after marking something read,
  /// instead of re-fetching locations/insights/audit to update one number.
  Future<void> loadUnreadCount() async {
    final session = _session;
    try {
      final items = await ApiService.getNotifications();
      if (session != _session) return;
      _unreadNotifications = items.where((n) => n is Map && n['is_read'] != true).length;
      notifyListeners();
    } catch (_) {}
  }

  /// Replaces the managed set. Throws the caught ApiException on failure -
  /// deliberately not swallowed to a plain String here, since the caller
  /// needs the real status code to tell a plan-limit error (402, gets an
  /// Upgrade button) apart from anything else.
  Future<void> setManagedLocations(List<String> ids) async {
    final session = _session;
    final allowance = await ApiService.setManagedLocations(ids);
    if (session != _session) return;
    _allowance = allowance;
    await loadDashboard();
  }

  Future<void> refresh() => loadDashboard();
}
