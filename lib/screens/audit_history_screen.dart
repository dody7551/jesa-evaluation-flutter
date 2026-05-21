import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:evaluation_app_flutter/l10n/app_localizations.dart';

import '../agent/screen_context.dart';
import '../agent/screen_context_mixin.dart';
import '../models/history_item.dart';
import '../providers/dynamic_ui_state.dart';
import '../repositories/audit_local_repository.dart';
import '../services/question_service.dart';
import '../utils/score_engine.dart';
import 'audit_axes_screen.dart';

// ── Palette ───────────────────────────────────────────────────────────────────
const _kPrimary    = Color(0xFF2D7DD2);
const _kBg         = Color(0xFFF0F5FB);
const _kTextDark   = Color(0xFF1A2B42);
const _kTextMedium = Color(0xFF4A6080);
const _kCardBorder = Color(0xFFD0E3F5);
const _kGreen      = Color(0xFF3DAA6D);
const _kOrange     = Color(0xFFE67E22);
const _kRed        = Color(0xFFD95F5F);

// ── Helpers ───────────────────────────────────────────────────────────────────

Color _statusColor(double score) {
  if (score >= 80) return _kGreen;
  if (score >= 50) return _kOrange;
  return _kRed;
}

String _historyStatusLabel(BuildContext context, double displayPct) {
  final en = Localizations.localeOf(context).languageCode == 'en';
  return coarseTierLabelFromPercent(displayPct, english: en);
}

String _formatDate(String raw) {
  if (raw.isEmpty) return '—';
  try {
    final dt = DateTime.parse(raw).toLocal();
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$d/$m/${dt.year} à $h:$min';
  } catch (_) {
    return raw;
  }
}

// ── Filter enum ───────────────────────────────────────────────────────────────

enum _Filter { all, inProgress, completed }

String _filterChipLabel(_Filter f, AppLocalizations loc) => switch (f) {
      _Filter.all => loc.historyFilterAll,
      _Filter.inProgress => loc.historyFilterInProgress,
      _Filter.completed => loc.historyFilterCompleted,
    };

extension _FilterIcon on _Filter {
  IconData get icon {
    switch (this) {
      case _Filter.all:        return Icons.list_rounded;
      case _Filter.inProgress: return Icons.pending_rounded;
      case _Filter.completed:  return Icons.check_circle_rounded;
    }
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// AuditHistoryScreen
// ══════════════════════════════════════════════════════════════════════════════

class AuditHistoryScreen extends StatefulWidget {
  /// Mode pré-chargé : le parent passe déjà la liste.
  final List<HistoryItem> history;
  final String            auditorName;
  final String            companyName;

  /// Mode self-fetch : on passe uniquement le username et l'écran charge
  /// lui-même l'historique via GET /audit/history?username=X.
  final String? username;

  const AuditHistoryScreen({
    super.key,
    this.history     = const [],
    this.auditorName = '',
    this.companyName = '',
    this.username,
  });

  @override
  State<AuditHistoryScreen> createState() => _AuditHistoryScreenState();
}

class _AuditHistoryScreenState extends State<AuditHistoryScreen>
    with SingleTickerProviderStateMixin, ScreenContextMixin {
  late final AnimationController _fadeCtrl;
  late final Animation<double>   _fadeAnim;

  final _service    = QuestionService();
  String  _searchQuery  = '';
  _Filter _activeFilter = _Filter.all;
  bool    _loadingAudit = false;
  bool    _deletingAudit = false;

  // Self-fetch state
  List<HistoryItem> _fetchedHistory = [];
  late List<HistoryItem> _localHistory;
  final Set<int> _removingIds = {};
  bool   _fetching  = false;
  String? _fetchErr;

  List<HistoryItem> get _allItems {
    final raw = widget.history.isNotEmpty ? _localHistory : _fetchedHistory;
    return AuditLocalRepository.instance.filterVisible(raw);
  }

  @override
  void initState() {
    super.initState();
    _localHistory = List<HistoryItem>.from(widget.history);
    _fadeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    )..forward();
    _fadeAnim = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);

    AuditLocalRepository.instance.addListener(_onAuditRepoChanged);

    // Self-fetch mode: load history from network if not pre-provided
    if (widget.history.isEmpty && widget.username != null) {
      _fetchUserHistory();
    }
    registerContext(); // ScreenContextMixin: initial registration
  }

  void _onAuditRepoChanged() {
    if (!mounted) return;
    setState(() {});
  }

  // ── ScreenContextMixin ────────────────────────────────────────────────────

  @override
  ScreenContext buildScreenContext() => const ScreenContext(
        screenName: 'AuditHistoryScreen',
        widgetDescriptors: [
          WidgetDescriptor(
            id:          'historySearchBar',
            description: 'Barre de recherche pour filtrer les audits par site ou auditeur',
            properties:  ['visible'],
          ),
          WidgetDescriptor(
            id:          'auditHistoryList',
            description: 'Liste complète des audits passés',
            properties:  ['visible'],
          ),
          WidgetDescriptor(
            id:          'auditCard',
            description: 'Carte d\'un audit individuel dans l\'historique (site, date, score)',
            properties:  ['backgroundColor', 'visible', 'scale'],
          ),
          WidgetDescriptor(
            id:          'continueButton',
            description: 'Bouton "Continuer" sur chaque carte d\'audit pour reprendre l\'audit',
            properties:  ['backgroundColor', 'textColor', 'visible', 'text'],
          ),
          WidgetDescriptor(
            id:          'statusBadge',
            description: 'Badge de statut (terminologie industrielle) sur la carte',
            properties:  ['backgroundColor', 'visible'],
          ),
        ],
      );

  Future<void> _fetchUserHistory() async {
    if (!mounted) return;
    setState(() { _fetching = true; _fetchErr = null; });
    try {
      final items = await _service.getUserHistory(widget.username!);
      if (!mounted) return;
      setState(() => _fetchedHistory = items);
    } catch (e) {
      if (!mounted) return;
      setState(() => _fetchErr = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _fetching = false);
    }
  }

  @override
  void dispose() {
    AuditLocalRepository.instance.removeListener(_onAuditRepoChanged);
    _fadeCtrl.dispose();
    super.dispose();
  }

  // ── Data ──────────────────────────────────────────────────────────────────

  List<HistoryItem> get _filtered {
    var list = _allItems.where((item) {
      if (_searchQuery.isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      return (item.siteName ?? '').toLowerCase().contains(q) ||
          (item.username ?? '').toLowerCase().contains(q);
    });

    switch (_activeFilter) {
      case _Filter.inProgress:
        return list.where((i) => i.completionPct < 100).toList();
      case _Filter.completed:
        return list.where((i) => i.completionPct >= 100).toList();
      case _Filter.all:
        return list.toList();
    }
  }

  int _countFor(_Filter f) {
    final all = _allItems;
    switch (f) {
      case _Filter.inProgress: return all.where((i) => i.completionPct < 100).length;
      case _Filter.completed:  return all.where((i) => i.completionPct >= 100).length;
      case _Filter.all:        return all.length;
    }
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _continueAudit(HistoryItem item) async {
    if (item.id == null) {
      _showSnack('Identifiant audit introuvable.', isError: true);
      return;
    }
    setState(() => _loadingAudit = true);
    try {
      final audit          = await _service.getAuditById(item.id!);
      final initialAnswers = audit.answers;
      if (!mounted) return;
      Navigator.push(
        context,
        PageRouteBuilder(
          pageBuilder: (_, __, ___) => AuditAxesScreen(
            username: item.username ??
                (widget.auditorName.isNotEmpty
                    ? widget.auditorName
                    : widget.username),
            siteName:       item.siteName ?? widget.companyName,
            entityName:     audit.entityName,
            auditId:        item.id,
            initialAnswers: initialAnswers,
          ),
          transitionsBuilder: (_, anim, __, child) =>
              FadeTransition(opacity: anim, child: child),
          transitionDuration: const Duration(milliseconds: 350),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      _showSnack(
        'Impossible de charger cet audit : '
        '${e.toString().replaceFirst("Exception: ", "")}',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _loadingAudit = false);
    }
  }

  void _showDetails(BuildContext context, HistoryItem item) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AuditDetailSheet(item: item),
    );
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? _kRed : _kGreen,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  Future<void> _confirmDeleteAudit(HistoryItem item) async {
    if (_deletingAudit) return;
    final loc = AppLocalizations.of(context)!;

    final step1 = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          loc.historyDeleteAuditTitle,
          style: const TextStyle(
            color: _kTextDark,
            fontWeight: FontWeight.w800,
            fontSize: 17,
          ),
        ),
        content: Text(
          loc.historyDeleteAuditMessage,
          style: TextStyle(
            color: _kTextMedium.withAlpha(220),
            height: 1.45,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(loc.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: _kRed,
              foregroundColor: Colors.white,
            ),
            child: Text(loc.historyDeleteAuditConfirm),
          ),
        ],
      ),
    );
    if (step1 != true || !mounted) return;

    final step2 = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          loc.historyDeleteAuditFinalTitle,
          style: const TextStyle(
            color: _kTextDark,
            fontWeight: FontWeight.w800,
            fontSize: 17,
          ),
        ),
        content: Text(
          loc.historyDeleteAuditFinalMessage,
          style: TextStyle(
            color: _kTextMedium.withAlpha(220),
            height: 1.45,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(loc.historyDeleteAuditFinalBack),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: _kRed,
              foregroundColor: Colors.white,
            ),
            child: Text(loc.historyDeleteAuditFinalConfirm),
          ),
        ],
      ),
    );
    if (step2 != true || !mounted) return;

    await _performDeleteAudit(item);
  }

  Future<void> _performDeleteAudit(HistoryItem item) async {
    final loc = AppLocalizations.of(context)!;
    final id = item.id;

    setState(() {
      _deletingAudit = true;
      if (id != null) _removingIds.add(id);
    });

    await Future<void>.delayed(const Duration(milliseconds: 280));

    try {
      await AuditLocalRepository.instance.deleteAudit(
        item,
        questionService: _service,
      );
      if (!mounted) return;

      setState(() {
        if (id != null) _removingIds.remove(id);
        if (widget.history.isNotEmpty) {
          _localHistory.removeWhere(
            (i) => AuditLocalRepository.itemKey(i) ==
                AuditLocalRepository.itemKey(item),
          );
        } else {
          _fetchedHistory.removeWhere(
            (i) => AuditLocalRepository.itemKey(i) ==
                AuditLocalRepository.itemKey(item),
          );
        }
      });

      _showSnack(loc.historyAuditDeletedSuccess);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (id != null) _removingIds.remove(id);
      });
      _showSnack(
        'Impossible de supprimer cet audit : '
        '${e.toString().replaceFirst("Exception: ", "")}',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _deletingAudit = false);
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final items = _filtered;

    return Scaffold(
      backgroundColor: _kBg,
      body: Stack(
        children: [
          SafeArea(
            child: FadeTransition(
              opacity: _fadeAnim,
              child: _fetching
                  ? const Center(
                      child: CircularProgressIndicator(color: _kPrimary),
                    )
                  : _fetchErr != null && _allItems.isEmpty
                      ? _FetchErrorView(
                          message: _fetchErr!,
                          onRetry: _fetchUserHistory,
                        )
                      : CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  // ── Header ────────────────────────────────────────────
                  SliverToBoxAdapter(child: _buildHeader()),

                  // ── Search + filters ──────────────────────────────────
                  SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                          child: _SearchBar(
                            onChanged: (q) =>
                                setState(() => _searchQuery = q),
                          ),
                        ),
                        _FilterRow(
                          active:   _activeFilter,
                          countFor: _countFor,
                          onSelect: (f) =>
                              setState(() => _activeFilter = f),
                        ),
                        const SizedBox(height: 8),
                        Padding(
                          padding:
                              const EdgeInsets.symmetric(horizontal: 16),
                          child: Text(
                            '${items.length} audit${items.length > 1 ? 's' : ''}',
                            style: TextStyle(
                              color:      _kTextMedium.withAlpha(160),
                              fontSize:   12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                    ),
                  ),

                  // ── List or empty state ───────────────────────────────
                  if (items.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: _EmptyState(
                        hasSearch: _searchQuery.isNotEmpty ||
                            _activeFilter != _Filter.all,
                        query: _searchQuery,
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (ctx, i) {
                            final item = items[i];
                            final removing = item.id != null &&
                                _removingIds.contains(item.id);
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 14),
                              child: AnimatedOpacity(
                                opacity: removing ? 0.0 : 1.0,
                                duration: const Duration(milliseconds: 280),
                                curve: Curves.easeOut,
                                child: AnimatedSize(
                                  duration: const Duration(milliseconds: 280),
                                  curve: Curves.easeOut,
                                  alignment: Alignment.topCenter,
                                  child: removing
                                      ? const SizedBox.shrink()
                                      : AuditCard(
                                          item:       item,
                                          index:      i,
                                          onContinue: () =>
                                              _continueAudit(item),
                                          onView: () =>
                                              _showDetails(ctx, item),
                                          onDelete: () =>
                                              _confirmDeleteAudit(item),
                                        ),
                                ),
                              ),
                            );
                          },
                          childCount: items.length,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // ── Loading overlay ───────────────────────────────────────────
          if (_loadingAudit) const _LoadingOverlay(),
        ],
      ),
    );
  }

  // ── Header ────────────────────────────────────────────────────────────────

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Back button
              _IconBtn(
                icon: Icons.arrow_back_ios_new_rounded,
                onTap: () => Navigator.pop(context),
              ),
              const Spacer(),
              // Company badge (if not empty)
              if (widget.companyName.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(
                    color:        _kPrimary.withAlpha(18),
                    borderRadius: BorderRadius.circular(20),
                    border:       Border.all(
                        color: _kPrimary.withAlpha(80)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.business_rounded,
                          size: 13, color: _kPrimary),
                      const SizedBox(width: 5),
                      ConstrainedBox(
                        constraints:
                            const BoxConstraints(maxWidth: 140),
                        child: Text(
                          widget.companyName,
                          style: const TextStyle(
                            color:      _kPrimary,
                            fontSize:   12,
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          const Text(
            'Historique des audits',
            style: TextStyle(
              color:        _kTextDark,
              fontSize:     22,
              fontWeight:   FontWeight.w900,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            'Reprenez ou consultez vos audits',
            style: TextStyle(
              color:    _kTextMedium.withAlpha(200),
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// AuditCard — reusable public widget
// ══════════════════════════════════════════════════════════════════════════════

class AuditCard extends StatelessWidget {
  final HistoryItem  item;
  final int          index;
  final VoidCallback onContinue;
  final VoidCallback onView;
  final VoidCallback onDelete;

  const AuditCard({
    super.key,
    required this.item,
    required this.index,
    required this.onContinue,
    required this.onView,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    // ── Dynamic UI bindings ─────────────────────────────────────────────────
    final dynCard   = DynamicUiScope.of(context).getWidgetState('auditCard');
    final dynBtn    = DynamicUiScope.of(context).getWidgetState('continueButton');
    debugPrint('[DYNAMIC_UI] auditCard rebuild — props=$dynCard');
    debugPrint('[DYNAMIC_UI] continueButton rebuild — props=$dynBtn');

    final cardVisible = UiPropertyParser.parseVisibility(dynCard['visible'], true);
    final cardBg      = UiPropertyParser.parseColor(dynCard['backgroundColor'], Colors.white);
    final cardScale   = (dynCard['scale'] as num?)?.toDouble() ?? 1.0;

    final btnBg    = UiPropertyParser.parseColor(dynBtn['backgroundColor'], _kPrimary);
    final loc = AppLocalizations.of(context)!;
    final btnText  = UiPropertyParser.parseText(dynBtn['text'], loc.continueLabel);
    final btnColor = UiPropertyParser.parseColor(dynBtn['textColor'], Colors.white);

    if (!cardVisible) return const SizedBox.shrink();

    final displayPct = displayPercentFromHistoryScore(item.score);
    final color      = _statusColor(displayPct);
    final label      = _historyStatusLabel(context, displayPct);
    final completion = item.completionPct;
    final barVal     = (completion / 100).clamp(0.0, 1.0);

    return Transform.scale(
      scale: cardScale,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        decoration: BoxDecoration(
          color:        cardBg,
          borderRadius: BorderRadius.circular(20),
          border:       Border.all(color: _kCardBorder),
          boxShadow: [
            BoxShadow(
              color:      Colors.black.withAlpha(10),
              blurRadius: 10,
              offset:     const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          children: [
            // ── Accent top bar ──────────────────────────────────────────
            Container(
              height: 4,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                    colors: [color.withAlpha(140), color]),
                borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(20)),
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Row 1: index + site + status badge ─────────────────
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Score circle
                      _ScoreCircle(score: displayPct, color: color),
                      const SizedBox(width: 14),

                      // Site + auditor
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.siteName?.isNotEmpty == true
                                  ? item.siteName!
                                  : 'Site inconnu',
                              style: const TextStyle(
                                color:      _kTextDark,
                                fontWeight: FontWeight.w700,
                                fontSize:   15,
                                height:     1.2,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                const Icon(Icons.person_outline_rounded,
                                    size: 12, color: _kTextMedium),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    item.username?.isNotEmpty == true
                                        ? item.username!
                                        : 'Auditeur inconnu',
                                    style: TextStyle(
                                      color:    _kTextMedium.withAlpha(200),
                                      fontSize: 12,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                const Icon(Icons.calendar_today_rounded,
                                    size: 11, color: _kTextMedium),
                                const SizedBox(width: 4),
                                Text(
                                  _formatDate(item.createdAt),
                                  style: TextStyle(
                                    color:    _kTextMedium.withAlpha(160),
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      // Delete + status
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          _DeleteAuditBtn(onTap: onDelete),
                          const SizedBox(height: 6),
                          _StatusBadge(label: label, color: color),
                        ],
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),
                  const Divider(height: 1, color: _kCardBorder),
                  const SizedBox(height: 12),

                  // ── Progress bar section ──────────────────────────────────
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Progression',
                        style: TextStyle(
                          color:      _kTextMedium.withAlpha(200),
                          fontSize:   12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        '${completion.round()}%',
                        style: const TextStyle(
                          color:      _kPrimary,
                          fontSize:   12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: barVal),
                      duration: const Duration(milliseconds: 700),
                      curve: Curves.easeOut,
                      builder: (_, v, __) => LinearProgressIndicator(
                        value:           v,
                        minHeight:       7,
                        backgroundColor: const Color(0xFFE0EEF8),
                        valueColor: AlwaysStoppedAnimation<Color>(
                          completion >= 100 ? _kGreen : _kPrimary,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 14),

                  // ── Action buttons ───────────────────────────────────────
                  Row(
                    children: [
                      // Voir (secondary)
                      Expanded(
                        child: _OutlineBtn(
                          label:     'Voir',
                          icon:      Icons.visibility_rounded,
                          color:     _kPrimary,
                          onPressed: onView,
                        ),
                      ),
                      const SizedBox(width: 10),
                      // Continuer (primary — dynamically bindable)
                      Expanded(
                        flex: 2,
                        child: _FilledBtn(
                          label:     btnText,
                          icon:      Icons.play_arrow_rounded,
                          color:     btnBg,
                          textColor: btnColor,
                          onPressed: onContinue,
                        ),
                      ),
                    ],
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

// ══════════════════════════════════════════════════════════════════════════════
// _AuditDetailSheet — bottom sheet "Voir"
// ══════════════════════════════════════════════════════════════════════════════

class _AuditDetailSheet extends StatelessWidget {
  final HistoryItem item;
  const _AuditDetailSheet({required this.item});

  @override
  Widget build(BuildContext context) {
    final displayPct = displayPercentFromHistoryScore(item.score);
    final color  = _statusColor(displayPct);
    final compl  = item.completionPct;
    final loc = AppLocalizations.of(context)!;

    return Container(
      margin: const EdgeInsets.only(top: 60),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 40, height: 4,
            decoration: BoxDecoration(
              color: const Color(0xFFD0E3F5),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 20),

          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              children: [
                Container(
                  width: 48, height: 48,
                  decoration: BoxDecoration(
                    color:        color.withAlpha(22),
                    borderRadius: BorderRadius.circular(14),
                    border:       Border.all(color: color.withAlpha(80)),
                  ),
                  child: Icon(Icons.assignment_rounded,
                      color: color, size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.siteName ?? 'Site inconnu',
                        style: const TextStyle(
                          color:      _kTextDark,
                          fontWeight: FontWeight.w800,
                          fontSize:   16,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        item.username ?? 'Auditeur inconnu',
                        style: TextStyle(
                          color:    _kTextMedium.withAlpha(180),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Stats grid
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              children: [
                _DetailStat(
                  label: loc.historyDetailScore,
                  value: '${displayPct.round()}%',
                  color: color,
                  icon:  Icons.auto_graph_rounded,
                ),
                const SizedBox(width: 12),
                _DetailStat(
                  label: loc.historyDetailCompletion,
                  value: '${compl.round()}%',
                  color: _kPrimary,
                  icon:  Icons.checklist_rounded,
                ),
                const SizedBox(width: 12),
                _DetailStat(
                  label: loc.resultStatLevel,
                  value: _historyStatusLabel(context, displayPct),
                  color: color,
                  icon:  Icons.star_rounded,
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Date
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color:        _kBg,
                borderRadius: BorderRadius.circular(12),
                border:       Border.all(color: _kCardBorder),
              ),
              child: Row(
                children: [
                  const Icon(Icons.calendar_today_rounded,
                      size: 14, color: _kTextMedium),
                  const SizedBox(width: 10),
                  Text(
                    'Créé le ${_formatDate(item.createdAt)}',
                    style: const TextStyle(
                      color:    _kTextMedium,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 24),

          // Close button
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
            child: SizedBox(
              width: double.infinity,
              height: 46,
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                style: TextButton.styleFrom(
                  backgroundColor: _kBg,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text(
                  'Fermer',
                  style: TextStyle(
                    color:      _kTextMedium,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Filter row
// ══════════════════════════════════════════════════════════════════════════════

class _FilterRow extends StatelessWidget {
  final _Filter              active;
  final int Function(_Filter) countFor;
  final ValueChanged<_Filter> onSelect;

  const _FilterRow({
    required this.active,
    required this.countFor,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    return SizedBox(
      height: 38,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: _Filter.values.map((f) {
          final isActive = f == active;
          final count    = countFor(f);
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () => onSelect(f),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color:        isActive
                      ? _kPrimary
                      : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isActive
                        ? _kPrimary
                        : _kCardBorder,
                  ),
                  boxShadow: isActive
                      ? [
                          BoxShadow(
                            color:      _kPrimary.withAlpha(50),
                            blurRadius: 8,
                            offset:     const Offset(0, 2),
                          ),
                        ]
                      : [],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      f.icon,
                      size:  13,
                      color: isActive ? Colors.white : _kTextMedium,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      _filterChipLabel(f, loc),
                      style: TextStyle(
                        color:      isActive ? Colors.white : _kTextMedium,
                        fontSize:   12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(
                        color: isActive
                            ? Colors.white.withAlpha(50)
                            : _kPrimary.withAlpha(22),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$count',
                        style: TextStyle(
                          color:      isActive ? Colors.white : _kPrimary,
                          fontSize:   10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Small reusable widgets
// ══════════════════════════════════════════════════════════════════════════════

/// Circular score mini-gauge.
class _ScoreCircle extends StatelessWidget {
  final double score;
  final Color  color;

  const _ScoreCircle({required this.score, required this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 56,
      height: 56,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: score / 100),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOut,
        builder: (_, t, __) => CustomPaint(
          painter: _CirclePainter(ratio: t, color: color),
          child: Center(
            child: Text(
              '${score.round()}%',
              style: TextStyle(
                color:      color,
                fontSize:   11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CirclePainter extends CustomPainter {
  final double ratio;
  final Color  color;
  const _CirclePainter({required this.ratio, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 4.5;
    final cx = size.width / 2;
    final cy = size.height / 2;
    final r  = math.min(cx, cy) - stroke / 2;
    final rect = Rect.fromCircle(center: Offset(cx, cy), radius: r);

    // Track
    canvas.drawArc(
      rect, 0, 2 * math.pi, false,
      Paint()
        ..color       = const Color(0xFFE0EEF8)
        ..strokeWidth = stroke
        ..style       = PaintingStyle.stroke,
    );

    // Progress
    if (ratio > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        2 * math.pi * ratio,
        false,
        Paint()
          ..color       = color
          ..strokeWidth = stroke
          ..style       = PaintingStyle.stroke
          ..strokeCap   = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_CirclePainter old) =>
      old.ratio != ratio || old.color != color;
}

class _DeleteAuditBtn extends StatelessWidget {
  final VoidCallback onTap;

  const _DeleteAuditBtn({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color:        _kRed.withAlpha(14),
            borderRadius: BorderRadius.circular(10),
            border:       Border.all(color: _kRed.withAlpha(70)),
          ),
          child: Icon(
            Icons.delete_outline_rounded,
            size:  18,
            color: _kRed.withAlpha(210),
          ),
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String label;
  final Color  color;

  const _StatusBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    // ── Dynamic UI binding (target: "statusBadge") ──────────────────────────
    final dyn     = DynamicUiScope.of(context).getWidgetState('statusBadge');
    debugPrint('[DYNAMIC_UI] statusBadge rebuild — props=$dyn');
    final visible = UiPropertyParser.parseVisibility(dyn['visible'], true);
    final dynBg   = UiPropertyParser.parseColor(dyn['backgroundColor'], color.withAlpha(25));

    if (!visible) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color:        dynBg,
        borderRadius: BorderRadius.circular(20),
        border:       Border.all(color: color.withAlpha(90)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6, height: 6,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color:        color,
              fontSize:     10,
              fontWeight:   FontWeight.w800,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailStat extends StatelessWidget {
  final String  label;
  final String  value;
  final Color   color;
  final IconData icon;

  const _DetailStat({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color:        color.withAlpha(15),
          borderRadius: BorderRadius.circular(14),
          border:       Border.all(color: color.withAlpha(60)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(height: 6),
            Text(
              value,
              style: TextStyle(
                color:      color,
                fontSize:   14,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(
                color:    _kTextMedium,
                fontSize: 10,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _IconBtn extends StatelessWidget {
  final IconData     icon;
  final VoidCallback onTap;

  const _IconBtn({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 42, height: 42,
        decoration: BoxDecoration(
          color:        Colors.white,
          borderRadius: BorderRadius.circular(12),
          border:       Border.all(color: _kCardBorder),
          boxShadow: [
            BoxShadow(
              color:      _kPrimary.withAlpha(15),
              blurRadius: 8,
              offset:     const Offset(0, 2),
            ),
          ],
        ),
        child: Icon(icon, size: 18, color: _kTextDark),
      ),
    );
  }
}

class _FilledBtn extends StatelessWidget {
  final String       label;
  final IconData     icon;
  final Color        color;
  final Color        textColor;
  final VoidCallback onPressed;

  const _FilledBtn({
    required this.label,
    required this.icon,
    required this.color,
    required this.onPressed,
    this.textColor = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 42,
      child: ElevatedButton.icon(
        onPressed: onPressed,
        icon:  Icon(icon, size: 16),
        label: Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: textColor,
          elevation:       0,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }
}

class _OutlineBtn extends StatelessWidget {
  final String       label;
  final IconData     icon;
  final Color        color;
  final VoidCallback onPressed;

  const _OutlineBtn({
    required this.label,
    required this.icon,
    required this.color,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 42,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon:  Icon(icon, size: 15),
        label: Text(
          label,
          style: const TextStyle(
              fontWeight: FontWeight.w700, fontSize: 13),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: color,
          side:            BorderSide(color: color.withAlpha(120)),
          shape:           RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }
}

class _LoadingOverlay extends StatelessWidget {
  const _LoadingOverlay();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black.withAlpha(55),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(
              horizontal: 28, vertical: 24),
          decoration: BoxDecoration(
            color:        Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color:      Colors.black.withAlpha(20),
                blurRadius: 20,
              ),
            ],
          ),
          child: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(
                color:       _kPrimary,
                strokeWidth: 3,
              ),
              SizedBox(height: 14),
              Text(
                'Chargement de l\'audit…',
                style: TextStyle(
                  color:      _kTextDark,
                  fontWeight: FontWeight.w600,
                  fontSize:   14,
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
// Search bar
// ══════════════════════════════════════════════════════════════════════════════

class _SearchBar extends StatefulWidget {
  final ValueChanged<String> onChanged;
  const _SearchBar({required this.onChanged});

  @override
  State<_SearchBar> createState() => _SearchBarState();
}

class _SearchBarState extends State<_SearchBar> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color:        Colors.white,
        borderRadius: BorderRadius.circular(14),
        border:       Border.all(color: _kCardBorder),
        boxShadow: [
          BoxShadow(
            color:      _kPrimary.withAlpha(10),
            blurRadius: 6,
            offset:     const Offset(0, 2),
          ),
        ],
      ),
      child: TextField(
        controller: _ctrl,
        onChanged:  widget.onChanged,
        style: const TextStyle(color: _kTextDark, fontSize: 14),
        decoration: InputDecoration(
          hintText:  'Rechercher site, auditeur…',
          hintStyle: TextStyle(
            color:    _kTextMedium.withAlpha(140),
            fontSize: 14,
          ),
          prefixIcon: const Icon(Icons.search_rounded,
              color: _kTextMedium, size: 20),
          suffixIcon: _ctrl.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear_rounded,
                      size: 18, color: _kTextMedium),
                  onPressed: () {
                    _ctrl.clear();
                    widget.onChanged('');
                    setState(() {});
                  },
                )
              : null,
          border:         InputBorder.none,
          contentPadding:
              const EdgeInsets.symmetric(vertical: 14),
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Empty state
// ══════════════════════════════════════════════════════════════════════════════

class _EmptyState extends StatelessWidget {
  final bool   hasSearch;
  final String query;

  const _EmptyState({required this.hasSearch, required this.query});

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final isSearching = query.isNotEmpty || hasSearch;

    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 24, 32, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80, height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _kPrimary.withAlpha(15),
                border: Border.all(
                    color: _kPrimary.withAlpha(50), width: 1.5),
              ),
              child: Icon(
                isSearching
                    ? Icons.search_off_rounded
                    : Icons.history_rounded,
                size:  38,
                color: _kTextMedium.withAlpha(160),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              isSearching
                  ? 'Aucun résultat trouvé'
                  : loc.historyEmptySavedTitle,
              style: const TextStyle(
                color:      _kTextDark,
                fontSize:   16,
                fontWeight: FontWeight.w800,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              isSearching
                  ? 'Essayez d\'autres mots-clés ou réinitialisez les filtres.'
                  : loc.historyEmptySavedHint,
              style: TextStyle(
                color:    _kTextMedium.withAlpha(180),
                fontSize: 13,
                height:   1.5,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// _FetchErrorView — affichée quand le self-fetch échoue
// ══════════════════════════════════════════════════════════════════════════════

class _FetchErrorView extends StatelessWidget {
  final String       message;
  final VoidCallback onRetry;

  const _FetchErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72, height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _kRed.withAlpha(18),
                border: Border.all(color: _kRed.withAlpha(80)),
              ),
              child: const Icon(Icons.wifi_off_rounded,
                  size: 34, color: _kRed),
            ),
            const SizedBox(height: 20),
            const Text(
              'Impossible de charger l\'historique',
              style: TextStyle(
                color:      _kTextDark,
                fontSize:   16,
                fontWeight: FontWeight.w800,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              message,
              style: TextStyle(
                color:    _kTextMedium.withAlpha(200),
                fontSize: 13,
                height:   1.5,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 46,
              child: ElevatedButton.icon(
                onPressed: onRetry,
                icon:  const Icon(Icons.refresh_rounded, size: 18),
                label: const Text(
                  'Réessayer',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize:   14,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _kPrimary,
                  foregroundColor: Colors.white,
                  elevation:       0,
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
