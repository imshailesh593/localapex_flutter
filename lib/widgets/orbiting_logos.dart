import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'neu_widgets.dart';

/// The brand mark with the two services LocalApex actually plugs into
/// orbiting it - Google (the listing itself) and WhatsApp (review
/// requests) - each on its own ring and speed, like small moons rather
/// than a synchronized pair. Splash-only: this is a first-impression beat,
/// not something to repeat on every screen the mark appears on.
class OrbitingLogos extends StatefulWidget {
  final double size;
  const OrbitingLogos({super.key, this.size = 96});

  @override
  State<OrbitingLogos> createState() => _OrbitingLogosState();
}

class _OrbitingLogosState extends State<OrbitingLogos> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(seconds: 16))..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stage = widget.size * 2.7;
    return SizedBox(
      width: stage,
      height: stage,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _controller.value;
          return Stack(
            alignment: Alignment.center,
            children: [
              _ring(stage * 0.72),
              _ring(stage),
              _satellite(
                stage: stage,
                orbitRadius: stage * 0.36,
                // A slower, wider orbit for the primary integration.
                angle: t * 2 * math.pi,
                badge: const _GoogleBadge(size: 30),
              ),
              _satellite(
                stage: stage,
                orbitRadius: stage * 0.5,
                // Opposite direction and a different period, so the two
                // satellites read as independent rather than a mirrored pair.
                angle: -t * 2 * math.pi * 1.7 + math.pi,
                badge: const _WhatsAppBadge(size: 26),
              ),
              EntranceFade(child: AppIconTile(size: widget.size, borderRadiusFactor: 0.32)),
            ],
          );
        },
      ),
    );
  }

  Widget _ring(double diameter) => Container(
        width: diameter,
        height: diameter,
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.border, width: 1.2)),
      );

  Widget _satellite({required double stage, required double orbitRadius, required double angle, required Widget badge}) {
    return Transform.translate(
      offset: Offset(orbitRadius * math.cos(angle), orbitRadius * math.sin(angle)),
      child: badge,
    );
  }
}

/// A small stand-in for the Google "G" - four brand-colour arcs and a
/// crossbar, close enough to read as Google at satellite size without
/// tracing the exact glyph.
class _GoogleBadge extends StatelessWidget {
  final double size;
  const _GoogleBadge({required this.size});

  @override
  Widget build(BuildContext context) {
    return _Chip(size: size, painter: _GooglePainter());
  }
}

class _GooglePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width * 0.30;
    final stroke = size.width * 0.20;

    void arc(double startDeg, double sweepDeg, Color color) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startDeg * math.pi / 180,
        sweepDeg * math.pi / 180,
        false,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke,
      );
    }

    arc(-15, 205, const Color(0xFF4285F4)); // blue - the dominant arc
    arc(190, 55, const Color(0xFF34A853)); // green
    arc(140, 50, const Color(0xFFFBBC05)); // yellow
    arc(-65, 50, const Color(0xFFEA4335)); // red

    canvas.drawRect(
      Rect.fromLTWH(center.dx - stroke * 0.1, center.dy - stroke / 2, radius * 0.95, stroke),
      Paint()..color = const Color(0xFF4285F4),
    );
  }

  @override
  bool shouldRepaint(covariant _GooglePainter oldDelegate) => false;
}

/// WhatsApp's brand green with a chat glyph - not the exact trademarked
/// silhouette, close enough for a small orbiting badge to read correctly.
class _WhatsAppBadge extends StatelessWidget {
  final double size;
  const _WhatsAppBadge({required this.size});

  @override
  Widget build(BuildContext context) {
    return _Chip(
      size: size,
      background: const Color(0xFF25D366),
      child: Icon(Icons.chat_rounded, size: size * 0.52, color: Colors.white),
    );
  }
}

/// The common white-disc-with-shadow shell every satellite badge sits in,
/// so Google and WhatsApp read as the same kind of thing at a glance.
class _Chip extends StatelessWidget {
  final double size;
  final Color background;
  final Widget? child;
  final CustomPainter? painter;
  const _Chip({required this.size, this.background = Colors.white, this.child, this.painter});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background,
        shape: BoxShape.circle,
        boxShadow: AppShadows.raised(blur: size * 0.35, offset: size * 0.14),
      ),
      child: painter != null ? CustomPaint(painter: painter) : Center(child: child),
    );
  }
}
