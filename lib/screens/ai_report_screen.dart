import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:evaluation_app_flutter/l10n/app_localizations.dart';

import '../agent/screen_context.dart';
import '../agent/screen_context_mixin.dart';
import '../models/ai_report.dart';
import '../providers/agent_state.dart';
import '../providers/dynamic_chart_state.dart';
import '../providers/dynamic_ui_state.dart';
import '../services/question_service.dart';

// ── Palette ───────────────────────────────────────────────────────────────────
const _kPrimary    = Color(0xFF2D7DD2);
const _kBg         = Color(0xFFF0F5FB);
const _kTextDark   = Color(0xFF1A2B42);
const _kTextMedium = Color(0xFF4A6080);
const _kCardBorder = Color(0xFFD0E3F5);
const _kPurple = Color(0xFF7E57C2);
const _kGreen  = Color(0xFF3DAA6D);
const _kOrange = Color(0xFFE67E22);
const _kYellow = Color(0xFFD4AC0D);
const _kCyan   = Color(0xFF2D8EBF);

// ── Section descriptor ────────────────────────────────────────────────────────

class _SectionDef {
  final String        key;
  final String        title;
  final IconData      icon;
  final Color         color;
  final String Function(AiReport) extract;

  const _SectionDef({
    required this.key,
    required this.title,
    required this.icon,
    required this.color,
    required this.extract,
  });
}

List<_SectionDef> _reportSections(AppLocalizations l10n) => [
      _SectionDef(
        key:     'resume',
        title:   l10n.summary,
        icon:    Icons.auto_awesome_rounded,
        color:   _kCyan,
        extract: _resume,
      ),
      _SectionDef(
        key:     'forts',
        title:   l10n.strengths,
        icon:    Icons.check_circle_rounded,
        color:   _kGreen,
        extract: _forts,
      ),
      _SectionDef(
        key:     'faibles',
        title:   l10n.weaknesses,
        icon:    Icons.warning_rounded,
        color:   _kOrange,
        extract: _faibles,
      ),
      _SectionDef(
        key:     'reco',
        title:   l10n.recommendations,
        icon:    Icons.lightbulb_rounded,
        color:   _kYellow,
        extract: _recommandations,
      ),
      _SectionDef(
        key:     'conclusion',
        title:   l10n.conclusion,
        icon:    Icons.flag_rounded,
        color:   _kPurple,
        extract: _conclusion,
      ),
    ];

// Static helpers needed because const lambdas aren't allowed in Dart.
String _resume(AiReport r)          => r.resume;
String _forts(AiReport r)           => r.pointsForts;
String _faibles(AiReport r)         => r.pointsFaibles;
String _recommandations(AiReport r) => r.recommandations;
String _conclusion(AiReport r)      => r.conclusion;

// ══════════════════════════════════════════════════════════════════════════════
// AIReportScreen
// ══════════════════════════════════════════════════════════════════════════════

class AIReportScreen extends StatefulWidget {
  /// Optional context forwarded to the backend (e.g. username, site).
  final Map<String, dynamic> reportContext;

  const AIReportScreen({
    super.key,
    this.reportContext = const {},
  });

  @override
  State<AIReportScreen> createState() => _AIReportScreenState();
}

class _AIReportScreenState extends State<AIReportScreen>
    with SingleTickerProviderStateMixin, ScreenContextMixin {
  // ── State ─────────────────────────────────────────────────────────────────

  AiReport? _report;
  bool      _loading = false;
  String?   _error;

  late final AnimationController _pulseCtrl;

  // ── ScreenContextMixin ────────────────────────────────────────────────────

  @override
  ScreenContext buildScreenContext() => const ScreenContext(
        screenName:   'AIReportScreen',
        activeCharts: ['aiReportRadarChart'],
        widgetDescriptors: [
          WidgetDescriptor(
            id:          'generateReportButton',
            description: 'Bouton principal "Générer le rapport IA" en bas de l\'écran',
            properties:  ['backgroundColor', 'textColor', 'borderRadius', 'visible', 'text'],
          ),
          WidgetDescriptor(
            id:          'aiReportRadarChart',
            description: 'Grand graphique « Profil radar par axe » / visualisation (radar/barres/courbe/camembert) '
                '— CHANGE_CHART avec target « aiReportRadarChart » ou target omis tant que cet écran est actif '
                '; UPDATE_WIDGET pour visible, scale, fond, rayon',
            properties:  ['visible', 'scale', 'backgroundColor', 'borderRadius'],
          ),
          WidgetDescriptor(
            id:          'aiSummaryCard',
            description: 'Carte résumé généré par l\'IA',
            properties:  ['visible', 'backgroundColor'],
          ),
          WidgetDescriptor(
            id:          'strengthsSection',
            description: 'Section "Points forts" du rapport IA',
            properties:  ['visible'],
          ),
          WidgetDescriptor(
            id:          'weaknessesSection',
            description: 'Section "Points faibles" du rapport IA',
            properties:  ['visible'],
          ),
          WidgetDescriptor(
            id:          'recommendationsSection',
            description: 'Section "Recommandations" du rapport IA',
            properties:  ['visible'],
          ),
        ],
      );

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);
    registerContext(); // ScreenContextMixin: initial registration
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose(); // ScreenContextMixin.dispose handles unsubscribe + clearIfOwner
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _generate() async {
    setState(() {
      _loading = true;
      _error   = null;
      _report  = null;
    });

    try {
      final report = await QuestionService.fetchAiReport(widget.reportContext);
      if (mounted) {
        setState(() {
          _report  = report;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error   = e.toString().replaceFirst('Exception: ', '');
          _loading = false;
        });
      }
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg,
      body: SafeArea(
        child: Column(
          children: [
            _buildAppBar(),
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                child: Column(
                  children: [
                    _buildHeroHeader(),
                    const SizedBox(height: 24),
                    // Dynamic generate button — reads from global DynamicUiScope
                    _DynamicGenerateButton(
                      loading: _loading,
                      onTap:   _generate,
                    ),
                    const SizedBox(height: 16),

                    // Agent-driven chart section
                    _AgentChartSection(reportContext: widget.reportContext),
                    const SizedBox(height: 8),

                    _buildBody(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── App bar ───────────────────────────────────────────────────────────────

  Widget _buildAppBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 16, 0),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: _kTextDark,
              size:  20,
            ),
            onPressed: () => Navigator.maybePop(context),
          ),
          Expanded(
            child: Text(
              AppLocalizations.of(context)!.aiReportTitle,
              style: const TextStyle(
                color:        _kTextDark,
                fontSize:     18,
                fontWeight:   FontWeight.w700,
                letterSpacing: -0.4,
              ),
            ),
          ),
          // AI badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: _kPurple.withAlpha(20),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _kPurple.withAlpha(100)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.smart_toy_rounded, color: _kPurple, size: 13),
                const SizedBox(width: 5),
                Text(
                  AppLocalizations.of(context)!.appBrandShort,
                  style: TextStyle(
                    color:      _kPurple,
                    fontSize:   11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Hero header ───────────────────────────────────────────────────────────

  Widget _buildHeroHeader() {
    return _GlassCard(
      child: Row(
        children: [
          // Animated glow icon
          AnimatedBuilder(
            animation: _pulseCtrl,
            builder: (_, __) {
              final glow = 0.4 + 0.6 * _pulseCtrl.value;
              return Container(
                width: 56, height: 56,
                decoration: BoxDecoration(
                  shape:  BoxShape.circle,
                  color: _kPrimary.withAlpha((50 + (80 * glow).round())),
                  border: Border.all(color: _kPrimary.withAlpha(120)),
                  boxShadow: [
                    BoxShadow(
                      color:      _kPrimary.withAlpha((40 * glow).round()),
                      blurRadius: 12 * glow,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.psychology_rounded,
                  color: Colors.white,
                  size:  28,
                ),
              );
            },
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppLocalizations.of(context)!.aiHeroTitle,
                  style: const TextStyle(
                    color:      _kTextDark,
                    fontSize:   15,
                    fontWeight: FontWeight.w700,
                    height:     1.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  AppLocalizations.of(context)!.aiHeroSubtitle,
                  style: TextStyle(
                    color:    _kTextMedium,
                    fontSize: 12,
                    height:   1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }


  // ── Dynamic body ──────────────────────────────────────────────────────────

  Widget _buildBody() {
    // Loading state
    if (_loading) {
      return _SkeletonLoader();
    }

    // Error state
    if (_error != null) {
      return _ErrorCard(
        message: _error!,
        onRetry: _generate,
      );
    }

    // Empty / initial state
    if (_report == null) {
      return _EmptyState();
    }

    // Empty report content
    if (_report!.isEmpty) {
      return _GlassCard(
        child: Column(
          children: [
            const Icon(Icons.inbox_rounded, color: _kTextMedium, size: 48),
            const SizedBox(height: 12),
            Text(
              AppLocalizations.of(context)!.aiEmptyReport,
              textAlign: TextAlign.center,
              style: TextStyle(
                color:    _kTextMedium,
                fontSize: 13,
                height:   1.4,
              ),
            ),
          ],
        ),
      );
    }

    final l10n = AppLocalizations.of(context)!;
    final sections = _reportSections(l10n);

    // Report sections with staggered fade-in
    return Column(
      children: [
        for (var i = 0; i < sections.length; i++) ...[
          _FadeInSection(
            delay: Duration(milliseconds: 80 * i),
            child: _SectionCard(
              def:  sections[i],
              text: sections[i].extract(_report!),
            ),
          ),
          if (i < sections.length - 1) const SizedBox(height: 14),
        ],
      ],
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// _SectionCard — one collapsible report section
// ══════════════════════════════════════════════════════════════════════════════

class _SectionCard extends StatefulWidget {
  final _SectionDef def;
  final String      text;

  const _SectionCard({required this.def, required this.text});

  @override
  State<_SectionCard> createState() => _SectionCardState();
}

class _SectionCardState extends State<_SectionCard> {
  bool _expanded = true;

  @override
  Widget build(BuildContext context) {
    final def   = widget.def;
    final empty = widget.text.isEmpty;

    return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: def.color.withAlpha(80)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(8),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            children: [
              // ── Header row ──────────────────────────────────────────
              InkWell(
                onTap: () => setState(() => _expanded = !_expanded),
                borderRadius: BorderRadius.circular(18),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                  child: Row(
                    children: [
                      // Coloured icon bubble
                      Container(
                        width: 36, height: 36,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: def.color.withAlpha(28),
                          border: Border.all(
                            color: def.color.withAlpha(100),
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color:      def.color.withAlpha(60),
                              blurRadius: 10,
                            ),
                          ],
                        ),
                        child: Icon(def.icon, color: def.color, size: 17),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          def.title,
                          style: const TextStyle(
                            color:      _kTextDark,
                            fontSize:   14,
                            fontWeight: FontWeight.w700,
                            height:     1.2,
                          ),
                        ),
                      ),
                      if (empty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color:        _kBg,
                            borderRadius: BorderRadius.circular(10),
                            border:       Border.all(color: _kCardBorder),
                          ),
                          child: const Text(
                            'N/A',
                            style: TextStyle(
                              color:    _kTextMedium,
                              fontSize: 10,
                            ),
                          ),
                        )
                      else
                        AnimatedRotation(
                          turns:    _expanded ? 0.0 : -0.25,
                          duration: const Duration(milliseconds: 250),
                          child: const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: _kTextMedium,
                            size:  20,
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              // ── Collapsible content ──────────────────────────────────
              AnimatedCrossFade(
                firstChild: empty
                    ? Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                        child: Text(
                          AppLocalizations.of(context)!.aiSectionEmpty,
                          style: TextStyle(
                            color:    _kTextMedium,
                            fontSize: 12,
                            fontStyle: FontStyle.italic,
                            height:   1.4,
                          ),
                        ),
                      )
                    : Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Divider(
                              color:  def.color.withAlpha(40),
                              height: 1,
                            ),
                            const SizedBox(height: 12),
                            // Bullet-point rendering: split on \n
                            ..._buildTextBody(widget.text, def.color),
                          ],
                        ),
                      ),
                secondChild: const SizedBox(height: 0),
                crossFadeState: _expanded
                    ? CrossFadeState.showFirst
                    : CrossFadeState.showSecond,
                duration: const Duration(milliseconds: 280),
              ),
            ],
          ),
    );
  }

  /// Splits the text on newlines and renders each non-empty line as a row
  /// with a coloured bullet dot.
  List<Widget> _buildTextBody(String text, Color accent) {
    final lines = text
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    if (lines.isEmpty) {
      return [
        Text(
          text,
          style: const TextStyle(
            color:  _kTextMedium,
            fontSize: 13,
            height: 1.55,
          ),
        ),
      ];
    }

    return lines.map((line) {
      final isBullet = line.startsWith('-') || line.startsWith('•');
      final display  = isBullet ? line.replaceFirst(RegExp(r'^[-•]\s*'), '') : line;

      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Container(
                width: 5, height: 5,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accent.withAlpha(200),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                display,
                style: const TextStyle(
                  color:  _kTextMedium,
                  fontSize: 13,
                  height: 1.55,
                ),
              ),
            ),
          ],
        ),
      );
    }).toList();
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// _FadeInSection — staggered fade + slide-up animation
// ══════════════════════════════════════════════════════════════════════════════

class _FadeInSection extends StatefulWidget {
  final Widget   child;
  final Duration delay;

  const _FadeInSection({required this.child, required this.delay});

  @override
  State<_FadeInSection> createState() => _FadeInSectionState();
}

class _FadeInSectionState extends State<_FadeInSection>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double>   _fade;
  late final Animation<Offset>   _slide;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync:    this,
      duration: const Duration(milliseconds: 480),
    );
    _fade  = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.06),
      end:   Offset.zero,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic));

    Future.delayed(widget.delay, () {
      if (mounted) _ctrl.forward();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: _fade,
        child: SlideTransition(
          position: _slide,
          child: widget.child,
        ),
      );
}

// ══════════════════════════════════════════════════════════════════════════════
// Skeleton loader — shown while the AI is generating
// ══════════════════════════════════════════════════════════════════════════════

class _SkeletonLoader extends StatefulWidget {
  @override
  State<_SkeletonLoader> createState() => _SkeletonLoaderState();
}

class _SkeletonLoaderState extends State<_SkeletonLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync:    this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) {
        final alpha = (20 + 18 * _ctrl.value).round();
        return Column(
          children: [
            for (var i = 0; i < 5; i++) ...[
              _SkeletonCard(alpha: alpha, lineCount: 2 + i % 3),
              if (i < 4) const SizedBox(height: 14),
            ],
          ],
        );
      },
    );
  }
}

class _SkeletonCard extends StatelessWidget {
  final int alpha;
  final int lineCount;

  const _SkeletonCard({required this.alpha, required this.lineCount});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color:        _kCardBorder.withAlpha(alpha * 3),
        borderRadius: BorderRadius.circular(18),
        border:       Border.all(color: _kCardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Container(
                width: 36, height: 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _kCardBorder.withAlpha(alpha * 4),
                ),
              ),
              const SizedBox(width: 12),
              Container(
                width: 120, height: 13,
                decoration: BoxDecoration(
                  color: _kCardBorder.withAlpha(alpha * 4),
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Lines
          for (var i = 0; i < lineCount; i++) ...[
            Container(
              width:  i == lineCount - 1
                  ? MediaQuery.of(context).size.width * 0.55
                  : double.infinity,
              height: 10,
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: _kCardBorder.withAlpha(alpha * 3),
                borderRadius: BorderRadius.circular(5),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Utility widgets
// ══════════════════════════════════════════════════════════════════════════════

class _EmptyState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return _GlassCard(
      child: Column(
        children: [
          Container(
            width: 72, height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _kPrimary.withAlpha(25),
              border: Border.all(color: _kPrimary.withAlpha(80)),
            ),
            child: const Icon(
              Icons.psychology_rounded,
              color: _kPrimary,
              size: 36,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Prêt à analyser',
            style: TextStyle(
              color:      _kTextDark,
              fontSize:   16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Appuyez sur « Générer le rapport IA »\npour lancer l\'analyse de vos audits.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color:    _kTextMedium,
              fontSize: 13,
              height:   1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  final String      message;
  final VoidCallback onRetry;

  const _ErrorCard({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    return _GlassCard(
      child: Column(
        children: [
          Container(
            width: 52, height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.red.withAlpha(28),
            ),
            child: const Icon(Icons.error_outline_rounded,
                color: Color(0xFFEF4444), size: 28),
          ),
          const SizedBox(height: 14),
          Text(
            loc.aiGenerationError,
            style: const TextStyle(
              color:      _kTextDark,
              fontSize:   15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color:    _kTextMedium,
              fontSize: 13,
              height:   1.4,
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: _kPrimary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(
                  horizontal: 20, vertical: 12),
            ),
            onPressed: onRetry,
            icon:  const Icon(Icons.refresh_rounded, size: 16),
            label: Text(loc.retry,
                style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// _DynamicGenerateButton
// ══════════════════════════════════════════════════════════════════════════════

/// The "Générer le rapport IA" button whose appearance is controlled at runtime
/// by the [DynamicUiState] engine via the widget key `"generateReportButton"`.
///
/// Supported dynamic properties:
/// | Property        | Default              |
/// |-----------------|----------------------|
/// | backgroundColor | _kPrimary            |
/// | textColor       | Colors.white         |
/// | borderRadius    | 16.0                 |
/// | visible         | true                 |
/// | text            | "Générer le rapport IA" |
///
/// When [loading] is true the button shows a spinner regardless of properties.
class _DynamicGenerateButton extends StatelessWidget {
  static const _widgetId     = 'generateReportButton';
  static const _defaultLabel = 'Générer le rapport IA';
  static const _defaultBg    = _kPrimary;
  static const _defaultRadius = 16.0;

  final bool        loading;
  final VoidCallback onTap;

  const _DynamicGenerateButton({
    required this.loading,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // Reactive read — rebuilds when DynamicUiState notifies.
    final props   = DynamicUiScope.of(context).getWidgetState(_widgetId);

    debugPrint('[DYNAMIC_UI] $_widgetId rebuild — props=$props');

    final bg      = UiPropertyParser.parseColor(
        props['backgroundColor'], _defaultBg);
    final tc      = UiPropertyParser.parseColor(
        props['textColor'],       Colors.white);
    final radius  = UiPropertyParser.parseRadius(
        props['borderRadius'],    _defaultRadius);
    final visible = UiPropertyParser.parseVisibility(
        props['visible'],         true);
    final label   = UiPropertyParser.parseText(
        props['text'],            _defaultLabel);

    if (!visible) return const SizedBox.shrink();

    return GestureDetector(
      onTap: loading ? null : onTap,
      child: AnimatedOpacity(
        opacity:  loading ? 0.65 : 1.0,
        duration: const Duration(milliseconds: 200),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve:    Curves.easeOut,
          width:    double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
            color:        loading ? const Color(0xFFE0EEF8) : bg,
            borderRadius: BorderRadius.circular(radius),
            boxShadow: loading
                ? const []
                : [
                    BoxShadow(
                      color:      bg.withAlpha(80),
                      blurRadius: 20,
                      offset:     const Offset(0, 6),
                    ),
                  ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (loading) ...[
                SizedBox(
                  width: 18, height: 18,
                  child: CircularProgressIndicator(
                    color:       _defaultBg,
                    strokeWidth: 2.5,
                  ),
                ),
                const SizedBox(width: 12),
                const Text(
                  'Génération en cours…',
                  style: TextStyle(
                    color:      _kTextMedium,
                    fontSize:   15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ] else ...[
                Icon(Icons.auto_awesome_rounded, color: tc, size: 18),
                const SizedBox(width: 10),
                Text(
                  label,
                  style: TextStyle(
                    color:        tc,
                    fontSize:     15,
                    fontWeight:   FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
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

// ══════════════════════════════════════════════════════════════════════════════
// _AgentChartSection
// ══════════════════════════════════════════════════════════════════════════════

/// Reactive section keyed by [`aiReportRadarChart`] in [DynamicChartState].
///
/// Reads container props from UPDATE_WIDGET [`aiReportRadarChart`].
/// Rebuilds when [DynamicChartScope] notifies (CHANGE_CHART).
class _AgentChartSection extends StatelessWidget {
  static const String _chartId = 'aiReportRadarChart';

  final Map<String, dynamic> reportContext;

  const _AgentChartSection({required this.reportContext});

  @override
  Widget build(BuildContext context) {
    final dynCharts = DynamicChartScope.of(context);
    debugPrint('[DYNAMIC_CHART] rebuild $_chartId');

    final dyn   = DynamicUiScope.of(context).getWidgetState(_chartId);

    debugPrint('[DYNAMIC_UI] $_chartId rebuild — props=$dyn');

    // Dynamic properties (fallback to defaults)
    final visible = UiPropertyParser.parseVisibility(dyn['visible'], true);
    final scale   = (dyn['scale']   as num?)?.toDouble() ?? 1.0;
    final bgColor = UiPropertyParser.parseColor(
        dyn['backgroundColor'], Colors.white);
    final radius  = UiPropertyParser.parseRadius(dyn['borderRadius'], 20.0);

    final chartType = dynCharts.chartTypeFor(_chartId);
    final accent    = dynCharts.chartColorFor(_chartId);

    if (!visible || !dynCharts.isRenderable(_chartId)) {
      return const SizedBox.shrink();
    }

    debugPrint('[DYNAMIC_CHART] rendering ${_chartTypeLabel(chartType)}');

    return Transform.scale(
      scale: scale,
      alignment: Alignment.topCenter,
      child: AnimatedSize(
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOut,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve:    Curves.easeOut,
        margin: const EdgeInsets.only(bottom: 4),
        decoration: BoxDecoration(
          color:        bgColor,
          borderRadius: BorderRadius.circular(radius),
          border:       Border.all(color: _kCardBorder),
          boxShadow: [
            BoxShadow(
              color:      Colors.black.withAlpha(10),
              blurRadius: 8,
              offset:     const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Accent bar (uses agent colour)
            Container(
              height: 4,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [
                  accent.withAlpha(140),
                  accent,
                ]),
                borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(20)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title row
                  Row(
                    children: [
                      Container(
                        width: 28, height: 28,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: accent.withAlpha(20),
                          border: Border.all(
                              color: accent.withAlpha(60)),
                        ),
                        child: Icon(
                          _chartIcon(chartType),
                          size:  13,
                          color: accent,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Visualisation — ${chartType.label}',
                        style: const TextStyle(
                          color:      _kTextDark,
                          fontSize:   13,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const Spacer(),
                      // "Agent" badge
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: accent.withAlpha(18),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                              color: accent.withAlpha(60)),
                        ),
                        child: Text(
                          'Agent IA',
                          style: TextStyle(
                            color:      accent,
                            fontSize:   9,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Chart
                  _buildChart(chartType, accent, reportContext),
                ],
              ),
            ),
          ],
        ),
      ),
      ), // AnimatedSize
    ); // Transform.scale
  }

  Widget _buildChart(
    ChartType type,
    Color accent,
    Map<String, dynamic> reportCtx,
  ) {
    switch (type) {
      case ChartType.radar:
        return _AgentRadarChart(
          reportContext: reportCtx,
          color:         accent,
        );
      case ChartType.bar:
        return _AgentBarChart(
          reportContext: reportCtx,
          color:         accent,
        );
      case ChartType.line:
        return _AgentLineChart(
          reportContext: reportCtx,
          color:         accent,
        );
      case ChartType.pie:
        return _AgentPieChart(
          reportContext: reportCtx,
          color:         accent,
        );
      case ChartType.none:
        return const SizedBox.shrink();
    }
  }

  String _chartTypeLabel(ChartType type) => switch (type) {
    ChartType.radar => 'RadarChart',
    ChartType.bar   => 'BarChart',
    ChartType.line  => 'LineChart',
    ChartType.pie   => 'PieChart',
    ChartType.none  => 'none',
  };

  IconData _chartIcon(ChartType type) => switch (type) {
    ChartType.radar => Icons.radar_rounded,
    ChartType.bar   => Icons.bar_chart_rounded,
    ChartType.line  => Icons.show_chart_rounded,
    ChartType.pie   => Icons.pie_chart_rounded,
    ChartType.none  => Icons.insert_chart_outlined_rounded,
  };
}

// ══════════════════════════════════════════════════════════════════════════════
// Chart implementations
// ══════════════════════════════════════════════════════════════════════════════

/// Extracts axes list from [reportContext].
/// Each entry has at minimum {'axeName': String, 'percentage': double}.
List<Map<String, dynamic>> _axesFromContext(Map<String, dynamic> ctx) {
  final raw = ctx['axes'];
  if (raw is! List) return [];
  return raw
      .whereType<Map<String, dynamic>>()
      .where((a) => (a['axeName'] as String?)?.isNotEmpty == true)
      .toList();
}

// ── Radar chart ───────────────────────────────────────────────────────────────

class _AgentRadarChart extends StatelessWidget {
  final Map<String, dynamic> reportContext;
  final Color color;

  const _AgentRadarChart({
    required this.reportContext,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final axes = _axesFromContext(reportContext);

    if (axes.length < 3) {
      return _ChartPlaceholder(
        color:   color,
        label:   'Radar',
        message: axes.isEmpty
            ? 'Aucune donnée d\'axe disponible'
            : 'Au moins 3 axes requis (${axes.length} disponible${axes.length > 1 ? "s" : ""})',
      );
    }

    final values = axes
        .map((a) => ((a['percentage'] as num?)?.toDouble() ?? 0.0) / 100.0)
        .toList();
    final labels = axes
        .map((a) => (a['axeName'] as String?) ?? '')
        .toList();

    return SizedBox(
      height: 240,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOut,
        builder: (_, t, __) => CustomPaint(
          painter: _RadarPainter(
            values: values.map((v) => v * t).toList(),
            labels: labels,
            color:  color,
          ),
          size: const Size(double.infinity, 240),
        ),
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  final List<double> values;  // 0.0 – 1.0
  final List<String> labels;
  final Color        color;

  const _RadarPainter({
    required this.values,
    required this.labels,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;

    final cx     = size.width  / 2;
    final cy     = size.height / 2;
    final radius = math.min(cx, cy) * 0.65;
    final n      = values.length;
    final step   = 2 * math.pi / n;
    const rings  = 4;

    final gridPaint = Paint()
      ..color       = const Color(0xFFD0E3F5)
      ..style       = PaintingStyle.stroke
      ..strokeWidth = 1;

    final fillPaint = Paint()
      ..color = color.withAlpha(40)
      ..style = PaintingStyle.fill;

    final strokePaint = Paint()
      ..color       = color
      ..style       = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap   = StrokeCap.round;

    final dotPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    // ── Grid rings ─────────────────────────────────────────────────────────
    for (int r = 1; r <= rings; r++) {
      final rr = radius * r / rings;
      final path = Path();
    for (int i = 0; i < n; i++) {
      final angle = -math.pi / 2 + i * step;
      final x     = cx + rr * math.cos(angle);
      final y     = cy + rr * math.sin(angle);
      if (i == 0) { path.moveTo(x, y); } else { path.lineTo(x, y); }
    }
    path.close();
      canvas.drawPath(path, gridPaint);
    }

    // ── Axis lines ─────────────────────────────────────────────────────────
    for (int i = 0; i < n; i++) {
      final angle = -math.pi / 2 + i * step;
      canvas.drawLine(
        Offset(cx, cy),
        Offset(cx + radius * math.cos(angle), cy + radius * math.sin(angle)),
        gridPaint,
      );
    }

    // ── Data polygon ───────────────────────────────────────────────────────
    final dataPath = Path();
    for (int i = 0; i < n; i++) {
      final angle = -math.pi / 2 + i * step;
      final v     = values[i].clamp(0.0, 1.0);
      final x     = cx + radius * v * math.cos(angle);
      final y     = cy + radius * v * math.sin(angle);
      if (i == 0) { dataPath.moveTo(x, y); } else { dataPath.lineTo(x, y); }
    }
    dataPath.close();
    canvas.drawPath(dataPath, fillPaint);
    canvas.drawPath(dataPath, strokePaint);

    // ── Dots ───────────────────────────────────────────────────────────────
    for (int i = 0; i < n; i++) {
      final angle = -math.pi / 2 + i * step;
      final v     = values[i].clamp(0.0, 1.0);
      canvas.drawCircle(
        Offset(cx + radius * v * math.cos(angle),
               cy + radius * v * math.sin(angle)),
        4,
        dotPaint,
      );
    }

    // ── Labels ─────────────────────────────────────────────────────────────
    final tp = TextPainter(textDirection: TextDirection.ltr);
    for (int i = 0; i < n; i++) {
      final angle    = -math.pi / 2 + i * step;
      final lx       = cx + (radius + 22) * math.cos(angle);
      final ly       = cy + (radius + 22) * math.sin(angle);
      final rawLabel = labels[i];
      final label    = rawLabel.length > 12
          ? '${rawLabel.substring(0, 11)}…'
          : rawLabel;

      tp.text = TextSpan(
        text:  label,
        style: TextStyle(
          color:      color.withAlpha(200),
          fontSize:   9,
          fontWeight: FontWeight.w700,
        ),
      );
      tp.layout(maxWidth: 80);
      tp.paint(
        canvas,
        Offset(lx - tp.width / 2, ly - tp.height / 2),
      );
    }
  }

  @override
  bool shouldRepaint(_RadarPainter o) =>
      o.values != values || o.color != color;
}

// ── Bar chart ─────────────────────────────────────────────────────────────────

class _AgentBarChart extends StatelessWidget {
  final Map<String, dynamic> reportContext;
  final Color                color;

  const _AgentBarChart({
    required this.reportContext,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final axes = _axesFromContext(reportContext);
    if (axes.isEmpty) {
      return _ChartPlaceholder(
        color: color, label: 'Barres',
        message: 'Aucune donnée d\'axe disponible',
      );
    }

    return Column(
      children: axes.map((axe) {
        final name  = (axe['axeName']    as String?) ?? '';
        final pct   = ((axe['percentage'] as num?)?.toDouble() ?? 0.0)
            .clamp(0.0, 100.0);
        final val   = pct / 100;

        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      name,
                      style: const TextStyle(
                        color:    _kTextDark,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    '${pct.round()}%',
                    style: TextStyle(
                      color:      color,
                      fontSize:   11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: val),
                  duration: const Duration(milliseconds: 600),
                  curve: Curves.easeOut,
                  builder: (_, v, __) => LinearProgressIndicator(
                    value:           v,
                    minHeight:       9,
                    backgroundColor: const Color(0xFFE0EEF8),
                    valueColor:      AlwaysStoppedAnimation<Color>(color),
                  ),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

// ── Line chart (sparkline) ────────────────────────────────────────────────────

class _AgentLineChart extends StatelessWidget {
  final Map<String, dynamic> reportContext;
  final Color                color;

  const _AgentLineChart({
    required this.reportContext,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final axes = _axesFromContext(reportContext);
    if (axes.isEmpty) {
      return _ChartPlaceholder(
        color: color, label: 'Courbe',
        message: 'Aucune donnée d\'axe disponible',
      );
    }

    final values = axes
        .map((a) => ((a['percentage'] as num?)?.toDouble() ?? 0.0) / 100.0)
        .toList();

    return SizedBox(
      height: 140,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOut,
        builder: (_, t, __) => CustomPaint(
          painter: _SparklinePainter(
              values: values.map((v) => v * t).toList(), color: color),
          size: const Size(double.infinity, 140),
        ),
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  final List<double> values;
  final Color        color;

  const _SparklinePainter({required this.values, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final n = values.length;

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end:   Alignment.bottomCenter,
        colors: [color.withAlpha(60), color.withAlpha(0)],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
      ..style = PaintingStyle.fill;

    final linePaint = Paint()
      ..color       = color
      ..style       = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap   = StrokeCap.round;

    final dotPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    Offset pointAt(int i) {
      final x = n == 1 ? size.width / 2 : i * size.width / (n - 1);
      final y = size.height - values[i].clamp(0.0, 1.0) * size.height * 0.85;
      return Offset(x, y);
    }

    // Fill area
    final fill = Path();
    fill.moveTo(0, size.height);
    for (int i = 0; i < n; i++) {
      final p = pointAt(i);
      fill.lineTo(p.dx, p.dy);
    }
    fill.lineTo(size.width, size.height);
    fill.close();
    canvas.drawPath(fill, fillPaint);

    // Line
    final line = Path();
    for (int i = 0; i < n; i++) {
      final p = pointAt(i);
      if (i == 0) {
        line.moveTo(p.dx, p.dy);
      } else {
        line.lineTo(p.dx, p.dy);
      }
    }
    canvas.drawPath(line, linePaint);

    // Dots
    for (int i = 0; i < n; i++) {
      canvas.drawCircle(pointAt(i), 4, dotPaint);
    }
  }

  @override
  bool shouldRepaint(_SparklinePainter o) =>
      o.values != values || o.color != color;
}

// ── Pie / donut chart ─────────────────────────────────────────────────────────

class _AgentPieChart extends StatelessWidget {
  final Map<String, dynamic> reportContext;
  final Color                color;

  const _AgentPieChart({
    required this.reportContext,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final axes = _axesFromContext(reportContext);
    if (axes.isEmpty) {
      return _ChartPlaceholder(
        color:   color,
        label:   'Camembert',
        message: 'Aucune donnée d\'axe disponible',
      );
    }

    // Palette: cycle hues from the agent color, lightening for each slice
    final n      = axes.length;
    final values = axes
        .map((a) => ((a['percentage'] as num?)?.toDouble() ?? 0.0)
            .clamp(0.0, 100.0))
        .toList();
    final labels = axes
        .map((a) => (a['axeName'] as String?) ?? '')
        .toList();

    // Build a slice-color palette derived from the agent color
    final sliceColors = List<Color>.generate(n, (i) {
      final hslBase = HSLColor.fromColor(color);
      final hue     = (hslBase.hue + i * (360 / n)) % 360;
      return HSLColor.fromAHSL(1.0, hue, hslBase.saturation.clamp(0.4, 0.9),
          hslBase.lightness.clamp(0.35, 0.65)).toColor();
    });

    return Column(
      children: [
        // Donut canvas
        SizedBox(
          height: 200,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 750),
            curve: Curves.easeOut,
            builder: (_, t, __) => CustomPaint(
              painter: _PiePainter(
                values: values,
                colors: sliceColors,
                progress: t,
              ),
              size: const Size(double.infinity, 200),
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Legend
        Wrap(
          spacing: 12,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: List.generate(n, (i) {
            final pct = values[i];
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 10, height: 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: sliceColors[i],
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  '${labels[i]}  ${pct.round()}%',
                  style: const TextStyle(
                    color:    _kTextDark,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            );
          }),
        ),
      ],
    );
  }
}

class _PiePainter extends CustomPainter {
  final List<double> values;
  final List<Color>  colors;
  final double       progress; // 0→1 for entrance animation

  const _PiePainter({
    required this.values,
    required this.colors,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;

    final total  = values.fold<double>(0, (s, v) => s + v);
    if (total == 0) return;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.shortestSide / 2) * 0.85;
    final rect   = Rect.fromCircle(center: center, radius: radius);
    const gap    = 0.018; // radians between slices

    double startAngle = -3.14159 / 2; // start at top

    for (int i = 0; i < values.length; i++) {
      final sweep = (values[i] / total) * 2 * 3.14159 * progress - gap;
      if (sweep <= 0) {
        startAngle += (values[i] / total) * 2 * 3.14159 * progress;
        continue;
      }

      // Outer slice
      canvas.drawArc(
        rect, startAngle + gap / 2, sweep, true,
        Paint()..color = colors[i % colors.length]..style = PaintingStyle.fill,
      );

      // Donut hole (white circle in center)
      canvas.drawCircle(
        center, radius * 0.48,
        Paint()..color = Colors.white..style = PaintingStyle.fill,
      );

      startAngle += sweep + gap;
    }

    // Center text — score moyen
    final avg   = total / values.length;
    final tp    = TextPainter(
      text: TextSpan(
        text: '${avg.round()}%',
        style: TextStyle(
          color:      colors.first,
          fontSize:   22,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(_PiePainter o) =>
      o.progress != progress || o.values != values || o.colors != colors;
}

// ── Placeholder when data is insufficient ─────────────────────────────────────

class _ChartPlaceholder extends StatelessWidget {
  final Color  color;
  final String label;
  final String message;

  const _ChartPlaceholder({
    required this.color,
    required this.label,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 80,
      decoration: BoxDecoration(
        color:        color.withAlpha(10),
        borderRadius: BorderRadius.circular(12),
        border:       Border.all(color: color.withAlpha(50), width: 1),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.insert_chart_outlined_rounded,
                color: color.withAlpha(120), size: 22),
            const SizedBox(height: 6),
            Text(
              message,
              style: TextStyle(
                color:    color.withAlpha(160),
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
