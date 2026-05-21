import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:evaluation_app_flutter/l10n/app_localizations.dart';
import 'package:evaluation_app_flutter/l10n/l10n_utils.dart';
import '../agent/screen_context.dart';
import '../agent/screen_context_mixin.dart';
import '../models/axe_result.dart';
import '../models/evaluation_result.dart';
import '../models/history_item.dart';
import '../providers/dynamic_ui_state.dart';
import '../services/question_service.dart';
import '../utils/score_engine.dart';
import 'ai_report_screen.dart';
import 'audit_history_screen.dart';
import 'axis_detail_screen.dart';

// ─── Palette ──────────────────────────────────────────────────────────────────
const _kBlue   = Color(0xFF2D7DD2); // soft primary blue
const _kPurple = Color(0xFF7E57C2); // softer purple
const _kRed    = Color(0xFFD95F5F); // soft red
const _kOrange = Color(0xFFE67E22); // soft amber
const _kGreen  = Color(0xFF27AE60); // soft green
const _kBg1    = Color(0xFFEEF4FB); // very light blue-grey
const _kBg2    = Color(0xFFF5F9FF); // near white
// text helpers
const _kTextDark   = Color(0xFF1A2B42);
const _kTextMedium = Color(0xFF4A6080);

// ─── Status helpers ────────────────────────────────────────────────────────────
Color _statusColor(String status) {
  switch (status.toUpperCase()) {
    case 'EXCELLENT': return _kGreen;
    case 'MOYEN':     return _kOrange;
    case 'FAIBLE':    return _kRed;
    case 'INCOMPLET': return Colors.grey;
    default:          return Colors.grey;
  }
}

String _scoreStatus(double pct) {
  if (pct >= 75) return 'EXCELLENT';
  if (pct >= 50) return 'MOYEN';
  if (pct >  0)  return 'FAIBLE';
  return 'INCOMPLET';
}

// ─── Chart helpers ─────────────────────────────────────────────────────────────

/// Parse a createdAt string and return a short "dd/MM" label.
String _shortDate(String raw) {
  final dt = DateTime.tryParse(raw);
  if (dt != null) {
    final d = dt.toLocal();
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
  }
  // Fallback: keep first 5 chars (handles "21/04/…" French format)
  return raw.length > 5 ? raw.substring(0, 5) : raw;
}

/// Convert a HistoryItem score to a 0–100 percentage (industrial mapping).
double _toPct(double score) =>
    displayPercentFromHistoryScore(score);

// ─── Painter text anchor ───────────────────────────────────────────────────────
enum _Anchor { right, topCenter, bottomCenter, center }

/// Paints [text] on [canvas] at [origin], aligned according to [anchor].
void _paintLabel(
  Canvas  canvas,
  String  text,
  Offset  origin, {
  _Anchor anchor   = _Anchor.center,
  double  fontSize = 10,
  int     alpha    = 200,
  bool    bold     = false,
  Color   color    = const Color(0xFF1A2B42),
}) {
  final tp = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        color:      color.withAlpha(alpha),
        fontSize:   fontSize,
        fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  final Offset at;
  switch (anchor) {
    case _Anchor.right:
      at = Offset(origin.dx - tp.width, origin.dy - tp.height / 2);
    case _Anchor.topCenter:
      at = Offset(origin.dx - tp.width / 2, origin.dy);
    case _Anchor.bottomCenter:
      at = Offset(origin.dx - tp.width / 2, origin.dy - tp.height);
    case _Anchor.center:
      at = Offset(origin.dx - tp.width / 2, origin.dy - tp.height / 2);
  }
  tp.paint(canvas, at);
}

// ══════════════════════════════════════════════════════════════════════════════
// DashboardScreen
// ══════════════════════════════════════════════════════════════════════════════

class DashboardScreen extends StatefulWidget {
  final String? username;

  /// Pass the [EvaluationResult] from the last audit to populate charts
  /// and the per-axe breakdown with real data.
  final EvaluationResult? latestResult;

  const DashboardScreen({super.key, this.username, this.latestResult});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with ScreenContextMixin {
  final _service = QuestionService();
  late Future<List<dynamic>> _dataFuture;

  // ── ScreenContextMixin ────────────────────────────────────────────────────

  @override
  ScreenContext buildScreenContext() => const ScreenContext(
        screenName: 'DashboardScreen',
        widgetDescriptors: [
          WidgetDescriptor(
            id:          'profileHeader',
            description: 'En-tête du profil avec avatar (initiale), nom et badge de rôle',
            properties:  ['backgroundColor', 'textColor', 'visible'],
          ),
          WidgetDescriptor(
            id:          'scoreCard',
            description: 'Carte du score principal avec jauge circulaire et pourcentage',
            properties:  ['backgroundColor', 'visible', 'scale'],
          ),
          WidgetDescriptor(
            id:          'scoreCards',
            description: 'Rangée de 3 cartes KPI : total audits, score moyen, meilleur score',
            properties:  ['backgroundColor', 'visible'],
          ),
          WidgetDescriptor(
            id:          'auditCard',
            description: 'Carte affichant le dernier audit effectué (site, date, score, progression)',
            properties:  ['backgroundColor', 'visible'],
          ),
          WidgetDescriptor(
            id:          'auditDistribution',
            description: 'Graphique d\'évolution des scores sur les derniers audits',
            properties:  ['visible', 'scale'],
          ),
          WidgetDescriptor(
            id:          'historyCard',
            description: 'Aperçu des derniers audits avec lien "Voir tout"',
            properties:  ['visible'],
          ),
          WidgetDescriptor(
            id:          'quickActionsSection',
            description: 'Section avec les boutons d\'action rapide (Nouvel audit, Historique)',
            properties:  ['visible'],
          ),
        ],
      );

  @override
  void initState() {
    super.initState();
    _load();
    registerContext(); // ScreenContextMixin: initial registration
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      debugPrint('[I18N] screen translated -> DashboardScreen');
    });
  }

  void _load() {
    _dataFuture = Future.wait([
      _service.fetchStats(auditorName: widget.username),
      _service.fetchEvaluations(auditorName: widget.username),
      // History for the line chart — only load when username is available.
      widget.username != null && widget.username!.isNotEmpty
          ? _service.getUserHistory(widget.username!)
          : Future.value(<HistoryItem>[]),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_kBg1, _kBg2],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              _TopBar(
                username:  widget.username,
                onRefresh: () => setState(_load),
              ),
              Expanded(
                child: FutureBuilder<List<dynamic>>(
                  future:  _dataFuture,
                  builder: _buildBody,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    AsyncSnapshot<List<dynamic>> snap,
  ) {
    if (snap.connectionState == ConnectionState.waiting) {
      final loc = AppLocalizations.of(context)!;
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: _kBlue),
            const SizedBox(height: 16),
            Text(loc.loading,
                style: TextStyle(color: _kTextMedium, fontSize: 14)),
          ],
        ),
      );
    }

    if (snap.hasError) {
      return _ErrorView(
        message: snap.error.toString().replaceFirst('Exception: ', ''),
        onRetry: () => setState(_load),
      );
    }

    final stats   = snap.data![0] as Map<String, dynamic>;
    final evals   = snap.data![1] as List<dynamic>;
    final history = snap.data![2] as List<HistoryItem>;

    final avgPct    = (stats['averageScore'] as num?)?.toDouble() ?? 0.0;
    final totalEval = (stats['totalEvaluations'] as num?)?.toInt() ?? 0;
    final bestPct   = evals.isEmpty
        ? 0.0
        : evals
            .map((e) => (e['percentage'] as num?)?.toDouble() ?? 0.0)
            .reduce((a, b) => a > b ? a : b);

    final displayPct    = widget.latestResult?.percentage ?? avgPct;
    final displayStatus = widget.latestResult?.status     ?? _scoreStatus(avgPct);
    final sColor        = _statusColor(displayStatus);

    final hasAxes = widget.latestResult != null &&
        widget.latestResult!.axes.isNotEmpty;

    return RefreshIndicator(
      onRefresh:       () async => setState(_load),
      color:           _kBlue,
      backgroundColor: Colors.white,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Score gauge + status ───────────────────────────────
            _ScoreCard(
              pct:    displayPct,
              status: displayStatus,
              color:  sColor,
            ),
            const SizedBox(height: 14),

            // ── 3 summary metrics ──────────────────────────────────
            _SummaryRow(
              total:   totalEval,
              avgPct:  avgPct,
              bestPct: bestPct,
            ),
            const SizedBox(height: 14),

            // ── Line chart: score evolution (needs ≥ 2 points) ────
            if (history.length >= 2) ...[
              _LineChartCard(history: history),
              const SizedBox(height: 14),
            ],

            // ── Bar chart: score per axe ───────────────────────────
            if (hasAxes) ...[
              _BarChartCard(axes: widget.latestResult!.axes),
              const SizedBox(height: 14),
            ],

            // ── Detailed axes list ─────────────────────────────────
            if (hasAxes) ...[
              _AxesCard(axes: widget.latestResult!.axes),
              const SizedBox(height: 14),
            ],

            // ── Empty state ────────────────────────────────────────
            if (totalEval == 0 && !hasAxes && history.length < 2)
              _EmptyCard(),

            // ── History shortcut ────────────────────────────────────
            const SizedBox(height: 14),
            _HistoryShortcutCard(
              history:  history,
              username: widget.username,
            ),

            // ── AI Report shortcut ──────────────────────────────────
            const SizedBox(height: 14),
            _AIReportCard(username: widget.username),
          ],
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Top bar
// ══════════════════════════════════════════════════════════════════════════════

class _TopBar extends StatelessWidget {
  final String?      username;
  final VoidCallback onRefresh;

  const _TopBar({required this.username, required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    // ── Dynamic binding (UPDATE_WIDGET target: "profileHeader") ───────────
    final dyn = DynamicUiScope.of(context).getWidgetState('profileHeader');
    debugPrint('[DYNAMIC_UI] profileHeader rebuild — props=$dyn');

    final visible   = UiPropertyParser.parseVisibility(dyn['visible'], true);
    final avatarBg  = UiPropertyParser.parseColor(
        dyn['backgroundColor'], const Color(0xFF2370C0));
    final textColor = UiPropertyParser.parseColor(
        dyn['textColor'], _kTextDark);
    // ──────────────────────────────────────────────────────────────────────

    if (!visible) return const SizedBox.shrink();

    final loc = AppLocalizations.of(context)!;
    String greetingForHour() {
      final h = DateTime.now().hour;
      if (h < 12) return loc.greetingMorning;
      if (h < 18) return loc.greetingAfternoon;
      return loc.greetingEvening;
    }

    final name    = (username?.isNotEmpty == true) ? username! : null;
    final initial = name != null ? name[0].toUpperCase() : 'U';

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 8, 10),
      child: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            width: 42, height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [avatarBg, _kBlue],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Center(
              child: Text(
                initial,
                style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 300),
                  style: TextStyle(
                    color: textColor, fontSize: 16, fontWeight: FontWeight.w700,
                  ),
                  child: Text(
                    name != null ? '${greetingForHour()}, $name' : loc.dashboardTitle,
                  ),
                ),
                Text(
                  loc.dashboardSubtitle,
                  style: TextStyle(color: _kTextMedium.withAlpha(180), fontSize: 11),
                ),
              ],
            ),
          ),
          IconButton(
            icon: Icon(Icons.refresh_rounded, color: _kTextMedium.withAlpha(160)),
            tooltip:   loc.refreshTooltip,
            onPressed: onRefresh,
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Score card — animated ring + status badge
// ══════════════════════════════════════════════════════════════════════════════

class _ScoreCard extends StatelessWidget {
  final double pct;
  final String status;
  final Color  color;

  const _ScoreCard({
    required this.pct,
    required this.status,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    // ── Dynamic binding (UPDATE_WIDGET target: "scoreCard") ───────────────
    final dyn = DynamicUiScope.of(context).getWidgetState('scoreCard');
    debugPrint('[DYNAMIC_UI] scoreCard rebuild — props=$dyn');

    final visible  = UiPropertyParser.parseVisibility(dyn['visible'], true);
    final scale    = (dyn['scale'] as num?)?.toDouble() ?? 1.0;
    final dynColor = UiPropertyParser.parseColor(dyn['backgroundColor'], color);
    // ──────────────────────────────────────────────────────────────────────

    if (!visible) return const SizedBox.shrink();

    final loc = AppLocalizations.of(context)!;

    return Transform.scale(
      scale: scale,
      child: _GlassCard(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 24),
      child: Column(
        children: [
          _RingGauge(pct: pct, color: dynColor, scoreCaption: loc.scoreGlobalLabel),
          const SizedBox(height: 20),
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 9),
            decoration: BoxDecoration(
              color:        dynColor.withAlpha(28),
              border:       Border.all(color: dynColor.withAlpha(110), width: 1.5),
              borderRadius: BorderRadius.circular(30),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 9, height: 9,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: dynColor),
                ),
                const SizedBox(width: 9),
                Text(
                  loc.localizedAuditStatus(status),
                  style: TextStyle(
                    color:        dynColor,
                    fontWeight:   FontWeight.w800,
                    fontSize:     13,
                    letterSpacing: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      ),
    );
  }
}

class _RingGauge extends StatelessWidget {
  final double pct;
  final Color  color;
  final String scoreCaption;

  const _RingGauge({
    required this.pct,
    required this.color,
    required this.scoreCaption,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween:    Tween(begin: 0, end: (pct / 100).clamp(0.0, 1.0)),
      duration: const Duration(milliseconds: 1400),
      curve:    Curves.easeOutCubic,
      builder:  (_, ratio, __) => SizedBox(
        width: 190, height: 190,
        child: CustomPaint(
          painter: _RingPainter(ratio: ratio, color: color),
          child: Center(
            child: TweenAnimationBuilder<double>(
              tween:    Tween(begin: 0, end: pct),
              duration: const Duration(milliseconds: 1400),
              curve:    Curves.easeOutCubic,
              builder:  (_, v, __) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${v.round()}%',
                    style: TextStyle(
                      fontSize:     44,
                      fontWeight:   FontWeight.w800,
                      color:        color,
                      height:       1.0,
                      letterSpacing: -1.5,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    scoreCaption,
                    style: TextStyle(
                      fontSize:   11,
                      color:      _kTextMedium.withAlpha(180),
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

class _RingPainter extends CustomPainter {
  final double ratio;
  final Color  color;

  const _RingPainter({required this.ratio, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 14;
    const stroke = 14.0;

    canvas.drawCircle(center, radius,
      Paint()
        ..color       = const Color(0xFFD8E8F5)
        ..strokeWidth = stroke
        ..style       = PaintingStyle.stroke,
    );

    if (ratio <= 0) return;

    const startAngle = -math.pi / 2;
    final sweepAngle = 2 * math.pi * ratio;
    final rect       = Rect.fromCircle(center: center, radius: radius);

    canvas.drawArc(rect, startAngle, sweepAngle, false,
      Paint()
        ..shader = SweepGradient(
          startAngle: startAngle,
          endAngle:   startAngle + sweepAngle,
          colors:     [color.withAlpha(160), color],
          transform:  GradientRotation(startAngle),
        ).createShader(rect)
        ..strokeWidth = stroke
        ..style       = PaintingStyle.stroke
        ..strokeCap   = StrokeCap.round,
    );

    final tipAngle = startAngle + sweepAngle;
    final tip      = Offset(
      center.dx + radius * math.cos(tipAngle),
      center.dy + radius * math.sin(tipAngle),
    );
    canvas.drawCircle(tip, stroke / 2 + 3,
      Paint()
        ..color      = color.withAlpha(120)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawCircle(tip, stroke / 2, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.ratio != ratio || old.color != color;
}

// ══════════════════════════════════════════════════════════════════════════════
// Summary row — 3 metric cards
// ══════════════════════════════════════════════════════════════════════════════

class _SummaryRow extends StatelessWidget {
  final int    total;
  final double avgPct;
  final double bestPct;

  const _SummaryRow({
    required this.total,
    required this.avgPct,
    required this.bestPct,
  });

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    return Row(
      children: [
        Expanded(child: _MetricCard(icon: Icons.assignment_rounded,  color: _kBlue,   label: loc.metricTotal,   value: '$total')),
        const SizedBox(width: 10),
        Expanded(child: _MetricCard(icon: Icons.bar_chart_rounded,   color: _kPurple, label: loc.metricAverage, value: '${avgPct.toStringAsFixed(0)}%')),
        const SizedBox(width: 10),
        Expanded(child: _MetricCard(icon: Icons.emoji_events_rounded, color: _kGreen,  label: loc.metricBest, value: bestPct > 0 ? '${bestPct.toStringAsFixed(0)}%' : loc.metricDash)),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  final IconData icon;
  final Color    color;
  final String   label;
  final String   value;

  const _MetricCard({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    // ── Dynamic binding (UPDATE_WIDGET target: "scoreCards") ──────────────
    final dyn = DynamicUiScope.of(context).getWidgetState('scoreCards');
    debugPrint('[DYNAMIC_UI] scoreCards/$label rebuild — props=$dyn');

    final visible  = UiPropertyParser.parseVisibility(dyn['visible'], true);
    final dynColor = UiPropertyParser.parseColor(dyn['backgroundColor'], color);
    // ──────────────────────────────────────────────────────────────────────

    if (!visible) return const SizedBox.shrink();

    return _GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            width: 36, height: 36,
            decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: dynColor.withAlpha(28)),
            child: Icon(icon, color: dynColor, size: 18),
          ),
          const SizedBox(height: 10),
          Text(value,
            style: const TextStyle(
              color: _kTextDark, fontSize: 22, fontWeight: FontWeight.w800,
            )),
          const SizedBox(height: 2),
          Text(label,
            style: const TextStyle(color: _kTextMedium, fontSize: 10)),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// LINE CHART — score evolution over time
// ══════════════════════════════════════════════════════════════════════════════

class _LineChartCard extends StatelessWidget {
  /// Most-recent evaluations (up to 10 shown).
  final List<HistoryItem> history;

  const _LineChartCard({required this.history});

  @override
  Widget build(BuildContext context) {
    // ── Dynamic binding (UPDATE_WIDGET target: "auditDistribution") ───────
    final dyn = DynamicUiScope.of(context).getWidgetState('auditDistribution');
    debugPrint('[DYNAMIC_UI] auditDistribution rebuild — props=$dyn');

    final visible = UiPropertyParser.parseVisibility(dyn['visible'], true);
    final scale   = (dyn['scale'] as num?)?.toDouble() ?? 1.0;
    // ──────────────────────────────────────────────────────────────────────

    if (!visible) return const SizedBox.shrink();

    // Keep the last 10 evaluations for readability.
    final items  = history.length > 10
        ? history.sublist(history.length - 10)
        : history;
    final values  = items.map((h) => _toPct(h.score)).toList();
    final xLabels = items.map((h) => _shortDate(h.createdAt)).toList();
    final loc     = AppLocalizations.of(context)!;

    return Transform.scale(
      scale: scale,
      child: _GlassCard(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ChartHeader(
            icon:     Icons.show_chart_rounded,
            color:    _kBlue,
            title:    loc.chartScoreEvolution,
            subtitle: loc.evaluationsCountShort(items.length),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 185,
            child: TweenAnimationBuilder<double>(
              tween:    Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 1300),
              curve:    Curves.easeOutCubic,
              builder:  (_, progress, __) => CustomPaint(
                painter: _LineChartPainter(
                  values:    values,
                  xLabels:   xLabels,
                  progress:  progress,
                  lineColor: _kBlue,
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ],
      ),
      ), // _GlassCard
    ); // Transform.scale
  }
}

/// Draws an animated line chart using [CustomPainter].
///
/// Animation: the line reveals itself from left to right as [progress] → 1.
class _LineChartPainter extends CustomPainter {
  final List<double> values;
  final List<String> xLabels;
  final double       progress;  // 0 → 1
  final Color        lineColor;

  const _LineChartPainter({
    required this.values,
    required this.xLabels,
    required this.progress,
    required this.lineColor,
  });

  // Chart area insets
  static const _lp = 40.0; // left  — Y-axis labels
  static const _rp = 12.0; // right
  static const _tp = 20.0; // top   — room for value labels
  static const _bp = 26.0; // bottom — X-axis labels

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;

    final cL = _lp;
    final cR = size.width - _rp;
    final cT = _tp;
    final cB = size.height - _bp;
    final cW = cR - cL;
    final cH = cB - cT;
    final n  = values.length;

    // ── Coordinate helpers ──────────────────────────────────────────────────
    double xOf(int i) =>
        n == 1 ? cL + cW / 2 : cL + (i / (n - 1)) * cW;
    double yOf(double v) =>
        cB - (v / 100.0).clamp(0.0, 1.0) * cH;

    // ── Grid + Y labels ─────────────────────────────────────────────────────
    const yTicks = [0, 25, 50, 75, 100];
    final gridPaint = Paint()
      ..color       = const Color(0xFFD0DFF0)
      ..strokeWidth = 0.8;

    for (final pct in yTicks) {
      final y = yOf(pct.toDouble());
      canvas.drawLine(Offset(cL, y), Offset(cR, y), gridPaint);
      _paintLabel(canvas, '$pct%', Offset(cL - 5, y),
          anchor: _Anchor.right, fontSize: 9, alpha: 160);
    }

    // ── X labels ────────────────────────────────────────────────────────────
    // Show at most 6 labels to avoid overlap.
    final step = ((n - 1) / 5).ceil().clamp(1, n);
    for (var i = 0; i < n; i++) {
      if (i % step != 0 && i != n - 1) continue;
      final lbl = i < xLabels.length ? xLabels[i] : '${i + 1}';
      _paintLabel(canvas, lbl, Offset(xOf(i), cB + 6),
          anchor: _Anchor.topCenter, fontSize: 9, alpha: 180);
    }

    // ── Left-to-right clip for the draw animation ────────────────────────────
    final clipRight = cL + cW * progress;

    // Pre-compute pixel positions
    final pts = List.generate(n, (i) => Offset(xOf(i), yOf(values[i])));

    // ── Smooth bezier helper: control point x midway between two points ──────
    //   We use cardinal-spline-like cubic bezier for a visually smooth line.
    Path smoothPath(Offset start, List<Offset> points) {
      final path = Path()..moveTo(start.dx, start.dy);
      for (var i = 1; i < points.length; i++) {
        final prev = points[i - 1];
        final curr = points[i];
        final cpX  = (prev.dx + curr.dx) / 2;
        path.cubicTo(cpX, prev.dy, cpX, curr.dy, curr.dx, curr.dy);
      }
      return path;
    }

    // ── Fill area under the smooth line ─────────────────────────────────────
    //   Clip fill to [cL, cR] to eliminate the left-edge artifact (white line).
    final fillLinePath = smoothPath(pts.first, pts);
    final fillPath = Path.from(fillLinePath)
      ..lineTo(pts.last.dx, cB)
      ..lineTo(pts.first.dx, cB)
      ..close();

    canvas.save();
    // Clip to chart area (excludes the Y-label column on the left),
    // which removes the vertical "white line" artifact at x = cL.
    canvas.clipRect(Rect.fromLTRB(cL, cT - _tp, clipRight + 2, cB + _bp));
    canvas.drawPath(
      fillPath,
      Paint()
        ..shader = LinearGradient(
          begin:  Alignment.topCenter,
          end:    Alignment.bottomCenter,
          colors: [lineColor.withAlpha(60), lineColor.withAlpha(0)],
        ).createShader(Rect.fromLTWH(cL, cT, cW, cH)),
    );
    canvas.restore();

    // ── Smooth line (drawn over the fill, no left-edge artefact) ────────────
    final linePath = smoothPath(pts.first, pts);
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(cL - 2, cT - _tp, clipRight + 2, cB + _bp));
    canvas.drawPath(
      linePath,
      Paint()
        ..color       = lineColor
        ..strokeWidth = 2.5
        ..style       = PaintingStyle.stroke
        ..strokeCap   = StrokeCap.round
        ..strokeJoin  = StrokeJoin.round,
    );

    // ── Data point circles + value labels ───────────────────────────────────
    for (var i = 0; i < n; i++) {
      final p = pts[i];
      if (p.dx > clipRight + 4) break; // don't draw points beyond animation
      canvas.drawCircle(p, 7,   Paint()..color = lineColor.withAlpha(28));
      canvas.drawCircle(p, 4.5, Paint()..color = lineColor);
      canvas.drawCircle(p, 2.0, Paint()..color = Colors.white.withAlpha(220));
      _paintLabel(canvas, '${values[i].round()}%', Offset(p.dx, p.dy - 13),
          anchor:   _Anchor.bottomCenter,
          fontSize: 9,
          alpha:    230,
          bold:     true);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(_LineChartPainter old) =>
      old.progress != progress ||
      old.values.length != values.length ||
      old.lineColor != lineColor;
}

// ══════════════════════════════════════════════════════════════════════════════
// BAR CHART — score per audit axe
// ══════════════════════════════════════════════════════════════════════════════

class _BarChartCard extends StatelessWidget {
  final List<AxeResult> axes;

  const _BarChartCard({required this.axes});

  @override
  Widget build(BuildContext context) {
    final values = axes.map((a) => a.percentage).toList();
    final labels = List.generate(axes.length, (i) => '${i + 1}');
    final colors = axes.map((a) => _statusColor(a.status)).toList();
    final loc    = AppLocalizations.of(context)!;

    return _GlassCard(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ChartHeader(
            icon:     Icons.bar_chart_rounded,
            color:    _kPurple,
            title:    loc.chartScorePerAxis,
            subtitle: loc.axesAuditedCaption(axes.length),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 185,
            child: TweenAnimationBuilder<double>(
              tween:    Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 1000),
              curve:    Curves.easeOutCubic,
              builder:  (_, progress, __) => CustomPaint(
                painter: _BarChartPainter(
                  values:   values,
                  labels:   labels,
                  colors:   colors,
                  progress: progress,
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Colour legend
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              _LegendDot(color: _kGreen,  label: loc.legendExcellentThreshold),
              _LegendDot(color: _kOrange, label: loc.legendMediumThreshold),
              _LegendDot(color: _kRed,    label: loc.legendWeakThreshold),
            ],
          ),
        ],
      ),
    );
  }
}

/// Draws an animated vertical bar chart using [CustomPainter].
///
/// All bars grow upward simultaneously as [progress] → 1.
class _BarChartPainter extends CustomPainter {
  final List<double> values;
  final List<String> labels;
  final List<Color>  colors;
  final double       progress; // 0 → 1

  const _BarChartPainter({
    required this.values,
    required this.labels,
    required this.colors,
    required this.progress,
  });

  static const _lp = 40.0;
  static const _rp = 8.0;
  static const _tp = 16.0;
  static const _bp = 26.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;

    final cL = _lp;
    final cR = size.width - _rp;
    final cT = _tp;
    final cB = size.height - _bp;
    final cW = cR - cL;
    final cH = cB - cT;
    final n  = values.length;

    double yOf(double v) =>
        cB - (v / 100.0).clamp(0.0, 1.0) * cH;

    // ── Grid + Y labels ─────────────────────────────────────────────────────
    const yTicks = [0, 25, 50, 75, 100];
    final gridPaint = Paint()
      ..color       = const Color(0xFFD0DFF0)
      ..strokeWidth = 0.8;

    for (final pct in yTicks) {
      final y = yOf(pct.toDouble());
      canvas.drawLine(Offset(cL, y), Offset(cR, y), gridPaint);
      _paintLabel(canvas, '$pct%', Offset(cL - 5, y),
          anchor: _Anchor.right, fontSize: 9, alpha: 160);
    }

    // ── Bars ────────────────────────────────────────────────────────────────
    final slotW = cW / n;
    // Bar width: 60% of slot, clamped between 5 and 22 dp.
    final barW  = (slotW * 0.6).clamp(5.0, 22.0);

    for (var i = 0; i < n; i++) {
      final centerX = cL + (i + 0.5) * slotW;
      final barL    = centerX - barW / 2;
      final barH    = (values[i] / 100.0).clamp(0.0, 1.0) * cH * progress;
      final barTop  = cB - barH;
      final color   = i < colors.length ? colors[i] : _kBlue;

      if (barH < 1) {
        // Just draw a thin base line to show the bar exists
        canvas.drawLine(
          Offset(barL, cB),
          Offset(barL + barW, cB),
          Paint()..color = color.withAlpha(80)..strokeWidth = 1,
        );
        // X label
        final lbl = i < labels.length ? labels[i] : '${i + 1}';
        _paintLabel(canvas, lbl, Offset(centerX, cB + 6),
            anchor: _Anchor.topCenter, fontSize: 8.5, alpha: 120);
        continue;
      }

      // Rounded-top rectangle
      final cornerR = math.min(barW / 2, 4.0);
      final rRect   = RRect.fromLTRBAndCorners(
        barL, barTop, barL + barW, cB,
        topLeft:  Radius.circular(cornerR),
        topRight: Radius.circular(cornerR),
      );

      // Gradient fill (lighter at top)
      canvas.drawRRect(
        rRect,
        Paint()
          ..shader = LinearGradient(
            begin:  Alignment.topCenter,
            end:    Alignment.bottomCenter,
            colors: [color, color.withAlpha(160)],
          ).createShader(Rect.fromLTWH(barL, barTop, barW, barH)),
      );

      // Value label above bar (shown near the end of animation only)
      if (progress > 0.85 && barH > 16) {
        _paintLabel(
          canvas,
          '${values[i].round()}',
          Offset(centerX, barTop - 3),
          anchor:   _Anchor.bottomCenter,
          fontSize: 8,
          alpha:    220,
          bold:     true,
          color:    color,
        );
      }

      // X-axis label (axe number)
      final lbl = i < labels.length ? labels[i] : '${i + 1}';
      _paintLabel(canvas, lbl, Offset(centerX, cB + 6),
          anchor: _Anchor.topCenter, fontSize: 8.5, alpha: 130);
    }
  }

  @override
  bool shouldRepaint(_BarChartPainter old) =>
      old.progress != progress || old.values.length != values.length;
}

// ══════════════════════════════════════════════════════════════════════════════
// Shared chart UI components
// ══════════════════════════════════════════════════════════════════════════════

class _ChartHeader extends StatelessWidget {
  final IconData icon;
  final Color    color;
  final String   title;
  final String   subtitle;

  const _ChartHeader({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 30, height: 30,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withAlpha(28),
          ),
          child: Icon(icon, color: color, size: 15),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
              style: const TextStyle(
                color: _kTextDark, fontSize: 14, fontWeight: FontWeight.w700,
              )),
            Text(subtitle,
              style: TextStyle(color: _kTextMedium.withAlpha(160), fontSize: 10)),
          ],
        ),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color  color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8, height: 8,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        ),
        const SizedBox(width: 5),
        Text(label, style: TextStyle(color: _kTextMedium.withAlpha(180), fontSize: 9)),
      ],
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Axes card — per-axe breakdown with progress bars
// ══════════════════════════════════════════════════════════════════════════════

class _AxesCard extends StatelessWidget {
  final List<AxeResult> axes;

  const _AxesCard({required this.axes});

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    return _GlassCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30, height: 30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _kBlue.withAlpha(28),
                ),
                child: const Icon(Icons.list_alt_rounded, color: _kBlue, size: 16),
              ),
              const SizedBox(width: 10),
              Text(
                loc.detailPerAxis,
                style: const TextStyle(color: _kTextDark, fontSize: 15, fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              Text(loc.axesCountLabel(axes.length),
                style: TextStyle(color: _kTextMedium.withAlpha(160), fontSize: 11)),
            ],
          ),
          const SizedBox(height: 18),
          ...axes.asMap().entries.map((entry) {
            final isLast = entry.key == axes.length - 1;
            return Column(
              children: [
                _AxeRow(
                  axe:      entry.value,
                  allAxes:  axes,
                  axeIndex: entry.key,
                ),
                if (!isLast)
                  Divider(height: 16, thickness: 1,
                    color: const Color(0xFFD4E6F4)),
              ],
            );
          }),
        ],
      ),
    );
  }
}

class _AxeRow extends StatelessWidget {
  final AxeResult       axe;
  final List<AxeResult> allAxes;
  final int             axeIndex;

  const _AxeRow({
    required this.axe,
    required this.allAxes,
    required this.axeIndex,
  });

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(axe.status);
    final loc = AppLocalizations.of(context)!;

    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AxisDetailScreen(
            axe:      axe,
            allAxes:  allAxes,
            axeIndex: axeIndex,
          ),
        ),
      ),
      behavior: HitTestBehavior.opaque,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
                  Expanded(
                child: Text(axe.name,
                  style: const TextStyle(
                    color: _kTextDark, fontSize: 12,
                    fontWeight: FontWeight.w600, height: 1.3,
                  ),
                  maxLines: 2, overflow: TextOverflow.ellipsis),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color:        color.withAlpha(25),
                  borderRadius: BorderRadius.circular(20),
                  border:       Border.all(color: color.withAlpha(70)),
                ),
                child: Text(loc.localizedAuditStatus(axe.status),
                  style: TextStyle(
                    color: color, fontSize: 8,
                    fontWeight: FontWeight.w800, letterSpacing: 0.8,
                  )),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right_rounded,
                color: _kTextMedium.withAlpha(140),
                size: 16,
              ),
            ],
          ),
          const SizedBox(height: 7),
          Row(
            children: [
              Expanded(
                child: TweenAnimationBuilder<double>(
                  tween:    Tween(begin: 0, end: (axe.percentage / 100).clamp(0.0, 1.0)),
                  duration: const Duration(milliseconds: 800),
                  curve:    Curves.easeOut,
                  builder:  (_, v, __) => ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value:           v,
                      minHeight:       7,
                      backgroundColor: const Color(0xFFE0EEF8),
                      valueColor:      AlwaysStoppedAnimation<Color>(color),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 36,
                child: Text('${axe.percentage.toStringAsFixed(0)}%',
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    color: color, fontSize: 11, fontWeight: FontWeight.w700,
                  )),
              ),
              const SizedBox(width: 6),
              Text(formatAverageLevelOutOf4(axe.score),
                style: TextStyle(color: _kTextMedium.withAlpha(160), fontSize: 10)),
            ],
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// History shortcut card
// ══════════════════════════════════════════════════════════════════════════════

class _HistoryShortcutCard extends StatelessWidget {
  final List<HistoryItem> history;
  final String?           username;

  const _HistoryShortcutCard({
    required this.history,
    this.username,
  });

  @override
  Widget build(BuildContext context) {
    // ── Dynamic binding (target: "historyCard") ─────────────────────────────
    final dyn     = DynamicUiScope.of(context).getWidgetState('historyCard');
    debugPrint('[DYNAMIC_UI] historyCard rebuild — props=$dyn');
    final visible = UiPropertyParser.parseVisibility(dyn['visible'], true);
    if (!visible) return const SizedBox.shrink();

    final count = history.length;
    final loc   = AppLocalizations.of(context)!;

    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AuditHistoryScreen(
            history:      history,
            auditorName:  username ?? '',
            companyName:  '',
          ),
        ),
      ),
      behavior: HitTestBehavior.opaque,
      child: _GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 38, height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [_kPurple.withAlpha(80), _kBlue.withAlpha(60)],
                  begin: Alignment.topLeft,
                  end:   Alignment.bottomRight,
                ),
              ),
              child: const Icon(
                Icons.history_rounded,
                color: Colors.white,
                size:  18,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    loc.historyAuditsTitle,
                    style: const TextStyle(
                      color:      _kTextDark,
                      fontSize:   14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    loc.evaluationsCompletedSummary(count),
                    style: TextStyle(
                      color:    _kTextMedium.withAlpha(180),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: _kTextMedium.withAlpha(140),
              size:  22,
            ),
          ],
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Empty state card
// ══════════════════════════════════════════════════════════════════════════════

class _EmptyCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    return _GlassCard(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
      child: Column(
        children: [
          Container(
            width: 64, height: 64,
            decoration: BoxDecoration(shape: BoxShape.circle, color: _kBlue.withAlpha(25)),
            child: const Icon(Icons.assignment_outlined, color: _kBlue, size: 30),
          ),
          const SizedBox(height: 16),
          Text(
            loc.emptyEvaluationsTitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _kTextDark, fontSize: 15, fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            loc.emptyEvaluationsHint,
            textAlign: TextAlign.center,
            style: TextStyle(color: _kTextMedium.withAlpha(180), fontSize: 12, height: 1.5),
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Error view
// ══════════════════════════════════════════════════════════════════════════════

class _ErrorView extends StatelessWidget {
  final String       message;
  final VoidCallback onRetry;

  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64, height: 64,
              decoration: BoxDecoration(shape: BoxShape.circle, color: _kRed.withAlpha(25)),
              child: const Icon(Icons.cloud_off_rounded, color: _kRed, size: 30),
            ),
            const SizedBox(height: 20),
            Text(message,
              textAlign: TextAlign.center,
              style: TextStyle(color: _kTextMedium.withAlpha(200), fontSize: 13, height: 1.5)),
            const SizedBox(height: 24),
            Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [_kPurple, _kBlue]),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Material(
                color:        Colors.transparent,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  onTap:        onRetry,
                  borderRadius: BorderRadius.circular(14),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.refresh_rounded, color: Colors.white, size: 18),
                        const SizedBox(width: 8),
                        Text(loc.retry,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// AI Report shortcut card
// ══════════════════════════════════════════════════════════════════════════════

class _AIReportCard extends StatelessWidget {
  final String? username;

  const _AIReportCard({this.username});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AIReportScreen(
            reportContext: username != null && username!.isNotEmpty
                ? {'username': username!}
                : {},
          ),
        ),
      ),
      behavior: HitTestBehavior.opaque,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _kBlue.withAlpha(80), width: 1.5),
          boxShadow: [
            BoxShadow(
              color:      _kBlue.withAlpha(25),
              blurRadius: 16,
              offset:     const Offset(0, 4),
            ),
          ],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 38, height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  colors: [_kPurple, _kBlue],
                  begin:  Alignment.topLeft,
                  end:    Alignment.bottomRight,
                ),
                boxShadow: [
                  BoxShadow(color: _kPurple.withAlpha(80), blurRadius: 10),
                ],
              ),
              child: const Icon(
                Icons.psychology_rounded,
                color: Colors.white,
                size:  18,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppLocalizations.of(context)!.aiReportTitle,
                    style: const TextStyle(
                      color:      _kTextDark,
                      fontSize:   14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    AppLocalizations.of(context)!.aiReportCardSubtitle,
                    style: TextStyle(
                      color:    _kTextMedium.withAlpha(180),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: _kTextMedium.withAlpha(140),
              size:  22,
            ),
          ],
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Frosted-glass card base
// ══════════════════════════════════════════════════════════════════════════════

class _GlassCard extends StatelessWidget {
  final Widget     child;
  final EdgeInsets padding;

  const _GlassCard({
    required this.child,
    this.padding = const EdgeInsets.all(20),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width:   double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color:        Colors.white,
        borderRadius: BorderRadius.circular(20),
        border:       Border.all(color: const Color(0xFFD4E6F7)),
        boxShadow: [
          BoxShadow(
            color:      const Color(0xFF2D7DD2).withAlpha(18),
            blurRadius: 16,
            offset:     const Offset(0, 4),
          ),
          BoxShadow(
            color:      Colors.black.withAlpha(8),
            blurRadius: 8,
            offset:     const Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }
}
