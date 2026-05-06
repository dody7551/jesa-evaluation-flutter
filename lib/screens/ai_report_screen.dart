import 'package:flutter/material.dart';
import '../models/ai_report.dart';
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

const _kSections = [
  _SectionDef(
    key:     'resume',
    title:   'Résumé',
    icon:    Icons.auto_awesome_rounded,
    color:   _kCyan,
    extract: _resume,
  ),
  _SectionDef(
    key:     'forts',
    title:   'Points forts',
    icon:    Icons.check_circle_rounded,
    color:   _kGreen,
    extract: _forts,
  ),
  _SectionDef(
    key:     'faibles',
    title:   'Points faibles',
    icon:    Icons.warning_rounded,
    color:   _kOrange,
    extract: _faibles,
  ),
  _SectionDef(
    key:     'reco',
    title:   'Recommandations',
    icon:    Icons.lightbulb_rounded,
    color:   _kYellow,
    extract: _recommandations,
  ),
  _SectionDef(
    key:     'conclusion',
    title:   'Conclusion',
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
    with SingleTickerProviderStateMixin {
  // ── State ─────────────────────────────────────────────────────────────────

  AiReport? _report;
  bool      _loading = false;
  String?   _error;

  late final AnimationController _pulseCtrl;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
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
                      _buildGenerateButton(),
                      const SizedBox(height: 20),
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
          const Expanded(
            child: Text(
              'Rapport IA',
              style: TextStyle(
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
                const Text(
                  'IA',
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
                const Text(
                  'Analyse intelligente',
                  style: TextStyle(
                    color:      _kTextDark,
                    fontSize:   15,
                    fontWeight: FontWeight.w700,
                    height:     1.2,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Génération d\'un rapport complet basé\nsur vos données d\'audit.',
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

  // ── Generate button ───────────────────────────────────────────────────────

  Widget _buildGenerateButton() {
    return GestureDetector(
      onTap: _loading ? null : _generate,
      child: AnimatedOpacity(
        opacity: _loading ? 0.65 : 1.0,
        duration: const Duration(milliseconds: 200),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
            color: _loading ? const Color(0xFFE0EEF8) : _kPrimary,
            borderRadius: BorderRadius.circular(16),
            boxShadow: _loading
                ? []
                : [
                    BoxShadow(
                      color:      _kPrimary.withAlpha(80),
                      blurRadius: 20,
                      offset:     const Offset(0, 6),
                    ),
                  ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (_loading) ...[
                SizedBox(
                  width: 18, height: 18,
                  child: CircularProgressIndicator(
                    color:       _kPrimary,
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
                const Icon(Icons.auto_awesome_rounded,
                    color: Colors.white, size: 18),
                const SizedBox(width: 10),
                const Text(
                  'Générer le rapport IA',
                  style: TextStyle(
                    color:        Colors.white,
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
            const Text(
              'Le rapport généré ne contient\naucune donnée.',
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

    // Report sections with staggered fade-in
    return Column(
      children: [
        for (var i = 0; i < _kSections.length; i++) ...[
          _FadeInSection(
            delay: Duration(milliseconds: 80 * i),
            child: _SectionCard(
              def:  _kSections[i],
              text: _kSections[i].extract(_report!),
            ),
          ),
          if (i < _kSections.length - 1) const SizedBox(height: 14),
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
                        child: const Text(
                          'Aucun contenu disponible pour cette section.',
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
          const Text(
            'Erreur de génération',
            style: TextStyle(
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
            label: const Text('Réessayer',
                style: TextStyle(fontWeight: FontWeight.w700)),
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
