import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/theme_score.dart';
import '../utils/radar_spoke_label.dart';
import '../utils/score_engine.dart';

/// Interactive radar for internal themes/categories within one audit axis.
/// Spokes use industrial tier colors; tap selects the nearest spoke.
class AxisThemesRadarChart extends StatefulWidget {
  final List<ThemeScore> themes;
  final double scaleMax;
  final Color axisAccent;
  final int? selectedIndex;
  final ValueChanged<int> onSpokeTapped;

  const AxisThemesRadarChart({
    super.key,
    required this.themes,
    required this.scaleMax,
    required this.axisAccent,
    required this.selectedIndex,
    required this.onSpokeTapped,
  });

  @override
  State<AxisThemesRadarChart> createState() => _AxisThemesRadarChartState();
}

class _AxisThemesRadarChartState extends State<AxisThemesRadarChart>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 880),
    )..forward();
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(
          constraints.maxWidth,
          constraints.maxHeight,
        );
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) => _handleTap(details.localPosition, size),
          child: AnimatedBuilder(
            animation: _anim,
            builder: (context, _) {
              return CustomPaint(
                size: size,
                painter: _AxisThemesRadarPainter(
                  themes: widget.themes,
                  scaleMax: widget.scaleMax,
                  axisAccent: widget.axisAccent,
                  selectedIndex: widget.selectedIndex,
                  animTag:
                      Curves.easeOutCubic.transform(_anim.value),
                ),
              );
            },
          ),
        );
      },
    );
  }

  void _handleTap(Offset local, Size size) {
    final n = widget.themes.length;
    if (n < 3) return;
    final center = Offset(size.width / 2, size.height / 2);
    final pad = radarChartOuterLabelPadding(n);
    final radius = math.min(size.width, size.height) / 2 - pad;
    final idx = _nearestSpokeIndex(local, center, radius, pad, n);
    if (idx != null) widget.onSpokeTapped(idx);
  }
}

int? _nearestSpokeIndex(
  Offset tap,
  Offset center,
  double radius,
  double pad,
  int n,
) {
  const start = -math.pi / 2;
  final dx = tap.dx - center.dx;
  final dy = tap.dy - center.dy;
  final dist = math.sqrt(dx * dx + dy * dy);
  if (dist < 16) return null;
  if (dist > radius + pad + 28) return null;
  var bestDot = -2.0;
  var bestI = 0;
  for (var i = 0; i < n; i++) {
    final ang = start + i * (2 * math.pi / n);
    final vx = math.cos(ang);
    final vy = math.sin(ang);
    final dot = (dx * vx + dy * vy) / dist;
    if (dot > bestDot) {
      bestDot = dot;
      bestI = i;
    }
  }
  if (bestDot < 0.82) return null;
  return bestI;
}

class _AxisThemesRadarPainter extends CustomPainter {
  _AxisThemesRadarPainter({
    required this.themes,
    required this.scaleMax,
    required this.axisAccent,
    required this.selectedIndex,
    required this.animTag,
  })  : assert(scaleMax > 0),
        _n = themes.length;

  final List<ThemeScore> themes;
  final double scaleMax;
  final Color axisAccent;
  final int? selectedIndex;
  final double animTag;
  final int _n;

  static const double _startAngle = -math.pi / 2;
  static const Color _kGrid = Color(0xFFD0DFF0);

  Offset _vertex(Offset center, double radius, int i, double fraction) {
    final angle = _startAngle + i * (2 * math.pi / _n);
    return Offset(
      center.dx + fraction * radius * math.cos(angle),
      center.dy + fraction * radius * math.sin(angle),
    );
  }

  double _fracForIndex(int i) {
    final v = themes[i].score.clamp(0.0, scaleMax) / scaleMax;
    return (v * animTag).clamp(0.0, 1.0);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (_n < 3) return;

    final center = Offset(size.width / 2, size.height / 2);
    final pad = radarChartOuterLabelPadding(_n);
    final radius = math.min(size.width, size.height) / 2 - pad;

    for (final lvl in [0.25, 0.5, 0.75, 1.0]) {
      final gridPath = Path();
      for (var i = 0; i < _n; i++) {
        final p = _vertex(center, radius, i, lvl);
        if (i == 0) {
          gridPath.moveTo(p.dx, p.dy);
        } else {
          gridPath.lineTo(p.dx, p.dy);
        }
      }
      gridPath.close();
      canvas.drawPath(
        gridPath,
        Paint()
          ..color = _kGrid.withAlpha(lvl == 1.0 ? 200 : 115)
          ..style = PaintingStyle.stroke
          ..strokeWidth = lvl == 1.0 ? 1.0 : 0.65,
      );
    }

    final spokePaint = Paint()
      ..color = _kGrid
      ..strokeWidth = 0.85;
    for (var i = 0; i < _n; i++) {
      canvas.drawLine(center, _vertex(center, radius, i, 1.0), spokePaint);
    }

    final dataPath = Path();
    for (var i = 0; i < _n; i++) {
      final f = _fracForIndex(i);
      final p = _vertex(center, radius, i, f);
      if (i == 0) {
        dataPath.moveTo(p.dx, p.dy);
      } else {
        dataPath.lineTo(p.dx, p.dy);
      }
    }
    dataPath.close();

    canvas.drawPath(
      dataPath,
      Paint()
        ..color = axisAccent.withAlpha(48)
        ..style = PaintingStyle.fill,
    );

    for (var i = 0; i < _n; i++) {
      final j = (i + 1) % _n;
      final p1 = _vertex(center, radius, i, _fracForIndex(i));
      final p2 = _vertex(center, radius, j, _fracForIndex(j));
      final c1 = industrialGaugeColorForPercent(themes[i].score);
      final c2 = industrialGaugeColorForPercent(themes[j].score);
      final edge = Color.lerp(c1, c2, 0.5)!;
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = edge
          ..strokeWidth = selectedIndex == i || selectedIndex == j ? 3.2 : 2.4
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round,
      );
    }

    for (var i = 0; i < _n; i++) {
      final f = _fracForIndex(i);
      if (f < 0.02) continue;
      final p = _vertex(center, radius, i, f);
      final tier = industrialGaugeColorForPercent(themes[i].score);
      final isSel = selectedIndex == i;
      final rOuter = isSel ? 7.5 : 5.5;
      canvas.drawCircle(p, rOuter, Paint()..color = tier);
      canvas.drawCircle(
        p,
        isSel ? 4.0 : 3.0,
        Paint()..color = Colors.white,
      );
      if (isSel) {
        canvas.drawCircle(
          p,
          rOuter + 2,
          Paint()
            ..color = axisAccent.withAlpha(180)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4,
        );
      }
    }

    final labelRing = radius + pad - 10;
    final baseFs = _n > 8 ? 7.8 : (_n > 6 ? 8.4 : 9.0);
    final labelMaxW = 64.0;

    for (var i = 0; i < _n; i++) {
      final angle = _startAngle + i * (2 * math.pi / _n);
      final lx = center.dx + labelRing * math.cos(angle);
      final ly = center.dy + labelRing * math.sin(angle);
      final label = radarSpokeDisplayLabel(themes[i].nom);
      final isSel = selectedIndex == i;
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            color: isSel ? axisAccent : _kTextDarkForLabels(themes[i].score),
            fontSize: isSel ? baseFs + 0.9 : baseFs,
            fontWeight: isSel ? FontWeight.w800 : FontWeight.w600,
            height: 1.05,
          ),
        ),
        maxLines: 2,
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
      )..layout(maxWidth: labelMaxW + 18);

      tp.paint(
        canvas,
        Offset(lx - tp.width / 2, ly - tp.height / 2),
      );
    }
  }

  Color _kTextDarkForLabels(double pct) {
    final c = industrialGaugeColorForPercent(pct);
    return Color.lerp(const Color(0xFF1A2B42), c, 0.35)!;
  }

  @override
  bool shouldRepaint(covariant _AxisThemesRadarPainter old) {
    if (identical(old.themes, themes)) {
      return old.scaleMax != scaleMax ||
          old.axisAccent != axisAccent ||
          old.selectedIndex != selectedIndex ||
          old.animTag != animTag;
    }
    if (old.themes.length != themes.length) return true;
    for (var i = 0; i < themes.length; i++) {
      if (old.themes[i].nom != themes[i].nom ||
          old.themes[i].score != themes[i].score) {
        return true;
      }
    }
    return old.scaleMax != scaleMax ||
        old.axisAccent != axisAccent ||
        old.selectedIndex != selectedIndex ||
        old.animTag != animTag;
  }
}
