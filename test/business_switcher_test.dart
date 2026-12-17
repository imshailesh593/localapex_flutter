import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:localapex_app/providers/app_provider.dart';
import 'package:localapex_app/widgets/business_switcher.dart';

/// Right after a Google account is connected, nothing is managed yet. The
/// picker must still list the account's businesses, not only "Manage businesses".
void main() {
  Future<void> open(WidgetTester t, AppProvider app) async {
    await t.pumpWidget(MaterialApp(
      home: Builder(builder: (c) => TextButton(onPressed: () => showBusinessSwitcher(c, app), child: const Text('open'))),
    ));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
  }

  testWidgets('just connected: every business is listed before Manage businesses', (t) async {
    final app = AppProvider()
      ..debugSeed([
        {'id': 'a', 'store_name': 'Maveric Dental Care', 'city': 'Pune', 'is_managed': false},
        {'id': 'b', 'store_name': 'Maveric Smile Studio', 'city': 'Pune', 'is_managed': false},
      ], {'limit': 1, 'used': 0, 'plan': 'Basic'});
    await open(t, app);

    expect(find.text('Choose a business'), findsOneWidget);
    expect(find.text('Maveric Dental Care'), findsOneWidget);
    expect(find.text('Maveric Smile Studio'), findsOneWidget);
    expect(find.text('Pune · Not managed yet'), findsNWidgets(2));
    final list = t.getTopLeft(find.text('Maveric Smile Studio')).dy;
    expect(list, lessThan(t.getTopLeft(find.text('Manage businesses')).dy));
  });

  testWidgets('managed businesses come first, the rest after them', (t) async {
    final app = AppProvider()
      ..debugSeed([
        {'id': 'a', 'store_name': 'Maveric Dental Care', 'is_managed': true},
        {'id': 'b', 'store_name': 'Maveric Smile Studio', 'is_managed': false},
      ], {'limit': 1, 'used': 1, 'plan': 'Basic'});
    await open(t, app);

    expect(find.text('Show data for'), findsOneWidget);
    expect(find.text('Your other businesses'), findsOneWidget);
    expect(t.getTopLeft(find.text('Maveric Dental Care')).dy,
        lessThan(t.getTopLeft(find.text('Maveric Smile Studio')).dy));
  });

  testWidgets('tapping a managed business switches to it', (t) async {
    final app = AppProvider()
      ..debugSeed([
        {'id': 'a', 'store_name': 'Maveric Dental Care', 'is_managed': true},
        {'id': 'b', 'store_name': 'Maveric Baner', 'is_managed': true},
      ], {'limit': 2, 'used': 2, 'plan': 'Growth'});
    await open(t, app);
    await t.tap(find.text('Maveric Baner'));
    await t.pumpAndSettle();
    expect(app.selectedLocation?['id'], 'b');
  });
}
