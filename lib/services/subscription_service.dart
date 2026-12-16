import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'analytics_service.dart';

/// Plans and credit packs sold through the App Store and Google Play, with
/// RevenueCat between the app and the two stores. The website keeps Razorpay.
///
/// Who owns a purchase: RevenueCat is logged in with the tenant's id, not the
/// user's, so a plan bought on one team member's phone covers the whole
/// business.
///
/// What decides access: the LocalApex backend, never this class. After a
/// purchase the app asks the backend to sync (POST /billing/store/sync); the
/// backend reads RevenueCat itself and sets the plan or adds the credits, and
/// renewals, cancellations and refunds reach it through RevenueCat's webhook.
///
/// What has to exist in RevenueCat (tool/revenuecat_setup.py creates it):
///  - entitlements localapex_starter, localapex_growth, localapex_pro
///  - an offering of the same name for each, with a monthly and a yearly package
///  - an offering localapex_packs, whose packages are named after the packs'
///    keys on the server, such as graphic_pack_10
class SubscriptionService {
  SubscriptionService._();

  /// Public SDK keys, safe to ship in an app. tool/release.sh passes them in
  /// and refuses to build without them.
  static const _appleKey = String.fromEnvironment('REVENUECAT_APPLE_KEY');
  static const _googleKey = String.fromEnvironment('REVENUECAT_GOOGLE_KEY');

  /// RevenueCat's Test Store: purchases that work without any store set up.
  /// Debug and profile builds only. RevenueCat refuses test keys in a store
  /// release, so a release build without real keys has purchases switched off
  /// rather than broken.
  static const _testStoreKey = 'test_buPTaguixYTrGsesCodNhWuDtSV';

  /// Plans the stores sell, smallest first. Enterprise is not one of them.
  static const tiers = ['starter', 'growth', 'pro'];

  static const termsUrl = 'https://localapex.online/terms';
  static const privacyUrl = 'https://localapex.online/privacy';

  static bool _configured = false;
  static String? _tenantId;
  static StoreCatalog? _catalog;
  static Future<StoreCatalog>? _loading;

  /// A pretend store for tests and the browser preview.
  @visibleForTesting
  static FakeStore? fake;

  /// Whether purchases can be offered at all on this build and device.
  static bool get available => fake != null || _configured;

  static bool get isApple => defaultTargetPlatform == TargetPlatform.iOS;

  /// The billing_provider the server records for a plan bought on this phone.
  static String get thisStore => isApple ? 'app_store' : 'play_store';

  static String storeName(String? provider) => provider == 'app_store' ? 'the App Store' : 'Google Play';

  /// Called when RevenueCat reports a change on this device (a purchase, a
  /// restore, a renewal noticed on launch); AuthProvider uses it to have the
  /// backend re-read the subscription.
  static VoidCallback? onSubscriptionChanged;

  static Future<void> init() async {
    if (_configured || kIsWeb) return;
    final platformKey = switch (defaultTargetPlatform) {
      TargetPlatform.iOS => _appleKey,
      TargetPlatform.android => _googleKey,
      _ => null,
    };
    if (platformKey == null) return;
    final key = platformKey.isNotEmpty ? platformKey : (kReleaseMode ? null : _testStoreKey);
    if (key == null) {
      debugPrint('RevenueCat: no API key for this release build; purchases off.');
      return;
    }
    try {
      await Purchases.setLogLevel(kDebugMode ? LogLevel.info : LogLevel.warn);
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

  /// Ties purchases on this device to the tenant. Never blocks sign-in: if it
  /// fails here, [_requireAccount] tries again before anything is sold.
  static Future<void> logIn(String? tenantId) async {
    _tenantId = (tenantId ?? '').isEmpty ? null : tenantId;
    if (!_configured || _tenantId == null) return;
    try {
      await Purchases.logIn(_tenantId!);
      await _linkAnalytics();
    } catch (e) {
      debugPrint('RevenueCat logIn failed: $e');
    }
  }

  static Future<void> logOut() async {
    _tenantId = null;
    if (!_configured) return;
    try {
      // logOut throws for an anonymous user, which is what a signed-out app is.
      if (!await Purchases.isAnonymous) await Purchases.logOut();
    } catch (e) {
      debugPrint('RevenueCat logOut failed: $e');
    }
  }

  /// Lets RevenueCat report purchases, renewals and cancellations to Google
  /// Analytics against this phone. After logIn, because the id is kept on
  /// whichever customer is logged in. Never worth failing a sign-in or a sale.
  static Future<void> _linkAnalytics() async {
    try {
      final id = await AnalyticsService.instanceId().timeout(const Duration(seconds: 3));
      if (id != null && id.isNotEmpty) await Purchases.setFirebaseAppInstanceId(id);
    } catch (e) {
      debugPrint('RevenueCat analytics link failed: $e');
    }
  }

  /// Nothing may be bought by an account we cannot name: the money would be
  /// taken and no business would get the plan.
  static Future<void> _requireAccount() async {
    final id = _tenantId;
    if (id == null) throw const SubscriptionException('Please sign in again, then try once more.');
    if (await Purchases.appUserID != id) {
      await Purchases.logIn(id);
      await _linkAnalytics();
    }
  }

  // ── What is for sale ───────────────────────────────────────────────────────

  /// Everything the store on this phone sells, at the price it will charge, in
  /// the buyer's own currency. Throws when the store cannot be reached.
  static Future<StoreCatalog> catalog({bool refresh = false}) {
    if (fake != null) return Future.value(_catalog = fake!.catalog);
    if (_catalog != null && !refresh) return Future.value(_catalog);
    return _loading ??= _loadCatalog().whenComplete(() => _loading = null);
  }

  static Future<StoreCatalog> _loadCatalog() async {
    if (!_configured) return const StoreCatalog({}, {});
    try {
      final all = (await Purchases.getOfferings()).all;
      StoreOffer? offer(Package? p) => p == null
          ? null
          : StoreOffer(
              price: p.storeProduct.priceString,
              amount: p.storeProduct.price,
              perMonth: p.storeProduct.pricePerMonthString,
              package: p,
            );
      return _catalog = StoreCatalog({
        for (final tier in tiers)
          if (all['localapex_$tier'] case final o?)
            if (o.monthly != null || o.annual != null)
              tier: StorePlan(monthly: offer(o.monthly), yearly: offer(o.annual)),
      }, {
        for (final p in all['localapex_packs']?.availablePackages ?? const <Package>[]) p.identifier: offer(p)!,
      });
    } on PlatformException catch (e) {
      throw SubscriptionException(_message(e));
    }
  }

  /// The last prices loaded, for places that mention one in passing.
  static StoreCatalog? get known => _catalog;

  /// The store subscription this business has, or null when there is none or
  /// the store cannot say. Display only; the server decides access.
  static Future<OwnedPlan?> owned() async {
    if (fake != null) return fake!.owned;
    if (!_configured) return null;
    try {
      final active = (await Purchases.getCustomerInfo()).entitlements.active;
      for (final tier in tiers.reversed) {
        if (active['localapex_$tier'] case final e?) return OwnedPlan(tier, yearly: _isYearly(e), renews: e.willRenew);
      }
    } catch (_) {}
    return null;
  }

  static bool _isYearly(EntitlementInfo e) => (e.productPlanIdentifier ?? e.productIdentifier).contains('year');

  // ── Buying ─────────────────────────────────────────────────────────────────

  /// Opens Apple's or Google's own payment sheet for [tier].
  static Future<PurchaseOutcome> buyPlan(String tier, {required bool yearly}) async {
    final plan = _catalog?.plans[tier];
    final offer = yearly ? plan?.yearly : plan?.monthly;
    if (offer == null) throw const SubscriptionException('This plan is not available in the app yet.');
    if (fake != null) return fake!.buy(tier);

    return _buy(() async {
      final change = _replacing(await Purchases.getCustomerInfo(), tier, yearly: yearly);
      final PurchaseResult result;
      try {
        result = await Purchases.purchase(PurchaseParams.package(offer.package!, productChangeInfo: change));
      } on TypeError {
        // Google reports a change that starts later without a transaction,
        // which the SDK (12.2) fails to read. The change itself went through.
        if (change?.replacementMode == StoreReplacementMode.deferred) return PurchaseOutcome.startsLater;
        rethrow;
      }
      // A smaller plan, or Apple switching between monthly and yearly, starts
      // when the period already paid for runs out.
      return result.customerInfo.entitlements.active.containsKey('localapex_$tier')
          ? PurchaseOutcome.done
          : PurchaseOutcome.startsLater;
    });
  }

  /// Buys one credit pack. The server adds the credits when it next syncs.
  static Future<PurchaseOutcome> buyPack(String key) async {
    final offer = _catalog?.packs[key];
    if (offer == null) throw const SubscriptionException('This pack is not available in the app yet.');
    if (fake != null) return fake!.buy(key);
    return _buy(() async {
      await Purchases.purchase(PurchaseParams.package(offer.package!));
      return PurchaseOutcome.done;
    });
  }

  static Future<PurchaseOutcome> _buy(Future<PurchaseOutcome> Function() purchase) async {
    if (!_configured) {
      throw const SubscriptionException('Purchases are not available on this phone.');
    }
    try {
      await _requireAccount();
      return await purchase();
    } on PlatformException catch (e) {
      switch (PurchasesErrorHelper.getErrorCode(e)) {
        case PurchasesErrorCode.purchaseCancelledError:
          return PurchaseOutcome.cancelled;
        // UPI and cash payments in Google Play, and Ask to Buy on iPhone, can
        // take minutes or days to clear.
        case PurchasesErrorCode.paymentPendingError:
          return PurchaseOutcome.pending;
        default:
          throw SubscriptionException(_message(e));
      }
    }
  }

  /// Google Play charges for two plans at once unless it is told which one the
  /// new plan replaces. Apple works that out from the subscription group and
  /// ignores this.
  static StoreProductChangeInfo? _replacing(CustomerInfo info, String tier, {required bool yearly}) {
    if (isApple) return null;
    for (final old in tiers.reversed) {
      final e = info.entitlements.active['localapex_$old'];
      if (e == null || e.store != Store.playStore) continue;
      return StoreProductChangeInfo(
        e.productIdentifier.split(':').first,
        replacementMode: replacementFor(
          from: old,
          fromYearly: _isYearly(e),
          to: tier,
          toYearly: yearly,
        ),
      );
    }
    return null;
  }

  /// A bigger plan starts now and the buyer pays only the difference. Google
  /// allows that only within the same billing period, so a bigger plan on the
  /// other period, or a move to yearly, starts now at full price with unused
  /// days carried over. Anything smaller waits until the paid period ends.
  @visibleForTesting
  static StoreReplacementMode replacementFor(
      {required String from, required bool fromYearly, required String to, required bool toYearly}) {
    final step = tiers.indexOf(to).compareTo(tiers.indexOf(from));
    if (step > 0 && fromYearly == toYearly) return StoreReplacementMode.chargeProratedPrice;
    if (step > 0 || (step == 0 && toYearly)) return StoreReplacementMode.chargeFullPrice;
    return StoreReplacementMode.deferred;
  }

  /// Required by Apple for any app selling subscriptions. True when there was
  /// something to restore.
  static Future<bool> restore() async {
    if (fake != null) return false;
    if (!_configured) return false;
    try {
      await _requireAccount();
      final info = await Purchases.restorePurchases();
      return info.entitlements.active.isNotEmpty;
    } on PlatformException catch (e) {
      throw SubscriptionException(_message(e));
    }
  }

  /// Opens the store's own page for changing or cancelling the subscription.
  static Future<void> manage() async {
    String? url;
    if (_configured) {
      try {
        url = (await Purchases.getCustomerInfo()).managementURL;
      } catch (_) {}
    }
    url ??= isApple
        ? 'https://apps.apple.com/account/subscriptions'
        : 'https://play.google.com/store/account/subscriptions?package=in.mavericinfotech.localapex';
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  /// Feeds RevenueCat's "how many people who saw the plans bought one" chart.
  static Future<void> paywallSeen(String? tier) async {
    if (!_configured) return;
    try {
      await Purchases.trackCustomPaywallImpression(
          params: CustomPaywallImpressionParams(paywallId: 'plans${tier == null ? '' : '_$tier'}'));
    } catch (_) {}
  }

  static String _message(PlatformException e) => switch (PurchasesErrorHelper.getErrorCode(e)) {
        PurchasesErrorCode.networkError ||
        PurchasesErrorCode.offlineConnectionError =>
          'No connection to the store. Check your internet and try again.',
        PurchasesErrorCode.storeProblemError => 'The store is having a problem right now. Please try again shortly.',
        PurchasesErrorCode.purchaseNotAllowedError => 'Purchases are switched off on this phone.',
        PurchasesErrorCode.productAlreadyPurchasedError =>
          'You already pay for this plan. Tap “Restore purchases” to bring it back.',
        PurchasesErrorCode.receiptAlreadyInUseError =>
          'This store account already pays for another LocalApex business.',
        PurchasesErrorCode.productNotAvailableForPurchaseError ||
        PurchasesErrorCode.configurationError =>
          'Plans are not available in the app yet. Please try again later.',
        _ => 'The store could not complete this. Please try again.',
      };
}

enum PurchaseOutcome {
  /// Paid, and the plan or pack is theirs now.
  done,

  /// Agreed, but it starts when the period already paid for ends.
  startsLater,

  /// The store is still waiting for the money.
  pending,

  /// They closed the payment sheet.
  cancelled,
}

class StoreCatalog {
  /// By tier: starter, growth, pro.
  final Map<String, StorePlan> plans;

  /// By the pack's key on the server.
  final Map<String, StoreOffer> packs;

  const StoreCatalog(this.plans, this.packs);
}

class StorePlan {
  final StoreOffer? monthly;
  final StoreOffer? yearly;
  const StorePlan({this.monthly, this.yearly});

  StoreOffer? offer({required bool yearly}) => yearly ? this.yearly : monthly;

  /// How much cheaper a year is than twelve months, when it is.
  int? get savingPct {
    final m = monthly?.amount ?? 0, y = yearly?.amount ?? 0;
    if (m <= 0 || y <= 0) return null;
    final pct = ((1 - y / (m * 12)) * 100).floor();
    return pct > 0 ? pct : null;
  }
}

class OwnedPlan {
  final String tier;
  final bool yearly;

  /// False once they have cancelled and it is only running out.
  final bool renews;
  const OwnedPlan(this.tier, {required this.yearly, required this.renews});
}

class StoreOffer {
  /// As the store writes it, currency included.
  final String price;
  final double amount;

  /// A yearly price spread over its months.
  final String? perMonth;
  final Package? package;
  const StoreOffer({required this.price, required this.amount, this.perMonth, this.package});
}

class FakeStore {
  final StoreCatalog catalog;
  PurchaseOutcome outcome;
  OwnedPlan? owned;
  final List<String> bought = [];
  FakeStore(this.catalog, {this.outcome = PurchaseOutcome.done});

  Future<PurchaseOutcome> buy(String what) async {
    bought.add(what);
    return outcome;
  }
}

class SubscriptionException implements Exception {
  final String message;
  const SubscriptionException(this.message);
  @override
  String toString() => message;
}
