import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:evaluation_app_flutter/l10n/app_localizations.dart';
import '../agent/global_agent.dart';
import '../agent/screen_context.dart';
import '../agent/screen_context_mixin.dart';
import '../models/audit_axe.dart';
import '../models/question_answer.dart';
import '../providers/dynamic_ui_state.dart';
import '../models/theme_score.dart';
import '../services/audit_progress_service.dart';
import '../services/question_service.dart';
import '../utils/audit_logic.dart';
import '../utils/score_engine.dart';
import '../utils/logout_helper.dart';
import 'ai_report_screen.dart';
import 'audit_questions_screen.dart';
import 'audit_history_screen.dart';
import 'select_site_screen.dart';
import 'technician_profile_screen.dart';
import '../widgets/axis_themes_radar_chart.dart';
import '../widgets/axis_action_plan_section.dart';
import '../widgets/industrial_thermometer_widget.dart';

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
  /// Mine / entity when applicable (optional).
  final String?       entityName;

  /// Non-null when the user is continuing an existing audit.
  final int?          auditId;

  /// Pre-filled answers from the backend (questionId → level).
  /// When provided, bypasses the local-draft and backend auto-restore.
  final Map<int, int>? initialAnswers;

  const AuditAxesScreen({
    super.key,
    this.username,
    required this.siteName,
    this.entityName,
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
  // Clé = questionId, valeur = score + commentaire optionnel
  final Map<int, QuestionAnswer> _globalAnswers = {};

  /// Total questions for the whole audit from GET /audit/questions/grouped metadata only
  /// ([totalQuestions] / [auditTotalQuestions] or sum of per-axis [declaredQuestionCount]).
  /// Never derived from a fold of lazy-loaded [AuditAxe.questions.length].
  int? _auditSessionTotalQuestions;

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
      for (final e in widget.initialAnswers!.entries) {
        _globalAnswers[e.key] = QuestionAnswer.scoreOnly(e.value);
      }
      debugPrint(
        '[AuditAxesScreen] initState: ${widget.initialAnswers!.length} réponse(s) '
        'pré-chargées (auditId=${widget.auditId})',
      );
    }

    _loadData();
    registerContext(); // ScreenContextMixin: initial registration
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) debugPrint('[I18N] screen translated -> AuditAxesScreen');
    });
    if (widget.auditId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(_mergeContinueAuditFromLocalPrefs());
      });
    }
  }

  /// Fusionne les [QuestionAnswer] locaux (commentaires) avec les scores issus du backend.
  Future<void> _mergeContinueAuditFromLocalPrefs() async {
    if (widget.auditId == null ||
        widget.initialAnswers == null ||
        widget.initialAnswers!.isEmpty) {
      return;
    }
    final progress = await AuditProgressService.load();
    if (progress == null) return;
    if (progress.username != (widget.username ?? '') ||
        progress.site != widget.siteName ||
        (progress.entity ?? '') != (widget.entityName ?? '')) {
      return;
    }
    if (!mounted) return;
    setState(() {
      for (final e in widget.initialAnswers!.entries) {
        final qid = e.key;
        final disk = progress.answers[qid];
        _globalAnswers[qid] = QuestionAnswer(
          score: e.value,
          comment: disk?.comment ?? _globalAnswers[qid]?.comment ?? '',
          photoPaths: (disk != null && disk.photoPaths.isNotEmpty)
              ? List<String>.from(disk.photoPaths)
              : List<String>.from(
                  _globalAnswers[qid]?.photoPaths ?? const [],
                ),
        );
      }
      for (final e in progress.answers.entries) {
        if (!_globalAnswers.containsKey(e.key)) {
          _globalAnswers[e.key] = e.value;
        }
      }
    });
  }

  // ── ScreenContextMixin ────────────────────────────────────────────────────

  @override
  ScreenContext buildScreenContext() => const ScreenContext(
        screenName:   'AuditAxesScreen',
        activeCharts: [],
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

    // ── 1. Grouped + préchargement des listes de questions par axe (évite lazy 0 answered) ──
    try {
      final result = await _service.fetchGroupedQuestions();
      debugPrint(
        '[AuditAxesScreen] fetchGroupedQuestions: ${result.axes.length} axe(s); '
        'auditTotalQuestions=${result.auditTotalQuestions}',
      );
      final axes = List<AuditAxe>.from(result.axes);
      await _hydrateEmptyAxisQuestionLists(axes);

      var sessionTotal = result.auditTotalQuestions;
      if (sessionTotal == null || sessionTotal <= 0) {
        final sumQuestions = axes.fold<int>(0, (s, a) => s + a.questions.length);
        if (sumQuestions > 0) sessionTotal = sumQuestions;
      }

      if (!mounted) return;
      setState(() {
        _axes                       = axes;
        _auditSessionTotalQuestions = sessionTotal;
        _axesLoading                = false;
      });
      _logCompletionDebug('after grouped+hydrate');
    } catch (e) {
      debugPrint('Error loading axes: $e');
      if (mounted) {
        setState(() {
          _axesError   = e.toString().replaceFirst('Exception: ', '');
          _axesLoading = false;
        });
      }
      return;
    }

    // ── 2. Mode "continuer" (auditId) — scores backend + commentaires locaux prefs
    if (widget.auditId != null) {
      await _mergeContinueAuditFromLocalPrefs();
      if (mounted) {
        setState(() => _isRestoringProgress = false);
        _logCompletionDebug('after mergeContinueAudit');
      }
      return;
    }

    // ── 3. Mode "nouveau" — brouillon local, puis backend fallback ─────────
    final hadLocal = await _checkAndApplyLocalProgress();
    if (!hadLocal) {
      await _restoreProgress();
    } else if (mounted) {
      _logCompletionDebug('after local draft');
    }
  }

  /// Remplit [axes][i].questions via GET /audit/questions?axe=… lorsque le grouped
  /// n’a pas inclus les questions (lazy). Une seule rafraîche UI après [Future.wait].
  Future<void> _hydrateEmptyAxisQuestionLists(List<AuditAxe> axes) async {
    final jobs = <Future<void>>[];
    for (var i = 0; i < axes.length; i++) {
      if (axes[i].questions.isNotEmpty) continue;
      final idx = i;
      jobs.add(() async {
        try {
          final loaded =
              await QuestionService.fetchQuestionsByAxe(axes[idx].nom);
          axes[idx] = loaded;
        } catch (e) {
          debugPrint(
            '[AuditAxesScreen] hydrate questions for axis "${axes[idx].nom}" failed: $e',
          );
        }
      }());
    }
    if (jobs.isEmpty) return;
    await Future.wait(jobs);
  }

  void _logCompletionDebug(String phase) {
    if (!kDebugMode) return;
    debugPrint(
      '[COMPLETION_DEBUG] phase=$phase totalAuditQuestions='
      '${_auditSessionTotalQuestions ?? -1}',
    );
    debugPrint('[COMPLETION_DEBUG] globalAnswered=${_globalAnswers.length}');
    for (final axe in _axes) {
      final t = _perAxisQuestionTarget(axe);
      final a = _answeredForAxe(axe);
      debugPrint(
        '[COMPLETION_DEBUG] axis="${axe.nom}" total=${t ?? -1} answered=$a',
      );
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
        debugPrint('[AuditAxesScreen] App reprise (mode continuer) → ré-injection + disque');
        unawaited(_mergeContinueAuditFromLocalPrefs());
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
        final local = await AuditProgressService.load();
        final mergeLocal = local != null &&
            local.username == (widget.username ?? '') &&
            local.site == widget.siteName &&
            (local.entity ?? '') == (widget.entityName ?? '');

        if (!mounted) return;

        setState(() {
          _globalAnswers.clear();
          for (final e in response.answers.entries) {
            final disk = mergeLocal ? local.answers[e.key] : null;
            _globalAnswers[e.key] = QuestionAnswer(
              score: e.value,
              comment: disk?.comment ?? '',
              photoPaths: List<String>.from(disk?.photoPaths ?? const []),
            );
          }
        });
        debugPrint('Restored answers: ${_globalAnswers.length}');
        if (mounted) setState(() => _isRestoringProgress = false);
        _logCompletionDebug('after restoreProgress');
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
        for (final e in widget.initialAnswers!.entries) {
          _globalAnswers[e.key] = QuestionAnswer.scoreOnly(e.value);
        }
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

    // Stale data (different user, site or entity) → silently discard
    if (progress.username != (widget.username ?? '') ||
        progress.site != widget.siteName ||
        (progress.entity ?? '') != (widget.entityName ?? '')) {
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
        entity:      progress.entity,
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
      _logCompletionDebug('after local draft restore');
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

  int? _perAxisQuestionTarget(AuditAxe axe) {
    return axe.declaredQuestionCount ??
        (axe.questions.isNotEmpty ? axe.questions.length : null);
  }

  _AxeStatus _statusForAxe(AuditAxe axe) {
    final answered = _answeredForAxe(axe);
    if (answered == 0) return _AxeStatus.notStarted;
    final t = _perAxisQuestionTarget(axe);
    if (t != null && answered >= t) return _AxeStatus.completed;
    return _AxeStatus.inProgress;
  }

  /// Pourcentage industriel moyen pour les questions répondues de cet axe.
  /// Retourne null si aucune question n'a été répondue.
  double? _avgIndustrialPercentForAxe(AuditAxe axe) {
    final levels = axe.questions
        .where((q) => _globalAnswers.containsKey(q.id))
        .map((q) => _globalAnswers[q.id]!.score)
        .toList();
    if (levels.isEmpty) return null;
    return averageIndustrialPercentFromLevels(levels);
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
    final allAnswered = _globalAnswers.values.map((a) => a.score).toList();
    final globalScore = allAnswered.isEmpty
        ? 0.0
        : allAnswered.fold<int>(0, (s, v) => s + v) / allAnswered.length;
    final pct    = allAnswered.isEmpty
        ? 0.0
        : double.parse(
            averageIndustrialPercentFromLevels(allAnswered).toStringAsFixed(2));
    final status = _statusFromPct(pct);

    // ── Per-axis breakdown ────────────────────────────────────────────────
    final axesData = <Map<String, dynamic>>[];
    for (final axe in _axes) {
      final axeAnswers = axe.questions
          .where((q) => _globalAnswers.containsKey(q.id))
          .map((q) => _globalAnswers[q.id]!.score)
          .toList();
      if (axeAnswers.isEmpty) continue;

      final axeScore = axeAnswers.fold<int>(0, (s, v) => s + v) /
          axeAnswers.length;
      final axePct   = double.parse(
          averageIndustrialPercentFromLevels(axeAnswers).toStringAsFixed(2));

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
      if (widget.entityName != null && widget.entityName!.isNotEmpty)
        'entityName': widget.entityName,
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

  /// % industriel moyen des questions de l’axe déjà répondues dans la session (null si aucune).
  double? _axisIndustrialPercentFromSession(AuditAxe axe) {
    final levels = <int>[];
    for (final q in axe.questions) {
      final a = _globalAnswers[q.id];
      if (a != null) levels.add(a.score);
    }
    if (levels.isEmpty) return null;
    return averageIndustrialPercentFromLevels(levels);
  }

  /// Opens a modal bottom sheet with the per-axis radar chart fetched from
  /// GET /api/radar/axe?name={axe.nom}.
  void _showAxeRadar(int index, AuditAxe axe) {
    debugPrint('[DYNAMIC_CHART] popup radar opened');

    final sessionPct = _axisIndustrialPercentFromSession(axe);

    final base = buildScreenContext();
    kScreenContext.setContext(
      ScreenContext(
        screenName: base.screenName,
        widgetDescriptors: [
          const WidgetDescriptor(
            id: 'radarChart',
            description:
                'Radar interactif du détail axe (catégories / thèmes) — entièrement '
                'géré côté Flutter (tap sur une catégorie → panneau diagnostic).',
            properties: [],
          ),
          ...base.widgetDescriptors,
        ],
        activeCharts: const ['radarChart'],
        visibleWidgets: base.visibleWidgets,
      ),
    );

    showModalBottomSheet(
      context:            context,
      isScrollControlled: true,
      backgroundColor:    Colors.transparent,
      builder:            (sheetCtx) => _AxeRadarSheet(
        hostContext:                    context,
        auditAxe:                       axe,
        color:                          _axeColor(index),
        axisIndustrialPercentFromAudit: sessionPct,
        globalAnswers:                  _globalAnswers,
        siteName:                       widget.siteName,
        entityName:                     widget.entityName,
        username:                       widget.username,
        auditId:                        widget.auditId,
        auditTotalQuestionCount:        _auditSessionTotalQuestions,
        allAuditAxesForIndustrialRecompute: _axes,
      ),
    ).whenComplete(() {
      if (!mounted) return;
      debugPrint('[DYNAMIC_CHART] popup radar closed');
      kScreenContext.setContext(buildScreenContext());
    });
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
          axe:                      effectiveAxe,
          siteName:                 widget.siteName,
          entityName:               widget.entityName,
          username:                 widget.username,
          globalAnswers:            _globalAnswers, // shared reference
          auditId:                  widget.auditId,
          auditTotalQuestionCount:  _auditSessionTotalQuestions,
          allAuditAxesForIndustrialRecompute: _axes,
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

    final totalQ = _auditSessionTotalQuestions;
    final totalAnswered = _globalAnswers.length;
    final globalPct = (totalQ != null && totalQ > 0)
        ? (totalAnswered / totalQ).clamp(0.0, 1.0)
        : 0.0;

    return Column(
      children: [
        // Bandeau d'avertissement non-bloquant si les axes ont échoué
        // mais qu'on a pu afficher des données (ex. cache ou retry partiel)
        if (_axesError != null)
          _AxesWarningBanner(error: _axesError!, onRetry: _reload),

        // Bandeau progression globale
        _GlobalProgressBanner(
          axesCount:           _axes.length,
          auditTotalQuestions: totalQ,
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
                AppLocalizations.of(context)!.noAxesFromServer,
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
                final total    = _perAxisQuestionTarget(axe);
                final status   = _statusForAxe(axe);
                final avgIndustrialPct = _avgIndustrialPercentForAxe(axe);
                return _AxeCard(
                  axe:           axe,
                  index:         i,
                  color:         color,
                  answeredCount: answered,
                  axisTotalQuestions: total,
                  status:        status,
                  avgIndustrialPct: avgIndustrialPct,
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
                              AppLocalizations.of(ctx)!.axesAudit,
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
                              Builder(builder: (sub) {
                                final cLoc = AppLocalizations.of(sub)!;
                                return Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: _kBlue.withAlpha(22),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                      color: _kBlue.withAlpha(60), width: 1),
                                ),
                                child: Text(
                                  cLoc.continueLabel,
                                  style: const TextStyle(
                                    color:      _kBlue,
                                    fontSize:   10,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                              );
                              }),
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
                                widget.entityName != null &&
                                        widget.entityName!.isNotEmpty
                                    ? '${widget.siteName} · ${widget.entityName}'
                                    : widget.siteName,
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
  final int?   auditTotalQuestions;
  final int    answeredQ;
  final double globalPct;
  final bool   isRestoringProgress;

  const _GlobalProgressBanner({
    required this.axesCount,
    required this.auditTotalQuestions,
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

    final loc       = AppLocalizations.of(context)!;
    final hasTotal =
        auditTotalQuestions != null && auditTotalQuestions! > 0;
    final pctRounded = hasTotal
        ? (globalPct * 100).round()
        : 0;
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
                    loc.restoringProgress,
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
                  hasTotal
                      ? loc.globalProgressQuestions(
                          answeredQ,
                          auditTotalQuestions!,
                          pctRounded,
                        )
                      : loc.globalProgressAnswersOnly(answeredQ),
                  style: const TextStyle(
                    color: _kPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (hasTotal) ...[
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
  final int?          axisTotalQuestions;
  final _AxeStatus    status;
  /// Pourcentage industriel moyen (0–100) ; null si aucune réponse.
  final double?       avgIndustrialPct;
  final VoidCallback  onTap;
  final VoidCallback? onPreview;   // œil → feuille radar + thermomètre (détail axe)

  const _AxeCard({
    required this.axe,
    required this.index,
    required this.color,
    required this.answeredCount,
    required this.axisTotalQuestions,
    required this.status,
    required this.onTap,
    this.avgIndustrialPct,
    this.onPreview,
  });

  AuditLevel? get _auditLevel {
    if (avgIndustrialPct == null) return null;
    return getLevel(avgIndustrialPct!.clamp(0.0, 100.0));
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

  @override
  Widget build(BuildContext context) {
    // ── Dynamic binding (target: "axisCard") ───────────────────────────────
    final dyn      = DynamicUiScope.of(context).getWidgetState('axisCard');
    debugPrint('[DYNAMIC_UI] axisCard rebuild — props=$dyn');
    final visible  = UiPropertyParser.parseVisibility(dyn['visible'], true);
    final cardScale = (dyn['scale'] as num?)?.toDouble() ?? 1.0;
    if (!visible) return const SizedBox.shrink();

    final hasAxisTotal =
        axisTotalQuestions != null && axisTotalQuestions! > 0;
    final t = hasAxisTotal ? axisTotalQuestions! : 0;
    final remaining =
        hasAxisTotal ? (t - answeredCount).clamp(0, t) : 0;
    final pctAxis = hasAxisTotal
        ? ((answeredCount / t) * 100).round()
        : 0;
    final progress =
        hasAxisTotal ? answeredCount / t : 0.0;
    final isCompleted = status == _AxeStatus.completed;

    final defaultBg = isCompleted
        ? const Color(0xFF43A047).withAlpha(14)
        : Colors.white;
    final dynBg = UiPropertyParser.parseColor(dyn['backgroundColor'], defaultBg);
    final loc = AppLocalizations.of(context)!;
    final statusText = switch (status) {
      _AxeStatus.completed => loc.axisStatusCompleted,
      _AxeStatus.inProgress => loc.axisStatusInProgress,
      _AxeStatus.notStarted => loc.axisStatusNotStarted,
    };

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
                            hasAxisTotal
                                ? loc.axisProgressLine(
                                    answeredCount, t, pctAxis)
                                : loc.axisProgressNoAxisTotal(answeredCount),
                            style: const TextStyle(
                              color: _kTextMedium,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (hasAxisTotal && remaining > 0) ...[
                            const SizedBox(height: 2),
                            Text(
                              loc.questionsRemainingCount(remaining),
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
                            statusText,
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
                if (hasAxisTotal) ...[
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
    final loc = AppLocalizations.of(context)!;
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
              loc.axesStaleWarning,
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
    final loc = AppLocalizations.of(context)!;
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
          Text(
            loc.loadAxesErrorTitle,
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
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.refresh_rounded,
                        color: Colors.white, size: 18),
                    const SizedBox(width: 8),
                    Text(loc.retry,
                        style: const TextStyle(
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
    final l10n = AppLocalizations.of(context)!;
    final dynText = UiPropertyParser.parseText(
      dyn['text'],
      enabled
          ? '🤖  ${l10n.generateReport}'
          : '🤖  ${l10n.generateReportDisabled}',
    );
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
          Text(
            AppLocalizations.of(context)!.inProgressChip,
            style: const TextStyle(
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
  final String?   entity;
  final String    username;
  final DateTime? savedAt;

  const _ResumeDialog({
    required this.answerCount,
    required this.site,
    this.entity,
    required this.username,
    required this.savedAt,
  });

  String _timeAgoLabel(AppLocalizations loc) {
    if (savedAt == null) return '';
    final diff = DateTime.now().difference(savedAt!);
    if (diff.inMinutes < 1)  return loc.relativeTimeJustNow;
    if (diff.inMinutes < 60) return loc.relativeTimeMinutes(diff.inMinutes);
    if (diff.inHours   < 24) return loc.relativeTimeHours(diff.inHours);
    return loc.relativeTimeDays(diff.inDays);
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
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
          Expanded(
            child: Text(
              loc.resumeAuditTitle,
              style: const TextStyle(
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
            loc.resumeAuditPrompt,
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
                if (entity != null && entity!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  _InfoRow(
                    icon:  Icons.business_rounded,
                    label: entity!,
                    color: _kBlue,
                  ),
                ],
                const SizedBox(height: 6),
                _InfoRow(
                  icon:  Icons.person_rounded,
                  label: username,
                  color: _kPurple,
                ),
                const SizedBox(height: 6),
                _InfoRow(
                  icon:  Icons.checklist_rounded,
                  label: loc.answersSavedCount(answerCount),
                  color: const Color(0xFF43A047),
                ),
                if (savedAt != null) ...[
                  const SizedBox(height: 6),
                  _InfoRow(
                    icon:  Icons.access_time_rounded,
                    label: _timeAgoLabel(loc),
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
            loc.resumeRestart,
            style: TextStyle(color: _kTextMedium),
          ),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: _kPurple,
          ),
          onPressed: () => Navigator.of(context).pop(true),
          icon: const Icon(Icons.play_arrow_rounded, size: 18),
          label: Text(loc.continueLabel),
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
// _AxeRadarSheet — thermometer + interactive theme radar + diagnostic panel
// ══════════════════════════════════════════════════════════════════════════════

bool _auditQuestionMatchesTheme(
  AuditQuestion q,
  String themeNom,
  String parentAxeNom,
) {
  final t = themeNom.trim().toLowerCase();
  if (t.isEmpty) return false;
  final sub = q.axe.trim().toLowerCase();
  final parent = parentAxeNom.trim().toLowerCase();
  if (sub == t) return true;
  if (sub.isNotEmpty && sub != parent) {
    if (sub.contains(t) || t.contains(sub)) return true;
  }
  return false;
}

class _AxeRadarSheet extends StatefulWidget {
  final BuildContext hostContext;
  final AuditAxe auditAxe;
  final Color color;
  final double? axisIndustrialPercentFromAudit;
  final Map<int, QuestionAnswer> globalAnswers;
  final String siteName;
  final String? entityName;
  final String? username;
  final int? auditId;
  final int? auditTotalQuestionCount;
  final List<AuditAxe> allAuditAxesForIndustrialRecompute;

  const _AxeRadarSheet({
    required this.hostContext,
    required this.auditAxe,
    required this.color,
    this.axisIndustrialPercentFromAudit,
    required this.globalAnswers,
    required this.siteName,
    this.entityName,
    this.username,
    this.auditId,
    this.auditTotalQuestionCount,
    required this.allAuditAxesForIndustrialRecompute,
  });

  @override
  State<_AxeRadarSheet> createState() => _AxeRadarSheetState();
}

class _AxeRadarSheetState extends State<_AxeRadarSheet> {
  List<ThemeScore> _themes = [];
  bool _loading = true;
  String? _error;
  int? _selectedThemeIndex;
  final ScrollController _sheetScrollController = ScrollController();

  String get _axeTitle => widget.auditAxe.nom;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  @override
  void dispose() {
    _sheetScrollController.dispose();
    super.dispose();
  }

  Future<void> _fetch() async {
    setState(() {
      _loading = true;
      _error = null;
      _selectedThemeIndex = null;
    });
    try {
      final data = await QuestionService.fetchAxeRadar(_axeTitle);
      if (mounted) {
        setState(() {
          _themes = data;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceFirst('Exception: ', '');
          _loading = false;
        });
      }
    }
  }

  double _meanThemeIndustrialPercent(List<ThemeScore> themes) {
    if (themes.isEmpty) return 0;
    var sum = 0.0;
    for (final t in themes) {
      sum += t.score.clamp(0.0, 100.0);
    }
    return sum / themes.length;
  }

  List<AuditQuestion> _questionsForTheme(ThemeScore theme) {
    final parent = widget.auditAxe.nom;
    final matched = widget.auditAxe.questions
        .where((q) => _auditQuestionMatchesTheme(q, theme.nom, parent))
        .toList();
    matched.sort((a, b) {
      final sa = widget.globalAnswers[a.id]?.score ?? 99;
      final sb = widget.globalAnswers[b.id]?.score ?? 99;
      if (sa != sb) return sa.compareTo(sb);
      return a.id.compareTo(b.id);
    });
    return matched;
  }

  Future<void> _openQuestionnaire({int? focusQuestionId}) async {
    var axe = widget.auditAxe;
    if (axe.questions.isEmpty) {
      try {
        axe = await QuestionService.fetchQuestionsByAxe(axe.nom);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e.toString().replaceFirst('Exception: ', '')),
              backgroundColor: Colors.red.shade700,
            ),
          );
        }
        return;
      }
    }
    if (!mounted) return;
    final host = widget.hostContext;
    Navigator.of(context).pop();
    if (!host.mounted) return;
    await Navigator.of(host).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => AuditQuestionsScreen(
          axe: axe,
          siteName: widget.siteName,
          entityName: widget.entityName,
          username: widget.username,
          globalAnswers: widget.globalAnswers,
          auditId: widget.auditId,
          auditTotalQuestionCount: widget.auditTotalQuestionCount,
          allAuditAxesForIndustrialRecompute:
              widget.allAuditAxesForIndustrialRecompute,
          initialScrollQuestionId: focusQuestionId,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenH = MediaQuery.sizeOf(context).height;
    final keyboardBottom = MediaQuery.viewInsetsOf(context).bottom;
    final loc = AppLocalizations.of(context)!;
    final sheetMaxH = math.max(240.0, screenH * 0.88 - keyboardBottom);

    return Container(
      constraints: BoxConstraints(maxHeight: sheetMaxH),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.max,
        children: [
            Container(
              margin: const EdgeInsets.symmetric(vertical: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: _kCardBorder,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: widget.color.withAlpha(35),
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
                          loc.axisDiagnosticTitle,
                          style: TextStyle(
                            color: widget.color,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _axeTitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _kTextDark,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            height: 1.25,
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
            Expanded(
              child: SafeArea(
                top: false,
                child: SingleChildScrollView(
                  controller: _sheetScrollController,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  physics: const ClampingScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(
                    20,
                    0,
                    20,
                    keyboardBottom + 24,
                  ),
                  child: _buildContent(loc),
                ),
              ),
            ),
          ],
        ),
      );
  }

  Widget _buildContent(AppLocalizations loc) {
    if (_loading) {
      final english = Localizations.localeOf(context).languageCode == 'en';
      final session = widget.axisIndustrialPercentFromAudit;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(
          children: [
            if (session != null) ...[
              IndustrialThermometerWidget(
                scorePercent: session.clamp(0.0, 100.0),
                vertical: true,
                height: 200,
                animated: true,
                english: english,
                caption: _axeTitle,
              ),
              const SizedBox(height: 20),
            ],
            CircularProgressIndicator(color: widget.color, strokeWidth: 2.5),
            const SizedBox(height: 18),
            Text(
              loc.axisDetailRadarLoading,
              style: const TextStyle(
                color: _kTextMedium,
                fontSize: 13,
              ),
            ),
          ],
        ),
      );
    }

    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Column(
          children: [
            Icon(
              Icons.wifi_off_rounded,
              size: 52,
              color: Colors.red.withAlpha(160),
            ),
            const SizedBox(height: 14),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _kTextMedium,
                fontSize: 13,
                height: 1.4,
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
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: Text(loc.retry),
            ),
            const SizedBox(height: 28),
            AxisActionPlanSection(
              axeName: _axeTitle,
              axisIndustrialPercent:
                  widget.axisIndustrialPercentFromAudit ?? 0.0,
              accentColor: widget.color,
            ),
          ],
        ),
      );
    }

    if (_themes.isEmpty) {
      final session = widget.axisIndustrialPercentFromAudit;
      final english = Localizations.localeOf(context).languageCode == 'en';
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(
          children: [
            if (session != null) ...[
              IndustrialThermometerWidget(
                scorePercent: session.clamp(0.0, 100.0),
                vertical: true,
                height: 220,
                animated: true,
                english: english,
                caption: _axeTitle,
              ),
              const SizedBox(height: 20),
            ],
            Icon(
              Icons.inbox_rounded,
              size: 52,
              color: _kTextMedium.withAlpha(100),
            ),
            const SizedBox(height: 14),
            Text(
              loc.axisDetailNoThemeData,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _kTextMedium,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 28),
            AxisActionPlanSection(
              axeName: _axeTitle,
              axisIndustrialPercent:
                  widget.axisIndustrialPercentFromAudit ?? 0.0,
              accentColor: widget.color,
            ),
          ],
        ),
      );
    }

    final maxScore = _themes.fold(0.0, (m, t) => t.score > m ? t.score : m);
    final scaleMax = maxScore > 0 ? maxScore : 100.0;
    final themeMean = _meanThemeIndustrialPercent(_themes);
    final axisPercent =
        (widget.axisIndustrialPercentFromAudit ?? themeMean).clamp(0.0, 100.0);
    final english = Localizations.localeOf(context).languageCode == 'en';
    final n = _themes.length;
    final radarBox =
        (MediaQuery.sizeOf(context).width - 40).clamp(260.0, 520.0) * 0.92;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        IndustrialThermometerWidget(
          scorePercent: axisPercent.clamp(0.0, 100.0),
          vertical: true,
          height: 200,
          animated: true,
          english: english,
          caption: _axeTitle,
        ),
        const SizedBox(height: 14),
        if (n >= 3) ...[
          Center(
            child: SizedBox(
              width: radarBox,
              height: radarBox.clamp(288.0, 392.0),
              child: AxisThemesRadarChart(
                themes: _themes,
                scaleMax: scaleMax,
                axisAccent: widget.color,
                selectedIndex: _selectedThemeIndex,
                onSpokeTapped: (i) => setState(() => _selectedThemeIndex = i),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              loc.axisRadarTapHint,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _kTextMedium.withAlpha(120),
                fontSize: 10.5,
                height: 1.15,
                fontWeight: FontWeight.w400,
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (_selectedThemeIndex != null)
            _buildThemeDiagnostic(_themes[_selectedThemeIndex!], english, loc)
          else
            _buildSelectPrompt(loc),
        ] else ...[
          _buildFewThemesRadarFallback(axisPercent, english, loc),
        ],
        const SizedBox(height: 24),
        AxisActionPlanSection(
          axeName: _axeTitle,
          axisIndustrialPercent: axisPercent,
          accentColor: widget.color,
        ),
      ],
    );
  }

  /// Questions to highlight when the radar API returns fewer than 3 themes (no polygon).
  List<AuditQuestion> _weakOrMissingQuestionsForFewThemes() {
    final all = List<AuditQuestion>.from(widget.auditAxe.questions);
    final weak = <AuditQuestion>[];
    for (final q in all) {
      final a = widget.globalAnswers[q.id];
      if (a == null || a.score <= 2) weak.add(q);
    }
    weak.sort((a, b) {
      final aa = widget.globalAnswers[a.id];
      final bb = widget.globalAnswers[b.id];
      if (aa == null && bb != null) return -1;
      if (aa != null && bb == null) return 1;
      final sa = aa?.score ?? 0;
      final sb = bb?.score ?? 0;
      if (sa != sb) return sa.compareTo(sb);
      return a.id.compareTo(b.id);
    });
    return weak;
  }

  Widget _buildFewThemesRadarFallback(
    double axisPercent,
    bool english,
    AppLocalizations loc,
  ) {
    final tierColor = industrialGaugeColorForPercent(axisPercent);
    final qs = _weakOrMissingQuestionsForFewThemes();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          decoration: BoxDecoration(
            color: const Color(0xFFF5F8FD),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _kCardBorder),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.insights_rounded,
                color: widget.color.withAlpha(210),
                size: 26,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      loc.axisRadarFallbackMessage,
                      style: const TextStyle(
                        color: _kTextDark,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      loc.axisRadarFallbackWeakHeading,
                      style: TextStyle(
                        color: tierColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.1,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (widget.auditAxe.questions.isEmpty)
          Text(
            loc.axisRadarFallbackEmptyAxis,
            style: const TextStyle(
              color: _kTextMedium,
              fontSize: 13,
              height: 1.4,
            ),
          )
        else if (qs.isEmpty)
          Text(
            loc.axisRadarFallbackNoWeak,
            style: const TextStyle(
              color: _kTextMedium,
              fontSize: 13,
              height: 1.4,
            ),
          )
        else
          for (final q in qs) _diagnosticQuestionTile(q, english, loc),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: () => _openQuestionnaire(),
            icon: const Icon(Icons.open_in_new_rounded, size: 18),
            label: Text(loc.axisOpenInQuestionnaire),
            style: TextButton.styleFrom(foregroundColor: widget.color),
          ),
        ),
      ],
    );
  }

  Widget _buildSelectPrompt(AppLocalizations loc) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F8FD),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _kCardBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.touch_app_rounded, color: widget.color.withAlpha(200), size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              loc.axisDiagnosticSelectPrompt,
              style: const TextStyle(
                color: _kTextMedium,
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildThemeDiagnostic(
    ThemeScore theme,
    bool english,
    AppLocalizations loc,
  ) {
    final qs = _questionsForTheme(theme);
    final pct = theme.score.clamp(0.0, 100.0);
    final tierColor = industrialGaugeColorForPercent(pct);
    final pctLabel = pct % 1 == 0 ? '${pct.round()}' : pct.toStringAsFixed(1);

    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: _kCardBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              theme.nom,
              style: const TextStyle(
                color: _kTextDark,
                fontSize: 15,
                fontWeight: FontWeight.w700,
                height: 1.25,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '$pctLabel% • ${industrialMaturityLabelFromPercent(pct, english: english, logLabel: false)}',
              style: TextStyle(
                color: tierColor,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.tonalIcon(
              onPressed: () => _openQuestionnaire(),
              icon: Icon(Icons.open_in_new_rounded, size: 18, color: widget.color),
              label: Text(
                loc.axisOpenInQuestionnaire,
                style: TextStyle(
                  color: widget.color,
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: FilledButton.styleFrom(
                foregroundColor: widget.color,
                backgroundColor: widget.color.withAlpha(28),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
              ),
            ),
            const SizedBox(height: 14),
            if (qs.isEmpty)
              Text(
                loc.axisDiagnosticNoQuestions,
                style: const TextStyle(
                  color: _kTextMedium,
                  fontSize: 13,
                  height: 1.35,
                ),
              )
            else
              for (final q in qs) _diagnosticQuestionTile(q, english, loc),
          ],
        ),
      ),
    );
  }

  Widget _diagnosticQuestionTile(
    AuditQuestion q,
    bool english,
    AppLocalizations loc,
  ) {
    final ans = widget.globalAnswers[q.id];
    final levelCol =
        ans != null ? industrialLevelColor(ans.score) : _kTextMedium;
    final answerLine = ans != null
        ? loc.axisAnswerLabel(
            ans.score,
            levelLabel(ans.score, english: english),
          )
        : loc.axisAnswerNotRecorded;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: const Color(0xFFF8FAFD),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _openQuestionnaire(focusQuestionId: q.id),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Q${q.id}',
                        style: TextStyle(
                          color: levelCol,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        q.question,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _kTextDark,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        answerLine,
                        style: TextStyle(
                          color: levelCol,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonal(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () => _openQuestionnaire(focusQuestionId: q.id),
                  child: Text(loc.axisOpenInQuestionnaire),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
