import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:localapex_app/widgets/free_preview.dart';

/// An account with no plan sees its own business's numbers, then locked
/// features that lead to the plans.
void main() {
  final look = <String, dynamic>{
    'location_id': 'a',
    'business': {'name': 'Maveric Dental Care', 'category': 'Dentist', 'city': 'Pune'},
    'rating': 4.7,
    'review_count': 312,
    'unreplied': 2,
    'recent_reviews': 20,
    'insights': {'views': 3183, 'search': 1811, 'calls': 86, 'directions': 214},
    'rank': {'keyword': 'dentist in Pune', 'position': 3, 'total': 20, 'above': 2},
    'other_businesses': 0,
  };

  Future<void> pump(WidgetTester t, Widget w) async {
    await t.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: w))));
    await t.pumpAndSettle();
  }

  testWidgets('shows the business, its rank, rating and 30 days of numbers', (t) async {
    await pump(t, FreePreview(onUpgrade: () {}, load: (_) async => look));

    expect(find.text('Here’s Maveric Dental Care on Google'), findsOneWidget);
    expect(find.text('for “dentist in Pune”'), findsOneWidget);
    expect(find.text('2 businesses show up before you'), findsOneWidget);
    expect(find.text('312 reviews on Google'), findsOneWidget);
    expect(find.text('2 of your latest 20 have no reply'), findsOneWidget);
    expect(find.text('Reply to all 2 in one tap'), findsOneWidget);
    expect(find.text('3,183'), findsOneWidget);
    expect(find.text('86'), findsOneWidget);
    expect(find.textContaining('86 people tapped Call'), findsOneWidget);
  });

  testWidgets('every locked feature opens the plans', (t) async {
    var opened = 0;
    await pump(t, FreePreview(onUpgrade: () => opened++, load: (_) async => look));

    for (final label in ['Autopilot', 'Listing check', 'See everything with a plan']) {
      await t.ensureVisible(find.text(label));
      await t.tap(find.text(label));
    }
    expect(opened, 3);
  });

  testWidgets('several businesses: asks which one, then shows it', (t) async {
    final asked = <String?>[];
    await pump(
      t,
      FreePreview(
        onUpgrade: () {},
        load: (id) async {
          asked.add(id);
          return id == null
              ? {
                  'choose': true,
                  'locations': [
                    {'id': 'a', 'name': 'Maveric Dental Care', 'city': 'Pune'},
                    {'id': 'b', 'name': 'Maveric Smile Studio', 'city': 'Pune'},
                  ],
                }
              : {...look, 'other_businesses': 1};
        },
      ),
    );

    expect(find.text('Which business should we look at?'), findsOneWidget);
    await t.tap(find.text('Maveric Dental Care'));
    await t.pumpAndSettle();
    expect(asked, [null, 'a']);
    expect(find.text('Here’s Maveric Dental Care on Google'), findsOneWidget);
  });

  testWidgets('Google numbers missing: still shows the business without them', (t) async {
    await pump(
      t,
      FreePreview(onUpgrade: () {}, load: (_) async => {...look, 'insights': null, 'rank': null, 'unreplied': null}),
    );
    expect(find.text('Here’s Maveric Dental Care on Google'), findsOneWidget);
    expect(find.text('Last 30 days on Google'), findsNothing);
    expect(find.text('312 reviews on Google'), findsOneWidget);
    expect(find.text('See everything with a plan'), findsOneWidget);
  });
}
