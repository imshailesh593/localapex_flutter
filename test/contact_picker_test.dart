import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:localapex_app/screens/contact_picker_screen.dart';

/// The picker is what keeps the import from uploading the whole address book
/// (App Store guideline 5.1.2 and the privacy policy), so pin its behaviour.
void main() {
  const entries = [
    PhoneEntry('Asha Patil', '+91 98765 43210'),
    PhoneEntry('Ravi Sharma', '+91 91234 56789'),
    PhoneEntry('Meena Sharma', '+91 99887 76655'),
  ];

  /// Pushes the picker and records what it pops with.
  Future<List<List<PhoneEntry>?>> open(WidgetTester tester) async {
    final results = <List<PhoneEntry>?>[];
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async {
            results.add(await Navigator.of(context).push<List<PhoneEntry>>(
              MaterialPageRoute(builder: (_) => const ContactPickerScreen(entries: entries)),
            ));
          },
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return results;
  }

  testWidgets('nothing is chosen until the owner ticks someone', (tester) async {
    final results = await open(tester);

    expect(find.text('0 of 3 chosen'), findsOneWidget);
    expect(find.text('Choose contacts to import'), findsOneWidget);

    // The import button does nothing with no one ticked.
    await tester.tap(find.text('Choose contacts to import'));
    await tester.pumpAndSettle();
    expect(results, isEmpty);
  });

  testWidgets('only the ticked contacts come back', (tester) async {
    final results = await open(tester);

    await tester.tap(find.text('Ravi Sharma'));
    await tester.pump();
    expect(find.text('Import 1 contact'), findsOneWidget);

    await tester.tap(find.text('Import 1 contact'));
    await tester.pumpAndSettle();
    expect(results.single!.map((e) => e.name), ['Ravi Sharma']);
  });

  testWidgets('select all acts on the search results only', (tester) async {
    final results = await open(tester);

    await tester.enterText(find.byType(TextField), 'sharma');
    await tester.pump();
    await tester.tap(find.text('Select all 2 shown'));
    await tester.pump();
    expect(find.text('2 of 3 chosen'), findsOneWidget);

    await tester.tap(find.text('Import 2 contacts'));
    await tester.pumpAndSettle();
    expect(results.single!.map((e) => e.name), ['Ravi Sharma', 'Meena Sharma']);
  });

  testWidgets('backing out sends nothing', (tester) async {
    final results = await open(tester);

    await tester.tap(find.text('Asha Patil'));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.arrow_back_ios_rounded));
    await tester.pumpAndSettle();
    expect(results.single, isNull);
  });
}
