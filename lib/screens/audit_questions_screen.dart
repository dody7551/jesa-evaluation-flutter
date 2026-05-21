import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:evaluation_app_flutter/l10n/app_localizations.dart';
import '../agent/screen_context.dart';
import '../agent/screen_context_mixin.dart';
import '../models/audit_axe.dart';
import '../models/question_answer.dart';
import '../providers/dynamic_ui_state.dart';
import '../services/audit_photo_storage.dart';
import '../services/audit_progress_service.dart';
import '../services/question_service.dart';
import '../utils/score_engine.dart';
import 'result_screen.dart';

// ── Palette ────────────────────────────────────────────────────────────────────
const _kPrimary    = Color(0xFF2D7DD2);
const _kBg         = Color(0xFFF0F5FB);
const _kTextDark   = Color(0xFF1A2B42);
const _kTextMedium = Color(0xFF4A6080);
const _kCardBorder = Color(0xFFD0E3F5);

const _kLevelColors = <Color>[
  Color(0xFFD95F5F),
  Color(0xFFE67E22),
  Color(0xFF3DAA6D),
  Color(0xFF2D7DD2),
];

List<({String label, Color color, int value})> _levelsMeta(AppLocalizations loc) => [
      (label: loc.quizLevelElementary, color: _kLevelColors[0], value: 1),
      (label: loc.quizLevelBasic, color: _kLevelColors[1], value: 2),
      (label: loc.quizLevelAdvanced, color: _kLevelColors[2], value: 3),
      (label: loc.quizLevelExcellent, color: _kLevelColors[3], value: 4),
    ];

class AuditQuestionsScreen extends StatefulWidget {
  final AuditAxe       axe;
  final String         siteName;
  final String?        entityName;
  final String?        username;
  /// Référence partagée avec AuditAxesScreen — mutations directement visibles
  final Map<int, QuestionAnswer>  globalAnswers;
  /// Non-null en mode "continuer un audit" — transmis au backend lors de la sauvegarde.
  final int?           auditId;

  /// Total questions in the audit from GET /audit/questions/grouped metadata only.
  /// Null if the backend omitted totals (result screen falls back to generic completion copy).
  final int? auditTotalQuestionCount;

  /// Liste des axes chargés (même réf. que [AuditAxesScreen]) — sert à recalculer le % industriel
  /// par axe pour l’écran résultat sans interpolation JSON.
  final List<AuditAxe>? allAuditAxesForIndustrialRecompute;

  /// When set, scrolls this question into view after the first frame (e.g. from axis radar drill-down).
  final int? initialScrollQuestionId;

  const AuditQuestionsScreen({
    super.key,
    required this.axe,
    required this.siteName,
    this.entityName,
    this.username,
    required this.globalAnswers,
    this.auditId,
    this.auditTotalQuestionCount,
    this.allAuditAxesForIndustrialRecompute,
    this.initialScrollQuestionId,
  });

  @override
  State<AuditQuestionsScreen> createState() =>
      _AuditQuestionsScreenState();
}

class _AuditQuestionsScreenState extends State<AuditQuestionsScreen>
    with ScreenContextMixin {
  final _service     = QuestionService();
  final _imagePicker = ImagePicker();
  bool _isSubmitting = false;
  bool _isSaving     = false;

  final Map<int, GlobalKey> _questionTileKeys = {};

  /// Texte saisi avant qu’un score ne soit choisi (non persisté tant qu’il n’y a pas de score).
  final Map<int, String> _draftComments = {};

  // ── Métriques pour l'axe courant ──────────────────────────────────────────
  int get _totalCount    => widget.axe.questions.length;

  int get _answeredCount => widget.axe.questions
      .where((q) => widget.globalAnswers.containsKey(q.id))
      .length;

  double get _completionRate =>
      _totalCount == 0 ? 0.0 : _answeredCount / _totalCount;

  double get _averageIndustrialPercent {
    final answered = widget.axe.questions
        .where((q) => widget.globalAnswers.containsKey(q.id))
        .toList();
    if (answered.isEmpty) return 0;
    return averageIndustrialPercentFromLevels(
      answered.map((q) => widget.globalAnswers[q.id]!.score),
    );
  }

  // Toujours autorisé à soumettre dès qu'il y a au moins une réponse
  bool get _canSubmit =>
      widget.globalAnswers.isNotEmpty && !_isSubmitting && !_isSaving;

  bool get _canSave =>
      widget.globalAnswers.isNotEmpty && !_isSubmitting && !_isSaving;

  // ── ScreenContextMixin ────────────────────────────────────────────────────

  @override
  ScreenContext buildScreenContext() => ScreenContext(
        screenName: 'AuditQuestionsScreen',
        widgetDescriptors: const [
          WidgetDescriptor(
            id:          'axisTitle',
            description: 'Titre de l\'axe d\'audit en cours (ex: Sécurité, Qualité…)',
            properties:  ['textColor', 'visible'],
          ),
          WidgetDescriptor(
            id:          'progressBar',
            description: 'Barre de progression indiquant les questions répondues dans l\'axe',
            properties:  ['visible'],
          ),
          WidgetDescriptor(
            id:          'questionCard',
            description: 'Carte affichant une question d\'audit avec ses niveaux de réponse',
            properties:  [
              'backgroundColor', 'visible', 'scale', 'borderRadius',
            ],
          ),
          WidgetDescriptor(
            id:          'levelButtons',
            description: 'Boutons de sélection du niveau (Élémentaire, Basique, Avancé, Excellent)',
            properties:  [
              'backgroundColor', 'visible', 'scale', 'borderRadius',
            ],
          ),
          WidgetDescriptor(
            id:          'saveButton',
            description: 'Bouton "Sauvegarder" pour enregistrer partiellement l\'audit',
            properties:  [
              'backgroundColor', 'textColor', 'visible', 'text',
              'scale', 'borderRadius',
            ],
          ),
          WidgetDescriptor(
            id:          'submitButton',
            description: 'Bouton "Terminer l\'audit" pour soumettre toutes les réponses',
            properties:  [
              'backgroundColor', 'textColor', 'visible', 'text',
              'scale', 'borderRadius',
            ],
          ),
        ],
      );

  @override
  void initState() {
    super.initState();
    debugPrint('Axe selected: ${widget.axe.nom}');
    debugPrint('Questions count: ${widget.axe.questions.length}');
    debugPrint('User: ${widget.username ?? 'anonymous'}');
    debugPrint('Site: ${widget.siteName}');
    registerContext(); // initial registration via ScreenContextMixin
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_hydrateDraftsFromDisk());
    });
    final focusId = widget.initialScrollQuestionId;
    if (focusId != null) {
      _scheduleScrollQuestionIntoView(focusId);
    }
  }

  void _scheduleScrollQuestionIntoView(int questionId, [int attempt = 0]) {
    if (!mounted || attempt > 24) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final key = _questionTileKeys.putIfAbsent(questionId, GlobalKey.new);
      final ctx = key.currentContext;
      if (ctx != null && ctx.mounted) {
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.12,
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeOutCubic,
        );
      } else {
        _scheduleScrollQuestionIntoView(questionId, attempt + 1);
      }
    });
  }

  Future<void> _hydrateDraftsFromDisk() async {
    final p = await AuditProgressService.load();
    if (!mounted || p == null) return;
    if (p.username != (widget.username ?? '') ||
        p.site != widget.siteName ||
        (p.entity ?? '') != (widget.entityName ?? '')) {
      return;
    }
    if (p.pendingComments.isEmpty) return;
    setState(() => _draftComments.addAll(p.pendingComments));
  }

  void _persistProgress() {
    if (widget.globalAnswers.isEmpty && _draftComments.isEmpty) return;
    AuditProgressService.save(
      username:         widget.username ?? '',
      site:             widget.siteName,
      entity:           widget.entityName,
      answers:          widget.globalAnswers,
      pendingComments:  Map<int, String>.from(_draftComments),
    );
  }

  void _selectLevel(int questionId, int level, String commentDraft) {
    final fromDraft = _draftComments[questionId];
    final merged = commentDraft.trim().isNotEmpty
        ? commentDraft.trim()
        : (fromDraft?.trim().isNotEmpty == true
            ? fromDraft!.trim()
            : (widget.globalAnswers[questionId]?.comment ?? ''));
    final prev = widget.globalAnswers[questionId];
    setState(() {
      _draftComments.remove(questionId);
      widget.globalAnswers[questionId] = QuestionAnswer(
        score: level,
        comment: merged,
        photoPaths: List<String>.from(prev?.photoPaths ?? const []),
      );
    });
    _persistProgress();
  }

  void _onCommentChanged(int questionId, String text) {
    final a = widget.globalAnswers[questionId];
    if (a != null) {
      setState(() {
        _draftComments.remove(questionId);
        widget.globalAnswers[questionId] = QuestionAnswer(
          score: a.score,
          comment: text,
          photoPaths: List<String>.from(a.photoPaths),
        );
      });
    } else {
      setState(() {
        if (text.isEmpty) {
          _draftComments.remove(questionId);
        } else {
          _draftComments[questionId] = text;
        }
      });
    }
    _persistProgress();
  }

  Future<void> _pickPhotoForQuestion(int questionId, ImageSource source) async {
    final a = widget.globalAnswers[questionId];
    if (a == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.questionPhotosNeedScore),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    try {
      final x = await _imagePicker.pickImage(
        source: source,
        imageQuality: 82,
      );
      if (x == null || !mounted) return;

      final path = await AuditPhotoStorage.persistPickedFile(x, questionId);
      if (path == null || !mounted) return;

      setState(() {
        widget.globalAnswers[questionId] = QuestionAnswer(
          score: a.score,
          comment: a.comment,
          photoPaths: [...a.photoPaths, path],
        );
      });
      _persistProgress();
    } catch (e) {
      debugPrint('[AuditQuestionsScreen] _pickPhotoForQuestion: $e');
      if (!mounted) return;
      final loc = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${loc.errorPrefix}${e.toString().replaceFirst("Exception: ", "")}',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _removePhotoAt(int questionId, int index) async {
    final a = widget.globalAnswers[questionId];
    if (a == null || index < 0 || index >= a.photoPaths.length) return;
    final path = a.photoPaths[index];
    await AuditPhotoStorage.deleteFileIfExists(path);
    if (!mounted) return;
    setState(() {
      final next = List<String>.from(a.photoPaths)..removeAt(index);
      widget.globalAnswers[questionId] = QuestionAnswer(
        score: a.score,
        comment: a.comment,
        photoPaths: next,
      );
    });
    _persistProgress();
  }

  Future<void> _submit() async {
    if (!_canSubmit) return;

    final username = widget.username ?? 'anonymous';
    debugPrint('Submitting evaluation...');
    debugPrint('User: $username');
    debugPrint('Site: ${widget.siteName}');
    debugPrint('Answers count: ${widget.globalAnswers.length}');

    setState(() => _isSubmitting = true);

    try {
      // Submit all collected answers and receive the scored result.
      final result = await _service.submitEvaluation(
        username: username,
        site:     widget.siteName,
        entity:   widget.entityName,
        answers:  QuestionAnswer.toScoreMap(widget.globalAnswers),
        auditId:  widget.auditId,
      );

      final submissionLevels =
          widget.globalAnswers.values.map((a) => a.score).toList();
      Map<String, double>? axisIndustrial;
      if (widget.allAuditAxesForIndustrialRecompute != null) {
        axisIndustrial = {};
        for (final ax in widget.allAuditAxesForIndustrialRecompute!) {
          final lv = <int>[];
          for (final q in ax.questions) {
            final ans = widget.globalAnswers[q.id];
            if (ans != null) lv.add(ans.score);
          }
          if (lv.isNotEmpty) {
            axisIndustrial[ax.nom] = averageIndustrialPercentFromLevels(lv);
          }
        }
        if (axisIndustrial.isEmpty) axisIndustrial = null;
      }

      for (final a in widget.globalAnswers.values) {
        for (final p in a.photoPaths) {
          await AuditPhotoStorage.deleteFileIfExists(p);
        }
      }
      // Audit done — wipe the local draft
      await AuditProgressService.clear();

      if (!mounted) return;
      // Replace this screen with the result screen so the back button
      // from ResultScreen returns to AuditAxesScreen, not here.
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => ResultScreen(
            result: result,
            completionTotalQuestions: widget.auditTotalQuestionCount,
            completionAnsweredCount: widget.globalAnswers.length,
            submissionAnswerLevels: submissionLevels,
            submissionAxisIndustrialPercentByAxeName: axisIndustrial,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  // ── Sauvegarde partielle ───────────────────────────────────────────────────
  Future<void> _save() async {
    if (!_canSave) return;

    final username = widget.username ?? 'anonymous';
    debugPrint('[AuditQuestionsScreen] _save → auditId=${widget.auditId}');
    setState(() => _isSaving = true);

    try {
      await _service.submitEvaluation(
        username: username,
        site:     widget.siteName,
        entity:   widget.entityName,
        answers:  QuestionAnswer.toScoreMap(widget.globalAnswers),
        auditId:  widget.auditId,
      );
      if (!mounted) return;
      final loc = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle_rounded,
                  color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Text(loc.auditSavedSnack,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
            ],
          ),
          backgroundColor: const Color(0xFF3DAA6D),
          behavior:        SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10)),
          margin: const EdgeInsets.all(16),
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      final loc = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${loc.errorPrefix}${e.toString().replaceFirst("Exception: ", "")}',
          ),
          backgroundColor: const Color(0xFFD95F5F),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10)),
          margin: const EdgeInsets.all(16),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showError(String message) {
    final loc = AppLocalizations.of(context)!;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.wifi_off_rounded, color: Color(0xFFD95F5F)),
            const SizedBox(width: 8),
            Text(loc.submitErrorTitle,
                style: const TextStyle(color: _kTextDark, fontSize: 17)),
          ],
        ),
        content: Text(
          message,
          style: const TextStyle(
              color: _kTextMedium,
              fontSize: 14,
              height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(loc.cancel,
                style: const TextStyle(color: _kTextMedium)),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
                backgroundColor: _kPrimary),
            onPressed: () {
              Navigator.pop(ctx);
              _submit();
            },
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: Text(loc.retry),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final axe = widget.axe;

    return Scaffold(
      backgroundColor: _kBg,
      body: SafeArea(
        child: Column(
          children: [
            _buildAppBar(context),
            _buildProgressBanner(),
            Expanded(
              child: ListView.separated(
                padding:
                    const EdgeInsets.fromLTRB(16, 12, 16, 110),
                cacheExtent: widget.initialScrollQuestionId != null ? 4000 : 800,
                itemCount: axe.questions.length,
                separatorBuilder: (_, __) =>
                    const SizedBox(height: 14),
                itemBuilder: (context, index) {
                  final q = axe.questions[index];
                  final tileKey =
                      _questionTileKeys.putIfAbsent(q.id, GlobalKey.new);
                  return KeyedSubtree(
                    key: tileKey,
                    child: _QuestionCard(
                    question:      q,
                    index:         index,
                    selectedLevel: widget.globalAnswers[q.id]?.score,
                    comment: widget.globalAnswers[q.id]?.comment ??
                        _draftComments[q.id] ??
                        '',
                    photoPaths:
                        widget.globalAnswers[q.id]?.photoPaths ?? const [],
                    onLevelSelect: (level, draft) =>
                        _selectLevel(q.id, level, draft),
                    onCommentChanged: (t) => _onCommentChanged(q.id, t),
                    onPickCamera: () =>
                        _pickPhotoForQuestion(q.id, ImageSource.camera),
                    onPickGallery: () =>
                        _pickPhotoForQuestion(q.id, ImageSource.gallery),
                    onRemovePhoto: (i) => _removePhotoAt(q.id, i),
                  ),
                  );
                },
              ),
            ),
            _buildSubmitBar(),
          ],
        ),
      ),
    );
  }

  // ── AppBar ─────────────────────────────────────────────────────────────────

  Widget _buildAppBar(BuildContext context) {
    return Container(
      padding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
            bottom: BorderSide(color: _kCardBorder)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(8),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          _LightIconButton(
            icon: Icons.arrow_back_rounded,
            onTap: () => Navigator.pop(context),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.axe.nom,
                  style: const TextStyle(
                    color: _kTextDark,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                  ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 2,
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    const Icon(Icons.location_city_rounded,
                        size: 12,
                        color: _kTextMedium),
                    const SizedBox(width: 4),
                    Text(widget.siteName,
                        style: const TextStyle(
                            color: _kPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w500)),
                  ],
                ),
              ],
            ),
          ),
          // Compteur questions de CET axe
          Container(
            padding: const EdgeInsets.symmetric(
                horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: _kPrimary.withAlpha(25),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _kPrimary.withAlpha(80)),
            ),
            child: Text(
              '$_answeredCount / $_totalCount',
              style: const TextStyle(
                color: _kPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Bandeau de progression de l'axe ───────────────────────────────────────

  Widget _buildProgressBanner() {
    final loc = AppLocalizations.of(context)!;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
            bottom: BorderSide(color: _kCardBorder)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                loc.questionsAnsweredThisAxis(_answeredCount, _totalCount),
                style: const TextStyle(
                    color: _kTextMedium,
                    fontSize: 12,
                    fontWeight: FontWeight.w500),
              ),
              Row(
                children: [
                  // Score moyen si des réponses existent
                  if (_answeredCount > 0) ...[
                    Icon(Icons.star_rounded,
                        size: 12,
                        color: const Color(0xFFE67E22).withAlpha(200)),
                    const SizedBox(width: 3),
                    Text(
                      loc.averageScoreAbbrev(
                          '${_averageIndustrialPercent.round()}%'),
                      style: const TextStyle(
                          color: Color(0xFFE67E22),
                          fontSize: 11,
                          fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Text(
                    '${(_completionRate * 100).round()} %',
                    style: const TextStyle(
                        color: _kPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: _completionRate),
            duration: const Duration(milliseconds: 400),
            curve: Curves.easeOut,
            builder: (_, p, __) => Stack(
              children: [
                Container(
                  height: 5,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE0EEF8),
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                FractionallySizedBox(
                  widthFactor: p.clamp(0.0, 1.0),
                  child: Container(
                    height: 5,
                    decoration: BoxDecoration(
                      color: _kPrimary,
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: [
                        BoxShadow(
                            color: _kPrimary.withAlpha(80),
                            blurRadius: 6),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Barre de soumission ────────────────────────────────────────────────────

  Widget _buildSubmitBar() {
    final remaining    = _totalCount - _answeredCount;
    final isPartial    = remaining > 0 && _answeredCount > 0;
    final globalCount  = widget.globalAnswers.length;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
            top: BorderSide(color: _kCardBorder)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(8),
            blurRadius: 4,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Info partielle (non bloquante)
          if (isPartial)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Icon(Icons.info_outline_rounded,
                      size: 13,
                      color: const Color(0xFFE67E22).withAlpha(200)),
                  const SizedBox(width: 6),
                  Text(
                    '$remaining question${remaining > 1 ? 's' : ''} '
                    'non répondue${remaining > 1 ? 's' : ''} sur cet axe',
                    style: const TextStyle(
                      color: Color(0xFFE67E22),
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),

          // ── Bouton Sauvegarder (sauvegarde partielle) ─────────────────────
          _SaveButton(
            canSave:   _canSave,
            isSaving:  _isSaving,
            onPressed: _save,
          ),
          const SizedBox(height: 10),
          // ── Bouton Soumettre (final) ───────────────────────────────────────
          _SubmitButton(
            canSubmit:    _canSubmit,
            isSubmitting: _isSubmitting,
            globalCount:  globalCount,
            onPressed:    _submit,
          ),
        ],
      ),
    );
  }
}

// ── Bouton de sauvegarde partielle ────────────────────────────────────────────

class _SaveButton extends StatelessWidget {
  final bool         canSave;
  final bool         isSaving;
  final VoidCallback onPressed;

  const _SaveButton({
    required this.canSave,
    required this.isSaving,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final dynamicUi = DynamicUiScope.of(context);
    final saveProps = dynamicUi.getWidgetState('saveButton');
    debugPrint('[DYNAMIC_UI] saveButton rebuild');

    final visible =
        UiPropertyParser.parseVisibility(saveProps['visible'], true);
    if (!visible) return const SizedBox.shrink();

    final scale =
        UiPropertyParser.parseScale(saveProps['scale'], 1.0);
    final borderR =
        UiPropertyParser.parseRadius(saveProps['borderRadius'], 14.0);

    final active = canSave && !isSaving;
    const idleBg = Color(0xFFF2F5F8);
    const activeBg = Color(0xFFEAF4FF);
    final bgFallback = active ? activeBg : idleBg;
    final Color bg = saveProps['backgroundColor'] != null
        ? UiPropertyParser.parseColor(
            saveProps['backgroundColor'], bgFallback,
          )
        : bgFallback;

    final fgFallback = active ? _kPrimary : _kTextMedium;
    final fg = UiPropertyParser.parseColor(
        saveProps['textColor'], fgFallback);

    final loc = AppLocalizations.of(context)!;
    final label =
        UiPropertyParser.parseText(saveProps['text'], loc.saveButtonDefault);

    return Transform.scale(
      scale: scale,
      alignment: Alignment.center,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        height: 46,
        width: double.infinity,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(borderR),
          border: Border.all(
            color: active
                ? _kPrimary.withAlpha(100)
                : _kCardBorder,
          ),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(borderR),
          child: InkWell(
            onTap: active ? onPressed : null,
            borderRadius: BorderRadius.circular(borderR),
            splashColor: fg.withAlpha(28),
            child: Center(
              child: isSaving
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: fg.withAlpha(200),
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.save_rounded,
                          color: fg,
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          label,
                          style: TextStyle(
                            color:      fg,
                            fontWeight: FontWeight.w700,
                            fontSize:   13,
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

// ── Bouton de soumission ───────────────────────────────────────────────────────

class _SubmitButton extends StatelessWidget {
  final bool         canSubmit;
  final bool         isSubmitting;
  final int          globalCount;
  final VoidCallback onPressed;

  const _SubmitButton({
    required this.canSubmit,
    required this.isSubmitting,
    required this.globalCount,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final dynamicUi = DynamicUiScope.of(context);
    final submitProps = dynamicUi.getWidgetState('submitButton');
    debugPrint('[DYNAMIC_UI] submitButton rebuild');

    final visible =
        UiPropertyParser.parseVisibility(submitProps['visible'], true);
    if (!visible) return const SizedBox.shrink();

    final scale =
        UiPropertyParser.parseScale(submitProps['scale'], 1.0);
    final borderR =
        UiPropertyParser.parseRadius(submitProps['borderRadius'], 16.0);

    final active      = canSubmit && !isSubmitting;
    const idleBg      = Color(0xFFE0EEF8);
    final Color bgClr = submitProps['backgroundColor'] != null
        ? UiPropertyParser.parseColor(
            submitProps['backgroundColor'],
            active ? _kPrimary : idleBg,
          )
        : (active ? _kPrimary : idleBg);

    final fg = UiPropertyParser.parseColor(
      submitProps['textColor'],
      active ? Colors.white : _kTextMedium,
    );

    final l10n = AppLocalizations.of(context)!;
    final activeLabel = l10n.finishAuditQuestions;
    final inactiveLabel = l10n.submitAuditDisabledHint;
    final label = UiPropertyParser.parseText(
      submitProps['text'],
      active ? activeLabel : inactiveLabel,
    );

    return Transform.scale(
      scale: scale,
      alignment: Alignment.center,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        height: 52,
        width: double.infinity,
        decoration: BoxDecoration(
          color: bgClr,
          borderRadius: BorderRadius.circular(borderR),
          boxShadow: active
              ? [
                  BoxShadow(
                    color: bgClr.withAlpha(80),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
          border: active
              ? null
              : Border.all(color: _kCardBorder),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(borderR),
          child: InkWell(
            onTap: active ? onPressed : null,
            borderRadius: BorderRadius.circular(borderR),
            splashColor: fg.withAlpha(36),
            child: Center(
              child: isSubmitting
                  ? SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: fg,
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          active
                              ? Icons.send_rounded
                              : Icons.lock_outline_rounded,
                          color: fg,
                          size: 17,
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            label,
                            style: TextStyle(
                              color: fg,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (active && globalCount > 0) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: fg.withAlpha(76),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '$globalCount rép.',
                              style: TextStyle(
                                color: fg,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Carte de question ──────────────────────────────────────────────────────────

class _QuestionCard extends StatefulWidget {
  final AuditQuestion            question;
  final int                      index;
  final int?                     selectedLevel;
  final String                   comment;
  final List<String>             photoPaths;
  final void Function(int level, String commentDraft) onLevelSelect;
  final void Function(String text) onCommentChanged;
  final VoidCallback             onPickCamera;
  final VoidCallback             onPickGallery;
  final void Function(int index) onRemovePhoto;

  const _QuestionCard({
    required this.question,
    required this.index,
    required this.selectedLevel,
    required this.comment,
    required this.photoPaths,
    required this.onLevelSelect,
    required this.onCommentChanged,
    required this.onPickCamera,
    required this.onPickGallery,
    required this.onRemovePhoto,
  });

  @override
  State<_QuestionCard> createState() => _QuestionCardState();
}

class _QuestionCardState extends State<_QuestionCard> {
  late final TextEditingController _commentCtrl;

  @override
  void initState() {
    super.initState();
    _commentCtrl = TextEditingController(text: widget.comment);
  }

  @override
  void didUpdateWidget(covariant _QuestionCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.comment != oldWidget.comment &&
        widget.comment != _commentCtrl.text) {
      _commentCtrl.text = widget.comment;
    }
  }

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  Color _colorForValue(int level) =>
      (level >= 1 && level <= 4) ? _kLevelColors[level - 1] : _kTextDark;

  /// Returns the description text for a level at [index] (0 = Élémentaire … 3 = Excellent).
  static String _levelDescription(AuditQuestion q, int index) {
    switch (index) {
      case 0: return q.niveauElementaire;
      case 1: return q.niveauBasique;
      case 2: return q.niveauAvance;
      case 3: return q.niveauExcellent;
      default: return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final question = widget.question;
    final index = widget.index;
    final selectedLevel = widget.selectedLevel;
    final dynamicUi = DynamicUiScope.of(context);
    final qProps    = dynamicUi.getWidgetState('questionCard');
    final lvProps   = dynamicUi.getWidgetState('levelButtons');

    final qVis = UiPropertyParser.parseVisibility(qProps['visible'], true);
    if (!qVis) return const SizedBox.shrink();

    final qScale = UiPropertyParser.parseScale(qProps['scale'], 1.0);
    final cardRadius =
        UiPropertyParser.parseRadius(qProps['borderRadius'], 20.0);
    final cardBg =
        UiPropertyParser.parseColor(qProps['backgroundColor'], Colors.white);

    final lvVis = UiPropertyParser.parseVisibility(lvProps['visible'], true);
    final lvScale =
        UiPropertyParser.parseScale(lvProps['scale'], 1.0);
    final lvRadius =
        UiPropertyParser.parseRadius(lvProps['borderRadius'], 14.0);
    final lvTint = UiPropertyParser.parseColor(
        lvProps['backgroundColor'], Colors.transparent,
    );

    final isAnswered = selectedLevel != null;
    final loc = AppLocalizations.of(context)!;
    final levels = _levelsMeta(loc);

    final levelRow = lvVis
        ? Transform.scale(
            scale: lvScale,
            alignment: Alignment.topCenter,
            child: Container(
              width: double.infinity,
              padding: lvTint.a > 0
                  ? const EdgeInsets.all(6)
                  : EdgeInsets.zero,
              decoration: lvTint.a > 0
                  ? BoxDecoration(
                      color: lvTint.withAlpha(35),
                      borderRadius: BorderRadius.circular(lvRadius),
                    )
                  : null,
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: List.generate(levels.length, (i) {
                  final lvl         = levels[i];
                  final isSelected  = selectedLevel == lvl.value;
                  final description = _levelDescription(question, i);
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(left: i == 0 ? 0 : 5),
                      child: _LevelButton(
                        label:       lvl.label,
                        color:       lvl.color,
                        value:       lvl.value,
                        isSelected:  isSelected,
                        description: description,
                        onTap: () => widget.onLevelSelect(
                              lvl.value,
                              _commentCtrl.text,
                            ),
                      ),
                    ),
                  );
                }),
                ),
              ),
            ),
          )
        : const SizedBox.shrink();

    return Transform.scale(
      scale: qScale,
      alignment: Alignment.topCenter,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(cardRadius),
          border: Border.all(
            color: isAnswered
                ? _colorForValue(selectedLevel).withAlpha(80)
                : _kCardBorder,
            width: isAnswered ? 1.5 : 1,
          ),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withAlpha(10),
                blurRadius: 8,
                offset: const Offset(0, 2)),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isAnswered
                          ? _colorForValue(selectedLevel).withAlpha(30)
                          : _kPrimary.withAlpha(20),
                      border: Border.all(
                        color: isAnswered
                            ? _colorForValue(selectedLevel).withAlpha(100)
                            : _kPrimary.withAlpha(60),
                      ),
                    ),
                    child: Center(
                      child: Text(
                        '${index + 1}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: isAnswered
                              ? _colorForValue(selectedLevel)
                              : _kPrimary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          question.question,
                          style: const TextStyle(
                            color: _kTextDark,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            height: 1.4,
                          ),
                        ),
                        if (question.elementAVerifier.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Row(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.info_outline_rounded,
                                  size: 12,
                                  color: _kTextMedium),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  question.elementAVerifier,
                                  style: const TextStyle(
                                    color: _kTextMedium,
                                    fontSize: 12,
                                    height: 1.3,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (isAnswered)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Icon(Icons.check_circle_rounded,
                          color: _colorForValue(selectedLevel),
                          size: 20),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              levelRow,
              const SizedBox(height: 12),
              TextField(
                controller: _commentCtrl,
                onChanged: widget.onCommentChanged,
                maxLines: 3,
                minLines: 1,
                style: const TextStyle(
                  color: _kTextDark,
                  fontSize: 13,
                  height: 1.35,
                ),
                decoration: InputDecoration(
                  hintText: loc.questionCommentHint,
                  hintStyle: TextStyle(
                    color: _kTextMedium.withAlpha(160),
                    fontSize: 13,
                  ),
                  filled: true,
                  fillColor: const Color(0xFFF8FAFD),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: _kCardBorder),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: _kCardBorder),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide:
                        const BorderSide(color: _kPrimary, width: 1.2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                loc.questionPhotosLabel,
                style: TextStyle(
                  color:    _kTextMedium,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: widget.onPickCamera,
                      icon: const Icon(Icons.photo_camera_rounded, size: 18),
                      label: Text(loc.questionPhotosCamera,
                          style: const TextStyle(fontSize: 12)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _kPrimary,
                        side: const BorderSide(color: _kCardBorder),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: widget.onPickGallery,
                      icon: const Icon(Icons.photo_library_rounded, size: 18),
                      label: Text(loc.questionPhotosGallery,
                          style: const TextStyle(fontSize: 12)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _kPrimary,
                        side: const BorderSide(color: _kCardBorder),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                ],
              ),
              if (widget.photoPaths.isNotEmpty) ...[
                const SizedBox(height: 8),
                SizedBox(
                  height: 76,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: widget.photoPaths.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, i) {
                      return _PhotoThumbnail(
                        path:     widget.photoPaths[i],
                        onRemove: () => widget.onRemovePhoto(i),
                      );
                    },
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

/// Miniature fichier local + suppression.
class _PhotoThumbnail extends StatelessWidget {
  final String       path;
  final VoidCallback onRemove;

  const _PhotoThumbnail({
    required this.path,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            width: 76,
            height: 76,
            child: Image.file(
              File(path),
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => ColoredBox(
                color: Colors.grey.shade300,
                child: Icon(
                  Icons.broken_image_outlined,
                  color: Colors.grey.shade600,
                  size: 28,
                ),
              ),
            ),
          ),
        ),
        Positioned(
          top:  -4,
          right: -4,
          child: Material(
            color: Colors.white,
            elevation: 1,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onRemove,
              child: const Padding(
                padding: EdgeInsets.all(3),
                child: Icon(Icons.close_rounded, size: 15),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ── Bottom sheet description de niveau ────────────────────────────────────────

/// Affiche une popup modale avec le titre et la description d'un niveau.
/// Déclenché par le long-press ou le bouton ⓘ sur un niveau.
void showLevelDescription(
  BuildContext context, {
  required String title,
  required String description,
  required Color  color,
}) {
  showModalBottomSheet<void>(
    context:            context,
    isScrollControlled: true,
    backgroundColor:    Colors.transparent,
    builder:            (_) => _LevelDescriptionSheet(
      title:       title,
      description: description,
      color:       color,
    ),
  );
}

class _LevelDescriptionSheet extends StatelessWidget {
  final String title;
  final String description;
  final Color  color;

  const _LevelDescriptionSheet({
    required this.title,
    required this.description,
    required this.color,
  });

  /// Icône par niveau (correspondance sur la couleur)
  IconData _icon() {
    if (color == const Color(0xFFD95F5F)) return Icons.looks_one_rounded;
    if (color == const Color(0xFFE67E22)) return Icons.looks_two_rounded;
    if (color == const Color(0xFF3DAA6D)) return Icons.looks_3_rounded;
    return Icons.looks_4_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final hasDesc = description.isNotEmpty;

    return DraggableScrollableSheet(
      initialChildSize: hasDesc ? 0.50 : 0.32,
      minChildSize:     0.25,
      maxChildSize:     0.88,
      expand:           false,
      builder: (_, scrollCtrl) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          boxShadow: [
            BoxShadow(
              color:      Color(0x22000000),
              blurRadius: 24,
              offset:     Offset(0, -6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Drag handle ─────────────────────────────────────────
            Center(
              child: Container(
                margin:     const EdgeInsets.only(top: 12, bottom: 4),
                width:      40,
                height:     4,
                decoration: BoxDecoration(
                  color:        const Color(0xFFD0E3F5),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

            // ── Header ──────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
              child: Row(
                children: [
                  // Icône du niveau dans un cercle coloré
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color:  color.withAlpha(28),
                      shape:  BoxShape.circle,
                      border: Border.all(color: color.withAlpha(60), width: 1.5),
                    ),
                    child: Icon(_icon(), color: color, size: 24),
                  ),
                  const SizedBox(width: 16),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Niveau',
                        style: TextStyle(
                          color:      _kTextMedium.withAlpha(180),
                          fontSize:   11,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        title,
                        style: TextStyle(
                          color:        color,
                          fontSize:     20,
                          fontWeight:   FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  // Bouton fermer
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      width:  32,
                      height: 32,
                      decoration: BoxDecoration(
                        color:        _kBg,
                        shape:        BoxShape.circle,
                        border:       Border.all(color: _kCardBorder),
                      ),
                      child: const Icon(Icons.close_rounded,
                          size: 16, color: _kTextMedium),
                    ),
                  ),
                ],
              ),
            ),

            // ── Séparateur ──────────────────────────────────────────
            Container(
              margin: const EdgeInsets.fromLTRB(24, 16, 24, 0),
              height: 1,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [
                  color.withAlpha(80),
                  _kCardBorder,
                  Colors.transparent,
                ]),
              ),
            ),

            // ── Texte description (scrollable) ───────────────────────
            Expanded(
              child: ListView(
                controller: scrollCtrl,
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 40),
                children: [
                  if (hasDesc)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color:        color.withAlpha(12),
                        borderRadius: BorderRadius.circular(16),
                        border:       Border.all(color: color.withAlpha(40)),
                      ),
                      child: Text(
                        description,
                        style: const TextStyle(
                          color:      _kTextDark,
                          fontSize:   14,
                          height:     1.65,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'Aucune description disponible pour ce niveau.',
                        style: TextStyle(
                          color:      _kTextMedium.withAlpha(160),
                          fontSize:   14,
                          fontStyle:  FontStyle.italic,
                        ),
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

// ── Bouton niveau ──────────────────────────────────────────────────────────────

class _LevelButton extends StatelessWidget {
  final String  label;
  final Color   color;
  final int     value;
  final bool    isSelected;
  final String  description;
  final VoidCallback onTap;

  const _LevelButton({
    required this.label,
    required this.color,
    required this.value,
    required this.isSelected,
    required this.description,
    required this.onTap,
  });

  bool get _hasDesc => description.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve:    Curves.easeOut,
      decoration: BoxDecoration(
        color: isSelected ? color.withAlpha(50) : _kBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSelected ? color : _kCardBorder,
          width: isSelected ? 1.5 : 1,
        ),
        boxShadow: isSelected
            ? [
                BoxShadow(
                  color:      color.withAlpha(70),
                  blurRadius: 8,
                  offset:     const Offset(0, 3),
                ),
              ]
            : null,
      ),
      child: Material(
        color:        Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          onLongPress: _hasDesc
              ? () => showLevelDescription(
                    context,
                    title:       label,
                    description: description,
                    color:       color,
                  )
              : null,
          borderRadius: BorderRadius.circular(12),
          splashColor:  color.withAlpha(30),
          child: SizedBox.expand(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$value',
                    style: TextStyle(
                      color:      isSelected ? color : _kTextMedium,
                      fontWeight: FontWeight.w800,
                      fontSize:   16,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    style: TextStyle(
                      color:      isSelected ? color : _kTextMedium,
                      fontSize:   10,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      height: 1.15,
                    ),
                    textAlign: TextAlign.center,
                    maxLines:  2,
                    overflow:  TextOverflow.ellipsis,
                  ),
                  if (_hasDesc) ...[
                    const SizedBox(height: 6),
                    Icon(
                      Icons.info_outline_rounded,
                      size:  10,
                      color: isSelected
                          ? color.withAlpha(180)
                          : _kTextMedium.withAlpha(100),
                    ),
                  ],
                ],
              ),
            ),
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
        color: _kBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _kCardBorder),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Icon(icon, color: _kTextDark, size: 20),
        ),
      ),
    );
  }
}
