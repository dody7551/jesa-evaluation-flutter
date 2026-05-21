import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/history_item.dart';
import '../services/question_service.dart';
import '../utils/audit_logic.dart';
import '../utils/logout_helper.dart';
import '../utils/score_engine.dart';
import 'audit_axes_screen.dart';
import 'audit_history_screen.dart';
import 'audit_start_screen.dart';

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

Color _scoreColor(double pct) {
  if (pct >= 80) return _kGreen;
  if (pct >= 50) return _kOrange;
  return _kRed;
}

String _scoreLabel(BuildContext context, double pct) {
  final en = Localizations.localeOf(context).languageCode == 'en';
  return coarseTierLabelFromPercent(pct, english: en);
}

String _formatDate(String raw) {
  if (raw.isEmpty) return '—';
  try {
    final dt = DateTime.parse(raw).toLocal();
    final d  = dt.day.toString().padLeft(2, '0');
    final m  = dt.month.toString().padLeft(2, '0');
    final h  = dt.hour.toString().padLeft(2, '0');
    final mn = dt.minute.toString().padLeft(2, '0');
    return '$d/$m/${dt.year} à $h:$mn';
  } catch (_) {
    return raw;
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// TechnicianProfileScreen
// ══════════════════════════════════════════════════════════════════════════════

class TechnicianProfileScreen extends StatefulWidget {
  final String username;
  const TechnicianProfileScreen({super.key, required this.username});

  @override
  State<TechnicianProfileScreen> createState() =>
      _TechnicianProfileScreenState();
}

class _TechnicianProfileScreenState extends State<TechnicianProfileScreen>
    with SingleTickerProviderStateMixin {
  final _service = QuestionService();

  List<HistoryItem> _history = [];
  bool    _loading      = true;
  String? _error;
  bool    _loadingAudit = false;

  late final AnimationController _fadeCtrl;
  late final Animation<double>   _fadeAnim;

  // ── Lifecycle ──────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _fadeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _fadeAnim = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);
    _load();
  }

  @override
  void dispose() {
    _fadeCtrl.dispose();
    super.dispose();
  }

  // ── Data ──────────────────────────────────────────────────────────────────

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final items = await _service.getUserHistory(widget.username);
      if (!mounted) return;
      setState(() => _history = items);
      _fadeCtrl..reset()..forward();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // ── Computed stats ─────────────────────────────────────────────────────────

  int    get _total   => _history.length;
  double get _average => _history.isEmpty ? 0.0
      : _history
              .map((e) => displayPercentFromHistoryScore(e.score))
              .reduce((a, b) => a + b) /
          _total;
  double get _best => _history.isEmpty ? 0.0
      : _history
          .map((e) => displayPercentFromHistoryScore(e.score))
          .reduce((a, b) => a > b ? a : b);

  HistoryItem? get _lastAudit =>
      _history.isNotEmpty ? _history.last : null;

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _continueAudit(HistoryItem item) async {
    if (item.id == null) {
      _snack('Identifiant audit introuvable.', isError: true);
      return;
    }
    setState(() => _loadingAudit = true);
    try {
      final audit = await _service.getAuditById(item.id!);
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => AuditAxesScreen(
            username:       item.username ?? widget.username,
            siteName:       item.siteName ?? '',
            entityName:     audit.entityName,
            auditId:        item.id,
            initialAnswers: audit.answers,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      _snack(e.toString().replaceFirst('Exception: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _loadingAudit = false);
    }
  }

  void _openHistory() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AuditHistoryScreen(
          username:    widget.username,
          auditorName: widget.username,
        ),
      ),
    );
  }

  void _newAudit() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AuditStartScreen(username: widget.username),
      ),
    );
  }

  void _snack(String msg, {bool isError = false}) {
    if (!mounted) return;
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

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg,
      body: Stack(
        children: [
          SafeArea(
            child: _loading
                ? const _LoadingView()
                : _error != null
                    ? _ErrorView(message: _error!, onRetry: _load)
                    : FadeTransition(
                        opacity: _fadeAnim,
                        child: _buildContent(),
                      ),
          ),
          if (_loadingAudit) const _LoadingOverlay(),
        ],
      ),
    );
  }

  Widget _buildContent() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      physics: const BouncingScrollPhysics(),
      children: [
        const SizedBox(height: 16),
        _buildTopBar(),
        const SizedBox(height: 20),
        _buildProfile(),
        const SizedBox(height: 20),
        if (_history.isEmpty) ...[
          _buildEmptyState(),
        ] else ...[
          _buildKpiRow(),
          const SizedBox(height: 20),
          _buildLastAuditSection(),
          const SizedBox(height: 20),
          _buildQuickActions(),
          const SizedBox(height: 20),
          _buildHistoryPreview(),
        ],
        if (_history.isEmpty) ...[
          const SizedBox(height: 20),
          _buildQuickActions(),
        ],
      ],
    );
  }

  // ── Top bar (back + logout) ────────────────────────────────────────────────

  Widget _buildTopBar() {
    return Row(
      children: [
        _IconBtn(
          icon:  Icons.arrow_back_ios_new_rounded,
          onTap: () => Navigator.pop(context),
        ),
        const Spacer(),
        _IconBtn(
          icon:  Icons.refresh_rounded,
          onTap: _load,
          tooltip: 'Actualiser',
        ),
        const SizedBox(width: 8),
        _IconBtn(
          icon:  Icons.logout_rounded,
          onTap: () => LogoutHelper.confirm(context, username: widget.username),
          color: _kRed,
          tooltip: 'Déconnexion',
        ),
      ],
    );
  }

  // ── Profile header ────────────────────────────────────────────────────────

  Widget _buildProfile() {
    final initial = widget.username.isNotEmpty
        ? widget.username[0].toUpperCase()
        : '?';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color:        Colors.white,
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
      child: Row(
        children: [
          // Avatar
          Container(
            width: 64, height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end:   Alignment.bottomRight,
                colors: [
                  _kPrimary,
                  _kPrimary.withAlpha(180),
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color:      _kPrimary.withAlpha(80),
                  blurRadius: 12,
                  offset:     const Offset(0, 4),
                ),
              ],
            ),
            child: Center(
              child: Text(
                initial,
                style: const TextStyle(
                  color:      Colors.white,
                  fontSize:   26,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),

          // Name + role
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.username,
                  style: const TextStyle(
                    color:      _kTextDark,
                    fontSize:   18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color:        _kPrimary.withAlpha(18),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _kPrimary.withAlpha(60)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.verified_user_rounded,
                          size: 12, color: _kPrimary),
                      SizedBox(width: 5),
                      Text(
                        'Technicien Auditeur',
                        style: TextStyle(
                          color:      _kPrimary,
                          fontSize:   11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── KPI row ───────────────────────────────────────────────────────────────

  Widget _buildKpiRow() {
    return Row(
      children: [
        _KpiCard(
          icon:  Icons.assignment_rounded,
          label: 'Audits',
          value: '$_total',
          color: _kPrimary,
        ),
        const SizedBox(width: 10),
        _KpiCard(
          icon:  Icons.auto_graph_rounded,
          label: 'Moy. score',
          value: '${_average.round()}%',
          color: _scoreColor(_average),
        ),
        const SizedBox(width: 10),
        _KpiCard(
          icon:  Icons.emoji_events_rounded,
          label: 'Meilleur',
          value: '${_best.round()}%',
          color: _kGreen,
        ),
      ],
    );
  }

  // ── Last audit ────────────────────────────────────────────────────────────

  Widget _buildLastAuditSection() {
    final item = _lastAudit;
    if (item == null) return const SizedBox.shrink();

    final rawLevel = item.score;
    final pct      = displayPercentFromHistoryScore(rawLevel);
    final color    = _scoreColor(pct);
    final label    = _scoreLabel(context, pct);
    final compl  = item.completionPct;
    final barVal = (compl / 100).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle(
          icon:  Icons.access_time_rounded,
          title: 'Dernier audit',
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color:        Colors.white,
            borderRadius: BorderRadius.circular(18),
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
            children: [
              // Top accent
              Container(
                height: 4,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                      colors: [color.withAlpha(140), color]),
                  borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(18)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Site + badge
                    Row(
                      children: [
                        const Icon(Icons.location_on_rounded,
                            size: 15, color: _kTextMedium),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            item.siteName?.isNotEmpty == true
                                ? item.siteName!
                                : 'Site non renseigné',
                            style: const TextStyle(
                              color:      _kTextDark,
                              fontWeight: FontWeight.w700,
                              fontSize:   15,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _StatusChip(label: label, color: color),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Date
                    Row(
                      children: [
                        const Icon(Icons.calendar_today_rounded,
                            size: 12, color: _kTextMedium),
                        const SizedBox(width: 5),
                        Text(
                          _formatDate(item.createdAt),
                          style: TextStyle(
                            color:    _kTextMedium.withAlpha(180),
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Icon(Icons.auto_graph_rounded,
                            size: 12, color: _kTextMedium),
                        const SizedBox(width: 5),
                        Text(
                          '${pct.round()}%',
                          style: TextStyle(
                            color:      color,
                            fontSize:   12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    // Progress bar
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Progression',
                          style: TextStyle(
                            color:    _kTextMedium.withAlpha(200),
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        Text(
                          '${compl.round()}%',
                          style: const TextStyle(
                            color:      _kPrimary,
                            fontSize:   11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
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
                            compl >= 100 ? _kGreen : _kPrimary,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 14),
                    const Divider(height: 1, color: _kCardBorder),
                    const SizedBox(height: 12),

                    // Buttons
                    Row(
                      children: [
                        Expanded(
                          child: _OutlineBtn(
                            label:     'Voir',
                            icon:      Icons.visibility_rounded,
                            color:     _kPrimary,
                            onPressed: () => _showDetails(item),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: _FilledBtn(
                            label:     'Continuer',
                            icon:      Icons.play_arrow_rounded,
                            color:     _kPrimary,
                            onPressed: () => _continueAudit(item),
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
      ],
    );
  }

  void _showDetails(HistoryItem item) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _DetailSheet(item: item),
    );
  }

  // ── Quick actions ─────────────────────────────────────────────────────────

  Widget _buildQuickActions() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle(
          icon:  Icons.bolt_rounded,
          title: 'Actions rapides',
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _ActionCard(
                icon:    Icons.add_circle_rounded,
                label:   'Nouvel audit',
                color:   _kPrimary,
                onTap:   _newAudit,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _ActionCard(
                icon:  Icons.history_rounded,
                label: 'Historique',
                color: _kOrange,
                onTap: _openHistory,
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ── History preview (max 2) ───────────────────────────────────────────────

  Widget _buildHistoryPreview() {
    if (_history.length < 2) return const SizedBox.shrink();

    // Show the 2 most recent items, excluding the last (already shown above)
    final preview = _history.reversed
        .skip(1)
        .take(2)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _SectionTitle(
              icon:  Icons.history_rounded,
              title: 'Audits récents',
            ),
            GestureDetector(
              onTap: _openHistory,
              child: const Text(
                'Voir tout →',
                style: TextStyle(
                  color:      _kPrimary,
                  fontSize:   13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ...preview.map((item) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _MiniHistoryCard(item: item),
        )),
      ],
    );
  }

  // ── Empty state ───────────────────────────────────────────────────────────

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
      decoration: BoxDecoration(
        color:        Colors.white,
        borderRadius: BorderRadius.circular(20),
        border:       Border.all(color: _kCardBorder),
      ),
      child: Column(
        children: [
          Container(
            width: 72, height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _kPrimary.withAlpha(15),
              border: Border.all(color: _kPrimary.withAlpha(50), width: 1.5),
            ),
            child: Icon(Icons.assignment_outlined,
                size: 34, color: _kTextMedium.withAlpha(160)),
          ),
          const SizedBox(height: 18),
          const Text(
            'Aucun audit pour le moment',
            style: TextStyle(
              color:      _kTextDark,
              fontSize:   16,
              fontWeight: FontWeight.w800,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'Démarrez votre premier audit pour\nsuivre vos progrès ici.',
            style: TextStyle(
              color:    _kTextMedium.withAlpha(200),
              fontSize: 13,
              height:   1.5,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Bottom sheet "Voir détails"
// ══════════════════════════════════════════════════════════════════════════════

class _DetailSheet extends StatelessWidget {
  final HistoryItem item;
  const _DetailSheet({required this.item});

  @override
  Widget build(BuildContext context) {
    final pct   = displayPercentFromHistoryScore(item.score);
    final color = _scoreColor(pct);
    final compl = item.completionPct;

    return Container(
      margin: const EdgeInsets.only(top: 60),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 40, height: 4,
            decoration: BoxDecoration(
              color: _kCardBorder,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 20),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Site + date
                Text(
                  item.siteName ?? 'Site inconnu',
                  style: const TextStyle(
                    color:      _kTextDark,
                    fontSize:   18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _formatDate(item.createdAt),
                  style: TextStyle(
                    color:    _kTextMedium.withAlpha(180),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 20),

                // Stats
                Row(
                  children: [
                    _SheetStat(
                      icon:  Icons.auto_graph_rounded,
                      label: 'Score',
                      value: '${pct.round()}%',
                      color: color,
                    ),
                    const SizedBox(width: 10),
                    _SheetStat(
                      icon:  Icons.checklist_rounded,
                      label: 'Complétion',
                      value: '${compl.round()}%',
                      color: _kPrimary,
                    ),
                    const SizedBox(width: 10),
                    _SheetStat(
                      icon:  Icons.star_rounded,
                      label: 'Niveau',
                      value: _scoreLabel(context, pct),
                      color: color,
                    ),
                  ],
                ),

                const SizedBox(height: 24),
                SizedBox(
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
                const SizedBox(height: 8),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Reusable small widgets
// ══════════════════════════════════════════════════════════════════════════════

class _SectionTitle extends StatelessWidget {
  final IconData icon;
  final String   title;

  const _SectionTitle({required this.icon, required this.title});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 28, height: 28,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _kPrimary.withAlpha(18),
            border: Border.all(color: _kPrimary.withAlpha(50)),
          ),
          child: Icon(icon, size: 13, color: _kPrimary),
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            color:        _kTextDark,
            fontSize:     14,
            fontWeight:   FontWeight.w800,
            letterSpacing: -0.2,
          ),
        ),
      ],
    );
  }
}

class _KpiCard extends StatelessWidget {
  final IconData icon;
  final String   label;
  final String   value;
  final Color    color;

  const _KpiCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
        decoration: BoxDecoration(
          color:        Colors.white,
          borderRadius: BorderRadius.circular(16),
          border:       Border.all(color: _kCardBorder),
          boxShadow: [
            BoxShadow(
              color:      Colors.black.withAlpha(8),
              blurRadius: 6,
              offset:     const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              width: 36, height: 36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withAlpha(22),
                border: Border.all(color: color.withAlpha(60)),
              ),
              child: Icon(icon, color: color, size: 17),
            ),
            const SizedBox(height: 10),
            Text(
              value,
              style: TextStyle(
                color:        color,
                fontSize:     18,
                fontWeight:   FontWeight.w900,
                height:       1.0,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: const TextStyle(
                color:    _kTextMedium,
                fontSize: 10,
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

class _StatusChip extends StatelessWidget {
  final String label;
  final Color  color;

  const _StatusChip({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color:        color.withAlpha(22),
        borderRadius: BorderRadius.circular(20),
        border:       Border.all(color: color.withAlpha(80)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6, height: 6,
            decoration:
                BoxDecoration(shape: BoxShape.circle, color: color),
          ),
          const SizedBox(width: 4),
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

class _ActionCard extends StatelessWidget {
  final IconData     icon;
  final String       label;
  final Color        color;
  final VoidCallback onTap;

  const _ActionCard({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 18),
        decoration: BoxDecoration(
          color:        Colors.white,
          borderRadius: BorderRadius.circular(16),
          border:       Border.all(color: color.withAlpha(60)),
          boxShadow: [
            BoxShadow(
              color:      color.withAlpha(15),
              blurRadius: 10,
              offset:     const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              width: 46, height: 46,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withAlpha(20),
                border: Border.all(color: color.withAlpha(60)),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(height: 10),
            Text(
              label,
              style: TextStyle(
                color:      color,
                fontSize:   13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniHistoryCard extends StatelessWidget {
  final HistoryItem item;
  const _MiniHistoryCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final pct = displayPercentFromHistoryScore(item.score);
    final color = _scoreColor(pct);
    final level = getLevel(pct);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color:        Colors.white,
        borderRadius: BorderRadius.circular(14),
        border:       Border.all(color: _kCardBorder),
        boxShadow: [
          BoxShadow(
            color:      Colors.black.withAlpha(7),
            blurRadius: 6,
            offset:     const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          // Score circle mini
          _MiniScoreCircle(displayPct: pct, color: color),
          const SizedBox(width: 12),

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
                    fontSize:   13,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  _formatDate(item.createdAt),
                  style: TextStyle(
                    color:    _kTextMedium.withAlpha(160),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),

          AuditLevelBadge(level: level),
        ],
      ),
    );
  }
}

class _MiniScoreCircle extends StatelessWidget {
  final double displayPct;
  final Color  color;
  const _MiniScoreCircle({required this.displayPct, required this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 42,
      height: 42,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: (displayPct / 100).clamp(0.0, 1.0)),
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeOut,
        builder: (_, t, __) => CustomPaint(
          painter: _CirclePainter(ratio: t, color: color),
          child: Center(
            child: Text(
              '${displayPct.round()}',
              style: TextStyle(
                color:      color,
                fontSize:   10,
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
    const stroke = 3.5;
    final cx = size.width / 2;
    final cy = size.height / 2;
    final r  = math.min(cx, cy) - stroke / 2;
    final rect = Rect.fromCircle(center: Offset(cx, cy), radius: r);

    canvas.drawArc(
      rect, 0, 2 * math.pi, false,
      Paint()
        ..color       = const Color(0xFFE0EEF8)
        ..strokeWidth = stroke
        ..style       = PaintingStyle.stroke,
    );
    if (ratio > 0) {
      canvas.drawArc(
        rect, -math.pi / 2, 2 * math.pi * ratio, false,
        Paint()
          ..color       = color
          ..strokeWidth = stroke
          ..style       = PaintingStyle.stroke
          ..strokeCap   = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_CirclePainter o) =>
      o.ratio != ratio || o.color != color;
}

class _IconBtn extends StatelessWidget {
  final IconData     icon;
  final VoidCallback onTap;
  final Color?       color;
  final String?      tooltip;

  const _IconBtn({
    required this.icon,
    required this.onTap,
    this.color,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final c = color ?? _kTextDark;
    return Tooltip(
      message: tooltip ?? '',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 40, height: 40,
          decoration: BoxDecoration(
            color:        Colors.white,
            borderRadius: BorderRadius.circular(12),
            border:       Border.all(color: _kCardBorder),
            boxShadow: [
              BoxShadow(
                color:      _kPrimary.withAlpha(10),
                blurRadius: 6,
                offset:     const Offset(0, 2),
              ),
            ],
          ),
          child: Icon(icon, size: 17, color: c),
        ),
      ),
    );
  }
}

class _FilledBtn extends StatelessWidget {
  final String       label;
  final IconData     icon;
  final Color        color;
  final VoidCallback onPressed;

  const _FilledBtn({
    required this.label,
    required this.icon,
    required this.color,
    required this.onPressed,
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
          foregroundColor: Colors.white,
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
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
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

class _SheetStat extends StatelessWidget {
  final IconData icon;
  final String   label;
  final String   value;
  final Color    color;

  const _SheetStat({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(
          color:        color.withAlpha(14),
          borderRadius: BorderRadius.circular(12),
          border:       Border.all(color: color.withAlpha(50)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(height: 5),
            Text(
              value,
              style: TextStyle(
                color:      color,
                fontSize:   13,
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

// ══════════════════════════════════════════════════════════════════════════════
// Loading / Error / Overlay
// ══════════════════════════════════════════════════════════════════════════════

class _LoadingView extends StatelessWidget {
  const _LoadingView();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(
            color:       _kPrimary,
            strokeWidth: 3,
          ),
          SizedBox(height: 16),
          Text(
            'Chargement du profil…',
            style: TextStyle(
              color:    _kTextMedium,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String       message;
  final VoidCallback onRetry;

  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 68, height: 68,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _kRed.withAlpha(18),
                border: Border.all(color: _kRed.withAlpha(80)),
              ),
              child: const Icon(Icons.wifi_off_rounded,
                  size: 32, color: _kRed),
            ),
            const SizedBox(height: 18),
            const Text(
              'Impossible de charger les données',
              style: TextStyle(
                color:      _kTextDark,
                fontSize:   15,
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
            const SizedBox(height: 22),
            SizedBox(
              height: 46,
              child: ElevatedButton.icon(
                onPressed: onRetry,
                icon:  const Icon(Icons.refresh_rounded, size: 17),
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
                  padding: const EdgeInsets.symmetric(horizontal: 24),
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

class _LoadingOverlay extends StatelessWidget {
  const _LoadingOverlay();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black.withAlpha(50),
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
                  color: _kPrimary, strokeWidth: 3),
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
