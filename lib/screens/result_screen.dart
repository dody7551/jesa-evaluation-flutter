import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/axe_result.dart';
import '../models/evaluation_result.dart';

// ─── Colour palette ────────────────────────────────────────────────────────────
const _kPrimary    = Color(0xFF2D7DD2);
const _kBlue       = Color(0xFF2D7DD2);
const _kPurple     = Color(0xFF7E57C2);
const _kRed        = Color(0xFFD95F5F);
const _kOrange     = Color(0xFFE67E22);
const _kGreen      = Color(0xFF3DAA6D);
const _kBg         = Color(0xFFF0F5FB);
const _kTextDark   = Color(0xFF1A2B42);
const _kTextMedium = Color(0xFF4A6080);
const _kCardBorder = Color(0xFFD0E3F5);

// ─── Status → colour ──────────────────────────────────────────────────────────
Color _statusColor(String status) {
  switch (status.toUpperCase()) {
    case 'EXCELLENT': return _kGreen;
    case 'BON':       return const Color(0xFF26A650);
    case 'MOYEN':     return _kOrange;
    case 'FAIBLE':
    case 'CRITIQUE':  return _kRed;
    case 'INCOMPLET': return Colors.grey;
    default:          return Colors.grey;
  }
}

// ─── Score % → label niveau lisible ───────────────────────────────────────────
String _levelLabel(double pct) {
  if (pct >= 85) return 'Excellent';
  if (pct >= 70) return 'Bon';
  if (pct >= 50) return 'Moyen';
  return 'Critique';
}

Color _levelColor(double pct) {
  if (pct >= 85) return _kGreen;
  if (pct >= 70) return const Color(0xFF26A650);
  if (pct >= 50) return _kOrange;
  return _kRed;
}

/// Format propre pour le ratio score/4 — supprime les zéros inutiles.
String _scoreRatio(double pct) {
  final v = (pct / 25).clamp(0.0, 4.0);
  // e.g. 3.0 → "3.0/4", 2.40 → "2.4/4", 0 → "0/4"
  return '${v % 1 == 0 ? v.toInt() : v.toStringAsFixed(1)}/4';
}

/// Format % sans décimale inutile (ex: "72%" au lieu de "72.0%").
String _pct(double v) => '${v.round()}%';

// ══════════════════════════════════════════════════════════════════════════════
// ResultScreen
// ══════════════════════════════════════════════════════════════════════════════

class ResultScreen extends StatelessWidget {
  final EvaluationResult result;

  /// When non-null the screen operates in **axis mode**: all displayed
  /// values (gauge, stats, charts) are scoped to this single axis.
  final AxeResult?       selectedAxis;

  /// Full axis list — needed to draw the multi-axis radar in axis mode.
  final List<AxeResult>? allAxes;

  /// 0-based index of [selectedAxis] inside [allAxes] (for the label).
  final int?             axeIndex;

  const ResultScreen({
    super.key,
    required this.result,
    this.selectedAxis,
    this.allAxes,
    this.axeIndex,
  });

  @override
  Widget build(BuildContext context) {
    // ── Mode switch ─────────────────────────────────────────────────────────
    final isAxisMode     = selectedAxis != null;
    final displayPct     = isAxisMode ? selectedAxis!.percentage : result.percentage;
    final displayStatus  = isAxisMode ? selectedAxis!.status     : result.status;
    final sColor         = _statusColor(displayStatus);
    final displayCompl   = isAxisMode
        ? (displayPct / 100).clamp(0.0, 1.0)
        : result.completionRate.clamp(0.0, 1.0);
    final effectiveAxes  = allAxes ?? result.axes;

    final rec = _RecEngine.analyze(
      displayPct,
      isAxisMode
          ? {selectedAxis!.name: (score: 0, maxScore: 0, pct: displayPct)}
          : {for (final a in result.axes) a.name: (score: 0, maxScore: 0, pct: a.percentage)},
    );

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
                      child: isAxisMode
                          ? Column(
                              children: [
                                Text(
                                  'Axe ${axeIndex! + 1}',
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
                                  selectedAxis!.name,
                                  textAlign: TextAlign.center,
                                  maxLines:  2,
                                  overflow:  TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color:      _kTextDark,
                                    fontSize:   13,
                                    fontWeight: FontWeight.w600,
                                    height:     1.3,
                                  ),
                                ),
                              ],
                            )
                          : const Text(
                              'Résultats de l\'Évaluation',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color:        _kTextDark,
                                fontSize:     18,
                                fontWeight:   FontWeight.w700,
                                letterSpacing: -0.3,
                              ),
                            ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
                const SizedBox(height: 16),

                // ── Score gauge ────────────────────────────────────────
                _ScoreGauge(
                  pct:      displayPct,
                  color:    sColor,
                  subtitle: isAxisMode ? 'Axe ${axeIndex! + 1}' : 'Score global',
                ),
                const SizedBox(height: 20),

                // ── Status badge ─ utilise le niveau calculé depuis le score ──
                _StatusBadge(
                  status: _levelLabel(displayPct),
                  color:  _levelColor(displayPct),
                ),
                const SizedBox(height: 24),

                // ── Stats row ──────────────────────────────────────────
                _GlassCard(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: isAxisMode
                        ? [
                            _StatBox(
                              value:    _scoreRatio(displayPct),
                              subtitle: 'Score moy.',
                              color:    sColor,
                            ),
                            _StatBox(
                              value:    _pct(displayPct),
                              subtitle: 'Niveau',
                              color:    _levelColor(displayPct),
                            ),
                            _StatBox(
                              value: selectedAxis!.maxScore > 0
                                  ? '${selectedAxis!.score.toStringAsFixed(0)}/${selectedAxis!.maxScore.toStringAsFixed(0)}'
                                  : _pct(displayPct),
                              subtitle: 'Pts obtenus',
                              color:    _kPurple,
                            ),
                          ]
                        : [
                            _StatBox(
                              value:    _scoreRatio(result.percentage),
                              subtitle: 'Score moy.',
                              color:    sColor,
                            ),
                            _StatBox(
                              value:    _pct(result.percentage),
                              subtitle: 'Score global',
                              color:    _levelColor(result.percentage),
                            ),
                            _StatBox(
                              value:    _pct(result.completionRate * 100),
                              subtitle: 'Complété',
                              color:    _kPurple,
                            ),
                          ],
                  ),
                ),
                const SizedBox(height: 12),

                // ── Score / completion bar ─────────────────────────────
                _GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _SectionLabel(
                        icon:  isAxisMode
                            ? Icons.trending_up_rounded
                            : Icons.check_circle_outline_rounded,
                        label: isAxisMode ? 'Score de l\'axe' : 'Taux de Complétude',
                      ),
                      const SizedBox(height: 14),
                      _AnimatedBar(
                        value: displayCompl,
                        color: isAxisMode ? sColor : _kBlue,
                        label: isAxisMode
                            ? _pct(displayPct)
                            : _pct(result.completionRate * 100),
                      ),
                    ],
                  ),
                ),

                // ── Radar chart ────────────────────────────────────────
                if (effectiveAxes.length > 1) ...[
                  const SizedBox(height: 12),
                  _RadarChartCard(axes: effectiveAxes),
                ],

                // ── Donut chart ────────────────────────────────────────
                if (isAxisMode) ...[
                  const SizedBox(height: 12),
                  _SingleAxisDonutCard(axe: selectedAxis!, color: sColor),
                ] else if (result.axes.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _DonutChartCard(axes: result.axes),
                ],

                // ── Axes breakdown (global mode only) ──────────────────
                if (!isAxisMode && result.axes.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _GlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _SectionLabel(
                          icon:  Icons.bar_chart_rounded,
                          label: 'Résultats par axe',
                        ),
                        const SizedBox(height: 16),
                        ...result.axes.asMap().entries.map(
                          (e) => _AxeTile(
                            result:   result,
                            axe:      e.value,
                            allAxes:  result.axes,
                            axeIndex: e.key,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // ── Recommendations ────────────────────────────────────
                const SizedBox(height: 12),
                _RecommendationCard(rec: rec),
                const SizedBox(height: 28),

                // ── Action buttons ─────────────────────────────────────
                if (isAxisMode) ...[
                  _GradientBtn(
                    icon:      Icons.assessment_rounded,
                    label:     'Résultats globaux',
                    onPressed: () => Navigator.pop(context),
                  ),
                ] else ...[
                  _GradientBtn(
                    icon:      Icons.home_rounded,
                    label:     'Retour à l\'accueil',
                    onPressed: () =>
                        Navigator.of(context).popUntil((r) => r.isFirst),
                  ),
                  const SizedBox(height: 10),
                  _OutlineBtn(
                    icon:      Icons.history_rounded,
                    label:     'Voir l\'historique',
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ],
            ),
          ),
        ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// _AxeTile — one row per audit axe
// ══════════════════════════════════════════════════════════════════════════════

class _AxeTile extends StatelessWidget {
  final EvaluationResult result;
  final AxeResult        axe;
  final List<AxeResult>  allAxes;
  final int              axeIndex;

  const _AxeTile({
    required this.result,
    required this.axe,
    required this.allAxes,
    required this.axeIndex,
  });

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(axe.status);

    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ResultScreen(
            result:       result,
            selectedAxis: axe,
            allAxes:      allAxes,
            axeIndex:     axeIndex,
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Name + status badge + chevron
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    axe.name,
                    style: const TextStyle(
                      color:      _kTextDark,
                      fontSize:   13,
                      fontWeight: FontWeight.w600,
                      height:     1.35,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color:        color.withAlpha(30),
                    borderRadius: BorderRadius.circular(20),
                    border:       Border.all(color: color.withAlpha(80)),
                  ),
                  child: Text(
                    axe.status.toUpperCase(),
                    style: TextStyle(
                      color:        color,
                      fontSize:     9,
                      fontWeight:   FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.chevron_right_rounded,
                  color: _kTextMedium,
                  size: 18,
                ),
              ],
            ),
            const SizedBox(height: 7),
            // Progress bar + score
            _AnimatedBar(
              value:    (axe.percentage / 100).clamp(0.0, 1.0),
              color:    color,
              label:    _pct(axe.percentage),
              trailing: _scoreRatio(axe.percentage),
            ),
          ],
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// _DonutChartCard — donut chart showing axe-level distribution
// ══════════════════════════════════════════════════════════════════════════════

/// One slice of the donut.
class _DonutSlice {
  final String label;
  final Color  color;
  final int    count;

  const _DonutSlice({
    required this.label,
    required this.color,
    required this.count,
  });
}

class _DonutChartCard extends StatelessWidget {
  final List<AxeResult> axes;

  const _DonutChartCard({required this.axes});

  List<_DonutSlice> _slices() {
    int incomplet = 0, faible = 0, moyen = 0, excellent = 0;
    for (final a in axes) {
      switch (a.status.toUpperCase()) {
        case 'EXCELLENT': excellent++; break;
        case 'MOYEN':     moyen++;     break;
        case 'FAIBLE':    faible++;    break;
        default:          incomplet++; break;
      }
    }
    return [
      _DonutSlice(label: 'Élémentaire', color: Colors.grey.shade500, count: incomplet),
      _DonutSlice(label: 'Basique',     color: _kRed,                count: faible),
      _DonutSlice(label: 'Avancé',      color: _kOrange,             count: moyen),
      _DonutSlice(label: 'Excellent',   color: _kGreen,              count: excellent),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final slices = _slices();
    final total  = axes.length;

    return _GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionLabel(
            icon:  Icons.donut_large_rounded,
            label: 'Distribution des niveaux',
          ),
          const SizedBox(height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // ── Donut ───────────────────────────────────────────────
              SizedBox(
                width:  160,
                height: 160,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.0, end: 1.0),
                  duration: const Duration(milliseconds: 1200),
                  curve: Curves.easeOutCubic,
                  builder: (_, t, __) => CustomPaint(
                    painter: _DonutPainter(
                      slices: slices,
                      total:  total,
                      animT:  t,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 20),
              // ── Legend ──────────────────────────────────────────────
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: slices.map((s) {
                    final pct = total > 0
                        ? (s.count / total * 100).round()
                        : 0;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        children: [
                          Container(
                            width: 10, height: 10,
                            decoration: BoxDecoration(
                              shape:  BoxShape.circle,
                              color:  s.color,
                              boxShadow: [
                                BoxShadow(
                                  color:      s.color.withAlpha(120),
                                  blurRadius: 6,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              s.label,
                              style: const TextStyle(
                                color:      _kTextMedium,
                                fontSize:   12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          Text(
                            '${s.count}',
                            style: TextStyle(
                              color:      s.color,
                              fontSize:   16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '($pct%)',
                            style: const TextStyle(
                              color:   _kTextMedium,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────

class _DonutPainter extends CustomPainter {
  final List<_DonutSlice> slices;
  final int    total;
  final double animT; // 0 → 1

  const _DonutPainter({
    required this.slices,
    required this.total,
    required this.animT,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (total == 0) return;

    final cx      = size.width  / 2;
    final cy      = size.height / 2;
    final center  = Offset(cx, cy);
    const stroke  = 30.0;
    final radius  = size.width / 2 - stroke / 2 - 2;
    final rect    = Rect.fromCircle(center: center, radius: radius);

    // Background ring
    canvas.drawCircle(
      center, radius,
      Paint()
        ..color       = const Color(0xFFE0EEF8)
        ..style       = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );

    // Active slices
    final nonEmpty      = slices.where((s) => s.count > 0).toList();
    const gapRad        = 0.06; // gap between slices in radians
    final totalGap      = gapRad * nonEmpty.length;
    final availableSweep = (2 * math.pi - totalGap) * animT;

    final arcPaint = Paint()
      ..style       = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap   = StrokeCap.butt;

    double angle = -math.pi / 2; // start at top

    for (final s in nonEmpty) {
      final sweep = availableSweep * (s.count / total);

      // Glow layer
      canvas.drawArc(
        rect, angle, sweep, false,
        Paint()
          ..color       = s.color.withAlpha(60)
          ..style       = PaintingStyle.stroke
          ..strokeWidth = stroke + 6
          ..maskFilter  = const MaskFilter.blur(BlurStyle.normal, 8),
      );

      // Main arc
      arcPaint.color = s.color;
      canvas.drawArc(rect, angle, sweep, false, arcPaint);

      // Bright leading edge cap
      final tipAngle = angle + sweep;
      final tipX     = cx + radius * math.cos(tipAngle);
      final tipY     = cy + radius * math.sin(tipAngle);
      canvas.drawCircle(
        Offset(tipX, tipY), stroke / 2,
        Paint()..color = s.color.withAlpha(180),
      );

      angle += sweep + gapRad;
    }

    // Center label
    final countTp = TextPainter(
      text: const TextSpan(
        children: [
          TextSpan(
            text: '',
            style: TextStyle(
              color:        _kTextDark,
              fontSize:     32,
              fontWeight:   FontWeight.w800,
              height:       1.0,
              letterSpacing: -1,
            ),
          ),
        ],
      ),
      textDirection: TextDirection.ltr,
      textAlign:     TextAlign.center,
    )..layout();

    // rebuild with the actual value
    final countTp2 = TextPainter(
      text: TextSpan(
        text: '$total',
        style: const TextStyle(
          color:        _kTextDark,
          fontSize:     32,
          fontWeight:   FontWeight.w800,
          height:       1.0,
          letterSpacing: -1,
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign:     TextAlign.center,
    )..layout();

    final subtitleTp = TextPainter(
      text: const TextSpan(
        text: 'axes',
        style: TextStyle(
          color:      _kTextMedium,
          fontSize:   11,
          fontWeight: FontWeight.w500,
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign:     TextAlign.center,
    )..layout();

    const gap = 3.0;
    final totalH = countTp2.height + gap + subtitleTp.height;
    countTp2.paint(
      canvas,
      Offset(cx - countTp2.width / 2, cy - totalH / 2),
    );
    subtitleTp.paint(
      canvas,
      Offset(cx - subtitleTp.width / 2, cy - totalH / 2 + countTp2.height + gap),
    );
  }

  @override
  bool shouldRepaint(_DonutPainter old) =>
      old.animT != animT || old.total != total;
}

// ══════════════════════════════════════════════════════════════════════════════
// _SingleAxisDonutCard — axis-mode donut: achieved score vs remaining potential
// ══════════════════════════════════════════════════════════════════════════════

class _SingleAxisDonutCard extends StatelessWidget {
  final AxeResult axe;
  final Color     color;

  const _SingleAxisDonutCard({required this.axe, required this.color});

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
                    painter: _SingleAxisDonutPainter(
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
                    _LegendDot(
                      color: color,
                      label: 'Score atteint',
                      value: _pct(pct),
                    ),
                    if (remaining > 0) ...[
                      const SizedBox(height: 14),
                      _LegendDot(
                        color: _kCardBorder,
                        label: 'Potentiel\nrestant',
                        value: _pct(remaining),
                      ),
                    ],
                    if (axe.maxScore > 0) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color:        _kBg,
                          borderRadius: BorderRadius.circular(10),
                          border:       Border.all(color: _kCardBorder),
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

class _SingleAxisDonutPainter extends CustomPainter {
  final double pct;
  final Color  color;
  final double animT;

  const _SingleAxisDonutPainter({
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
      canvas.drawArc(
        rect, startAngle, sweep, false,
        Paint()
          ..color       = color.withAlpha(60)
          ..style       = PaintingStyle.stroke
          ..strokeWidth = stroke + 8
          ..maskFilter  = const MaskFilter.blur(BlurStyle.normal, 10),
      );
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

    // Center label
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
      text: const TextSpan(
        text: 'score',
        style: TextStyle(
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
  bool shouldRepaint(_SingleAxisDonutPainter old) =>
      old.animT != animT || old.pct != pct || old.color != color;
}

/// Compact legend row used inside [_SingleAxisDonutCard].
class _LegendDot extends StatelessWidget {
  final Color  color;
  final String label;
  final String value;

  const _LegendDot({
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
            shape:     BoxShape.circle,
            color:     color,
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

// ══════════════════════════════════════════════════════════════════════════════
// _RadarChartCard — spider/web chart, one spoke per axe
// ══════════════════════════════════════════════════════════════════════════════

class _RadarChartCard extends StatelessWidget {
  final List<AxeResult> axes;

  const _RadarChartCard({required this.axes});

  @override
  Widget build(BuildContext context) {
    return _GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionLabel(
            icon:  Icons.radar,
            label: 'Profil radar par axe',
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 290,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.0, end: 1.0),
              duration: const Duration(milliseconds: 1400),
              curve: Curves.easeOutCubic,
              builder: (_, t, __) => CustomPaint(
                painter: _RadarPainter(axes: axes, animT: t),
                size: Size.infinite,
              ),
            ),
          ),
          const SizedBox(height: 8),
          // Legend: axis number → short name
          Wrap(
            spacing: 10,
            runSpacing: 6,
            children: List.generate(axes.length, (i) {
              final name = axes[i].name;
              // Extract just the leading number+dot prefix (e.g. "3.")
              final short = name.length > 30
                  ? '${name.substring(0, 30).trimRight()}…'
                  : name;
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 18, height: 18,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _kBlue.withAlpha(40),
                      border: Border.all(color: _kBlue.withAlpha(100)),
                    ),
                    child: Text(
                      '${i + 1}',
                      style: const TextStyle(
                        fontSize: 8,
                        fontWeight: FontWeight.w800,
                        color: _kPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 5),
                  SizedBox(
                    width: 130,
                    child: Text(
                      short,
                      style: const TextStyle(
                        fontSize: 9,
                        color: _kTextMedium,
                        height: 1.3,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────

class _RadarPainter extends CustomPainter {
  final List<AxeResult> axes;
  final double animT; // 0 → 1

  _RadarPainter({required this.axes, required this.animT});

  static const double _startAngle = -math.pi / 2;

  Offset _vertex(Offset center, double radius, int i, int n, double fraction) {
    final angle = _startAngle + i * (2 * math.pi / n);
    return Offset(
      center.dx + fraction * radius * math.cos(angle),
      center.dy + fraction * radius * math.sin(angle),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (axes.isEmpty) return;

    final n      = axes.length;
    final center = Offset(size.width / 2, size.height / 2);
    const pad    = 28.0; // space for axis-number labels
    final radius = math.min(size.width, size.height) / 2 - pad;

    // ── Grid rings at 25 / 50 / 75 / 100 % ──────────────────────────────────
    for (final lvl in [0.25, 0.5, 0.75, 1.0]) {
      final gridPath = Path();
      for (int i = 0; i < n; i++) {
        final p = _vertex(center, radius, i, n, lvl);
        i == 0 ? gridPath.moveTo(p.dx, p.dy) : gridPath.lineTo(p.dx, p.dy);
      }
      gridPath.close();
      canvas.drawPath(
        gridPath,
        Paint()
          ..color       = const Color(0xFFD0DFF0).withAlpha(lvl == 1.0 ? 200 : 120)
          ..style       = PaintingStyle.stroke
          ..strokeWidth = lvl == 1.0 ? 1.0 : 0.6,
      );
    }

    // ── Spoke lines ───────────────────────────────────────────────────────────
    final spokePaint = Paint()
      ..color       = const Color(0xFFD0DFF0)
      ..strokeWidth = 0.8;
    for (int i = 0; i < n; i++) {
      canvas.drawLine(center, _vertex(center, radius, i, n, 1.0), spokePaint);
    }

    // ── Filled data polygon ───────────────────────────────────────────────────
    final dataPath = Path();
    for (int i = 0; i < n; i++) {
      final frac = (axes[i].percentage.clamp(0.0, 100.0) / 100.0) * animT;
      final p    = _vertex(center, radius, i, n, frac);
      i == 0 ? dataPath.moveTo(p.dx, p.dy) : dataPath.lineTo(p.dx, p.dy);
    }
    dataPath.close();

    // gradient fill
    canvas.drawPath(
      dataPath,
      Paint()
        ..shader = RadialGradient(
          colors: [_kBlue.withAlpha(190), _kPurple.withAlpha(80)],
        ).createShader(Rect.fromCircle(center: center, radius: radius))
        ..style = PaintingStyle.fill,
    );

    // stroke
    canvas.drawPath(
      dataPath,
      Paint()
        ..color       = _kBlue.withAlpha(220)
        ..style       = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeJoin  = StrokeJoin.round,
    );

    // ── Data-point dots ───────────────────────────────────────────────────────
    for (int i = 0; i < n; i++) {
      final frac = (axes[i].percentage.clamp(0.0, 100.0) / 100.0) * animT;
      if (frac < 0.02) continue; // skip near-zero dots
      final p = _vertex(center, radius, i, n, frac);
      canvas.drawCircle(p, 4.5, Paint()..color = _kBlue);
      canvas.drawCircle(p, 2.5, Paint()..color = Colors.white);
    }

    // ── Axis number labels (fade in during second half of animation) ──────────
    final labelOpacity = ((animT - 0.5) / 0.5).clamp(0.0, 1.0);
    if (labelOpacity <= 0) return;

    for (int i = 0; i < n; i++) {
      final angle = _startAngle + i * (2 * math.pi / n);
      final lx    = center.dx + (radius + pad - 6) * math.cos(angle);
      final ly    = center.dy + (radius + pad - 6) * math.sin(angle);

      final pct  = axes[i].percentage.clamp(0.0, 100.0);
      final col  = _statusColor(axes[i].status);

      // Number bubble (numTp2 used below, defined after paint)
      final numTp2 = TextPainter(
        text: TextSpan(
          text: '${i + 1}',
          style: TextStyle(
            color:      const Color(0xFF1A2B42).withAlpha((220 * labelOpacity).round()),
            fontSize:   9,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      numTp2.paint(
        canvas,
        Offset(lx - numTp2.width / 2, ly - numTp2.height / 2),
      );

      // Percentage value near the data vertex (only when meaningful)
      if (pct > 5 && animT > 0.85) {
        final valFrac = pct / 100.0;
        final vp     = _vertex(center, radius, i, n, valFrac);
        final valTp  = TextPainter(
          text: TextSpan(
            text: '${pct.round()}%',
            style: TextStyle(
              color:      col.withAlpha((220 * labelOpacity).round()),
              fontSize:   8,
              fontWeight: FontWeight.w700,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();

        // Offset the label slightly outward along the spoke
        final dx = math.cos(angle) * 10;
        final dy = math.sin(angle) * 10;
        valTp.paint(
          canvas,
          Offset(vp.dx + dx - valTp.width / 2, vp.dy + dy - valTp.height / 2),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_RadarPainter old) =>
      old.animT != animT || old.axes.length != axes.length;
}

// ══════════════════════════════════════════════════════════════════════════════
// _ScoreGauge — animated circular arc with percentage label
// ══════════════════════════════════════════════════════════════════════════════

class _ScoreGauge extends StatelessWidget {
  final double pct;
  final Color  color;
  final String subtitle;

  const _ScoreGauge({
    required this.pct,
    required this.color,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 220,
      height: 220,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: (pct / 100).clamp(0.0, 1.0)),
        duration: const Duration(milliseconds: 1200),
        curve: Curves.easeOutCubic,
        builder: (_, ratio, __) => CustomPaint(
          painter: _GaugePainter(ratio: ratio, color: color),
          child: Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: pct),
              duration: const Duration(milliseconds: 1200),
              curve: Curves.easeOutCubic,
              builder: (_, v, __) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${v.round()}%',
                    style: TextStyle(
                      fontSize:     46,
                      fontWeight:   FontWeight.w800,
                      color:        color,
                      height:       1.0,
                      letterSpacing: -1,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize:   12,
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

class _GaugePainter extends CustomPainter {
  final double ratio;
  final Color  color;

  const _GaugePainter({required this.ratio, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    const stroke     = 16.0;
    const startAngle = -math.pi * 1.25;
    const sweep      = math.pi * 1.5;

    final cx     = size.width  / 2;
    final cy     = size.height / 2;
    final radius = size.width  / 2 - stroke / 2;
    final rect   = Rect.fromCircle(center: Offset(cx, cy), radius: radius);

    canvas.drawArc(
      rect, startAngle, sweep, false,
      Paint()
        ..color       = const Color(0xFFE0EEF8)
        ..strokeWidth = stroke
        ..style       = PaintingStyle.stroke
        ..strokeCap   = StrokeCap.round,
    );

    if (ratio <= 0) return;

    canvas.drawArc(
      rect, startAngle, sweep * ratio, false,
      Paint()
        ..shader = SweepGradient(
          startAngle: startAngle,
          endAngle:   startAngle + sweep * ratio,
          colors: [color.withAlpha(160), color],
        ).createShader(rect)
        ..strokeWidth = stroke
        ..style       = PaintingStyle.stroke
        ..strokeCap   = StrokeCap.round,
    );

    final endAngle = startAngle + sweep * ratio;
    final tipX     = cx + radius * math.cos(endAngle);
    final tipY     = cy + radius * math.sin(endAngle);
    canvas.drawCircle(
      Offset(tipX, tipY), stroke / 2 + 2,
      Paint()
        ..color      = color.withAlpha(130)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawCircle(Offset(tipX, tipY), stroke / 2, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_GaugePainter old) =>
      old.ratio != ratio || old.color != color;
}

// ══════════════════════════════════════════════════════════════════════════════
// Small reusable widgets
// ══════════════════════════════════════════════════════════════════════════════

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

// Animated progress bar used for both global completion and per-axe bars.
class _AnimatedBar extends StatelessWidget {
  final double  value;    // 0.0 – 1.0
  final Color   color;
  final String  label;    // right-side percentage text
  final String? trailing; // optional extra text (e.g. "3.2/4")

  const _AnimatedBar({
    required this.value,
    required this.color,
    required this.label,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: const Duration(milliseconds: 800),
      curve: Curves.easeOut,
      builder: (_, v, __) => Row(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value:            v,
                    minHeight:        8,
                    backgroundColor:  const Color(0xFFE0EEF8),
                    valueColor:       AlwaysStoppedAnimation<Color>(color),
                  ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            label,
            style: TextStyle(
              color:      color,
              fontSize:   12,
              fontWeight: FontWeight.w700,
            ),
          ),
            if (trailing != null) ...[
            const SizedBox(width: 6),
            Text(
              trailing!,
              style: const TextStyle(
                color:    _kTextMedium,
                fontSize: 10,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _GlassCard extends StatelessWidget {
  final Widget child;

  const _GlassCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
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
        Text(
          label,
          style: const TextStyle(
            color:        _kTextDark,
            fontWeight:   FontWeight.w700,
            fontSize:     14,
            letterSpacing: -0.2,
          ),
        ),
      ],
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
            fontSize:     22,
            fontWeight:   FontWeight.w800,
            color:        color,
            letterSpacing: -0.5,
          ),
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

class _GradientBtn extends StatelessWidget {
  final IconData     icon;
  final String       label;
  final VoidCallback onPressed;

  const _GradientBtn({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 54,
      width: double.infinity,
      decoration: BoxDecoration(
        color:        _kPrimary,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color:      _kPrimary.withAlpha(90),
            blurRadius: 18,
            offset:     const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color:        Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap:        onPressed,
          borderRadius: BorderRadius.circular(16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Colors.white, size: 19),
              const SizedBox(width: 9),
              Text(
                label,
                style: const TextStyle(
                  color:      Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize:   15,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OutlineBtn extends StatelessWidget {
  final IconData     icon;
  final String       label;
  final VoidCallback onPressed;

  const _OutlineBtn({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 54,
      width:  double.infinity,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon:  Icon(icon, size: 18),
        label: Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: _kBlue,
          side: BorderSide(color: _kBlue.withAlpha(160), width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Recommendation engine
// ══════════════════════════════════════════════════════════════════════════════

class _Rec {
  final String       title;
  final String       summary;
  final Color        color;
  final IconData     icon;
  final List<String> bullets;
  final String?      weakCategory;
  final String?      categoryTip;

  const _Rec({
    required this.title,
    required this.summary,
    required this.color,
    required this.icon,
    required this.bullets,
    this.weakCategory,
    this.categoryTip,
  });
}

class _RecEngine {
  static _Rec analyze(
    double pct,
    Map<String, ({int score, int maxScore, double pct})> categories,
  ) {
    String? weakCat;
    double  weakPct = 101;
    for (final e in categories.entries) {
      if (e.value.pct < weakPct) {
        weakPct = e.value.pct;
        weakCat = e.key;
      }
    }

    if (pct < 50) {
      return _Rec(
        title:   'Plan d\'action requis',
        summary: 'Des améliorations significatives sont nécessaires pour '
                 'atteindre les standards.',
        color:   _kRed,
        icon:    Icons.warning_amber_rounded,
        bullets: const [
          'Revoir les procédures fondamentales avec votre responsable',
          'Planifier une session de formation dans les 7 prochains jours',
          'Consulter le guide des bonnes pratiques techniques',
          'Définir des objectifs hebdomadaires mesurables et suivis',
        ],
        weakCategory: weakCat,
        categoryTip: weakCat != null
            ? 'Priorité absolue : l\'axe "$weakCat" requiert une '
              'attention immédiate (${weakPct.round()}%).'
            : null,
      );
    } else if (pct <= 75) {
      return _Rec(
        title:   'Axes d\'amélioration',
        summary: 'Bon résultat ! Quelques ajustements ciblés vous '
                 'permettront d\'atteindre l\'excellence.',
        color:   _kOrange,
        icon:    Icons.trending_up_rounded,
        bullets: const [
          'Analyser les réponses manquées pour identifier les lacunes',
          'Renforcer les pratiques sur les axes sous-performants',
          'Partager les bonnes pratiques avec les collègues',
        ],
        weakCategory: weakCat,
        categoryTip: weakCat != null
            ? 'Axe à renforcer en priorité : "$weakCat" (${weakPct.round()}%).'
            : null,
      );
    } else {
      return _Rec(
        title:   'Excellence confirmée',
        summary: 'Félicitations ! Vous démontrez une maîtrise exemplaire '
                 'des procédures.',
        color:   _kGreen,
        icon:    Icons.verified_rounded,
        bullets: const [
          'Continuez à partager votre expertise avec l\'équipe',
          'Proposez-vous pour des missions de mentorat',
          'Maintenez cette rigueur lors des prochaines évaluations',
        ],
        weakCategory: (weakCat != null && weakPct < 90) ? weakCat : null,
        categoryTip: (weakCat != null && weakPct < 90)
            ? 'Pour atteindre 100 % : "$weakCat" peut encore progresser '
              '(${weakPct.round()}%).'
            : null,
      );
    }
  }
}

class _RecommendationCard extends StatelessWidget {
  final _Rec rec;

  const _RecommendationCard({required this.rec});

  @override
  Widget build(BuildContext context) {
    return Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color:        Colors.white,
            borderRadius: BorderRadius.circular(20),
            border:       Border.all(color: rec.color.withAlpha(80)),
            boxShadow: [
              BoxShadow(
                color:      rec.color.withAlpha(20),
                blurRadius: 12,
                offset:     const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      rec.color.withAlpha(50),
                      rec.color.withAlpha(20),
                    ],
                  ),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(20),
                  ),
                  border: Border(
                    bottom: BorderSide(color: rec.color.withAlpha(50)),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 42, height: 42,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [
                            rec.color.withAlpha(100),
                            rec.color.withAlpha(50),
                          ],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color:      rec.color.withAlpha(90),
                            blurRadius: 12,
                          ),
                        ],
                      ),
                      child: Icon(rec.icon, color: Colors.white, size: 22),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            rec.title,
                            style: TextStyle(
                              fontSize:     15,
                              fontWeight:   FontWeight.w800,
                              color:        rec.color,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            rec.summary,
                            style: const TextStyle(
                              fontSize: 12,
                              height:   1.4,
                              color:    _kTextMedium,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Bullets
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.checklist_rounded,
                          size:  13,
                          color: _kTextMedium,
                        ),
                        const SizedBox(width: 6),
                        const Text(
                          'ACTIONS RECOMMANDÉES',
                          style: TextStyle(
                            fontSize:     10,
                            fontWeight:   FontWeight.w700,
                            color:        _kTextMedium,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ...rec.bullets.map(
                      (b) => _BulletItem(text: b, color: rec.color),
                    ),
                  ],
                ),
              ),

              // Weakest-axe tip (optional)
              if (rec.weakCategory != null && rec.categoryTip != null) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical:   10,
                    ),
                        decoration: BoxDecoration(
                      color:        _kBg,
                      borderRadius: BorderRadius.circular(12),
                      border:       Border.all(color: rec.color.withAlpha(50)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 28, height: 28,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: rec.color.withAlpha(30),
                          ),
                          child: Icon(
                            Icons.flag_rounded,
                            size:  15,
                            color: rec.color,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            rec.categoryTip!,
                            style: const TextStyle(
                              fontSize:   12,
                              height:     1.4,
                              fontWeight: FontWeight.w600,
                              color:      _kTextMedium,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ] else
                const SizedBox(height: 16),
            ],
          ),
    );
  }
}

class _BulletItem extends StatelessWidget {
  final String text;
  final Color  color;

  const _BulletItem({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Container(
              width: 6, height: 6,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color,
                boxShadow: [
                  BoxShadow(color: color.withAlpha(120), blurRadius: 4),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 13,
                height:   1.45,
                color:    _kTextMedium,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
