import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:qr/qr.dart';

/// The brand's QR mark: modules drawn as circles inside the LocalApex pin's
/// own head, with "pin ring" finder patterns and a mini pin badge at centre.
///
/// Hand-ported from the identical canvas algorithm at
/// frontend/src/components/PinQRCode.tsx (`drawPinQR`) - that is the QR
/// customers already see printed from the web dashboard, and this app's own
/// review-link sheet used to fall back to a plain square `QrImageView`, which
/// read as a different, unbranded code next to it.
class PinQrCode extends StatelessWidget {
  final String data;
  final double size;
  const PinQrCode({super.key, required this.data, this.size = 220});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _PinQrPainter(data: data)),
    );
  }
}

class _PinQrPainter extends CustomPainter {
  final String data;
  _PinQrPainter({required this.data});

  static const _gradLight = Color(0xFF9098EA);
  static const _gradDark = Color(0xFF4E57BB);
  static const _dotLight = Color(0xFF6E76D6);
  static const _dotDark = Color(0xFF2E357F);

  static const _pinW = 40.0;
  static const _pinH = 50.0;
  static const _headCx = 20.0;
  static const _headCy = 18.0;
  static const _headR = 14.0;

  // Same path (and the same arcToPoint approach) as AppLogoMark's own
  // _PinPainter in neu_widgets.dart - kept as a literal copy rather than a
  // shared helper, since the two painters differ in everything else about
  // how they use the traced outline (fill, shadow, clipping for the QR).
  Path _tracePin(double s, double ox, double oy) {
    Offset p(double x, double y) => Offset(ox + x * s, oy + y * s);
    return Path()
      ..moveTo(p(20, 48).dx, p(20, 48).dy)
      ..lineTo(p(13.5, 30.4).dx, p(13.5, 30.4).dy)
      ..arcToPoint(
        p(26.5, 30.4),
        radius: Radius.elliptical(14 * s, 14 * s),
        largeArc: true,
      )
      ..close();
  }

  Color _lerpDot(double t) => Color.lerp(_dotLight, _dotDark, t.clamp(0, 1))!;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Pin fills the canvas, centred, with a small margin for its own shadow.
    final pinScale = math.min((w * 0.94) / _pinW, (h * 0.94) / _pinH);
    final pinX = (w - _pinW * pinScale) / 2;
    final pinY = (h - _pinH * pinScale) / 2;
    final pinPath = _tracePin(pinScale, pinX, pinY);

    canvas.drawPath(
      pinPath.shift(Offset(0, h * 0.02)),
      Paint()
        ..color = _gradDark.withValues(alpha: 0.28)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.05),
    );
    canvas.drawPath(pinPath, Paint()..color = Colors.white);

    final cx = pinX + _headCx * pinScale;
    final cy = pinY + _headCy * pinScale;
    final headR = _headR * pinScale;

    final qrCode = QrCode.fromData(
      data: data,
      errorCorrectLevel: QrErrorCorrectLevel.H,
    );
    final qrImage = QrImage(qrCode);
    final n = qrImage.moduleCount;
    bool dark(int row, int col) => qrImage.isDark(row, col);

    final qrSize = headR * math.sqrt2 * 0.92;
    final qrX = cx - qrSize / 2;
    final qrY = cy - qrSize / 2;
    final cell = qrSize / n;

    bool inFinder(int row, int col) =>
        (row < 7 && col < 7) ||
        (row < 7 && col >= n - 7) ||
        (row >= n - 7 && col < 7);

    final centre = (n - 1) / 2;
    final maxD = math.sqrt2 * centre;

    for (var row = 0; row < n; row++) {
      for (var col = 0; col < n; col++) {
        if (!dark(row, col) || inFinder(row, col)) continue;
        final mx = qrX + (col + 0.5) * cell;
        final my = qrY + (row + 0.5) * cell;
        final d =
            math.sqrt(math.pow(row - centre, 2) + math.pow(col - centre, 2)) /
            maxD;
        final radius = cell * (0.34 + 0.16 * (1 - d));
        canvas.drawCircle(
          Offset(mx, my),
          radius,
          Paint()..color = _lerpDot((row + col) / (2 * n)),
        );
      }
    }

    // Custom finder patterns: a "pin ring" motif (rounded ring + solid dot)
    // in place of the standard QR square eyes, matching the web mark.
    for (final f in [(0, 0), (0, n - 7), (n - 7, 0)]) {
      final frow = f.$1, fcol = f.$2;
      final fx = qrX + fcol * cell;
      final fy = qrY + frow * cell;
      final color = _lerpDot((frow + fcol) / (2 * n));

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            fx + cell * 0.1,
            fy + cell * 0.1,
            cell * 6.8,
            cell * 6.8,
          ),
          Radius.circular(cell * 2.6),
        ),
        Paint()..color = color,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            fx + cell * 1.1,
            fy + cell * 1.1,
            cell * 4.8,
            cell * 4.8,
          ),
          Radius.circular(cell * 1.9),
        ),
        Paint()..color = Colors.white,
      );
      canvas.drawCircle(
        Offset(fx + cell * 3.5, fy + cell * 3.5),
        cell * 1.55,
        Paint()..color = color,
      );
    }

    // Centre badge: white disc + mini brand pin, so the mark reads as
    // LocalApex's even before the eye finds the pin silhouette around it.
    final badgeR = qrSize * 0.15;
    canvas.drawCircle(Offset(cx, cy), badgeR, Paint()..color = Colors.white);
    canvas.drawCircle(
      Offset(cx, cy),
      badgeR,
      Paint()
        ..color = const Color(0xFFE2E8F0)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, w * 0.004),
    );

    final miniScale = (badgeR * 1.3) / _pinH;
    final miniX = cx - (_pinW * miniScale) / 2;
    final miniY = cy - (_pinH * miniScale) / 2;
    final miniPath = _tracePin(miniScale, miniX, miniY);
    final miniGrad = Paint()
      ..shader =
          const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_gradLight, _gradDark],
          ).createShader(
            Rect.fromLTWH(miniX, miniY, _pinW * miniScale, _pinH * miniScale),
          );
    canvas.drawPath(miniPath, miniGrad);

    final chevron = Path()
      ..moveTo(miniX + 12 * miniScale, miniY + 23 * miniScale)
      ..lineTo(miniX + 20 * miniScale, miniY + 12 * miniScale)
      ..lineTo(miniX + 28 * miniScale, miniY + 23 * miniScale);
    canvas.drawPath(
      chevron,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8 * miniScale
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _PinQrPainter oldDelegate) =>
      oldDelegate.data != data;
}
