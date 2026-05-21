import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:evaluation_app_flutter/l10n/app_localizations.dart';

import '../models/company_site_entry.dart';
import '../services/question_service.dart';
import 'audit_axes_screen.dart';
import 'audit_history_screen.dart';

// ── Palette (cohérent avec login_screen) ──────────────────────────────────────
const _kPrimary    = Color(0xFF2D7DD2);
const _kAccent     = Color(0xFF5BA3D9);
const _kBg1        = Color(0xFFEAF2FB);
const _kBg2        = Color(0xFFF5F9FF);
const _kBg3        = Color(0xFFDDEDF8);
const _kTextDark   = Color(0xFF1A2B42);
const _kTextMedium = Color(0xFF4A6080);
const _kCardBorder = Color(0xFFD0E3F5);

const _kPrefKeyAuditor = 'audit_start_auditor_name';

// ══════════════════════════════════════════════════════════════════════════════
// AuditStartScreen
// ══════════════════════════════════════════════════════════════════════════════

class AuditStartScreen extends StatefulWidget {
  /// Username transmis depuis LoginScreen (peut être null si non connecté).
  final String? username;

  const AuditStartScreen({super.key, this.username});

  @override
  State<AuditStartScreen> createState() => _AuditStartScreenState();
}

class _AuditStartScreenState extends State<AuditStartScreen>
    with SingleTickerProviderStateMixin {
  final _service           = QuestionService();
  final _auditorController = TextEditingController();
  final _formKey           = GlobalKey<FormState>();

  // ── Données ───────────────────────────────────────────────────────────────
  List<String> _companies    = [];
  List<CompanySiteEntry> _siteEntries = [];
  String?      _selectedCompany;
  String?      _selectedSite;
  String?      _selectedEntity;

  // ── États ─────────────────────────────────────────────────────────────────
  bool    _loadingCompanies = true;
  bool    _loadingSites     = false;
  bool    _loadingHistory   = false;
  String? _companiesError;

  // ── Animation fade-in ─────────────────────────────────────────────────────
  late final AnimationController _fadeCtrl;
  late final Animation<double>   _fadeAnim;
  late final Animation<Offset>   _slideAnim;

  @override
  void initState() {
    super.initState();

    _fadeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnim = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.05),
      end:   Offset.zero,
    ).animate(_fadeAnim);

    _fadeCtrl.forward();
    _initAuditorName();
    _loadCompanies();
  }

  @override
  void dispose() {
    _auditorController.dispose();
    _fadeCtrl.dispose();
    super.dispose();
  }

  // ── Initialisation ────────────────────────────────────────────────────────

  Future<void> _initAuditorName() async {
    // Priorité 1 : username passé depuis Login
    if (widget.username != null && widget.username!.isNotEmpty) {
      _auditorController.text = widget.username!;
      return;
    }
    // Priorité 2 : valeur sauvegardée en local
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_kPrefKeyAuditor) ?? '';
    if (mounted && saved.isNotEmpty) {
      _auditorController.text = saved;
    }
  }

  Future<void> _saveAuditorName(String name) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kPrefKeyAuditor, name);
  }

  Future<void> _loadCompanies() async {
    setState(() {
      _loadingCompanies = true;
      _companiesError   = null;
    });
    try {
      final list = await _service.getCompanies();
      if (!mounted) return;
      setState(() {
        _companies        = list;
        _loadingCompanies = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _companiesError   = e.toString().replaceFirst('Exception: ', '');
        _loadingCompanies = false;
      });
    }
  }

  List<String> get _distinctSites {
    final s = _siteEntries.map((e) => e.site).toSet().toList()..sort();
    return s;
  }

  List<String> _entitiesForSite(String? site) {
    if (site == null || site.isEmpty) return [];
    return _siteEntries
        .where((e) => e.site == site)
        .map((e) => e.entity)
        .whereType<String>()
        .where((x) => x.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
  }

  Future<void> _onCompanySelected(String? company) async {
    setState(() {
      _selectedCompany = company;
      _selectedSite    = null;
      _selectedEntity  = null;
      _siteEntries     = [];
    });
    if (company == null) return;

    debugPrint('[ENTITY] selected company: $company');

    setState(() => _loadingSites = true);
    try {
      final list = await _service.getSites(company);
      if (!mounted) return;
      setState(() {
        _siteEntries    = list;
        _loadingSites   = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingSites = false);
    }
  }

  void _onSiteChanged(String? site) {
    setState(() {
      _selectedSite   = site;
      _selectedEntity = null;
    });
    if (site != null) {
      final n = _entitiesForSite(site).length;
      debugPrint('[ENTITY] selected site: $site');
      debugPrint('[ENTITY] entities found: $n');
    }
  }

  // ── Validation commune ────────────────────────────────────────────────────

  bool _validate() {
    if (!(_formKey.currentState?.validate() ?? false)) return false;
    if (_selectedCompany == null) {
      _showSnack('Veuillez sélectionner une société.');
      return false;
    }
    final loc = AppLocalizations.of(context)!;
    final entities = _entitiesForSite(_selectedSite);
    if (entities.isNotEmpty &&
        (_selectedEntity == null || _selectedEntity!.isEmpty)) {
      _showSnack(loc.selectEntityRequired);
      return false;
    }
    return true;
  }

  // ── Nouveau audit ─────────────────────────────────────────────────────────

  void _startNewAudit() {
    if (!_validate()) return;
    final auditor  = _auditorController.text.trim();
    final siteName = _selectedSite ?? _selectedCompany!;
    final entityForAudit = _entitiesForSite(_selectedSite);
    final entityName =
        entityForAudit.isNotEmpty ? _selectedEntity : null;
    _saveAuditorName(auditor);

    Navigator.push(
      context,
      _fadeRoute(
        AuditAxesScreen(
          username:   auditor,
          siteName:   siteName,
          entityName: entityName,
        ),
      ),
    );
  }

  // ── Continuer un audit ────────────────────────────────────────────────────

  Future<void> _continueAudit() async {
    if (!_validate()) return;
    final auditor = _auditorController.text.trim();
    _saveAuditorName(auditor);

    setState(() => _loadingHistory = true);
    try {
      final history = await _service
          .getAuditHistoryByCompany(_selectedCompany!);
      if (!mounted) return;
      setState(() => _loadingHistory = false);

      if (history.isEmpty) {
        _showSnack('Aucun audit trouvé pour cette société.');
        return;
      }

      await Navigator.push(
        context,
        _fadeRoute(
          AuditHistoryScreen(
            auditorName:  auditor,
            companyName:  _selectedCompany!,
            history:      history,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingHistory = false);
      _showSnack(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: const Color(0xFF1A2B42),
      ),
    );
  }

  PageRoute<T> _fadeRoute<T>(Widget page) => PageRouteBuilder<T>(
        pageBuilder: (_, __, ___) => page,
        transitionsBuilder: (_, anim, __, child) =>
            FadeTransition(opacity: anim, child: child),
        transitionDuration: const Duration(milliseconds: 350),
      );

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg1,
      body: Stack(
        children: [
          // Fond dégradé
          _GradientBg(),

          // Orbes décoratives
          const Positioned(top: -80, right: -80,
              child: _GlowOrb(color: _kPrimary, size: 300)),
          const Positioned(bottom: -70, left: -70,
              child: _GlowOrb(color: _kAccent, size: 240)),

          // Contenu
          SafeArea(
            child: FadeTransition(
              opacity: _fadeAnim,
              child: SlideTransition(
                position: _slideAnim,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 48),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ── Back + titre ─────────────────────────────────
                      _buildHeader(),
                      const SizedBox(height: 32),

                      // ── Carte formulaire ─────────────────────────────
                      _buildFormCard(),
                      const SizedBox(height: 24),

                      // ── Boutons actions ──────────────────────────────
                      _buildActionButtons(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Header ────────────────────────────────────────────────────────────────

  Widget _buildHeader() {
    final loc = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Bouton retour
        GestureDetector(
          onTap: () => Navigator.maybePop(context),
          child: Container(
            width: 42, height: 42,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _kCardBorder),
              boxShadow: [
                BoxShadow(
                  color: _kPrimary.withAlpha(20),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: const Icon(
              Icons.arrow_back_ios_new_rounded,
              size: 18,
              color: _kTextDark,
            ),
          ),
        ),
        const SizedBox(height: 20),

        // Badge
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: _kPrimary.withAlpha(20),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _kPrimary.withAlpha(80)),
          ),
          child: const Text(
            'JESA Evaluation',
            style: TextStyle(
              color: _kPrimary,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
            ),
          ),
        ),
        const SizedBox(height: 12),

        Text(
          loc.auditStartHeadline,
          style: const TextStyle(
            color:       _kTextDark,
            fontSize:    34,
            fontWeight:  FontWeight.w900,
            letterSpacing: -0.8,
            height: 1.1,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          loc.auditStartSubtitle,
          style: TextStyle(
            color:    _kTextMedium.withAlpha(200),
            fontSize: 14,
            height:   1.45,
          ),
        ),
      ],
    );
  }

  // ── Carte formulaire ──────────────────────────────────────────────────────

  Widget _buildFormCard() {
    final loc = AppLocalizations.of(context)!;
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          decoration: BoxDecoration(
            color:        Colors.white.withAlpha(230),
            borderRadius: BorderRadius.circular(28),
            border:       Border.all(color: _kCardBorder),
            boxShadow: [
              BoxShadow(
                color:      _kPrimary.withAlpha(18),
                blurRadius: 32,
                offset:     const Offset(0, 12),
              ),
            ],
          ),
          padding: const EdgeInsets.fromLTRB(24, 26, 24, 28),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Champ nom auditeur ─────────────────────────────
                _FieldLabel(
                  icon:  Icons.person_rounded,
                  label: loc.fieldAuditorName,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _auditorController,
                  textCapitalization: TextCapitalization.words,
                  style: const TextStyle(
                    color:      _kTextDark,
                    fontSize:   15,
                    fontWeight: FontWeight.w500,
                  ),
                  decoration: _inputDeco(
                    hint: loc.fieldAuditorHint,
                    icon: Icons.badge_rounded,
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return loc.fieldAuditorRequired;
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 20),

                // ── Dropdown société ───────────────────────────────
                _FieldLabel(
                  icon:  Icons.business_rounded,
                  label: loc.fieldCompany,
                ),
                const SizedBox(height: 8),
                _buildCompanyDropdown(),
                const SizedBox(height: 20),

                // ── Dropdown site (conditionnel) ───────────────────
                if (_selectedCompany != null) ...[
                  _FieldLabel(
                    icon:  Icons.location_on_rounded,
                    label: loc.fieldSite,
                  ),
                  const SizedBox(height: 8),
                  _buildSiteDropdown(),
                  if (_selectedSite != null &&
                      _entitiesForSite(_selectedSite).isNotEmpty) ...[
                    const SizedBox(height: 20),
                    _FieldLabel(
                      icon:  Icons.business_rounded,
                      label: loc.fieldEntity,
                    ),
                    const SizedBox(height: 8),
                    _buildEntityDropdown(),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCompanyDropdown() {
    final loc = AppLocalizations.of(context)!;
    if (_loadingCompanies) {
      return _DropdownSkeleton(label: loc.loadingCompanies);
    }
    if (_companiesError != null) {
      return _ErrorRetry(
        message: _companiesError!,
        onRetry:  _loadCompanies,
      );
    }
    if (_companies.isEmpty) {
      return _DropdownSkeleton(label: loc.noCompanyAvailable);
    }

    return _StyledDropdown<String>(
      value:       _selectedCompany,
      hint:        loc.hintSelectCompany,
      icon:        Icons.business_rounded,
      items:       _companies,
      onChanged:   _onCompanySelected,
    );
  }

  Widget _buildSiteDropdown() {
    final loc = AppLocalizations.of(context)!;
    if (_loadingSites) {
      return _DropdownSkeleton(label: loc.loadingSites);
    }
    if (_distinctSites.isEmpty) {
      return _DropdownSkeleton(label: loc.noSitesForCompany);
    }

    return _StyledDropdown<String>(
      value:     _selectedSite,
      hint:      loc.hintSelectSiteOptional,
      icon:      Icons.place_rounded,
      items:     _distinctSites,
      onChanged: _onSiteChanged,
    );
  }

  Widget _buildEntityDropdown() {
    final loc = AppLocalizations.of(context)!;
    final items = _entitiesForSite(_selectedSite);
    if (items.isEmpty) return const SizedBox.shrink();

    return _StyledDropdown<String>(
      value:     _selectedEntity,
      hint:      loc.hintSelectEntity,
      icon:      Icons.domain_rounded,
      items:     items,
      onChanged: (v) => setState(() => _selectedEntity = v),
    );
  }

  // ── Boutons ───────────────────────────────────────────────────────────────

  Widget _buildActionButtons() {
    final loc = AppLocalizations.of(context)!;
    return Column(
      children: [
        // ── Nouveau audit ────────────────────────────────────────
        _GradientButton(
          label:   loc.buttonNewAudit,
          icon:    Icons.add_circle_outline_rounded,
          loading: false,
          onTap:   _startNewAudit,
        ),
        const SizedBox(height: 14),

        // ── Continuer un audit ───────────────────────────────────
        _OutlineButton(
          label:   loc.buttonContinueAudit,
          icon:    Icons.history_rounded,
          loading: _loadingHistory,
          onTap:   _loadingHistory ? null : _continueAudit,
        ),
      ],
    );
  }

  // ── InputDecoration helper ────────────────────────────────────────────────

  InputDecoration _inputDeco({required String hint, required IconData icon}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: _kTextMedium.withAlpha(120), fontSize: 14),
      prefixIcon: Icon(icon, color: _kTextMedium, size: 20),
      filled: true,
      fillColor: _kBg2,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: _kCardBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: _kPrimary, width: 1.8),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Colors.red),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Colors.red, width: 1.8),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Widgets partagés
// ══════════════════════════════════════════════════════════════════════════════

class _FieldLabel extends StatelessWidget {
  final IconData icon;
  final String   label;
  const _FieldLabel({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 14, color: _kPrimary),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            color:      _kTextDark,
            fontSize:   13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _StyledDropdown<T> extends StatelessWidget {
  final T?             value;
  final String         hint;
  final IconData       icon;
  final List<T>        items;
  final ValueChanged<T?> onChanged;

  const _StyledDropdown({
    required this.value,
    required this.hint,
    required this.icon,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color:        _kBg2,
        borderRadius: BorderRadius.circular(16),
        border:       Border.all(color: _kCardBorder),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value:        value,
          isExpanded:   true,
          icon: const Icon(Icons.keyboard_arrow_down_rounded,
              color: _kTextMedium),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          borderRadius: BorderRadius.circular(16),
          hint: Row(
            children: [
              Icon(icon, size: 18, color: _kTextMedium.withAlpha(150)),
              const SizedBox(width: 10),
              Text(
                hint,
                style: TextStyle(
                  color:    _kTextMedium.withAlpha(160),
                  fontSize: 14,
                ),
              ),
            ],
          ),
          items: items.map((item) {
            return DropdownMenuItem<T>(
              value: item,
              child: Text(
                item.toString(),
                style: const TextStyle(
                  color:      _kTextDark,
                  fontSize:   14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            );
          }).toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _DropdownSkeleton extends StatelessWidget {
  final String label;
  const _DropdownSkeleton({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 52,
      decoration: BoxDecoration(
        color:        _kBg2,
        borderRadius: BorderRadius.circular(16),
        border:       Border.all(color: _kCardBorder),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          const SizedBox(
            width:  16,
            height: 16,
            child:  CircularProgressIndicator(
              strokeWidth: 2,
              color:       _kPrimary,
            ),
          ),
          const SizedBox(width: 12),
          Text(
            label,
            style: TextStyle(
              color:    _kTextMedium.withAlpha(160),
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorRetry extends StatelessWidget {
  final String       message;
  final VoidCallback onRetry;
  const _ErrorRetry({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color:        Colors.red.withAlpha(12),
        borderRadius: BorderRadius.circular(16),
        border:       Border.all(color: Colors.red.withAlpha(60)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, color: Colors.red, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: Colors.red, fontSize: 13),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            child: Text(loc.retry,
                style: const TextStyle(color: _kPrimary, fontSize: 12)),
          ),
        ],
      ),
    );
  }
}

class _GradientButton extends StatelessWidget {
  final String       label;
  final IconData     icon;
  final bool         loading;
  final VoidCallback onTap;

  const _GradientButton({
    required this.label,
    required this.icon,
    required this.loading,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: loading ? null : onTap,
      child: AnimatedOpacity(
        opacity:  loading ? 0.7 : 1.0,
        duration: const Duration(milliseconds: 200),
        child: Container(
          height: 58,
          width:  double.infinity,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF2370C0), Color(0xFF2D7DD2), Color(0xFF5BA3D9)],
              stops:  [0.0, 0.5, 1.0],
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color:      _kPrimary.withAlpha(90),
                blurRadius: 18,
                offset:     const Offset(0, 7),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: loading
                ? const [
                    SizedBox(
                      width: 20, height: 20,
                      child: CircularProgressIndicator(
                        color:       Colors.white,
                        strokeWidth: 2.5,
                      ),
                    ),
                  ]
                : [
                    Icon(icon, color: Colors.white, size: 20),
                    const SizedBox(width: 10),
                    Text(
                      label,
                      style: const TextStyle(
                        color:      Colors.white,
                        fontSize:   16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ],
          ),
        ),
      ),
    );
  }
}

class _OutlineButton extends StatelessWidget {
  final String        label;
  final IconData      icon;
  final bool          loading;
  final VoidCallback? onTap;

  const _OutlineButton({
    required this.label,
    required this.icon,
    required this.loading,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedOpacity(
        opacity:  loading ? 0.65 : 1.0,
        duration: const Duration(milliseconds: 200),
        child: Container(
          height: 58,
          width:  double.infinity,
          decoration: BoxDecoration(
            color:        Colors.white,
            borderRadius: BorderRadius.circular(20),
            border:       Border.all(color: _kPrimary.withAlpha(160), width: 1.5),
            boxShadow: [
              BoxShadow(
                color:      _kPrimary.withAlpha(15),
                blurRadius: 10,
                offset:     const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: loading
                ? const [
                    SizedBox(
                      width: 20, height: 20,
                      child: CircularProgressIndicator(
                        color:       _kPrimary,
                        strokeWidth: 2.5,
                      ),
                    ),
                  ]
                : [
                    Icon(icon, color: _kPrimary, size: 20),
                    const SizedBox(width: 10),
                    Text(
                      label,
                      style: const TextStyle(
                        color:      _kPrimary,
                        fontSize:   16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
          ),
        ),
      ),
    );
  }
}

class _GradientBg extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin:  Alignment.topLeft,
          end:    Alignment.bottomRight,
          stops:  [0.0, 0.55, 1.0],
          colors: [_kBg1, _kBg2, _kBg3],
        ),
      ),
    );
  }
}

class _GlowOrb extends StatelessWidget {
  final Color  color;
  final double size;
  const _GlowOrb({required this.color, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size, height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color.withAlpha(45), Colors.transparent],
        ),
      ),
    );
  }
}
