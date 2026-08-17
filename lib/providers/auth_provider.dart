import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';

class AuthProvider extends ChangeNotifier {
  Map<String, dynamic>? _user;
  Map<String, dynamic>? _tenant;
  bool _loading = true;

  Map<String, dynamic>? get user => _user;
  Map<String, dynamic>? get tenant => _tenant;
  bool get loading => _loading;
  bool get isLoggedIn => _user != null;
  String get userName => _user?['name'] ?? 'User';
  String get userInitial => (userName.isNotEmpty ? userName[0] : 'U').toUpperCase();
  String get tenantName => _tenant?['business_name'] ?? 'Your Business';
  String get planType => _tenant?['plan_type'] ?? 'free';

  /// True for a new signup that has never subscribed.
  ///
  /// The free tier grants nothing - no managed location, no review funnel, no
  /// insights - so a tenant sitting on it is not "on a small plan", they have
  /// not actually started yet. Everything gated behind this exists to make
  /// that visible rather than leaving them looking at an empty dashboard with
  /// no indication why.
  bool get needsPlan => planType == 'free';
  String get userEmail => _user?['email'] ?? '';

  /// Null for a plan with no fixed term - Enterprise is quote-only, and a
  /// trial or comped account may carry no end date at all. Absence here is
  /// not a loading state; the UI must not read a missing date as "expiring
  /// soon".
  DateTime? get planValidUntil {
    final raw = _tenant?['plan_valid_until'] as String?;
    if (raw == null) return null;
    return DateTime.tryParse(raw);
  }

  /// Negative once the term has passed. Whole days, so "renews tomorrow"
  /// does not flicker to "today" and back as the clock ticks past midnight
  /// mid-session.
  int? get planDaysRemaining {
    final until = planValidUntil;
    if (until == null) return null;
    final today = DateTime.now();
    final untilDate = DateTime(until.year, until.month, until.day);
    final todayDate = DateTime(today.year, today.month, today.day);
    return untilDate.difference(todayDate).inDays;
  }

  Future<void> init() async {
    // Tokens last an hour, so an app left open overnight wakes up rejected.
    // Signing out on the first 401 sends the user to the login screen instead
    // of leaving them tapping buttons that quietly do nothing.
    ApiService.onUnauthorized = () {
      if (_user != null) logout();
    };

    final token = await ApiService.loadToken();
    if (token != null) {
      _user = await ApiService.loadUser();
      try {
        _tenant = await ApiService.getTenant();
      } catch (_) {}
    }
    _loading = false;
    notifyListeners();
  }

  Future<String?> login(String email, String password) async {
    try {
      final r = await ApiService.login(email, password);
      await ApiService.saveToken(r['access_token']);
      _user = r['user'] as Map<String, dynamic>;
      await ApiService.saveUser(_user!);
      _tenant = await ApiService.getTenant();
      notifyListeners();
      return null; // success
    } on ApiException catch (e) {
      return e.message;
    }
  }

  Future<String?> register(String name, String email, String password) async {
    try {
      final r = await ApiService.register(name, email, password);
      await ApiService.saveToken(r['access_token']);
      _user = r['user'] as Map<String, dynamic>;
      await ApiService.saveUser(_user!);
      _tenant = await ApiService.getTenant();
      notifyListeners();
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  /// Takes a session issued by Firebase sign-in, which arrives already
  /// exchanged for a LocalApex token rather than through email and password.
  Future<void> adoptSession(String token, Map<String, dynamic> user) async {
    await ApiService.saveToken(token);
    _user = user;
    await ApiService.saveUser(user);
    try {
      _tenant = await ApiService.getTenant();
    } catch (_) {
      // A brand new account may have no tenant details yet; the dashboard
      // loads them again on open.
    }
    notifyListeners();
  }

  Future<void> logout() async {
    await AuthService.signOut();
    await ApiService.clearToken();
    _user = null;
    _tenant = null;
    notifyListeners();
  }

  void setTenant(Map<String, dynamic> t) {
    _tenant = t;
    notifyListeners();
  }
}
