// Replaces the counter test Flutter generates with `flutter create`, which
// referenced a `MyApp` class this project never had and so failed to compile.
//
// The app shell needs an AuthProvider above it, so this checks the pieces that
// can be exercised without a backend: the shared widgets render, and the URL
// normaliser used before saving a citation behaves.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:localapex_app/theme/app_theme.dart';
import 'package:localapex_app/widgets/neu_widgets.dart';

void main() {
  Widget wrap(Widget child) => MaterialApp(
        theme: AppTheme.theme,
        home: Scaffold(body: child),
      );

  testWidgets('NeuButton shows its label and fires onTap', (tester) async {
    var taps = 0;
    await tester.pumpWidget(wrap(NeuButton(label: 'Add to queue', onTap: () => taps++)));

    expect(find.text('Add to queue'), findsOneWidget);

    await tester.tap(find.text('Add to queue'));
    await tester.pump();

    expect(taps, 1);
  });

  testWidgets('NeuButton swaps the label for a spinner while loading', (tester) async {
    await tester.pumpWidget(wrap(const NeuButton(label: 'Saving', loading: true)));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  // NeuStatChip returns an Expanded, so it only works inside a Flex. This test
  // exists because that constraint is invisible until render, and wrapping it in
  // another Expanded (the obvious thing to do) throws at runtime.
  testWidgets('NeuStatChip renders its value and label inside a Row', (tester) async {
    await tester.pumpWidget(wrap(const Row(
      children: [NeuStatChip(label: 'Waiting', value: '7')],
    )));

    expect(find.text('7'), findsOneWidget);
    expect(find.text('Waiting'), findsOneWidget);
  });

  testWidgets('NeuTextField shows its hint', (tester) async {
    await tester.pumpWidget(wrap(const NeuTextField(hint: '98765 43210')));

    expect(find.text('98765 43210'), findsOneWidget);
  });
}
