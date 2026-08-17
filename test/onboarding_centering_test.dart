// Verifies OnboardingScreen's slide content is vertically centred within
// its available space, rather than pinned to the top. Written after the
// emulator's own display/input pipeline proved too unreliable in one
// session to trust screenshots alone - this pins the actual layout
// behaviour independent of any device flakiness.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:localapex_app/screens/onboarding_screen.dart';

void main() {
  testWidgets('first slide content is vertically centred, not top-pinned', (tester) async {
    // A representative tall-phone size, matching the aspect ratio this was
    // actually failing on.
    tester.view.physicalSize = const Size(1280, 2856);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: OnboardingScreen()));
    // Let the entrance animation (EntranceFade, ~480ms) finish so the
    // content is at its final, settled position before measuring.
    await tester.pumpAndSettle();

    final screenHeight = tester.view.physicalSize.height / tester.view.devicePixelRatio;

    // The slide's icon tile is the top of the content block; the last
    // bullet point's row is the bottom. If centred, the block's midpoint
    // should sit close to the screen's own midpoint - not in the upper
    // third, which is what the top-pinned bug produced.
    final iconTop = tester.getTopLeft(find.text('We run your\nGoogle presence')).dy;
    final lastBulletBottom =
        tester.getBottomLeft(find.text('Nothing for you to remember')).dy;
    final contentMid = (iconTop + lastBulletBottom) / 2;

    final screenMid = screenHeight / 2;

    // Generous tolerance (±12% of screen height) - this is checking "is it
    // centred", not pinning an exact pixel value that would break on every
    // unrelated copy change.
    final tolerance = screenHeight * 0.12;

    expect(
      contentMid,
      closeTo(screenMid, tolerance),
      reason: 'Slide content should be vertically centred in the available '
          'space (screen mid ≈ $screenMid), not pinned near the top '
          '(content mid was $contentMid).',
    );
  });
}
