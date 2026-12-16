import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import '../services/analytics_service.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../services/install_referrer_service.dart';
import '../services/integrity_service.dart';
import '../services/subscription_service.dart';

class AuthProvider extends ChangeNotifier {
  Map<String, dynamic>? _user;
  Map<String, dynamic>? _tenant;
  bool _loading = true;

  /// True from sign-up until the setup steps are finished.
  ///
  /// The Google connection completes in the browser and comes back through a
  /// link (see main.dart's _onLink), possibly long after sign-up if the owner
  /// looked around first. This is how that handler knows to carry on with the
  /// setup steps instead of only saying "Google connected".
  bool onboardingInProgress = false;

  /// Set when an account is created, taken once by the dashboard, which
  /// welcomes the person and then offers to connect Google.
  bool _justSignedUp = false;

  bool takeJustSignedUp() {
    final was = _justSignedUp;
    _justSignedUp = false;
    return was;
  }

  /// Before notifyListeners: that is what builds the dashboard.
  void _startOnboarding() {
    _justSignedUp = true;
    onboardingInProgress = true;
  }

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
    SubscriptionService.onSubscriptionChanged = () {
      if (isLoggedIn) syncStorePlan();
    };

    final token = await ApiService.loadToken();
    if (token != null) {
      _user = await ApiService.loadUser();
      try {
        _tenant = await ApiService.getTenant();
      } catch (_) {}
      _afterSignIn(token);
    }
    _loading = false;
    notifyListeners();

    // Fired whenever Firebase rotates the device's push token (reinstall,
    // token expiry) - re-sent to the backend so FcmToken never goes stale.
    // Only relevant to an already-signed-in session; a rotation before login
    // has nothing to attach the token to.
    FirebaseMessaging.instance.onTokenRefresh.listen((newToken) {
      if (isLoggedIn) ApiService.saveFcmToken(newToken).catchError((_) {});
    });
  }

  /// Push registration is a nice-to-have alongside login, never a blocker -
  /// a device without notification permission, or a simulator with no FCM
  /// support, should still be able to sign in normally.
  Future<void> _registerFcmToken() async {
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) await ApiService.saveFcmToken(token);
    } catch (_) {}
  }

  /// Everything a new session sets off that the person does not need to wait
  /// for. The store login alone can take seconds, and these used to run one by
  /// one before the app opened. Buying is safe meanwhile: the plan screen makes
  /// sure the store knows the business before it sells anything.
  void _afterSignIn(String token, {Future<void> Function()? log}) {
    unawaited(SubscriptionService.logIn(_tenantId));
    unawaited(AnalyticsService.identify(_user, _tenant).then((_) => log?.call()));
    unawaited(_registerFcmToken());
    unawaited(IntegrityService.checkAndReport(token));
  }

  /// Anything that is not an answer from the server: no signal, a timeout.
  /// Uncaught, it left the button saying "Signing in…" for good.
  static const offlineMessage = 'We could not reach LocalApex. Check your internet and try again.';

  Future<String?> login(String email, String password) async {
    try {
      final r = await ApiService.login(email, password);
      await ApiService.saveToken(r['access_token']);
      _user = r['user'] as Map<String, dynamic>;
      await ApiService.saveUser(_user!);
      _tenant = await ApiService.getTenant();
      _afterSignIn(r['access_token'], log: () => AnalyticsService.logLogin('email'));
      notifyListeners();
      return null; // success
    } on ApiException catch (e) {
      return e.isUnauthorized ? 'That email or password is not right. Check both and try again.' : e.message;
    } catch (_) {
      return offlineMessage;
    }
  }

  Future<String?> register(String name, String email, String password) async {
    try {
      final referrer = await InstallReferrerService.fetch();
      final r = await ApiService.register(name, email, password, installReferrer: referrer);
      await ApiService.saveToken(r['access_token']);
      _user = r['user'] as Map<String, dynamic>;
      await ApiService.saveUser(_user!);
      _tenant = await ApiService.getTenant();
      _afterSignIn(r['access_token'], log: () => AnalyticsService.logSignUp('email'));
      _startOnboarding();
      notifyListeners();
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (_) {
      return offlineMessage;
    }
  }

  /// Takes a session issued by Firebase sign-in, which arrives already
  /// exchanged for a LocalApex token rather than through email and password.
  ///
  /// [method] is phone, google or apple; [isNewUser] picks sign_up over login.
  Future<void> adoptSession(String token, Map<String, dynamic> user,
      {String? method, bool isNewUser = false}) async {
    await ApiService.saveToken(token);
    _user = user;
    await ApiService.saveUser(user);
    try {
      _tenant = await ApiService.getTenant();
    } catch (_) {
      // A brand new account may have no tenant details yet; the dashboard
      // loads them again on open.
    }
    _afterSignIn(token, log: method == null
        ? null
        : () => isNewUser ? AnalyticsService.logSignUp(method) : AnalyticsService.logLogin(method));
    if (isNewUser) _startOnboarding();
    notifyListeners();
  }

  /// RevenueCat's app user id: the business, so one purchase covers the team.
  String? get _tenantId =>
      (_tenant?['id'] ?? _user?['tenant_id'])?.toString();

  /// Whose billing the plan is on: razorpay, app_store, play_store, or null.
  String? get billingProvider => _tenant?['billing_provider'] as String?;

  bool get billedByStore =>
      billingProvider == 'app_store' || billingProvider == 'play_store';

  /// After a purchase or restore: the backend reads the subscription from
  /// RevenueCat and sets the plan or adds the credits; this then picks up the
  /// result. False when the server could not confirm it yet.
  Future<bool> syncStorePlan() async {
    try {
      await ApiService.syncStoreSubscription();
      _tenant = await ApiService.getTenant();
      AnalyticsService.identify(_user, _tenant);
      notifyListeners();
      return true;
    } catch (_) {
      // The webhook delivers the same result shortly.
      return false;
    }
  }

  Future<void> logout() async {
    await SubscriptionService.logOut();
    await AnalyticsService.clear();
    await AuthService.signOut();
    await ApiService.clearToken();
    _user = null;
    _tenant = null;
    _justSignedUp = false;
    onboardingInProgress = false;
    notifyListeners();
  }

  void setTenant(Map<String, dynamic> t) {
    _tenant = t;
    AnalyticsService.identify(_user, _tenant);
    notifyListeners();
  }
}
