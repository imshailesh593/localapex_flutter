import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:localapex_app/screens/plan_screen.dart';
import 'package:localapex_app/services/subscription_service.dart';
import 'package:localapex_app/widgets/upgrade_prompt.dart';
import 'package:purchases_flutter/purchases_flutter.dart' show StoreReplacementMode;

import '../benchmark/fake_store.dart';

void main() {
  final now = DateTime(2026, 12, 13);
  PlanControl control(String plan, {String? provider, int? days, String store = 'play_store'}) => planControl(
      planType: plan,
      validUntil: days == null ? null : now.add(Duration(days: days)),
      provider: provider,
      thisStore: store,
      now: now);

  group('who may be sold a plan', () {
    test('a free or ended account may buy any plan', () {
      expect(control('free'), PlanControl.open);
      expect(control('growth', provider: 'razorpay', days: -1), PlanControl.open);
      expect(control('pro', provider: 'app_store', days: -3), PlanControl.open);
    });
    test('a plan from this phone’s store can be changed here', () {
      expect(control('growth', provider: 'play_store', days: 9), PlanControl.here);
    });
    test('a plan from the other store is never sold again here', () {
      expect(control('growth', provider: 'play_store', days: 9, store: 'app_store'), PlanControl.otherStore);
      expect(control('growth', provider: 'app_store', days: 9), PlanControl.otherStore);
    });
    test('website, Enterprise and free-of-charge plans are left alone', () {
      expect(control('pro', provider: 'razorpay', days: 9), PlanControl.elsewhere);
      expect(control('enterprise'), PlanControl.elsewhere);
      expect(control('starter', days: 14), PlanControl.elsewhere);
    });
  });

  test('Google Play is told how to swap one plan for another', () {
    StoreReplacementMode swap(String from, bool fy, String to, bool ty) =>
        SubscriptionService.replacementFor(from: from, fromYearly: fy, to: to, toYearly: ty);
    expect(swap('starter', false, 'pro', false), StoreReplacementMode.chargeProratedPrice);
    expect(swap('starter', true, 'growth', true), StoreReplacementMode.chargeProratedPrice);
    expect(swap('starter', false, 'growth', true), StoreReplacementMode.chargeFullPrice);
    expect(swap('growth', true, 'pro', false), StoreReplacementMode.chargeFullPrice);
    expect(swap('growth', false, 'growth', true), StoreReplacementMode.chargeFullPrice);
    expect(swap('growth', true, 'growth', false), StoreReplacementMode.deferred);
    expect(swap('pro', false, 'starter', false), StoreReplacementMode.deferred);
    expect(swap('pro', false, 'growth', true), StoreReplacementMode.deferred);
  });

  test('yearly saving is rounded down, and never invented', () {
    StoreOffer p(double a) => StoreOffer(price: '$a', amount: a);
    expect(StorePlan(monthly: p(399), yearly: p(3990)).savingPct, 16);
    expect(StorePlan(monthly: p(100), yearly: p(1200)).savingPct, isNull);
    expect(StorePlan(monthly: p(100)).savingPct, isNull);
  });

  testWidgets('an upgrade prompt shows the store’s price', (tester) async {
    SubscriptionService.fake = fakeStore;
    addTearDown(() => SubscriptionService.fake = null);
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: UpgradePrompt(icon: Icons.star, title: 'T', body: 'B', tier: 'growth'))));
    await tester.pump();
    expect(find.text('₹399 a month'), findsOneWidget);
    expect(find.text('See the Growth plan'), findsOneWidget);
  });
}
