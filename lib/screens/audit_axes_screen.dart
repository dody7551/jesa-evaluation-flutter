import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../agent/screen_context.dart';
import '../agent/screen_context_mixin.dart';
import '../models/audit_axe.dart';
import '../providers/dynamic_ui_state.dart';
import '../models/theme_score.dart';
import '../services/audit_progress_service.dart';
import '../services/question_service.dart';
import '../utils/audit_logic.dart';
import '../utils/logout_helper.dart';
import 'ai_report_screen.dart';
import 'audit_questions_screen.dart';
import 'audit_history_screen.dart';
import 'select_site_screen.dart';
import 'technician_profile_screen.dart';

// ── Palette ────────────────────────────────────────────────────────────────────
const _kPrimary    = Color(0xFF2D7DD2); // soft blue
const _kPurple     = Color(0xFF7E57C2); // soft purple
const _kBlue       = Color(0xFF2D7DD2);
const _kBg         = Color(0xFFF0F5FB); // very light blue-grey
const _kTextDark   = Color(0xFF1A2B42);
const _kTextMedium = Color(0xFF4A6080);
const _kCardBorder = Color(0xFFD0E3F5);

const _kAxePalette = [
  Color(0xFF2D8EBF), // soft teal-blue
  Color(0xFF3DAA6D), // soft green
  Color(0xFFE67E22), // soft amber
  Color(0xFF7E57C2), // soft purple
  Color(0xFF26A9D0), // soft cyan
  Color(0xFFD95F5F), // soft red
  Color(0xFFE87B9C), // soft pink
  Color(0xFF5DA85D), // medium green
];

// ── Statut d'un axe ────────────────────────────────────────────────────────────
enum _AxeStatus { notStarted, inProgress, completed }

class AuditAxesScreen extends StatefulWidget {
  final String?       username;
  final String        siteName;

  /// Non-null when the user is continuing an existing audit.
  final int?          auditId;

  /// Pre-filled answers from the backend (questionId → level).
  /// When provided, bypasses the local-draft and backend auto-restore.
  final Map<int, int>? initialAnswers;

  const AuditAxesScreen({
    super.key,
    this.username,
    required this.siteName,
    this.auditId,
    this.initialAnswers,
  });

  @override
  State<AuditAxesScreen> createState() => _AuditAxesScreenState();
}

class _AuditAxesScreenState extends State<AuditAxesScreen>
    with WidgetsBindingObserver, ScreenContextMixin {
  final _service = QuestionService();

  // ── Chargement des axes ────────────────────────────────────────────────────
  List<AuditAxe> _axes       = [];
  bool           _axesLoading = true;
  String?        _axesError;          // null = pas d'erreur

  // ── Réponses globales partagées avec tous les écrans de questions ──────────
  // Clé = questionId, valeur = score (1-4)
  final Map<int, int> _globalAnswers = {};

  // Indique qu'une restauration depuis le backend est en cours
  bool _isRestoringProgress = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    // ── SYNCHRONOUS pre-fill — must happen before any await ────────────────
    // This guarantees that when the user opens a question axis right after
    // the axes list appears, _globalAnswers is already populated and
    // AuditQuestionsScreen receives the correct pre-filled map.
    if (widget.initialAnswers != null && widget.initialAnswers!.isNotEmpty) {
      _globalAnswers.addAll(widget.initialAnswers!);
      debugPrint(
        '[AuditAxesScreen] initState: ${widget.initialAnswers!.length} réponse(s) '
        'pré-chargées (auditId=${widget.auditId})',
      );
    }

    _loadData();
    registerContext(); // ScreenContextMixin: initial registration
  }

  // ── ScreenContextMixin ────────────────────────────────────────────────────

  @override
  ScreenContext buildScreenContext() => const ScreenContext(
        screenName:   'AuditAxesScreen',
        activeCharts: ['miniBarChart'],
        widgetDescriptors: [
          WidgetDescriptor(
            id:          'auditAxesTitle',
            description: 'Titre principal de la page "Axes d\'audit"',
            properties:  ['textColor', 'visible'],
          ),
          WidgetDescriptor(
            id:          'axesList',
            description: 'Liste scrollable de tous les axes d\'audit',
            properties:  ['visible'],
          ),
          WidgetDescriptor(
            id:          'axisCard',
            description: 'Carte d\'un axe d\'audit individuel (ex: Sécurité, Qualité…)',
            properties:  ['backgroundColor', 'visible', 'scale'],
          ),
          WidgetDescriptor(
            id:          'globalProgressBar',
            description: 'Barre de progression globale montrant le % d\'avancement de l\'audit',
            properties:  ['visible'],
          ),
          WidgetDescriptor(
            id:          'aiReportButton',
            description: 'Bouton pour générer le rapport IA ou voir les résultats',
            properties:  ['backgroundColor', 'textColor', 'visible', 'text'],
          ),
          WidgetDescriptor(
            id:          'scoreSummary',
            description: 'Résumé du score global (nombre de questions répondues)',
            properties:  ['visible', 'textColor'],
          ),
        ],
      );

  /// Charge les axes. En mode "continuer" (auditId != null) toute restauration
  /// automatique est court-circuitée — les réponses sont déjà dans _globalAnswers.
  Future<void> _loadData() async {
    setState(() {
      _axesLoading = true;
      _axesError   = null;
    });

    // ── 1. Chargement des axes (non-bloquant si erreur) ────────────────────
    try {
      final axes = await _service.fetchGroupedQuestions();
      debugPrint('[AuditAxesScreen] fetchGroupedQuestions: ${axes.length} axe(s)');
      if (mounted) {
        setState(() {
          _axes        = axes;
          _axesLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading axes: $e');
      if (mounted) {
        setState(() {
          _axesError   = e.toString().replaceFirst('Exception: ', '');
          _axesLoading = false;
        });
      }
    }

    // ── 2. Mode "continuer" — réponses déjà injectées dans initState ───────
    // On ne lance ni la dialog brouillon local ni la restauration backend
    // pour éviter d'écraser les réponses pré-chargées.
    if (widget.auditId != null) {
      if (mounted) setState(() => _isRestoringProgress = false);
      return;
    }

    // ── 3. Mode "nouveau" — brouillon local, puis backend fallback ─────────
    final hadLocal = await _checkAndApplyLocalProgress();
    if (!hadLocal) {
      await _restoreProgress();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Relance la restauration automatiquement quand l'app reprend
  /// depuis l'arrière-plan (utile si l'OS a vidé la mémoire).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _globalAnswers.isEmpty) {
      if (widget.auditId != null &&
          widget.initialAnswers != null &&
          widget.initialAnswers!.isNotEmpty) {
        // Re-apply pre-filled answers (OS may have cleared memory)
        debugPrint('[AuditAxesScreen] App reprise (mode continuer) → ré-injection initialAnswers');
        setState(() => _globalAnswers.addAll(widget.initialAnswers!));
      } else {
        debugPrint('[AuditAxesScreen] App reprise → restauration de la progression');
        _restoreProgress();
      }
    }
  }

  /// Charge la progression sauvegardée depuis le backend via [getLastEvaluation]
  /// et peuple [_globalAnswers]. Silencieux en cas d'erreur ou d'absence de données.
  Future<void> _restoreProgress() async {
    final username = widget.username;
    if (username == null || username.isEmpty) return;

    setState(() => _isRestoringProgress = true);

    try {
      final response = await QuestionService.getLastEvaluation(
        username: username,
        site:     widget.siteName,
      );

      if (!mounted) return;

      if (response != null && response.hasAnswers) {
        // Mise à jour des réponses dans un setState dédié pour forcer
        // le rebuild complet des cartes axes et du bandeau de progression.
        setState(() {
          _globalAnswers.clear();
          _globalAnswers.addAll(response.answers);
        });
        debugPrint('Restored answers: ${_globalAnswers.length}');
        if (mounted) setState(() => _isRestoringProgress = false);
      } else {
        setState(() => _isRestoringProgress = false);
        debugPrint('No previous evaluation found');
      }
    } catch (e) {
      debugPrint('Error restoring evaluation: $e');
      if (mounted) setState(() => _isRestoringProgress = false);
    }
  }

  void _reload() {
    setState(() {
      _globalAnswers.clear();
      // In "continue" mode, re-apply the initial answers so a network retry
      // does not wipe the pre-filled state.
      if (widget.initialAnswers != null && widget.initialAnswers!.isNotEmpty) {
        _globalAnswers.addAll(widget.initialAnswers!);
      }
    });
    _loadData();
  }

  // ── Reprise depuis la progression locale (SharedPreferences) ───────────────

  /// Returns true if a local draft was found and applied (or actively rejected).
  /// Returns false when there is no local draft, so the caller can fall back
  /// to the backend restore.
  Future<bool> _checkAndApplyLocalProgress() async {
    final progress = await AuditProgressService.load();
    if (progress == null || progress.isEmpty) return false;

    // Stale data (different user or site) → silently discard
    if (progress.username != (widget.username ?? '') ||
        progress.site != widget.siteName) {
      await AuditProgressService.clear();
      return false;
    }

    if (!mounted) return false;

    final resume = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ResumeDialog(
        answerCount: progress.answers.length,
        site:        progress.site,
        username:    progress.username,
        savedAt:     progress.savedAt,
      ),
    );

    if (resume == true) {
      setState(() {
        _globalAnswers.clear();
        _globalAnswers.addAll(progress.answers);
      });
      debugPrint('[AuditAxesScreen] Local draft restored: ${progress.answers.length} answers');
      return true;
    } else {
      await AuditProgressService.clear();
      debugPrint('[AuditAxesScreen] Local draft discarded by user');
      return false;
    }
  }

  // ── Helpers statut axe ─────────────────────────────────────────────────────

  int _answeredForAxe(AuditAxe axe) =>
      axe.questions.where((q) => _globalAnswers.containsKey(q.id)).length;

  _AxeStatus _statusForAxe(AuditAxe axe) {
    final answered = _answeredForAxe(axe);
    if (answered == 0) return _AxeStatus.notStarted;
    if (answered == axe.questions.length) return _AxeStatus.completed;
    return _AxeStatus.inProgress;
  }

  /// Score moyen (1-4) pour les questions répondues de cet axe.
  /// Retourne null si aucune question n'a été répondue.
  double? _avgScoreForAxe(AuditAxe axe) {
    final answered = axe.questions
        .where((q) => _globalAnswers.containsKey(q.id))
        .toList();
    if (answered.isEmpty) return null;
    final sum = answered.fold<int>(
        0, (s, q) => s + (_globalAnswers[q.id] ?? 0));
    return sum / answered.length;
  }

  // ── Construit le contexte complet pour le rapport IA ──────────────────────

  static String _statusFromPct(double pct) {
    if (pct >= 80) return 'EXCELLENT';
    if (pct >= 50) return 'MOYEN';
    return 'FAIBLE';
  }

  /// Builds the complete JSON body expected by POST /api/ai/report
  /// (AuditReportRequestDTO on the Spring side).
  Map<String, dynamic> _buildReportContext() {
    // ── Global score across all answered questions ────────────────────────
    final allAnswered = _globalAnswers.values.toList();
    final globalScore = allAnswered.isEmpty
        ? 0.0
        : allAnswered.fold<int>(0, (s, v) => s + v) / allAnswered.length;
    final pct        = double.parse(((globalScore / 4) * 100).toStringAsFixed(2));
    final status     = _statusFromPct(pct);

    // ── Per-axis breakdown ────────────────────────────────────────────────
    final axesData = <Map<String, dynamic>>[];
    for (final axe in _axes) {
      final axeAnswers = axe.questions
          .where((q) => _globalAnswers.containsKey(q.id))
          .map((q) => _globalAnswers[q.id]!)
          .toList();
      if (axeAnswers.isEmpty) continue;

      final axeScore = axeAnswers.fold<int>(0, (s, v) => s + v) /
          axeAnswers.length;
      final axePct   = double.parse(
          ((axeScore / 4) * 100).toStringAsFixed(2));

      axesData.add({
        'axeName':    axe.nom,
        'score':      double.parse(axeScore.toStringAsFixed(2)),
        'maxScore':   4.0,
        'percentage': axePct,
        'status':     _statusFromPct(axePct),
      });
    }

    final context = <String, dynamic>{
      'username':    widget.username ?? '',
      'siteName':    widget.siteName,
      'globalScore': double.parse(globalScore.toStringAsFixed(2)),
      'maxScore':    4.0,
      'percentage':  pct,
      'status':      status,
      'axes':        axesData,
    };

    debugPrint('[AuditAxesScreen] _buildReportContext → '
        'siteName=${context['siteName']}, '
        'globalScore=${context['globalScore']}, '
        'percentage=${context['percentage']}%, '
        'status=${context['status']}, '
        'axes=${axesData.length}');

    return context;
  }

  // ── Radar par axe (bottom sheet) ──────────────────────────────────────────

  /// Opens a modal bottom sheet with the per-axis radar chart fetched from
  /// GET /api/radar/axe?name={axe.nom}.
  void _showAxeRadar(int index, AuditAxe axe) {
    showModalBottomSheet(
      context:            context,
      isScrollControlled: true,
      backgroundColor:    Colors.transparent,
      builder:            (_) => _AxeRadarSheet(
        axeName: axe.nom,
        color:   _axeColor(index),
      ),
    );
  }

  // ── Navigation vers les questions ──────────────────────────────────────────

  Future<void> _openAxe(AuditAxe axe) async {
    debugPrint('[AuditAxesScreen] ──────────────────────────────────────────');
    debugPrint('[AuditAxesScreen] _openAxe: ${axe.nom}');
    debugPrint('[AuditAxesScreen] Questions in memory: ${axe.questions.length}');

    // If questions are empty (grouped endpoint returned a bad structure),
    // fetch them directly from the per-axe endpoint before opening the screen.
    AuditAxe effectiveAxe = axe;
    if (axe.questions.isEmpty) {
      debugPrint(
        '[AuditAxesScreen] ⚠️  0 questions for "${axe.nom}" — '
        'falling back to GET /audit/questions?axe=${axe.nom}',
      );
      try {
        effectiveAxe = await QuestionService.fetchQuestionsByAxe(axe.nom);
        debugPrint(
          '[AuditAxesScreen] ✓ Fetched ${effectiveAxe.questions.length} '
          'question(s) via per-axe endpoint',
        );

        // Patch the in-memory list so subsequent taps don't re-fetch
        final idx = _axes.indexOf(axe);
        if (idx != -1 && mounted) {
          setState(() => _axes[idx] = effectiveAxe);
        }
      } catch (e) {
        debugPrint('[AuditAxesScreen] ❌ fetchQuestionsByAxe error: $e');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e.toString().replaceFirst('Exception: ', '')),
              backgroundColor: Colors.red.shade700,
            ),
          );
        }
        return; // abort navigation — no point opening an empty screen
      }
    }

    if (!mounted) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AuditQuestionsScreen(
          axe:           effectiveAxe,
          siteName:      widget.siteName,
          username:      widget.username,
          globalAnswers: _globalAnswers, // shared reference
          auditId:       widget.auditId,
        ),
      ),
    );

    // Rebuild to refresh axis statuses
    if (mounted) setState(() {});
  }

  Color _axeColor(int index) => _kAxePalette[index % _kAxePalette.length];

  // ── Corps principal ────────────────────────────────────────────────────────

  Widget _buildBody() {
    // Chargement initial
    if (_axesLoading) {
      return const Center(
        child: CircularProgressIndicator(color: _kBlue),
      );
    }

    // Les deux sources ont échoué et on n'a aucune donnée : erreur bloquante
    if (_axesError != null && _axes.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: _ErrorCard(message: _axesError!, onRetry: _reload),
        ),
      );
    }

    final totalQ       = _axes.fold(0, (s, a) => s + a.questions.length);
    final totalAnswered = _globalAnswers.length;
    final globalPct    = totalQ == 0 ? 0.0 : totalAnswered / totalQ;

    return Column(
      children: [
        // Bandeau d'avertissement non-bloquant si les axes ont échoué
        // mais qu'on a pu afficher des données (ex. cache ou retry partiel)
        if (_axesError != null)
          _AxesWarningBanner(error: _axesError!, onRetry: _reload),

        // Bandeau progression globale
        _GlobalProgressBanner(
          axesCount:           _axes.length,
          totalQ:              totalQ,
          answeredQ:           totalAnswered,
          globalPct:           globalPct,
          isRestoringProgress: _isRestoringProgress,
        ),
        const SizedBox(height: 8),

        // Liste des axes (ou message vide)
        if (_axes.isEmpty)
          Expanded(
            child: Center(
              child: Text(
                'Aucun axe reçu du serveur.',
                style: TextStyle(color: _kTextMedium),
              ),
            ),
          )
        else
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              itemCount: _axes.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, i) {
                final axe      = _axes[i];
                final color    = _axeColor(i);
                final answered = _answeredForAxe(axe);
                final total    = axe.questions.length;
                final status   = _statusForAxe(axe);
                final avgScore = _avgScoreForAxe(axe);
                return _AxeCard(
                  axe:           axe,
                  index:         i,
                  color:         color,
                  answeredCount: answered,
                  totalCount:    total,
                  status:        status,
                  avgScore:      avgScore,
                  onTap:         () => _openAxe(axe),
                  onPreview:     () => _showAxeRadar(i, axe),
                );
              },
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasAnswers = _globalAnswers.isNotEmpty;

    return Scaffold(
      backgroundColor: _kBg,

      // ── Bouton IA sticky en bas ────────────────────────────────────────────
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: _AIReportButton(
            enabled: hasAnswers,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => AIReportScreen(
                  reportContext: _buildReportContext(),
                ),
              ),
            ),
          ),
        ),
      ),

      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── En-tête ──────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 16, 12, 0),
              child: Row(
                children: [
                  // ← Retour
                  _LightIconButton(
                    icon: Icons.arrow_back_rounded,
                    onTap: () {
                      if (Navigator.canPop(context)) {
                        Navigator.pop(context);
                      } else {
                        Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(
                            builder: (_) => SelectSiteScreen(
                              username: widget.username,
                            ),
                          ),
                        );
                      }
                    },
                  ),
                  const SizedBox(width: 12),

                  // Titre + sous-titre (prend tout l'espace disponible)
                  Expanded(
                    child: Builder(builder: (ctx) {
                      // ── Dynamic binding (target: "auditAxesTitle") ─────────
                      final dynTitle = DynamicUiScope.of(ctx).getWidgetState('auditAxesTitle');
                      debugPrint('[DYNAMIC_UI] auditAxesTitle rebuild — props=$dynTitle');
                      final titleVisible = UiPropertyParser.parseVisibility(dynTitle['visible'], true);
                      final titleColor   = UiPropertyParser.parseColor(dynTitle['textColor'], _kTextDark);
                      return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (titleVisible) Row(
                          children: [
                            Text(
                              'Axes d\'audit',
                              style: TextStyle(
                                color:        titleColor,
                                fontSize:     20,
                                fontWeight:   FontWeight.w800,
                                letterSpacing: -0.4,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (widget.auditId != null) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: _kBlue.withAlpha(22),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                      color: _kBlue.withAlpha(60), width: 1),
                                ),
                                child: const Text(
                                  'Continuer',
                                  style: TextStyle(
                                    color:      _kBlue,
                                    fontSize:   10,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Icon(Icons.location_city_rounded,
                                size: 12,
                                color: _kTextMedium),
                            const SizedBox(width: 3),
                            Flexible(
                              child: Text(
                                widget.siteName,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color:      _kBlue,
                                  fontSize:   12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (widget.username != null) ...[
                              Text(
                                '  ·  ',
                                style: TextStyle(
                                  color:    _kTextMedium.withAlpha(120),
                                  fontSize: 12,
                                ),
                              ),
                              Icon(Icons.person_rounded,
                                  size: 12,
                                  color: _kTextMedium),
                              const SizedBox(width: 3),
                              Flexible(
                                child: Text(
                                  widget.username!,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color:    _kTextMedium,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ); // end Column (Builder return)
                    }),
                  ),

                  const SizedBox(width: 8),

                  // Historique
                  _LightIconButton(
                    icon: Icons.history_rounded,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => AuditHistoryScreen(
                          username:    widget.username,
                          auditorName: widget.username ?? '',
                        ),
                      ),
                    ),
                  ),

                  // Profil (uniquement si username connu)
                  if (widget.username != null) ...[
                    const SizedBox(width: 6),
                    _LightIconButton(
                      icon: Icons.person_rounded,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => TechnicianProfileScreen(
                            username: widget.username!,
                          ),
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(width: 6),
                  LogoutButton(username: widget.username),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // ── Corps principal ───────────────────────────────
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }
}

// ── Bandeau progression globale ────────────────────────────────────────────────

class _GlobalProgressBanner extends StatelessWidget {
  final int    axesCount;
  final int    totalQ;
  final int    answeredQ;
  final double globalPct;
  final bool   isRestoringProgress;

  const _GlobalProgressBanner({
    required this.axesCount,
    required this.totalQ,
    required this.answeredQ,
    required this.globalPct,
    required this.isRestoringProgress,
  });

  @override
  Widget build(BuildContext context) {
    // ── Dynamic binding (target: "globalProgressBar") ───────────────────────
    final dyn     = DynamicUiScope.of(context).getWidgetState('globalProgressBar');
    debugPrint('[DYNAMIC_UI] globalProgressBar rebuild — props=$dyn');
    final visible = UiPropertyParser.parseVisibility(dyn['visible'], true);
    if (!visible) return const SizedBox.shrink();

    final pctRounded = (globalPct * 100).round();
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: _kPrimary.withAlpha(18),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _kPrimary.withAlpha(50)),
      ),
      child: Column(
        children: [
          // ── Indicateur de restauration ──────────────────────────
          if (isRestoringProgress)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: _kPrimary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Restauration de la progression…',
                    style: TextStyle(
                      color: _kPrimary.withAlpha(200),
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ),
            ),

          Row(
            children: [
              const Icon(Icons.assessment_rounded,
                  color: _kPrimary, size: 16),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '$answeredQ / $totalQ questions répondues  •  $pctRounded %',
                  style: const TextStyle(
                    color: _kPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (totalQ > 0) ...[
            const SizedBox(height: 8),
            Stack(
              children: [
                Container(
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE0EEF8),
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                FractionallySizedBox(
                  widthFactor: globalPct.clamp(0.0, 1.0),
                  child: Container(
                    height: 4,
                    decoration: BoxDecoration(
                      color: _kPrimary,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// ── Carte axe ──────────────────────────────────────────────────────────────────

class _AxeCard extends StatelessWidget {
  final AuditAxe      axe;
  final int           index;
  final Color         color;
  final int           answeredCount;
  final int           totalCount;
  final _AxeStatus    status;
  final double?       avgScore;    // score moyen 1-4 ; null si aucune réponse
  final VoidCallback  onTap;
  final VoidCallback? onPreview;   // eye-icon button → axis ResultScreen

  const _AxeCard({
    required this.axe,
    required this.index,
    required this.color,
    required this.answeredCount,
    required this.totalCount,
    required this.status,
    required this.onTap,
    this.avgScore,
    this.onPreview,
  });

  AuditLevel? get _auditLevel {
    if (avgScore == null) return null;
    return getLevel(scoreToPct(avgScore!));
  }

  // Couleur et icône selon le statut
  Color get _statusColor => switch (status) {
        _AxeStatus.completed  => const Color(0xFF43A047),
        _AxeStatus.inProgress => const Color(0xFFFB8C00),
        _AxeStatus.notStarted => _kTextMedium,
      };

  IconData get _statusIcon => switch (status) {
        _AxeStatus.completed  => Icons.check_circle_rounded,
        _AxeStatus.inProgress => Icons.pending_rounded,
        _AxeStatus.notStarted => Icons.radio_button_unchecked_rounded,
      };

  String get _statusLabel => switch (status) {
        _AxeStatus.completed  => 'Terminé',
        _AxeStatus.inProgress => 'En cours',
        _AxeStatus.notStarted => 'Non démarré',
      };

  @override
  Widget build(BuildContext context) {
    // ── Dynamic binding (target: "axisCard") ───────────────────────────────
    final dyn      = DynamicUiScope.of(context).getWidgetState('axisCard');
    debugPrint('[DYNAMIC_UI] axisCard rebuild — props=$dyn');
    final visible  = UiPropertyParser.parseVisibility(dyn['visible'], true);
    final cardScale = (dyn['scale'] as num?)?.toDouble() ?? 1.0;
    if (!visible) return const SizedBox.shrink();

    final remaining  = totalCount - answeredCount;
    final pctAxis    = totalCount == 0
        ? 0
        : ((answeredCount / totalCount) * 100).round();
    final progress   = totalCount == 0 ? 0.0 : answeredCount / totalCount;
    final isCompleted = status == _AxeStatus.completed;

    final defaultBg = isCompleted
        ? const Color(0xFF43A047).withAlpha(14)
        : Colors.white;
    final dynBg = UiPropertyParser.parseColor(dyn['backgroundColor'], defaultBg);

    return Transform.scale(
      scale: cardScale,
      child: AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      decoration: BoxDecoration(
        color: dynBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isCompleted
              ? const Color(0xFF43A047).withAlpha(80)
              : _kCardBorder,
        ),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withAlpha(12),
              blurRadius: 8,
              offset: const Offset(0, 2)),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          splashColor: color.withAlpha(25),
          highlightColor: color.withAlpha(12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    // ── Numéro de l'axe ──────────────────────
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [
                          color.withAlpha(80),
                          color.withAlpha(40),
                        ]),
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                            color: color.withAlpha(80)),
                      ),
                      child: Center(
                        child: Text(
                          '${index + 1}',
                          style: TextStyle(
                            color: color,
                            fontWeight: FontWeight.w800,
                            fontSize: 17,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),

                    // ── Texte ─────────────────────────────────
                    Expanded(
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          Text(
                            axe.nom,
                            style: const TextStyle(
                              color: _kTextDark,
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 4),
                          // Progression texte
                          Text(
                            '$answeredCount / $totalCount questions'
                            '  •  $pctAxis %',
                            style: const TextStyle(
                              color: _kTextMedium,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (remaining > 0) ...[
                            const SizedBox(height: 2),
                            Text(
                              '$remaining restante'
                              '${remaining > 1 ? 's' : ''}',
                              style: TextStyle(
                                color: _statusColor.withAlpha(180),
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                          // Niveau qualité (si des réponses existent)
                          if (_auditLevel != null) ...[
                            const SizedBox(height: 6),
                            AuditLevelBadge(level: _auditLevel!),
                          ],
                        ],
                      ),
                    ),

                    // ── Indicateur de statut + aperçu ─────────
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Icon(_statusIcon,
                            color: _statusColor.withAlpha(
                                status == _AxeStatus.notStarted
                                    ? 120
                                    : 220),
                            size: 22),
                        const SizedBox(height: 4),
                        if (status == _AxeStatus.inProgress)
                          _AxeInProgressBadge()
                        else
                          Text(
                            _statusLabel,
                            style: TextStyle(
                              color: _statusColor.withAlpha(
                                  status == _AxeStatus.notStarted
                                      ? 140
                                      : 200),
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        if (onPreview != null) ...[
                          const SizedBox(height: 8),
                          GestureDetector(
                            onTap: onPreview,
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: _kBlue.withAlpha(28),
                                border: Border.all(
                                  color: _kBlue.withAlpha(90),
                                ),
                              ),
                              child: Icon(
                                Icons.visibility_rounded,
                                size:  14,
                                color: _kBlue.withAlpha(200),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),

                // ── Barre de progression par axe ──────────────
                if (totalCount > 0) ...[
                  const SizedBox(height: 10),
                  Stack(
                    children: [
                      Container(
                        height: 6,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE0EEF8),
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      AnimatedFractionallySizedBox(
                        widthFactor: progress.clamp(0.0, 1.0),
                        duration:
                            const Duration(milliseconds: 400),
                        curve: Curves.easeOut,
                        child: Container(
                          height: 6,
                          decoration: BoxDecoration(
                            color: _statusColor,
                            borderRadius:
                                BorderRadius.circular(8),
                            boxShadow: status !=
                                    _AxeStatus.notStarted
                                ? [
                                    BoxShadow(
                                      color: _statusColor
                                          .withAlpha(80),
                                      blurRadius: 4,
                                    )
                                  ]
                                : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    )); // closes Transform.scale + _AxeCard build
  }
}

// ── Bandeau d'avertissement axes (non-bloquant) ────────────────────────────────

class _AxesWarningBanner extends StatelessWidget {
  final String       error;
  final VoidCallback onRetry;
  const _AxesWarningBanner({required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFB8C00).withAlpha(22),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFB8C00).withAlpha(70)),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded,
              color: Color(0xFFFB8C00), size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Axes non actualisés — affichage de la dernière version connue.',
              style: TextStyle(
                color: const Color(0xFFFB8C00).withAlpha(220),
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: onRetry,
            child: const Icon(Icons.refresh_rounded,
                color: Color(0xFFFB8C00), size: 18),
          ),
        ],
      ),
    );
  }
}

// ── Carte d'erreur ─────────────────────────────────────────────────────────────

class _ErrorCard extends StatelessWidget {
  final String       message;
  final VoidCallback onRetry;
  const _ErrorCard({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _kCardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(12),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFE53935).withAlpha(20),
              border: Border.all(
                  color: const Color(0xFFE53935).withAlpha(60)),
            ),
            child: const Icon(Icons.wifi_off_rounded,
                size: 32, color: Color(0xFFE53935)),
          ),
          const SizedBox(height: 16),
          const Text(
            'Impossible de charger les axes',
            style: TextStyle(
                color: _kTextDark,
                fontWeight: FontWeight.bold,
                fontSize: 15),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            message,
            style: const TextStyle(
                color: _kTextMedium, fontSize: 13),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          Container(
            height: 48,
            width: double.infinity,
            decoration: BoxDecoration(
              color: _kPrimary,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                onTap: onRetry,
                borderRadius: BorderRadius.circular(14),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.refresh_rounded,
                        color: Colors.white, size: 18),
                    SizedBox(width: 8),
                    Text('Réessayer',
                        style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Bouton "Générer rapport IA" (sticky bas) ───────────────────────────────────

class _AIReportButton extends StatelessWidget {
  final bool         enabled;
  final VoidCallback onTap;

  const _AIReportButton({required this.enabled, required this.onTap});

  @override
  Widget build(BuildContext context) {
    // ── Dynamic binding (target: "aiReportButton") ─────────────────────────
    final dyn      = DynamicUiScope.of(context).getWidgetState('aiReportButton');
    debugPrint('[DYNAMIC_UI] aiReportButton rebuild — props=$dyn');
    final visible  = UiPropertyParser.parseVisibility(dyn['visible'], true);
    final dynBg    = UiPropertyParser.parseColor(
        dyn['backgroundColor'], enabled ? _kPrimary : const Color(0xFFE0EEF8));
    final dynText  = UiPropertyParser.parseText(
        dyn['text'],
        enabled ? '🤖  Générer rapport IA' : '🤖  Répondez d\'abord aux questions');
    final dynColor = UiPropertyParser.parseColor(
        dyn['textColor'], enabled ? Colors.white : _kTextMedium);

    if (!visible) return const SizedBox.shrink();

    return AnimatedOpacity(
      opacity:  enabled ? 1.0 : 0.45,
      duration: const Duration(milliseconds: 250),
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          width:   double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 15),
          decoration: BoxDecoration(
            color: dynBg,
            borderRadius: BorderRadius.circular(16),
            boxShadow: enabled
                ? [
                    BoxShadow(
                      color:      dynBg.withAlpha(90),
                      blurRadius: 18,
                      offset:     const Offset(0, 5),
                    ),
                  ]
                : [],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.psychology_rounded, color: dynColor, size: 20),
              const SizedBox(width: 10),
              Text(
                dynText,
                style: TextStyle(
                  color:         dynColor,
                  fontSize:      15,
                  fontWeight:    FontWeight.w700,
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Bouton icône léger ─────────────────────────────────────────────────────────

class _LightIconButton extends StatelessWidget {
  final IconData     icon;
  final VoidCallback onTap;

  const _LightIconButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color:        Colors.white,
        borderRadius: BorderRadius.circular(12),
        border:       Border.all(color: _kCardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(10),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Material(
        color:        Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap:        onTap,
          borderRadius: BorderRadius.circular(12),
          child: Icon(icon, color: _kTextDark, size: 20),
        ),
      ),
    );
  }
}

// ── Badge "En cours" pour les axes partiellement répondus ─────────────────────

class _AxeInProgressBadge extends StatefulWidget {
  const _AxeInProgressBadge();

  @override
  State<_AxeInProgressBadge> createState() => _AxeInProgressBadgeState();
}

class _AxeInProgressBadgeState extends State<_AxeInProgressBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double>   _fade;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync:    this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const orange = Color(0xFFFB8C00);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color:        orange.withAlpha(28),
        borderRadius: BorderRadius.circular(20),
        border:       Border.all(color: orange.withAlpha(110)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FadeTransition(
            opacity: _fade,
            child: Container(
              width: 5, height: 5,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: orange,
              ),
            ),
          ),
          const SizedBox(width: 4),
          const Text(
            'En cours',
            style: TextStyle(
              color:      orange,
              fontSize:   9,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Dialogue de reprise d'audit ────────────────────────────────────────────────

class _ResumeDialog extends StatelessWidget {
  final int       answerCount;
  final String    site;
  final String    username;
  final DateTime? savedAt;

  const _ResumeDialog({
    required this.answerCount,
    required this.site,
    required this.username,
    required this.savedAt,
  });

  String get _timeAgo {
    if (savedAt == null) return '';
    final diff = DateTime.now().difference(savedAt!);
    if (diff.inMinutes < 1)  return 'à l\'instant';
    if (diff.inMinutes < 60) return 'il y a ${diff.inMinutes} min';
    if (diff.inHours   < 24) return 'il y a ${diff.inHours} h';
    return 'il y a ${diff.inDays} j';
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _kPrimary.withAlpha(30),
            ),
            child: const Icon(
              Icons.history_rounded,
              color: _kPrimary,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Audit en cours',
              style: TextStyle(
                color: _kTextDark,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Vous avez un audit en cours. Voulez-vous continuer ?',
            style: TextStyle(
              color: _kTextMedium,
              fontSize: 14,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _kBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _kCardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _InfoRow(
                  icon:  Icons.location_city_rounded,
                  label: site,
                  color: _kPrimary,
                ),
                const SizedBox(height: 6),
                _InfoRow(
                  icon:  Icons.person_rounded,
                  label: username,
                  color: _kPurple,
                ),
                const SizedBox(height: 6),
                _InfoRow(
                  icon:  Icons.checklist_rounded,
                  label: '$answerCount réponse${answerCount > 1 ? 's' : ''} '
                         'sauvegardée${answerCount > 1 ? 's' : ''}',
                  color: const Color(0xFF43A047),
                ),
                if (savedAt != null) ...[
                  const SizedBox(height: 6),
                  _InfoRow(
                    icon:  Icons.access_time_rounded,
                    label: _timeAgo,
                    color: const Color(0xFFFB8C00),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(
            'Recommencer',
            style: TextStyle(color: _kTextMedium),
          ),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: _kPurple,
          ),
          onPressed: () => Navigator.of(context).pop(true),
          icon: const Icon(Icons.play_arrow_rounded, size: 18),
          label: const Text('Continuer'),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String   label;
  final Color    color;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color: _kTextDark,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// _AxeRadarSheet — bottom sheet with per-axis radar chart (fl_chart)
// ══════════════════════════════════════════════════════════════════════════════

class _AxeRadarSheet extends StatefulWidget {
  final String axeName;
  final Color  color;

  const _AxeRadarSheet({required this.axeName, required this.color});

  @override
  State<_AxeRadarSheet> createState() => _AxeRadarSheetState();
}

class _AxeRadarSheetState extends State<_AxeRadarSheet> {
  List<ThemeScore> _themes  = [];
  bool             _loading = true;
  String?          _error;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    setState(() { _loading = true; _error = null; });
    try {
      final data = await QuestionService.fetchAxeRadar(widget.axeName);
      if (mounted) setState(() { _themes = data; _loading = false; });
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
    final screenH = MediaQuery.of(context).size.height;

    return Container(
      constraints: BoxConstraints(maxHeight: screenH * 0.88),
      decoration: const BoxDecoration(
        color:        Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.max,
        children: [
          // ── Drag handle ──────────────────────────────────────────────
          Container(
            margin: const EdgeInsets.symmetric(vertical: 12),
            width: 40, height: 4,
            decoration: BoxDecoration(
              color:        _kCardBorder,
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // ── Header ───────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Row(
              children: [
                Container(
                  width: 38, height: 38,
                  decoration: BoxDecoration(
                    shape:  BoxShape.circle,
                    color:  widget.color.withAlpha(35),
                    border: Border.all(color: widget.color.withAlpha(100)),
                  ),
                  child: Icon(Icons.radar, size: 18, color: widget.color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Profil radar',
                        style: TextStyle(
                          color:        widget.color,
                          fontSize:     11,
                          fontWeight:   FontWeight.w700,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.axeName,
                        maxLines:  2,
                        overflow:  TextOverflow.ellipsis,
                        style: const TextStyle(
                          color:      _kTextDark,
                          fontSize:   13,
                          fontWeight: FontWeight.w600,
                          height:     1.25,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(
                    Icons.close_rounded,
                    color: _kTextMedium,
                    size: 20,
                  ),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),

          // ── Scrollable content ────────────────────────────────────────
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 36),
              child: _buildContent(),
            ),
          ),
        ],
      ),
    );
  }

  // ── Content states ────────────────────────────────────────────────────────

  Widget _buildContent() {
    // Loading
    if (_loading) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 60),
        child: Column(
          children: [
            CircularProgressIndicator(color: widget.color, strokeWidth: 2.5),
            const SizedBox(height: 18),
            Text(
              'Chargement du radar…',
              style: const TextStyle(
                color:    _kTextMedium,
                fontSize: 13,
              ),
            ),
          ],
        ),
      );
    }

    // Error
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Column(
          children: [
            Icon(
              Icons.wifi_off_rounded,
              size:  52,
              color: Colors.red.withAlpha(160),
            ),
            const SizedBox(height: 14),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color:    _kTextMedium,
                fontSize: 13,
                height:   1.4,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: widget.color,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: _fetch,
              icon:  const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('Réessayer'),
            ),
          ],
        ),
      );
    }

    // Empty
    if (_themes.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Column(
          children: [
            Icon(
              Icons.inbox_rounded,
              size:  52,
              color: _kTextMedium.withAlpha(100),
            ),
            const SizedBox(height: 14),
            const Text(
              'Aucune donnée disponible\npour cet axe.',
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

    // Need ≥ 3 vertices for a polygon radar
    if (_themes.length < 3) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Column(
          children: [
            Icon(Icons.bar_chart_rounded, size: 52, color: widget.color.withAlpha(140)),
            const SizedBox(height: 14),
            Text(
              'Pas assez de thèmes (${_themes.length}) pour\nafficher un radar.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color:    _kTextMedium,
                fontSize: 13,
                height:   1.4,
              ),
            ),
            const SizedBox(height: 20),
            // Fallback: show as simple bars
            ..._themes.map((t) => _ThemeLegendRow(
              theme:    t,
              color:    widget.color,
              maxScore: _themes.fold(0.0, (m, x) => x.score > m ? x.score : m),
            )),
          ],
        ),
      );
    }

    // ── Radar + legend ──────────────────────────────────────────────────────
    final maxScore = _themes.fold(0.0, (m, t) => t.score > m ? t.score : m);
    final scaleMax = maxScore > 0 ? maxScore : 100.0;

    return Column(
      children: [
        // Radar chart
        SizedBox(
          height: 280,
          child: RadarChart(
            RadarChartData(
              radarShape: RadarShape.polygon,
              tickCount: 1,
              gridBorderData: const BorderSide(
                color: Color(0xFFD0DFF0),
                width: 0.8,
              ),
              borderData: FlBorderData(show: false),
              radarBorderData: const BorderSide(
                color: Color(0xFFD0DFF0),
                width: 1,
              ),
              tickBorderData: const BorderSide(
                color: Colors.transparent,
                width: 0,
              ),
              getTitle: (index, angle) {
                final raw = _themes[index].nom;
                final label = raw.length > 12
                    ? '${raw.substring(0, 12).trimRight()}…'
                    : raw;
                return RadarChartTitle(text: label, angle: 0);
              },
              titleTextStyle: const TextStyle(
                color:      _kTextDark,
                fontSize:   9,
                fontWeight: FontWeight.w600,
                height:     1.2,
              ),
              titlePositionPercentageOffset: 0.22,
              dataSets: [
                RadarDataSet(
                  fillColor:   widget.color.withAlpha(50),
                  borderColor: widget.color,
                  borderWidth: 2.5,
                  entryRadius: 4,
                  dataEntries: _themes
                      .map((t) => RadarEntry(value: t.score.clamp(0.0, scaleMax)))
                      .toList(),
                ),
              ],
            ),
            swapAnimationDuration: const Duration(milliseconds: 800),
            swapAnimationCurve:    Curves.easeOutCubic,
          ),
        ),

        const SizedBox(height: 8),
        const Divider(color: Color(0xFFD0DFF0)),
        const SizedBox(height: 10),

        // Legend with mini progress bars
        ..._themes.map((t) => _ThemeLegendRow(
          theme:    t,
          color:    widget.color,
          maxScore: scaleMax,
        )),
      ],
    );
  }
}

// ── Ligne de légende ─────────────────────────────────────────────────────────

class _ThemeLegendRow extends StatelessWidget {
  final ThemeScore theme;
  final Color      color;
  final double     maxScore;

  const _ThemeLegendRow({
    required this.theme,
    required this.color,
    required this.maxScore,
  });

  @override
  Widget build(BuildContext context) {
    final ratio = maxScore > 0
        ? (theme.score / maxScore).clamp(0.0, 1.0)
        : 0.0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Container(
            width: 8, height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color,
              boxShadow: [BoxShadow(color: color.withAlpha(100), blurRadius: 5)],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  theme.nom,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color:      _kTextMedium,
                    fontSize:   12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value:           ratio,
                    minHeight:       3,
                    backgroundColor: const Color(0xFFE0EEF8),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      color.withAlpha(180),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            theme.score % 1 == 0
                ? theme.score.toInt().toString()
                : theme.score.toStringAsFixed(1),
            style: TextStyle(
              color:      color,
              fontSize:   13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
