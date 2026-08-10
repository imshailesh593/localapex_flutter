import 'package:flutter/material.dart';
import '../services/api_service.dart';

class AppProvider extends ChangeNotifier {
  List<dynamic> _locations = [];
  Map<String, dynamic>? _reviewStats;
  Map<String, dynamic>? _report;
  Map<String, dynamic>? _allowance;
  bool _loadingDashboard = false;
  String? _selectedLocationId;

  List<dynamic> get locations => _locations;
  Map<String, dynamic>? get reviewStats => _reviewStats;
  Map<String, dynamic>? get report => _report;
  bool get loadingDashboard => _loadingDashboard;

  /// Locations the plan actually covers. Everything else is imported but held
  /// back, so the owner can see what they would get by upgrading.
  List<dynamic> get managedLocations =>
      _locations.where((l) => l['is_managed'] != false).toList();

  List<dynamic> get lockedLocations =>
      _locations.where((l) => l['is_managed'] == false).toList();

  int get locationLimit => (_allowance?['limit'] as int?) ?? 0;
  int get locationsUsed => (_allowance?['used'] as int?) ?? managedLocations.length;
  String get planName => (_allowance?['plan'] as String?) ?? '';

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
    // Insights belong to one listing, so switching business invalidates them.
    // Clearing before the refetch stops the previous shop's numbers sitting
    // under the new shop's name while the request is in flight.
    _insights = null;
    _keywords = null;
    notifyListeners();
    loadInsights();
  }

  Map<String, dynamic>? _insights;
  Map<String, dynamic>? get insights => _insights;

  Map<String, dynamic>? _keywords;
  Map<String, dynamic>? get keywords => _keywords;

  /// The share of people who found this business without already knowing it.
  /// Growing this is what the product is for, so it is the headline figure.
  int get discoveryPct => (_keywords?['split']?['discovery_pct'] as int?) ?? 0;

  /// Google's own view of the listing: views, searches, calls, directions.
  ///
  /// Only meaningful for a location linked to a Google listing, so an unlinked
  /// one clears rather than showing zeros that look like bad performance.
  Future<void> loadInsights() async {
    final loc = selectedLocation;
    if (loc == null || loc['gbp_location_id'] == null) {
      _insights = null;
      _keywords = null;
      notifyListeners();
      return;
    }

    try {
      final r = await ApiService.getGbpInsights(loc['id'] as String, days: 30);
      _insights = (r['summary'] as Map<String, dynamic>?) ?? {};
    } catch (_) {
      _insights = null;
    }

    _keywords = await ApiService.getSearchKeywords(loc['id'] as String);
    notifyListeners();
  }

  dynamic get primaryLocation => _locations.isNotEmpty ? _locations.first : null;

  /// Whether any location is linked to a Google listing. Nothing the product
  /// promises works until this is true, so the dashboard prompts for it.
  bool get hasGbpConnected =>
      _locations.any((l) => l['gbp_location_id'] != null);

  Future<void> loadDashboard() async {
    if (_loadingDashboard) return;
    _loadingDashboard = true;
    notifyListeners();
    try {
      final results = await Future.wait([
        ApiService.getLocations(),
        ApiService.getReviewStats(),
        ApiService.getOverviewReport(),
        ApiService.getLocationAllowance(),
      ]);
      _locations = results[0] as List;
      _reviewStats = results[1] as Map<String, dynamic>;
      _report = results[2] as Map<String, dynamic>;
      _allowance = results[3] as Map<String, dynamic>?;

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
    _loadingDashboard = false;
    notifyListeners();

    // After the selection settles, so it fetches for the right business.
    await loadInsights();
  }

  /// Replaces the managed set. Returns null on success, or the server's reason.
  Future<String?> setManagedLocations(List<String> ids) async {
    try {
      _allowance = await ApiService.setManagedLocations(ids);
      await loadDashboard();
      return null;
    } catch (e) {
      return e.toString().replaceAll('Exception: ', '');
    }
  }

  Future<void> refresh() => loadDashboard();
}
