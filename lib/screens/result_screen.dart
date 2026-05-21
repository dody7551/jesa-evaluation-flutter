import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:evaluation_app_flutter/l10n/app_localizations.dart';

import '../agent/screen_context.dart';
import '../agent/screen_context_mixin.dart';
import '../models/axe_result.dart';
import '../models/evaluation_result.dart';
import '../utils/score_engine.dart';
import '../widgets/industrial_thermometer_widget.dart';
import '../providers/agent_state.dart';
import '../providers/dynamic_chart_state.dart';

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

// ─── Score % → label (terminologie industrielle, alignée sur score_engine) ───
String _levelLabel(BuildContext context, double pct) {
  final en = Localizations.localeOf(context).languageCode == 'en';
  return industrialMaturityLabelFromPercent(pct, english: en);
}

Color _levelColor(double pct) => industrialGaugeColorForPercent(pct);

/// Format propre pour la moyenne d'échelle 1–4 renvoyée par le backend.
String _levelOutOf4FromAverage(double averageLevel) =>
    formatAverageLevelOutOf4(averageLevel);

/// Format % sans décimale inutile (ex: "72%" au lieu de "72.0%").
String _pct(double v) => '${v.round()}%';

/// Compact semi-circular gauge for global audit score (industrial palette via [score_engine]).
class _IndustrialRadialGauge extends StatefulWidget {
  final double scorePercent;
  final bool animated;
  final bool english;
  /// Pill UI pour le libellé de maturité industriel (écran résultat global).
  final bool showLevelPill;

  const _IndustrialRadialGauge({
    required this.scorePercent,
    this.animated = true,
    this.english = false,
    this.showLevelPill = false,
  });

  @override
  State<_IndustrialRadialGauge> createState() => _IndustrialRadialGaugeState();
}

class _IndustrialRadialGaugeState extends State<_IndustrialRadialGauge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late Animation<double> _tween;
  double _displayPct = 0;

  static const _d = Duration(milliseconds: 900);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _d);
    final target = widget.scorePercent.clamp(0.0, 100.0);
    final start = widget.animated ? 0.0 : target;
    _displayPct = start;
    _tween = Tween<double>(begin: start, end: target).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );
    _controller.addListener(() {
      setState(() => _displayPct = _tween.value);
    });
    if (widget.animated) {
      _controller.forward();
    } else {
      _controller.value = 1.0;
      _displayPct = target;
    }
  }

  @override
  void didUpdateWidget(covariant _IndustrialRadialGauge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scorePercent != widget.scorePercent ||
        oldWidget.animated != widget.animated) {
      final target = widget.scorePercent.clamp(0.0, 100.0);
      final from = widget.animated ? _displayPct : target;
      _tween = Tween<double>(begin: from, end: target).animate(
        CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
      );
      if (widget.animated) {
        _controller.forward(from: 0);
      } else {
        _controller.value = 1.0;
        setState(() => _displayPct = target);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pct = _displayPct.clamp(0.0, 100.0);
    final color = industrialGaugeColorForPercent(pct);
    final label = industrialMaturityLabelFromPercent(
      pct,
      english: widget.english,
      logLabel: false,
    );
    final sw = MediaQuery.sizeOf(context).width;
    final gaugeW = math.min(280.0, sw - 72);
    const stroke = 14.0;
    final radius = (gaugeW / 2) - stroke - 2;
    final arcBoxH = radius + stroke + 4;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: gaugeW,
          height: arcBoxH,
          child: CustomPaint(
            size: Size(gaugeW, arcBoxH),
            painter: _SemiGaugePainter(
              ratio: (pct / 100).clamp(0.0, 1.0),
              valueColor: color,
              trackColor: const Color(0xFFE0EEF8),
              strokeWidth: stroke,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '${pct.round()}%',
          style: TextStyle(
            fontSize:     sw < 360 ? 32 : 36,
            fontWeight:   FontWeight.w800,
            color:        color,
            height:       1.0,
            letterSpacing: -1,
          ),
        ),
        const SizedBox(height: 10),
        if (widget.showLevelPill)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            decoration: BoxDecoration(
              color:        color.withAlpha(32),
              borderRadius: BorderRadius.circular(24),
              border:       Border.all(color: color.withAlpha(140), width: 1.5),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize:     sw < 360 ? 13 : 15,
                fontWeight:   FontWeight.w800,
                color:        color,
                letterSpacing: 0.35,
              ),
            ),
          )
        else
          Text(
            label,
            style: TextStyle(
              fontSize:     14,
              fontWeight:   FontWeight.w700,
              color:        color,
              letterSpacing: -0.2,
            ),
          ),
      ],
    );
  }
}

class _SemiGaugePainter extends CustomPainter {
  final double ratio;
  final Color valueColor;
  final Color trackColor;
  final double strokeWidth;

  _SemiGaugePainter({
    required this.ratio,
    required this.valueColor,
    required this.trackColor,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final r = (w / 2) - strokeWidth - 2;
    final center = Offset(w / 2, r);
    final rect = Rect.fromCircle(center: center, radius: r);
    const start = 0.0;
    const fullSweep = -math.pi;
    final valueSweep = fullSweep * ratio.clamp(0.0, 1.0);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final valuePaint = Paint()
      ..color = valueColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, start, fullSweep, false, trackPaint);
    if (valueSweep.abs() > 0.01) {
      canvas.drawArc(rect, start, valueSweep, false, valuePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SemiGaugePainter oldDelegate) =>
      oldDelegate.ratio != ratio ||
      oldDelegate.valueColor != valueColor ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.strokeWidth != strokeWidth;
}

// ══════════════════════════════════════════════════════════════════════════════
// ResultScreen
// ══════════════════════════════════════════════════════════════════════════════

class ResultScreen extends StatefulWidget {
  final EvaluationResult result;

  /// When non-null the screen operates in **axis mode**: all displayed
  /// values (gauge, stats, charts) are scoped to this single axis.
  final AxeResult?       selectedAxis;

  /// Full axis list — needed to draw the multi-axis radar in axis mode.
  final List<AxeResult>? allAxes;

  /// 0-based index of [selectedAxis] inside [allAxes] (for the label).
  final int?             axeIndex;

  /// Après soumission d’un audit : effectif issu du formulaire ([AuditAxesScreen] / questions chargées).
  final int? completionTotalQuestions;
  final int? completionAnsweredCount;

  /// Après POST /audit/evaluation : niveaux 1–4 réels saisis (ordre quelconque).
  /// Utilisé pour le % industriel global et les seuils UI sans interpolation.
  final List<int>? submissionAnswerLevels;

  /// Par axe (`AuditAxe.nom` = clé), % industriel moyen depuis les réponses (même règle discrète).
  final Map<String, double>? submissionAxisIndustrialPercentByAxeName;

  const ResultScreen({
    super.key,
    required this.result,
    this.selectedAxis,
    this.allAxes,
    this.axeIndex,
    this.completionTotalQuestions,
    this.completionAnsweredCount,
    this.submissionAnswerLevels,
    this.submissionAxisIndustrialPercentByAxeName,
  });

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> with ScreenContextMixin {
  bool get _registerAuditSummaryChart =>
      widget.selectedAxis == null &&
      (widget.allAxes ?? widget.result.axes).length > 1;

  @override
  ScreenContext buildScreenContext() => ScreenContext(
        screenName: 'ResultScreen',
        activeCharts: _registerAuditSummaryChart
            ? const ['auditSummaryRadarChart']
            : const [],
        widgetDescriptors: [
          if (_registerAuditSummaryChart)
            const WidgetDescriptor(
              id:          'auditSummaryRadarChart',
              description: 'Synthèse après « Terminer audit » — graphique « Profil radar par axe » '
                  '(tous les axes, % avancement) ; CHANGE_CHART : RADAR, BAR, LINE, PIE',
              properties:  [],
            ),
        ],
      );

  @override
  void initState() {
    super.initState();
    registerContext();
  }

  Widget _buildGlobalCompletionCard(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final total = widget.completionTotalQuestions;
    final answeredRaw = widget.completionAnsweredCount;
    final hasDetail = total != null && total > 0 && answeredRaw != null;
    int totalSafe = 0;
    int answered = 0;
    if (hasDetail) {
      final t = widget.completionTotalQuestions!;
      final a = widget.completionAnsweredCount!;
      totalSafe = t;
      answered = a.clamp(0, t);
    }
    final remaining = hasDetail ? (totalSafe - answered).clamp(0, totalSafe) : 0;
    final rate = hasDetail
        ? (answered / totalSafe).clamp(0.0, 1.0)
        : widget.result.completionRate.clamp(0.0, 1.0);
    final pctRounded = (rate * 100).round();

    return _GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionLabel(
            icon: Icons.fact_check_outlined,
            label: loc.resultCompletionSectionTitle,
          ),
          const SizedBox(height: 14),
          if (hasDetail) ...[
            Text(
              loc.resultCompletionAnsweredLine(answered, totalSafe),
              style: const TextStyle(
                color:      _kTextDark,
                fontSize:   15,
                fontWeight: FontWeight.w700,
                height:     1.35,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              loc.questionsRemainingCount(remaining),
              style: const TextStyle(
                color:      _kTextMedium,
                fontSize:   14,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
          ] else ...[
            Text(
              loc.resultCompletionDetailsUnknown,
              style: TextStyle(
                color:      _kTextMedium.withAlpha(220),
                fontSize:   13,
                height:     1.4,
              ),
            ),
            const SizedBox(height: 10),
          ],
          Text(
            loc.resultCompletionPercentLine(pctRounded),
            style: const TextStyle(
              color:      _kPrimary,
              fontSize:   16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 14),
          _AnimatedBar(
            value: rate,
            color: _kBlue,
            label: '$pctRounded%',
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    // ── Mode switch ─────────────────────────────────────────────────────────
    final isAxisMode     = widget.selectedAxis != null;
    final effectiveAxesRaw  = widget.allAxes ?? widget.result.axes;
    final axisPctOverrides = widget.submissionAxisIndustrialPercentByAxeName;
    final effectiveAxes = !isAxisMode && axisPctOverrides != null
        ? effectiveAxesRaw
            .map((a) {
              final p = axisPctOverrides[a.name];
              return p != null ? a.copyWith(percentage: p) : a;
            })
            .toList()
        : effectiveAxesRaw;

    final displayPct = isAxisMode
        ? widget.selectedAxis!.percentage
        : (widget.submissionAnswerLevels != null &&
                widget.submissionAnswerLevels!.isNotEmpty
            ? averageIndustrialPercentFromLevels(widget.submissionAnswerLevels!)
            : widget.result.percentage);

    final displayStatus  =
        isAxisMode ? widget.selectedAxis!.status : widget.result.status;
    final sColor         = _statusColor(displayStatus);
    final displayComplAxis = (displayPct / 100).clamp(0.0, 1.0);

    final rec = _RecEngine.analyze(
      displayPct,
      isAxisMode
          ? {widget.selectedAxis!.name: (score: 0, maxScore: 0, pct: displayPct)}
          : {
              for (final a in effectiveAxes)
                a.name: (score: 0, maxScore: 0, pct: a.percentage)
            },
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
                                  'Axe ${(widget.axeIndex ?? 0) + 1}',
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
                                  widget.selectedAxis!.name,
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
                          : Text(
                              loc.resultEvaluationTitle,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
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

                if (isAxisMode) ...[
                  IndustrialThermometerWidget(
                    scorePercent: displayPct.clamp(0.0, 100.0),
                    vertical:     true,
                    height:       260,
                    animated:     true,
                    english:
                        Localizations.localeOf(context).languageCode == 'en',
                    caption: 'Axe ${(widget.axeIndex ?? 0) + 1}',
                  ),
                  const SizedBox(height: 20),
                  _StatusBadge(
                    status: _levelLabel(context, displayPct),
                    color:  _levelColor(displayPct),
                  ),
                  const SizedBox(height: 24),
                  _GlassCard(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _StatBox(
                          value: _levelOutOf4FromAverage(
                              widget.selectedAxis!.score),
                          subtitle: 'Score moy.',
                          color:    sColor,
                        ),
                        _StatBox(
                          value:    _pct(displayPct),
                          subtitle: 'Niveau',
                          color:    _levelColor(displayPct),
                        ),
                        _StatBox(
                          value: widget.selectedAxis!.maxScore > 0
                              ? '${widget.selectedAxis!.score.toStringAsFixed(0)}/${widget.selectedAxis!.maxScore.toStringAsFixed(0)}'
                              : _pct(displayPct),
                          subtitle: 'Pts obtenus',
                          color:    _kPurple,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _GlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _SectionLabel(
                          icon:  Icons.trending_up_rounded,
                          label: 'Score de l\'axe',
                        ),
                        const SizedBox(height: 14),
                        _AnimatedBar(
                          value: displayComplAxis,
                          color: sColor,
                          label: _pct(displayPct),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  _IndustrialRadialGauge(
                    scorePercent: displayPct.clamp(0.0, 100.0),
                    animated:     true,
                    english:
                        Localizations.localeOf(context).languageCode == 'en',
                    showLevelPill: true,
                  ),
                  const SizedBox(height: 24),
                  _buildGlobalCompletionCard(context),
                ],

                if (effectiveAxes.length > 1) ...[
                  const SizedBox(height: 12),
                  _RadarChartCard(
                    axes:                effectiveAxes,
                    enableAgentDynamics: !isAxisMode,
                  ),
                ],

                if (isAxisMode) ...[
                  const SizedBox(height: 12),
                  _SingleAxisDonutCard(axe: widget.selectedAxis!, color: sColor),
                ],

                // ── Recommendations ────────────────────────────────────
                const SizedBox(height: 12),
                _RecommendationCard(rec: rec),
                const SizedBox(height: 28),

                // ── Action buttons ─────────────────────────────────────
                if (isAxisMode) ...[
                  _GradientBtn(
                    icon:      Icons.assessment_rounded,
                    label:     loc.resultGlobalSummary,
                    onPressed: () => Navigator.pop(context),
                  ),
                ] else ...[
                  _GradientBtn(
                    icon:      Icons.home_rounded,
                    label:     loc.resultBackHome,
                    onPressed: () =>
                        Navigator.of(context).popUntil((r) => r.isFirst),
                  ),
                  const SizedBox(height: 10),
                  _OutlineBtn(
                    icon:      Icons.history_rounded,
                    label:     loc.resultViewHistory,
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
// Audit summary « Profil radar par axe » — fl_chart (CHANGE_CHART)
// ══════════════════════════════════════════════════════════════════════════════

const _kSummaryChartGrid = Color(0xFFD0DFF0);

String _summaryRenderingLabel(ChartType t) => switch (t) {
      ChartType.radar => 'RadarChart',
      ChartType.bar   => 'BarChart',
      ChartType.line  => 'LineChart',
      ChartType.pie   => 'PieChart',
      ChartType.none  => 'none',
    };

Widget _auditSummaryBarChart(List<AxeResult> axes, Color accent) {
  final n = axes.length;
  final interval = n > 8 ? 50.0 : 25.0;
  return BarChart(
    BarChartData(
      maxY: 100,
      barTouchData: BarTouchData(enabled: true),
      gridData: FlGridData(
        show:                 true,
        drawVerticalLine:     false,
        horizontalInterval:   interval,
        getDrawingHorizontalLine: (_) => FlLine(
          color:       _kSummaryChartGrid.withAlpha(120),
          strokeWidth: 0.8,
        ),
      ),
      borderData: FlBorderData(show: false),
      titlesData: FlTitlesData(
        topTitles:
            const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles:
            const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles:     true,
            reservedSize:   28,
            interval:       interval,
            getTitlesWidget: (v, __) => Text(
              '${v.toInt()}',
              style: TextStyle(
                color:    _kTextMedium.withAlpha(180),
                fontSize: 8,
              ),
            ),
          ),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles:     true,
            reservedSize:   n > 10 ? 32.0 : 38.0,
            getTitlesWidget: (v, __) {
              final i = v.toInt();
              if (i < 0 || i >= n) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '${i + 1}',
                  style: TextStyle(
                    color:    _kTextDark.withAlpha(200),
                    fontSize: n > 10 ? 7 : 8,
                  ),
                ),
              );
            },
          ),
        ),
      ),
      barGroups: List.generate(
        n,
        (i) => BarChartGroupData(
          x: i,
          barRods: [
            BarChartRodData(
              toY: axes[i].percentage.clamp(0.0, 100.0),
              color: Color.lerp(
                    accent,
                    _statusColor(axes[i].status),
                    0.38,
                  )!
                  .withAlpha(230),
              width:       n > 10 ? 7.0 : 12.0,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(4),
              ),
            ),
          ],
        ),
      ),
    ),
    swapAnimationDuration: Duration.zero,
  );
}

Widget _auditSummaryLineChart(List<AxeResult> axes, Color accent) {
  final n = axes.length;
  final interval = n > 8 ? 50.0 : 25.0;
  return LineChart(
    LineChartData(
      minY: 0,
      maxY: 100,
      gridData: FlGridData(
        show:                 true,
        drawVerticalLine:     false,
        horizontalInterval:   interval,
        getDrawingHorizontalLine: (_) => FlLine(
          color:       _kSummaryChartGrid.withAlpha(120),
          strokeWidth: 0.8,
        ),
      ),
      borderData: FlBorderData(show: false),
      titlesData: FlTitlesData(
        topTitles:
            const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles:
            const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles:     true,
            reservedSize:   28,
            interval:       interval,
            getTitlesWidget: (v, __) => Text(
              '${v.toInt()}',
              style: TextStyle(
                color:    _kTextMedium.withAlpha(180),
                fontSize: 8,
              ),
            ),
          ),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles:     true,
            reservedSize:   n > 10 ? 28.0 : 32.0,
            getTitlesWidget: (v, __) {
              final i = v.toInt();
              if (i < 0 || i >= n) return const SizedBox.shrink();
              return Text(
                '${i + 1}',
                style: TextStyle(
                  color:    _kTextDark.withAlpha(200),
                  fontSize: n > 10 ? 7 : 8,
                ),
              );
            },
          ),
        ),
      ),
      lineBarsData: [
        LineChartBarData(
          spots: List.generate(
            n,
            (i) => FlSpot(
              i.toDouble(),
              axes[i].percentage.clamp(0.0, 100.0),
            ),
          ),
          color:            accent,
          barWidth:         2.5,
          isStrokeCapRound: true,
          dotData: FlDotData(
            show: true,
            getDotPainter: (_, __, ___, ____) => FlDotCirclePainter(
              radius:       3.5,
              color:        accent,
              strokeWidth:  2,
              strokeColor:  Colors.white,
            ),
          ),
          belowBarData: BarAreaData(
            show:  true,
            color: accent.withAlpha(36),
          ),
        ),
      ],
    ),
    duration: Duration.zero,
  );
}

Widget _auditSummaryPieChart(List<AxeResult> axes, Color accent) {
  final sections = <PieChartSectionData>[];
  var sum = 0.0;
  for (final a in axes) {
    sum += math.max(a.percentage, 0);
  }
  if (sum <= 0) {
    return Center(
      child: Text(
        'Pourcentages nuls — camembert indisponible.',
        textAlign: TextAlign.center,
        style: TextStyle(
          color:    _kTextMedium.withAlpha(200),
          fontSize: 12,
        ),
      ),
    );
  }
  final n = axes.length;
  for (var i = 0; i < n; i++) {
    final p = axes[i].percentage.clamp(0.0, double.infinity);
    final col = Color.lerp(accent, _statusColor(axes[i].status), 0.35)!;
    sections.add(
      PieChartSectionData(
        color: col.withAlpha(230),
        value: p <= 0 ? 0.01 : p,
        title: '${p.round()}%',
        titleStyle: TextStyle(
          fontSize:     n > 10 ? 7 : 9,
          fontWeight:   FontWeight.w800,
          color:        Colors.white,
        ),
        radius: n > 10 ? 36 : 44,
      ),
    );
  }
  return PieChart(
    PieChartData(
      sectionsSpace:     1,
      centerSpaceRadius: n > 10 ? 22 : 28,
      sections:          sections,
    ),
  );
}

Widget _auditSummaryRadarFlChart(List<AxeResult> axes, Color accent) {
  final n = axes.length;
  return RadarChart(
    RadarChartData(
      radarShape: RadarShape.polygon,
      tickCount: 4,
      ticksTextStyle: const TextStyle(
        color: Colors.transparent,
        fontSize: 0,
        height: 0,
      ),
      gridBorderData: BorderSide(
        color: _kSummaryChartGrid.withAlpha(72),
        width: 0.55,
      ),
      borderData: FlBorderData(show: false),
      radarBorderData: BorderSide(
        color: _kSummaryChartGrid.withAlpha(150),
        width: 0.95,
      ),
      tickBorderData: const BorderSide(color: Colors.transparent, width: 0),
      getTitle: (index, angle) {
        if (index >= n) return RadarChartTitle(text: '', angle: 0);
        return RadarChartTitle(text: '${index + 1}', angle: angle);
      },
      titleTextStyle: TextStyle(
        color: _kTextDark,
        fontSize: n > 10 ? 10 : 12,
        fontWeight: FontWeight.w800,
        height: 1.0,
      ),
      titlePositionPercentageOffset: n > 10 ? 0.10 : 0.12,
      dataSets: [
        RadarDataSet(
          fillColor: accent.withAlpha(55),
          borderColor: accent,
          borderWidth: 2,
          entryRadius: 3,
          dataEntries: axes
              .map((a) => RadarEntry(value: a.percentage.clamp(0.0, 100.0)))
              .toList(),
        ),
      ],
    ),
    swapAnimationDuration: const Duration(milliseconds: 600),
    swapAnimationCurve: Curves.easeOutCubic,
  );
}

/// Legend for the global summary radar: full axis names + scores (mobile-readable).
Widget _auditSummaryRadarAxesLegend(BuildContext context, List<AxeResult> axes) {
  final loc = AppLocalizations.of(context)!;
  final english = Localizations.localeOf(context).languageCode == 'en';

  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 4),
      Text(
        loc.resultSummaryRadarAxesLegendTitle,
        style: const TextStyle(
          color: _kTextDark,
          fontSize: 13,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.15,
        ),
      ),
      const SizedBox(height: 12),
      for (var i = 0; i < axes.length; i++) ...[
        if (i > 0) const SizedBox(height: 12),
        _AuditSummaryAxisLegendRow(
          index: i,
          axe: axes[i],
          english: english,
        ),
      ],
    ],
  );
}

class _AuditSummaryAxisLegendRow extends StatelessWidget {
  final int index;
  final AxeResult axe;
  final bool english;

  const _AuditSummaryAxisLegendRow({
    required this.index,
    required this.axe,
    required this.english,
  });

  @override
  Widget build(BuildContext context) {
    final pct = axe.percentage.clamp(0.0, 100.0);
    final pctStr =
        pct % 1 == 0 ? '${pct.round()}' : pct.toStringAsFixed(1);
    final maturity = industrialMaturityLabelFromPercent(
      pct,
      english: english,
      logLabel: false,
    );
    final statusCol = _statusColor(axe.status);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _kBlue.withAlpha(32),
              border: Border.all(color: _kBlue.withAlpha(95)),
            ),
            child: Text(
              '${index + 1}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: _kPrimary,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(
                TextSpan(
                  style: const TextStyle(
                    color: _kTextDark,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                  ),
                  children: [
                    TextSpan(
                      text: '[${index + 1}] ',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    TextSpan(text: axe.name),
                  ],
                ),
              ),
              const SizedBox(height: 5),
              Text(
                '$pctStr% · $maturity · ${axe.status}',
                style: TextStyle(
                  color: statusCol,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  height: 1.25,
                ),
              ),
            ],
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
  final bool             enableAgentDynamics;

  const _RadarChartCard({
    required this.axes,
    this.enableAgentDynamics = false,
  });

  @override
  Widget build(BuildContext context) {
    if (!enableAgentDynamics) {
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
              height: 312,
              width: double.infinity,
              child: Center(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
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
                ),
              ),
            ),
            const SizedBox(height: 12),
            _auditSummaryRadarAxesLegend(context, axes),
          ],
        ),
      );
    }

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
            height: 312,
            width: double.infinity,
            child: Builder(
              builder: (ctx) {
                final dyn = DynamicChartScope.of(ctx);
                const chartId = 'auditSummaryRadarChart';
                debugPrint('[DYNAMIC_CHART] rebuild auditSummaryRadarChart');

                if (!dyn.isRenderable(chartId)) {
                  return const SizedBox.shrink();
                }

                var type = dyn.chartTypeFor(chartId);
                final accent = dyn.chartColorFor(chartId);
                final n = axes.length;

                if (type == ChartType.radar && n < 3) {
                  debugPrint(
                    '[DYNAMIC_CHART] radar requires ≥3 axes — using BarChart',
                  );
                  type = ChartType.bar;
                }

                debugPrint(
                  '[DYNAMIC_CHART] rendering ${_summaryRenderingLabel(type)}',
                );

                return switch (type) {
                  ChartType.bar => _auditSummaryBarChart(axes, accent),
                  ChartType.line =>
                    _auditSummaryLineChart(axes, accent),
                  ChartType.pie => _auditSummaryPieChart(axes, accent),
                  ChartType.radar => Center(
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: _auditSummaryRadarFlChart(axes, accent),
                        ),
                      ),
                    ),
                  ChartType.none => const SizedBox.shrink(),
                };
              },
            ),
          ),
          const SizedBox(height: 12),
          _auditSummaryRadarAxesLegend(context, axes),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// _RadarPainter — CustomPaint fallback (mode détail axe)
// ══════════════════════════════════════════════════════════════════════════════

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
    const pad    = 22.0;
    final radius = math.min(size.width, size.height) / 2 - pad;

    // ── Grid rings at 25 / 50 / 75 / 100 % (lighter secondary lines) ───────
    for (final lvl in [0.25, 0.5, 0.75, 1.0]) {
      final gridPath = Path();
      for (int i = 0; i < n; i++) {
        final p = _vertex(center, radius, i, n, lvl);
        i == 0 ? gridPath.moveTo(p.dx, p.dy) : gridPath.lineTo(p.dx, p.dy);
      }
      gridPath.close();
      final isOuter = lvl == 1.0;
      canvas.drawPath(
        gridPath,
        Paint()
          ..color = const Color(0xFFD0DFF0)
              .withAlpha(isOuter ? 185 : (48 + (lvl * 40).round()))
          ..style = PaintingStyle.stroke
          ..strokeWidth = isOuter ? 0.95 : 0.5,
      );
    }

    // ── Spoke lines ───────────────────────────────────────────────────────────
    final spokePaint = Paint()
      ..color = const Color(0xFFD0DFF0).withAlpha(130)
      ..strokeWidth = 0.65;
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
    }
  }

  @override
  bool shouldRepaint(_RadarPainter old) =>
      old.animT != animT || old.axes.length != axes.length;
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

  const _AnimatedBar({
    required this.value,
    required this.color,
    required this.label,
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
        summary: 'Progression solide — quelques ajustements ciblés vous '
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
