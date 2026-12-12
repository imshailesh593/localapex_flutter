import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:purchases_ui_flutter/purchases_ui_flutter.dart';

/// App Store and Google Play subscriptions, through RevenueCat.
///
/// Both stores require their own billing for a subscription sold inside the
/// app, so this replaces the Razorpay checkout the app used to open. The
/// website keeps Razorpay.
///
/// Who owns a purchase: RevenueCat is logged in with the tenant's id, not the
/// user's, so a plan bought on one team member's phone covers the whole
/// business.
///
/// What decides access: the LocalApex backend, never this class. After a
/// purchase the app asks the backend to sync (POST /billing/store/sync); the
/// backend reads RevenueCat itself and sets the tenant's plan, and renewals,
/// cancellations and refunds reach it through RevenueCat's webhook. The
/// entitlement checks here only drive what the screen shows.
///
/// Plans map to RevenueCat entitlements `localapex_starter`,
/// `localapex_growth` and `localapex_pro`, each with a monthly and a yearly
/// product. Each plan has an offering of the same name, presented with a
/// RevenueCat Paywall designed in the dashboard.
class SubscriptionService {
  SubscriptionService._();

  /// Public SDK keys, safe to ship in an app. Passed at build time:
  ///   --dart-define=REVENUECAT_APPLE_KEY=appl_...
  ///   --dart-define=REVENUECAT_GOOGLE_KEY=goog_...
  static const _appleKey = String.fromEnvironment('REVENUECAT_APPLE_KEY');
  static const _googleKey = String.fromEnvironment('REVENUECAT_GOOGLE_KEY');

  /// RevenueCat's Test Store: purchases that work without any store set up.
  /// Debug and profile builds only - RevenueCat refuses test keys in a store
  /// release, so a release build without real keys has purchases switched off
  /// rather than broken.
  static const _testStoreKey = 'test_buPTaguixYTrGsesCodNhWuDtSV';

  /// Store plans, best first. Enterprise is sold by the sales team, not here.
  static const storeTiers = ['pro', 'growth', 'starter'];

  static bool _configured = false;

  /// Whether purchases can be offered at all on this build and device.
  static bool get available => _configured;

  /// Called when RevenueCat reports a change on this device (a purchase, a
  /// restore, a renewal noticed on launch); AuthProvider uses it to have the
  /// backend re-read the subscription.
  static VoidCallback? onSubscriptionChanged;

  static String? _apiKey() {
    final platformKey = Platform.isIOS
        ? _appleKey
        : Platform.isAndroid
        ? _googleKey
        : '';
    if (platformKey.isNotEmpty) return platformKey;
    return kReleaseMode ? null : _testStoreKey;
  }

  static Future<void> init() async {
    if (_configured || kIsWeb || !(Platform.isIOS || Platform.isAndroid)) {
      return;
    }
    final key = _apiKey();
    if (key == null) {
      debugPrint('RevenueCat: no API key for this release build; purchases off.');
      return;
    }
    try {
      await Purchases.setLogLevel(kDebugMode ? LogLevel.debug : LogLevel.warn);
      await Purchases.configure(PurchasesConfiguration(key));
      _configured = true;
      Purchases.addCustomerInfoUpdateListener((info) {
        // A customer who has never bought anything has nothing to sync.
        if (info.entitlements.all.isNotEmpty) onSubscriptionChanged?.call();
      });
    } catch (e) {
      debugPrint('RevenueCat configure failed: $e');
    }
  }

  /// Ties purchases on this device to the tenant. Never blocks sign-in.
  static Future<void> logIn(String? tenantId) async {
    if (!_configured || tenantId == null || tenantId.isEmpty) return;
    try {
      await Purchases.logIn(tenantId);
    } catch (e) {
      debugPrint('RevenueCat logIn failed: $e');
    }
  }

  static Future<void> logOut() async {
    if (!_configured) return;
    try {
      // logOut throws for an anonymous user, which is what a signed-out app is.
      if (!await Purchases.isAnonymous) await Purchases.logOut();
    } catch (e) {
      debugPrint('RevenueCat logOut failed: $e');
    }
  }

  /// The best plan this device's store account is entitled to, or null.
  /// Display only; the backend decides what the tenant can use.
  static Future<String?> activeStoreTier() async {
    if (!_configured) return null;
    final info = await Purchases.getCustomerInfo();
    final active = info.entitlements.active;
    for (final tier in storeTiers) {
      if (active.containsKey('localapex_$tier') || active.containsKey(tier)) {
        return tier;
      }
    }
    return null;
  }

  static Future<Offering?> _offeringFor(String tier) async {
    final offerings = await Purchases.getOfferings();
    return offerings.all['localapex_$tier'] ??
        offerings.all[tier] ??
        // The offering RevenueCat's setup wizard creates holds the Pro products.
        (tier == 'pro' ? offerings.current : null);
  }

  /// Monthly and yearly store prices per plan, as the store will charge them
  /// (its currency, its formatting). Empty when purchases are off or the store
  /// cannot be reached, in which case the plan cards simply show no price.
  static Future<Map<String, StorePrices>> storePrices() async {
    if (!_configured) return {};
    try {
      final offerings = await Purchases.getOfferings();
      final out = <String, StorePrices>{};
      for (final tier in storeTiers) {
        final o = offerings.all['localapex_$tier'] ??
            offerings.all[tier] ??
            (tier == 'pro' ? offerings.current : null);
        if (o == null) continue;
        final m = o.monthly?.storeProduct;
        final y = o.annual?.storeProduct;
        if (m == null && y == null) continue;
        int? savePct;
        if (m != null && y != null && m.price > 0) {
          savePct = ((1 - y.price / (m.price * 12)) * 100).round();
          if (savePct <= 0) savePct = null;
        }
        out[tier] = StorePrices(
          monthly: m?.priceString,
          yearly: y?.priceString,
          yearlySavingsPct: savePct,
        );
      }
      return out;
    } catch (e) {
      debugPrint('RevenueCat offerings failed: $e');
      return {};
    }
  }

  /// Shows the RevenueCat Paywall for one plan. True when something was bought
  /// or restored, after which the caller should sync with the backend.
  static Future<bool> presentPaywall(String tier) async {
    if (!_configured) {
      throw const SubscriptionException('In-app purchases are not available on this device.');
    }
    final Offering? offering;
    try {
      offering = await _offeringFor(tier);
    } on PlatformException catch (e) {
      throw SubscriptionException(_message(e));
    }
    if (offering == null) {
      throw const SubscriptionException('This plan is not available in the app yet.');
    }
    final result = await RevenueCatUI.presentPaywall(
      offering: offering,
      displayCloseButton: true,
    );
    return result == PaywallResult.purchased || result == PaywallResult.restored;
  }

  /// Manage, cancel, restore or request a refund, in RevenueCat's own UI.
  static Future<void> presentCustomerCenter() async {
    if (!_configured) return;
    await RevenueCatUI.presentCustomerCenter();
  }

  /// Required by Apple for any app selling subscriptions.
  static Future<bool> restore() async {
    if (!_configured) return false;
    try {
      final info = await Purchases.restorePurchases();
      return info.entitlements.active.isNotEmpty;
    } on PlatformException catch (e) {
      throw SubscriptionException(_message(e));
    }
  }

  static String _message(PlatformException e) {
    final code = PurchasesErrorHelper.getErrorCode(e);
    switch (code) {
      case PurchasesErrorCode.networkError:
        return 'No connection to the store. Check your internet and try again.';
      case PurchasesErrorCode.storeProblemError:
        return 'The store is having a problem right now. Please try again shortly.';
      case PurchasesErrorCode.purchaseNotAllowedError:
        return 'Purchases are not allowed on this device.';
      case PurchasesErrorCode.configurationError:
        return 'In-app purchases are not set up correctly yet.';
      default:
        return e.message ?? 'Something went wrong with the store.';
    }
  }
}

class StorePrices {
  final String? monthly;
  final String? yearly;

  /// How much cheaper a year is than twelve months, when it is.
  final int? yearlySavingsPct;

  const StorePrices({this.monthly, this.yearly, this.yearlySavingsPct});
}

class SubscriptionException implements Exception {
  final String message;
  const SubscriptionException(this.message);
  @override
  String toString() => message;
}
