import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'apex_widgets.dart';

/// Position over time, drawn as a route on a street map climbing to #1.
///
/// Each stop is one check. The pin is where the business is now. A check that
/// did not find the business in the first 20 results is a null position: the
/// line skips it, because drawing it as #20 would claim a place it never had.
class RankRoute extends StatefulWidget {
  /// Oldest first.
  final List<int?> positions;

  /// Small version for Today: no date labels, fewer marks.
  final bool compact;
  final String startLabel;
  const RankRoute({super.key, required this.positions, this.compact = false, this.startLabel = ''});

  @override
  State<RankRoute> createState() => _RankRouteState();
}

class _RankRouteState extends State<RankRoute> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1250));

  void _play() => reduceMotion(context) ? _c.value = 1 : _c.forward(from: 0);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c.status == AnimationStatus.dismissed) _play();
  }

  @override
  void didUpdateWidget(RankRoute old) {
    super.didUpdateWidget(old);
    if (old.positions.join(',') != widget.positions.join(',')) _play();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = widget.positions.isEmpty ? null : widget.positions.last;
    return Semantics(
      label: now == null ? 'Not in the first 20 results' : 'Position $now in Google Maps results',
      child: RepaintBoundary(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(widget.compact ? 0 : 20),
          child: AspectRatio(
            aspectRatio: widget.compact ? 2.15 : 1.28,
            // The streets never move, so they are painted once on their own layer.
            child: Stack(fit: StackFit.expand, children: [
              RepaintBoundary(child: CustomPaint(painter: _StreetsPainter(AppColors.border, AppColors.palette.paper))),
              CustomPaint(
                painter: _RoutePainter(
                  progress: _c,
                  positions: widget.positions,
                  compact: widget.compact,
                  startLabel: widget.startLabel,
                  line: AppColors.accent,
                  pin: AppColors.highlight,
                  ink: AppColors.textDark,
                  label: AppColors.textMuted,
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _StreetsPainter extends CustomPainter {
  final Color block;
  final Color paper;
  _StreetsPainter(this.block, this.paper);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = AppPalette.mix(block, paper, .85));
    final street = Paint()..color = AppPalette.mix(Colors.white, paper, .8);
    for (var x = 2.0; x < size.width; x += 47) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 5, size.height), street);
    }
    for (var y = 4.0; y < size.height; y += 39) {
      canvas.drawRect(Rect.fromLTWH(0, y, size.width, 5), street);
    }
  }

  @override
  bool shouldRepaint(_StreetsPainter old) => old.block != block || old.paper != paper;
}

class _RoutePainter extends CustomPainter {
  final Animation<double> progress;
  final List<int?> positions;
  final bool compact;
  final String startLabel;
  final Color line, pin, ink, label;

  _RoutePainter({
    required this.progress,
    required this.positions,
    required this.compact,
    required this.startLabel,
    required this.line,
    required this.pin,
    required this.ink,
    required this.label,
  }) : super(repaint: progress);

  // Measured once per size, not on every frame of the animation.
  Size? _size;
  late List<Offset?> _points;
  late int _worst;
  Path _path = Path();
  final _labels = <(TextPainter, Offset)>[];
  TextPainter? _pinText;
  late double _top, _bottom;

  TextPainter _text(String s, TextStyle style) =>
      TextPainter(text: TextSpan(text: s, style: style), textDirection: TextDirection.ltr)..layout();

  void _measure(Size size) {
    if (_size == size) return;
    _size = size;
    _labels.clear();
    _path = Path();
    final found = positions.whereType<int>();
    _worst = math.max(9, found.isEmpty ? 9 : found.reduce(math.max));
    _top = compact ? 56 : 66;
    _bottom = size.height - (compact ? 16 : 46);
    final left = compact ? 26.0 : 44.0, right = size.width - 34;
    final n = positions.length;
    _points = [
      for (var i = 0; i < n; i++)
        positions[i] == null
            ? null
            : Offset(n == 1 ? right : left + (right - left) * i / (n - 1),
                _top + (positions[i]! - 1) / (_worst - 1) * (_bottom - _top)),
    ];
    var started = false;
    for (final p in _points.whereType<Offset>()) {
      started ? _path.lineTo(p.dx, p.dy) : _path.moveTo(p.dx, p.dy);
      started = true;
    }
    final style = TextStyle(fontFamily: 'PlusJakartaSans', fontSize: 11, fontWeight: FontWeight.w700, color: label);
    void at(int rank) {
      final t = _text('#$rank', style);
      _labels.add((t, Offset(7, _top + (rank - 1) / (_worst - 1) * (_bottom - _top) - t.height / 2)));
    }

    at(1);
    if (!compact) {
      at(((1 + _worst) / 2).round());
      at(_worst);
      if (startLabel.isNotEmpty && n > 1) {
        final t = _text(startLabel, style);
        _labels.add((t, Offset(left - 16, size.height - t.height - 10)));
      }
      final today = _text('Now', style);
      _labels.add((today, Offset(right - today.width / 2, size.height - today.height - 10)));
    }
    final last = positions.isEmpty ? null : positions.last;
    _pinText = last == null ? null : _text('$last', AppText.display(last > 9 ? 18 : 21).copyWith(color: ink));
  }

  @override
  void paint(Canvas canvas, Size size) {
    _measure(size);
    final dash = Paint()
      ..color = ink.withValues(alpha: .3)
      ..strokeWidth = 1.4;
    for (var x = 30.0; x < size.width; x += 8) {
      canvas.drawLine(Offset(x, _top), Offset(math.min(x + 4, size.width), _top), dash);
    }
    for (final (t, o) in _labels) {
      t.paint(canvas, o);
    }

    final v = progress.value;
    final drawn = Curves.easeInOutCubic.transform((v / .76).clamp(0, 1));
    final metrics = _path.computeMetrics().toList();
    if (metrics.isNotEmpty) {
      final m = metrics.first;
      final part = drawn >= 1 ? _path : m.extractPath(0, m.length * drawn);
      final stroke = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(part, stroke..color = Colors.white..strokeWidth = 10);
      canvas.drawPath(part, stroke..color = line..strokeWidth = 5.5);
    }
    final n = _points.length;
    final dot = Paint()..color = Colors.white;
    final ring = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6;
    final r = compact ? 3.4 : 4.2;
    for (var i = 0; i < n - 1; i++) {
      final p = _points[i];
      if (p == null || drawn < i / math.max(1, n - 1)) continue;
      canvas.drawCircle(p, r, dot);
      canvas.drawCircle(p, r, ring);
    }

    // The pin drops in once the route reaches it.
    final tip = _points.isEmpty ? null : _points.last;
    final land = ((v - .72) / .28).clamp(0.0, 1.0);
    if (tip == null || land <= 0) return;
    final t = Curves.easeOutBack.transform(land);
    final radius = compact ? 16.0 : 18.0;
    canvas.drawOval(Rect.fromCenter(center: tip, width: radius, height: 6), Paint()..color = ink.withValues(alpha: .2 * land));
    canvas.save();
    canvas.translate(tip.dx, tip.dy - 4 - (1 - t) * 14);
    canvas.scale(.6 + .4 * t);
    final head = Offset(0, -radius - 9);
    final shape = Path()
      ..moveTo(0, 0)
      ..cubicTo(0, 0, -radius, -radius + 1, -radius, head.dy)
      ..arcToPoint(Offset(radius, head.dy), radius: Radius.circular(radius))
      ..cubicTo(radius, -radius + 1, 0, 0, 0, 0)
      ..close();
    canvas.drawPath(shape, Paint()..color = pin);
    canvas.drawPath(
        shape,
        Paint()
          ..color = ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
    final text = _pinText;
    if (text != null) text.paint(canvas, head - Offset(text.width / 2, text.height / 2));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RoutePainter old) =>
      old.positions.join(',') != positions.join(',') || old.line != line || old.pin != pin || old.ink != ink || old.startLabel != startLabel;
}

/// "#2 for dentist near me". The one fact owners open the app for, so it is
/// the strongest thing on the screen: a dark band with the number in the
/// highlight colour, the same colour as the pin on the route above it.
class RankStrip extends StatelessWidget {
  final int? position;
  final String keyword;
  final int? change;
  final String unit, same;
  final Widget? trailing;
  final BorderRadius? radius;
  const RankStrip(
      {super.key,
      required this.position,
      required this.keyword,
      required this.change,
      this.unit = 'this week',
      this.same = 'Same as last week',
      this.trailing,
      this.radius});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(13, 13, 13, 13),
        decoration: BoxDecoration(color: AppColors.shell, borderRadius: radius),
        child: Row(children: [
          Container(
            constraints: const BoxConstraints(minWidth: 72, minHeight: 64),
            padding: const EdgeInsets.symmetric(horizontal: 11),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.highlight, borderRadius: BorderRadius.circular(16)),
            child: Text.rich(
              TextSpan(children: [
                if (position != null) TextSpan(text: '#', style: AppText.display(27)),
                TextSpan(text: position == null ? '20+' : '$position', style: AppText.display(position == null ? 36 : 50)),
              ]),
              textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15),
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('for “$keyword”',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 15.5, height: 1.25, fontWeight: FontWeight.w800, color: Colors.white)),
              const SizedBox(height: 2),
              Text(position == null ? 'Not in the first 20 yet' : 'in Google Maps results',
                  style: TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w500, color: Colors.white.withValues(alpha: .78))),
              if (change != null) ...[const SizedBox(height: 7), DeltaPill(change!, unit: unit, same: same)],
            ]),
          ),
          if (trailing != null) trailing!,
        ]),
      );
}
