import 'package:flutter/material.dart';
import '../services/api_service.dart';

class AppProvider extends ChangeNotifier {
  List<dynamic> _locations = [];
  Map<String, dynamic>? _reviewStats;
  Map<String, dynamic>? _report;
  bool _loadingDashboard = false;

  List<dynamic> get locations => _locations;
  Map<String, dynamic>? get reviewStats => _reviewStats;
  Map<String, dynamic>? get report => _report;
  bool get loadingDashboard => _loadingDashboard;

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
      ]);
      _locations = results[0] as List;
      _reviewStats = results[1] as Map<String, dynamic>;
      _report = results[2] as Map<String, dynamic>;
    } catch (_) {}
    _loadingDashboard = false;
    notifyListeners();
  }

  Future<void> refresh() => loadDashboard();
}
