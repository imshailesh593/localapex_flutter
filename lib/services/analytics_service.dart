import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Firebase Analytics and Crashlytics, tied to the signed-in user.
///
/// Both are off in debug builds, like Crashlytics already was, so testing on a
/// dev machine never lands in the dashboards. The user id is our own account
/// id (a UUID), never an email or phone number. No advertising id is
/// collected: that is switched off in Info.plist and AndroidManifest.xml.
///
/// Every call swallows its own errors. Analytics must never break a sign-in
/// or a purchase.
class AnalyticsService {
  static final _analytics = FirebaseAnalytics.instance;
  static final _crashlytics = FirebaseCrashlytics.instance;

  static Future<void> init() async {
    await _safe(() => _analytics.setAnalyticsCollectionEnabled(!kDebugMode));
  }

  /// This install's Analytics id, for RevenueCat's Google Analytics link.
  static Future<String?> instanceId() => _analytics.appInstanceId;

  /// Called whenever a session starts or the business details reload.
  static Future<void> identify(Map<String, dynamic>? user, Map<String, dynamic>? tenant) async {
    final userId = user?['id']?.toString();
    if (userId == null || userId.isEmpty) return;
    final tenantId = (tenant?['id'] ?? user?['tenant_id'])?.toString() ?? '';
    final plan = tenant?['plan_type']?.toString() ?? 'free';
    final role = user?['role']?.toString() ?? '';

    await _safe(() => _crashlytics.setUserIdentifier(userId));
    await _safe(() => _crashlytics.setCustomKey('tenant_id', tenantId));
    await _safe(() => _crashlytics.setCustomKey('plan', plan));
    await _safe(() => _crashlytics.setCustomKey('role', role));

    await _safe(() => _analytics.setUserId(id: userId));
    await _safe(() => _analytics.setUserProperty(name: 'plan', value: plan));
    await _safe(() => _analytics.setUserProperty(name: 'role', value: role.isEmpty ? null : role));
  }

  /// On sign-out and account deletion, so the next person on this phone is
  /// not reported as the last one.
  static Future<void> clear() async {
    await _safe(() => _crashlytics.setUserIdentifier(''));
    await _safe(() => _crashlytics.setCustomKey('tenant_id', ''));
    await _safe(() => _analytics.setUserId(id: null));
    await _safe(() => _analytics.setUserProperty(name: 'plan', value: null));
    await _safe(() => _analytics.setUserProperty(name: 'role', value: null));
  }

  /// [method]: phone, google, apple or email.
  static Future<void> logLogin(String method) =>
      _safe(() => _analytics.logLogin(loginMethod: method));

  static Future<void> logSignUp(String method) =>
      _safe(() => _analytics.logSignUp(signUpMethod: method));

  static Future<void> logScreen(String name) =>
      _safe(() => _analytics.logScreenView(screenName: name, screenClass: name));

  static Future<void> logPaywallShown(String tier) =>
      _safe(() => _analytics.logEvent(name: 'paywall_shown', parameters: {'tier': tier}));

  /// Purchased or restored through the store paywall. The store's own
  /// in_app_purchase event carries the price; this one carries our tier.
  static Future<void> logSubscribed(String tier) =>
      _safe(() => _analytics.logEvent(name: 'subscribed', parameters: {'tier': tier}));

  /// Logs the deletion, then drops the analytics id and anything still queued
  /// on this phone, so nothing more is tied to the deleted account.
  static Future<void> logAccountDeleted() async {
    await _safe(() => _analytics.logEvent(name: 'account_deleted'));
    await _safe(() => _analytics.resetAnalyticsData());
  }

  static Future<void> _safe(Future<void> Function() f) async {
    try {
      await f();
    } catch (_) {}
  }
}

/// Logs a screen_view for every page pushed onto the navigator.
///
/// Firebase's own FirebaseAnalyticsObserver names screens from
/// RouteSettings.name, and none of this app's routes are named, so it would
/// log nothing. This reads the name of the screen widget the route built
/// instead: the first widget below the route whose type ends in "Screen".
/// Builds made with --obfuscate would scramble those names.
class ScreenObserver extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => _report(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (newRoute != null) _report(newRoute);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute != null) _report(previousRoute);
  }

  void _report(Route<dynamic> route) {
    if (route is! PageRoute) return;
    // The page is built after the push, so look once the frame is done.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final name = route.settings.name ?? _screenName(route);
      if (name != null) AnalyticsService.logScreen(name);
    });
  }

  static String? _screenName(ModalRoute<dynamic> route) {
    final context = route.subtreeContext;
    if (context == null) return null;
    // The screen sits a few levels under the route's own wrappers; the cap
    // keeps a page with no *Screen widget from walking its whole tree.
    const maxDepth = 40;
    String? found;
    void visit(Element e, int depth) {
      if (found != null || depth > maxDepth) return;
      final type = e.widget.runtimeType.toString();
      if (type.endsWith('Screen')) {
        found = type;
        return;
      }
      e.visitChildren((c) => visit(c, depth + 1));
    }
    context.visitChildElements((c) => visit(c, 0));
    return found;
  }
}
