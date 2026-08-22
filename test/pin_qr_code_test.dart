// Renders the custom-painted brand QR (a hand-port of the web app's canvas
// algorithm in frontend/src/components/PinQRCode.tsx) and confirms it paints
// without throwing - dart analyze cannot catch a bad module-count index or a
// degenerate arc in a CustomPainter, only an actual paint pass can.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:localapex_app/widgets/pin_qr_code.dart';

void main() {
  testWidgets('PinQrCode paints without throwing for a typical review-funnel URL', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: PinQrCode(
              data: 'https://localapex.mavericinfotech.in/r/some-business-slug',
              size: 210,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.byType(PinQrCode), findsOneWidget);
  });

  testWidgets('PinQrCode paints for a short URL and a long business slug alike', (
    tester,
  ) async {
    for (final url in [
      'https://localapex.mavericinfotech.in/r/a',
      'https://localapex.mavericinfotech.in/r/a-very-long-business-name-slug-indeed-2026',
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: Center(child: PinQrCode(data: url, size: 180))),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'failed for $url');
    }
  });
}
