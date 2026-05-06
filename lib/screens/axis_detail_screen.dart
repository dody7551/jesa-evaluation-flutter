import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/axe_result.dart';

// ─── Colour palette ────────────────────────────────────────────────────────────
const _kPrimary    = Color(0xFF2D7DD2);
const _kBg         = Color(0xFFF0F5FB);
const _kTextDark   = Color(0xFF1A2B42);
const _kTextMedium = Color(0xFF4A6080);
const _kCardBorder = Color(0xFFD0E3F5);
const _kPurple = Color(0xFF7E57C2);
const _kRed    = Color(0xFFD95F5F);
const _kOrange = Color(0xFFE67E22);
const _kGreen  = Color(0xFF3DAA6D);

Color _statusColor(String status) {
  switch (status.toUpperCase()) {
    case 'EXCELLENT': return _kGreen;
    case 'MOYEN':     return _kOrange;
    case 'FAIBLE':    return _kRed;
    case 'INCOMPLET': return Colors.grey;
    default:          return Colors.grey;
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// AxisDetailScreen
// ══════════════════════════════════════════════════════════════════════════════

class AxisDetailScreen extends StatelessWidget {
  final AxeResult       axe;
  final List<AxeResult> allAxes;
  final int             axeIndex; // 0-based

  const AxisDetailScreen({
    super.key,
    required this.axe,
    required this.allAxes,
    required this.axeIndex,
  });

  @override
  Widget build(BuildContext context) {
    final sColor = _statusColor(axe.status);

    return Scaffold(
      backgroundColor: _kBg,
      body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // ── Header ─────────────────────────────────────────────
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: _kTextDark,
                        size: 20,
                      ),
                      onPressed: () => Navigator.pop(context),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            'Axe ${axeIndex + 1}',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color:        sColor,
                              fontSize:     11,
                              fontWeight:   FontWeight.w700,
                              letterSpacing: 1.0,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            axe.name,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color:      _kTextDark,
                              fontSize:   13,
                              fontWeight: FontWeight.w600,
                              height:     1.3,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
                const SizedBox(height: 20),

                // ── Score gauge ────────────────────────────────────────
                _AxeGauge(
                  pct:      axe.percentage,
                  color:    sColor,
                  axeIndex: axeIndex,
                ),
                const SizedBox(height: 20),

                // ── Status badge ───────────────────────────────────────
                _StatusBadge(status: axe.status, color: sColor),
                const SizedBox(height: 24),

                // ── Stats row ──────────────────────────────────────────
                _GlassCard(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _StatBox(
                        value:    '${(axe.percentage / 25).toStringAsFixed(2)} / 4',
                        subtitle: 'Score moy.',
                        color:    sColor,
                      ),
                      _StatBox(
                        value:    '${axe.percentage.toStringAsFixed(1)}%',
                        subtitle: 'Pourcentage',
                        color:    _kPrimary,
                      ),
                      _StatBox(
                        value: axe.maxScore > 0
                            ? '${axe.score.toStringAsFixed(0)} / ${axe.maxScore.toStringAsFixed(0)}'
                            : axe.score.toStringAsFixed(0),
                        subtitle: 'Pts obtenus',
                        color:    _kPurple,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // ── Radar (all axes, this one highlighted) ─────────────
                if (allAxes.length > 1) ...[
                  _AxeRadarCard(
                    allAxes:  allAxes,
                    selected: axeIndex,
                    color:    sColor,
                  ),
                  const SizedBox(height: 12),
                ],

                // ── Donut (score obtained vs remaining) ────────────────
                _AxeDonutCard(axe: axe, color: sColor),
                const SizedBox(height: 28),

                // ── Back button ────────────────────────────────────────
                SizedBox(
                  height: 54,
                  width:  double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.pop(context),
                    icon:  const Icon(Icons.arrow_back_rounded, size: 18),
                    label: const Text(
                      'Retour aux résultats',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _kPrimary,
                      side: BorderSide(color: _kPrimary.withAlpha(160), width: 1.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// _AxeGauge — animated arc gauge for this axe's percentage
// ══════════════════════════════════════════════════════════════════════════════

class _AxeGauge extends StatelessWidget {
  final double pct;
  final Color  color;
  final int    axeIndex;

  const _AxeGauge({
    required this.pct,
    required this.color,
    required this.axeIndex,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 200,
      height: 200,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.0, end: (pct / 100).clamp(0.0, 1.0)),
        duration: const Duration(milliseconds: 1200),
        curve: Curves.easeOutCubic,
        builder: (_, ratio, __) => CustomPaint(
          painter: _ArcGaugePainter(ratio: ratio, color: color),
          child: Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.0, end: pct),
              duration: const Duration(milliseconds: 1200),
              curve: Curves.easeOutCubic,
              builder: (_, v, __) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${v.round()}%',
                    style: TextStyle(
                      fontSize:     42,
                      fontWeight:   FontWeight.w800,
                      color:        color,
                      height:       1.0,
                      letterSpacing: -1,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Axe ${axeIndex + 1}',
                    style: const TextStyle(
                      fontSize:   11,
                      color:      _kTextMedium,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ArcGaugePainter extends CustomPainter {
  final double ratio;
  final Color  color;

  const _ArcGaugePainter({required this.ratio, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    const stroke     = 16.0;
    const startAngle = -math.pi * 1.25;
    const sweep      = math.pi * 1.5;

    final cx     = size.width  / 2;
    final cy     = size.height / 2;
    final radius = size.width  / 2 - stroke / 2;
    final rect   = Rect.fromCircle(center: Offset(cx, cy), radius: radius);

    // Track
    canvas.drawArc(
      rect, startAngle, sweep, false,
      Paint()
        ..color       = const Color(0xFFE0EEF8)
        ..strokeWidth = stroke
        ..style       = PaintingStyle.stroke
        ..strokeCap   = StrokeCap.round,
    );

    if (ratio <= 0) return;

    // Fill
    canvas.drawArc(
      rect, startAngle, sweep * ratio, false,
      Paint()
        ..shader = SweepGradient(
          startAngle: startAngle,
          endAngle:   startAngle + sweep * ratio,
          colors:     [color.withAlpha(160), color],
        ).createShader(rect)
        ..strokeWidth = stroke
        ..style       = PaintingStyle.stroke
        ..strokeCap   = StrokeCap.round,
    );

    // Leading dot
    final tipAngle = startAngle + sweep * ratio;
    final tipX     = cx + radius * math.cos(tipAngle);
    final tipY     = cy + radius * math.sin(tipAngle);
    canvas.drawCircle(
      Offset(tipX, tipY), stroke / 2 + 2,
      Paint()
        ..color      = color.withAlpha(130)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawCircle(Offset(tipX, tipY), stroke / 2, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_ArcGaugePainter old) =>
      old.ratio != ratio || old.color != color;
}

// ══════════════════════════════════════════════════════════════════════════════
// _AxeRadarCard — all-axes radar, selected axe highlighted
// ══════════════════════════════════════════════════════════════════════════════

class _AxeRadarCard extends StatelessWidget {
  final List<AxeResult> allAxes;
  final int             selected;
  final Color           color;

  const _AxeRadarCard({
    required this.allAxes,
    required this.selected,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return _GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionLabel(
            icon:  Icons.radar,
            label: 'Position dans le profil global',
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 260,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.0, end: 1.0),
              duration: const Duration(milliseconds: 1400),
              curve: Curves.easeOutCubic,
              builder: (_, t, __) => CustomPaint(
                painter: _HighlightRadarPainter(
                  axes:     allAxes,
                  selected: selected,
                  color:    color,
                  animT:    t,
                ),
                size: Size.infinite,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HighlightRadarPainter extends CustomPainter {
  final List<AxeResult> axes;
  final int             selected;
  final Color           color;
  final double          animT;

  _HighlightRadarPainter({
    required this.axes,
    required this.selected,
    required this.color,
    required this.animT,
  });

  static const double _startAngle = -math.pi / 2;

  Offset _vertex(Offset center, double radius, int i, int n, double frac) {
    final angle = _startAngle + i * (2 * math.pi / n);
    return Offset(
      center.dx + frac * radius * math.cos(angle),
      center.dy + frac * radius * math.sin(angle),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (axes.isEmpty) return;

    final n      = axes.length;
    final center = Offset(size.width / 2, size.height / 2);
    const pad    = 28.0;
    final radius = math.min(size.width, size.height) / 2 - pad;

    // ── Grid rings ────────────────────────────────────────────────────────────
    for (final lvl in [0.25, 0.5, 0.75, 1.0]) {
      final path = Path();
      for (int i = 0; i < n; i++) {
        final p = _vertex(center, radius, i, n, lvl);
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      path.close();
      canvas.drawPath(
        path,
        Paint()
          ..color       = const Color(0xFFD0DFF0)
          ..style       = PaintingStyle.stroke
          ..strokeWidth = lvl == 1.0 ? 1.0 : 0.7,
      );
    }

    // ── Spokes (selected one is brighter) ─────────────────────────────────────
    for (int i = 0; i < n; i++) {
      canvas.drawLine(
        center,
        _vertex(center, radius, i, n, 1.0),
        Paint()
          ..color       = i == selected
              ? color.withAlpha(90)
              : const Color(0xFFD0DFF0)
          ..strokeWidth = i == selected ? 1.5 : 0.8,
      );
    }

    // ── Background polygon (all axes, dimmed) ─────────────────────────────────
    final bgPath = Path();
    for (int i = 0; i < n; i++) {
      final frac = (axes[i].percentage.clamp(0.0, 100.0) / 100.0) * animT;
      final p    = _vertex(center, radius, i, n, frac);
      i == 0 ? bgPath.moveTo(p.dx, p.dy) : bgPath.lineTo(p.dx, p.dy);
    }
    bgPath.close();

    canvas.drawPath(
      bgPath,
      Paint()
        ..shader = RadialGradient(
          colors: [_kPrimary.withAlpha(40), _kPrimary.withAlpha(15)],
        ).createShader(Rect.fromCircle(center: center, radius: radius))
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      bgPath,
      Paint()
        ..color       = _kPrimary.withAlpha(80)
        ..style       = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // ── Dimmed dots for non-selected axes ─────────────────────────────────────
    for (int i = 0; i < n; i++) {
      if (i == selected) continue;
      final frac = (axes[i].percentage.clamp(0.0, 100.0) / 100.0) * animT;
      if (frac < 0.02) continue;
      final p = _vertex(center, radius, i, n, frac);
      canvas.drawCircle(p, 3.0, Paint()..color = _kPrimary.withAlpha(100));
      canvas.drawCircle(p, 1.5, Paint()..color = Colors.white);
    }

    // ── Highlighted dot for selected axe ─────────────────────────────────────
    final selFrac = (axes[selected].percentage.clamp(0.0, 100.0) / 100.0) * animT;
    final selPt   = _vertex(center, radius, selected, n, selFrac);

    // Glow
    canvas.drawCircle(
      selPt, 10,
      Paint()
        ..color      = color.withAlpha(70)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas.drawCircle(selPt, 7.0, Paint()..color = color);
    canvas.drawCircle(selPt, 3.5, Paint()..color = Colors.white);

    // Value label next to selected dot
    if (animT > 0.6) {
      final labelOpacity = ((animT - 0.6) / 0.4).clamp(0.0, 1.0);
      final selAngle     = _startAngle + selected * (2 * math.pi / n);
      final pctTp = TextPainter(
        text: TextSpan(
          text: '${axes[selected].percentage.round()}%',
          style: TextStyle(
            color:      color.withAlpha((240 * labelOpacity).round()),
            fontSize:   13,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final dx = math.cos(selAngle) * 16;
      final dy = math.sin(selAngle) * 16;
      pctTp.paint(
        canvas,
        Offset(
          selPt.dx + dx - pctTp.width  / 2,
          selPt.dy + dy - pctTp.height / 2,
        ),
      );
    }

    // ── Axis-number labels ────────────────────────────────────────────────────
    final labelOpacity = ((animT - 0.5) / 0.5).clamp(0.0, 1.0);
    if (labelOpacity <= 0) return;

    for (int i = 0; i < n; i++) {
      final angle      = _startAngle + i * (2 * math.pi / n);
      final isSelected = i == selected;
      final lx = center.dx + (radius + pad - 6) * math.cos(angle);
      final ly = center.dy + (radius + pad - 6) * math.sin(angle);

      final tp = TextPainter(
        text: TextSpan(
          text: '${i + 1}',
          style: TextStyle(
            color: isSelected
                ? color.withAlpha((240 * labelOpacity).round())
                : const Color(0xFF4A6080),
            fontSize:   isSelected ? 12 : 9,
            fontWeight: isSelected ? FontWeight.w900 : FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(lx - tp.width / 2, ly - tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(_HighlightRadarPainter old) =>
      old.animT != animT || old.selected != selected;
}

// ══════════════════════════════════════════════════════════════════════════════
// _AxeDonutCard — score obtained vs remaining potential
// ══════════════════════════════════════════════════════════════════════════════

class _AxeDonutCard extends StatelessWidget {
  final AxeResult axe;
  final Color     color;

  const _AxeDonutCard({required this.axe, required this.color});

  @override
  Widget build(BuildContext context) {
    final pct       = axe.percentage.clamp(0.0, 100.0);
    final remaining = 100.0 - pct;

    return _GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionLabel(
            icon:  Icons.donut_large_rounded,
            label: 'Score obtenu vs potentiel',
          ),
          const SizedBox(height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // ── Donut ─────────────────────────────────────────────────
              SizedBox(
                width: 160, height: 160,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.0, end: 1.0),
                  duration: const Duration(milliseconds: 1200),
                  curve: Curves.easeOutCubic,
                  builder: (_, t, __) => CustomPaint(
                    painter: _AxeDonutPainter(
                      pct:   pct,
                      color: color,
                      animT: t,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 20),
              // ── Legend ────────────────────────────────────────────────
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _LegendRow(
                      color: color,
                      label: 'Score atteint',
                      value: '${pct.toStringAsFixed(1)}%',
                    ),
                    const SizedBox(height: 14),
                    _LegendRow(
                      color: const Color(0xFFD0E3F5),
                      label: 'Potentiel\nrestant',
                      value: '${remaining.toStringAsFixed(1)}%',
                    ),
                    if (axe.maxScore > 0) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color:        const Color(0xFFF0F5FB),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFD0E3F5)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Score brut',
                              style: TextStyle(
                                color:    _kTextMedium,
                                fontSize: 11,
                              ),
                            ),
                            Text(
                              '${axe.score.toStringAsFixed(0)} / ${axe.maxScore.toStringAsFixed(0)} pts',
                              style: TextStyle(
                                color:      color,
                                fontSize:   11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AxeDonutPainter extends CustomPainter {
  final double pct;
  final Color  color;
  final double animT;

  const _AxeDonutPainter({
    required this.pct,
    required this.color,
    required this.animT,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx     = size.width  / 2;
    final cy     = size.height / 2;
    final center = Offset(cx, cy);
    const stroke = 28.0;
    final radius = size.width / 2 - stroke / 2 - 2;
    final rect   = Rect.fromCircle(center: center, radius: radius);

    // Background ring
    canvas.drawCircle(
      center, radius,
      Paint()
        ..color       = const Color(0xFFE0EEF8)
        ..style       = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );

    // Achieved arc
    const startAngle = -math.pi / 2;
    final sweep      = 2 * math.pi * (pct / 100) * animT;

    if (sweep > 0.01) {
      // Glow
      canvas.drawArc(
        rect, startAngle, sweep, false,
        Paint()
          ..color       = color.withAlpha(60)
          ..style       = PaintingStyle.stroke
          ..strokeWidth = stroke + 8
          ..maskFilter  = const MaskFilter.blur(BlurStyle.normal, 10),
      );
      // Main arc with gradient
      canvas.drawArc(
        rect, startAngle, sweep, false,
        Paint()
          ..shader = SweepGradient(
            startAngle: startAngle,
            endAngle:   startAngle + sweep,
            colors:     [color.withAlpha(180), color],
          ).createShader(rect)
          ..style       = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap   = StrokeCap.round,
      );
    }

    // Center: percentage + "score"
    final pctTp = TextPainter(
      text: TextSpan(
        text: '${pct.round()}%',
        style: TextStyle(
          color:        color,
          fontSize:     28,
          fontWeight:   FontWeight.w800,
          height:       1.0,
          letterSpacing: -0.5,
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign:     TextAlign.center,
    )..layout();

    final subTp = TextPainter(
      text: TextSpan(
        text: 'score',
        style: const TextStyle(
          color:      _kTextMedium,
          fontSize:   10,
          fontWeight: FontWeight.w500,
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign:     TextAlign.center,
    )..layout();

    const gap    = 3.0;
    final totalH = pctTp.height + gap + subTp.height;
    pctTp.paint(canvas, Offset(cx - pctTp.width / 2, cy - totalH / 2));
    subTp.paint(
      canvas,
      Offset(cx - subTp.width / 2, cy - totalH / 2 + pctTp.height + gap),
    );
  }

  @override
  bool shouldRepaint(_AxeDonutPainter old) =>
      old.animT != animT || old.pct != pct || old.color != color;
}

// ══════════════════════════════════════════════════════════════════════════════
// Shared UI micro-widgets  (same design as result_screen.dart)
// ══════════════════════════════════════════════════════════════════════════════

class _LegendRow extends StatelessWidget {
  final Color  color;
  final String label;
  final String value;

  const _LegendRow({
    required this.color,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 11, height: 11,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
            boxShadow: [BoxShadow(color: color.withAlpha(100), blurRadius: 6)],
          ),
        ),
        const SizedBox(width: 10),
          Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color:      _kTextMedium,
              fontSize:   12,
              fontWeight: FontWeight.w500,
              height:     1.3,
            ),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            color:      _kTextDark,
            fontSize:   14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _GlassCard extends StatelessWidget {
  final Widget child;

  const _GlassCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width:   double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color:        Colors.white,
        borderRadius: BorderRadius.circular(20),
        border:       Border.all(color: _kCardBorder),
        boxShadow: [
          BoxShadow(
            color:      Colors.black.withAlpha(10),
            blurRadius: 8,
            offset:     const Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final IconData icon;
  final String   label;

  const _SectionLabel({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 28, height: 28,
          decoration: BoxDecoration(
            shape:  BoxShape.circle,
            color:  _kPrimary.withAlpha(20),
            border: Border.all(color: _kPrimary.withAlpha(60)),
          ),
          child: Icon(icon, size: 14, color: _kPrimary),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color:        _kTextDark,
              fontWeight:   FontWeight.w700,
              fontSize:     14,
              letterSpacing: -0.2,
            ),
          ),
        ),
      ],
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String status;
  final Color  color;

  const _StatusBadge({required this.status, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
      decoration: BoxDecoration(
        color:        color.withAlpha(30),
        border:       Border.all(color: color.withAlpha(120), width: 1.5),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10, height: 10,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color),
          ),
          const SizedBox(width: 10),
          Text(
            status.toUpperCase(),
            style: TextStyle(
              color:        color,
              fontWeight:   FontWeight.w800,
              fontSize:     14,
              letterSpacing: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  final String value;
  final String subtitle;
  final Color  color;

  const _StatBox({
    required this.value,
    required this.subtitle,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize:     18,
            fontWeight:   FontWeight.w800,
            color:        color,
            letterSpacing: -0.5,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 3),
        Text(
          subtitle,
          style: const TextStyle(
            fontSize:   10,
            color:      _kTextMedium,
            fontWeight: FontWeight.w500,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
