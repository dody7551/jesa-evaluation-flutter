import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

import 'package:evaluation_app_flutter/l10n/app_localizations.dart';

import '../services/biometrics_service.dart';
import '../widgets/language_switcher_bar.dart';
import 'audit_start_screen.dart';

// ── Palette ────────────────────────────────────────────────────────────────────
const _kPrimary = Color(0xFF2D7DD2); // soft medium blue
const _kAccent  = Color(0xFF5BA3D9); // lighter blue
const _kBlue    = Color(0xFF2D7DD2); // alias for compat
const _kRed     = Color(0xFFD95F5F); // soft red
const _kBg1     = Color(0xFFEAF2FB); // very light blue
const _kBg2     = Color(0xFFF5F9FF); // near-white blue
const _kBg3     = Color(0xFFDDEDF8); // light blue-grey
// Legacy aliases kept for halo/glow reuse
const _kPurple  = Color(0xFF2D7DD2);
const _kViolet  = Color(0xFF5BA3D9);
const _kCyan    = Color(0xFF26A9D0);

// ─────────────────────────────────────────────────────────────────────────────

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with TickerProviderStateMixin {
  final _formKey            = GlobalKey<FormState>();
  final _usernameController = TextEditingController();

  // Animations staggerées
  late final AnimationController _masterCtrl;
  late final Animation<double>   _logoAnim;
  late final Animation<double>   _headAnim;
  late final Animation<double>   _cardAnim;

  // Rotation du halo
  late final AnimationController _haloCtrl;

  // Biométrie
  bool _bioReady       = false; // device supporte ET session sauvée
  bool _bioLoading     = true;  // vérification en cours au démarrage
  bool _bioAuthRunning = false; // prompt système ouvert

  @override
  void initState() {
    super.initState();

    _masterCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _logoAnim = CurvedAnimation(
      parent: _masterCtrl,
      curve: const Interval(0.0, 0.5, curve: Curves.easeOutBack),
    );
    _headAnim = CurvedAnimation(
      parent: _masterCtrl,
      curve: const Interval(0.25, 0.7, curve: Curves.easeOut),
    );
    _cardAnim = CurvedAnimation(
      parent: _masterCtrl,
      curve: const Interval(0.45, 1.0, curve: Curves.easeOut),
    );

    _haloCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat();

    _masterCtrl.forward();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      debugPrint('[I18N] screen translated -> LoginScreen');
    });

    // Vérifier si l'authentification biométrique est disponible
    _checkBiometrics();
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _masterCtrl.dispose();
    _haloCtrl.dispose();
    super.dispose();
  }

  // ── Biométrie ─────────────────────────────────────────────────────────────

  Future<void> _checkBiometrics() async {
    final ready = await BiometricsService.isBiometricsReady();
    if (!mounted) return;
    setState(() {
      _bioReady   = ready;
      _bioLoading = false;
    });
    // Auto-déclencher uniquement si prêt
    if (ready) _triggerBiometrics();
  }

  Future<void> _triggerBiometrics() async {
    if (_bioAuthRunning) return;
    setState(() => _bioAuthRunning = true);

    final success = await BiometricsService.authenticate();
    if (!mounted) return;
    setState(() => _bioAuthRunning = false);

    if (success) {
      final username = await BiometricsService.savedUsername();
      if (!mounted) return;
      if (username != null && username.isNotEmpty) {
        _navigateTo(username);
      }
    }
    // En cas d'échec → rester sur l'écran de login normal (rien à faire)
  }

  // ── Logique de connexion locale ────────────────────────────────────────────

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;

    final username = _usernameController.text.trim();
    debugPrint('Auditeur connecté: $username');

    // Sauvegarder la session pour les prochaines ouvertures biométriques
    final deviceSupported = await BiometricsService.isDeviceSupported();
    if (deviceSupported) {
      await BiometricsService.saveSession(username);
    }

    if (!mounted) return;
    _navigateTo(username);
  }

  void _navigateTo(String username) {
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => AuditStartScreen(username: username),
        transitionsBuilder: (_, anim, __, child) =>
            FadeTransition(opacity: anim, child: child),
        transitionDuration: const Duration(milliseconds: 400),
      ),
    );
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg1,
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          // ── Fond dégradé full-screen ──────────────────────────────
          const _GradientBackground(),

          // ── Particules décoratives ────────────────────────────────
          const Positioned(top: -110, right: -110,
              child: _GlowOrb(color: _kPurple, size: 340)),
          const Positioned(bottom: -90, left: -90,
              child: _GlowOrb(color: _kCyan, size: 280)),
          Positioned(top: 160, left: -60,
              child: _GlowOrb(color: _kViolet.withAlpha(60), size: 200)),

          // ── Contenu ───────────────────────────────────────────────
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                    horizontal: 28, vertical: 32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Logo
                    FadeTransition(
                      opacity: _logoAnim,
                      child: ScaleTransition(
                        scale: _logoAnim,
                        child: _LogoSection(haloCtrl: _haloCtrl),
                      ),
                    ),

                    const SizedBox(height: 32),

                    // Titre
                    FadeTransition(
                      opacity: _headAnim,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, 0.3),
                          end: Offset.zero,
                        ).animate(_headAnim),
                        child: const _HeadlineSection(),
                      ),
                    ),

                    const SizedBox(height: 40),

                    // Carte formulaire
                    FadeTransition(
                      opacity: _cardAnim,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, 0.4),
                          end: Offset.zero,
                        ).animate(_cardAnim),
                        child: _FormCard(
                          formKey:    _formKey,
                          controller: _usernameController,
                          onLogin:    () => _login(),
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // ── Section biométrie ─────────────────────────────────
                    FadeTransition(
                      opacity: _cardAnim,
                      child: _BioSection(
                        loading:    _bioLoading,
                        ready:      _bioReady,
                        running:    _bioAuthRunning,
                        onTrigger:  _triggerBiometrics,
                      ),
                    ),

                    const SizedBox(height: 24),

                    // Langue (fr / en)
                    FadeTransition(
                      opacity: _cardAnim,
                      child: const LanguageSwitcherBar(),
                    ),

                    const SizedBox(height: 20),

                    // Pied de page
                    FadeTransition(
                      opacity: _cardAnim,
                      child:                     Text(
                      'JESA Evaluation © 2025',
                      style: TextStyle(
                        color: const Color(0xFF1A2B42).withAlpha(80),
                        fontSize: 11,
                        letterSpacing: 1.0,
                      ),
                    ),
                    ),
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

// ══════════════════════════════════════════════════════════════════════════════
// Section Logo
// ══════════════════════════════════════════════════════════════════════════════

class _LogoSection extends StatefulWidget {
  final AnimationController haloCtrl;
  const _LogoSection({required this.haloCtrl});

  @override
  State<_LogoSection> createState() => _LogoSectionState();
}

class _LogoSectionState extends State<_LogoSection>
    with TickerProviderStateMixin {
  // ── Float : légère lévitation verticale ──────────────────────────────────
  late final AnimationController _floatCtrl;
  late final Animation<double>   _floatAnim;

  // ── Breathing : pulsation douce du logo ──────────────────────────────────
  late final AnimationController _breathCtrl;
  late final Animation<double>   _breathAnim;

  @override
  void initState() {
    super.initState();

    _floatCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3000),
    )..repeat(reverse: true);

    _floatAnim = Tween<double>(begin: -7.0, end: 7.0).animate(
      CurvedAnimation(parent: _floatCtrl, curve: Curves.easeInOut),
    );

    _breathCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);

    _breathAnim = Tween<double>(begin: 0.96, end: 1.04).animate(
      CurvedAnimation(parent: _breathCtrl, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _floatCtrl.dispose();
    _breathCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _floatAnim,
      builder: (_, child) => Transform.translate(
        offset: Offset(0, _floatAnim.value),
        child: child,
      ),
      child: SizedBox(
        width: 160,
        height: 160,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Halo rotatif externe
            AnimatedBuilder(
              animation: widget.haloCtrl,
              builder: (_, __) => Transform.rotate(
                angle: widget.haloCtrl.value * 2 * math.pi,
                child: Container(
                  width: 148,
                  height: 148,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: SweepGradient(
                      colors: [
                        _kPurple.withAlpha(0),
                        _kPurple.withAlpha(90),
                        _kBlue.withAlpha(110),
                        _kCyan.withAlpha(60),
                        _kPurple.withAlpha(0),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Halo rotatif interne (sens inverse)
            AnimatedBuilder(
              animation: widget.haloCtrl,
              builder: (_, __) => Transform.rotate(
                angle: -widget.haloCtrl.value * 2 * math.pi * 0.7,
                child: Container(
                  width: 132,
                  height: 132,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: SweepGradient(
                      colors: [
                        _kCyan.withAlpha(0),
                        _kCyan.withAlpha(70),
                        _kPurple.withAlpha(50),
                        _kCyan.withAlpha(0),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Glow diffus animé (pulse avec breathing)
            AnimatedBuilder(
              animation: _breathAnim,
              builder: (_, __) => Container(
                width: 120 * _breathAnim.value,
                height: 120 * _breathAnim.value,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: _kPrimary.withAlpha(
                          (60 + 40 * (_breathAnim.value - 0.96) / 0.08)
                              .round()),
                      blurRadius: 30 + 8 * (_breathAnim.value - 0.96) / 0.08,
                      spreadRadius: 4,
                    ),
                    BoxShadow(
                      color: _kAccent.withAlpha(50),
                      blurRadius: 40,
                      spreadRadius: 2,
                    ),
                  ],
                ),
              ),
            ),

            // Fond glassmorphique — scale avec breathing
            AnimatedBuilder(
              animation: _breathAnim,
              builder: (_, child) => Transform.scale(
                scale: _breathAnim.value,
                child: child,
              ),
              child: ClipOval(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                  child: Container(
                    width: 116,
                    height: 116,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Colors.white.withAlpha(200),
                          const Color(0xFFEAF3FB).withAlpha(220),
                        ],
                      ),
                      border: Border.all(
                        color: _kPrimary.withAlpha(60),
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // Logo image — scale avec breathing
            AnimatedBuilder(
              animation: _breathAnim,
              builder: (_, child) => Transform.scale(
                scale: _breathAnim.value,
                child: child,
              ),
              child: ClipOval(
                child: Image.asset(
                  'assets/images/logo.png',
                  width: 100,
                  height: 100,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    width: 100,
                    height: 100,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [Color(0xFF2370C0), Color(0xFF5BA3D9)],
                      ),
                    ),
                    child: const Icon(
                      Icons.business_center_rounded,
                      size: 46,
                      color: Colors.white,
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
// Section Titre
// ══════════════════════════════════════════════════════════════════════════════

class _HeadlineSection extends StatelessWidget {
  const _HeadlineSection();

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    return Column(
      children: [
        // Badge app name
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
          decoration: BoxDecoration(
            color: _kPrimary.withAlpha(20),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _kPrimary.withAlpha(80)),
          ),
          child: const Text(
            'JESA Evaluation',
            style: TextStyle(
              color: _kPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.5,
            ),
          ),
        ),

        const SizedBox(height: 14),

        Text(
          loc.loginWelcome,
          style: const TextStyle(
            color: Color(0xFF1A2B42),
            fontSize: 38,
            fontWeight: FontWeight.w900,
            letterSpacing: -1.0,
            height: 1.1,
          ),
        ),

        const SizedBox(height: 10),

        Text(
          loc.loginSubtitle,
          style: TextStyle(
            color: const Color(0xFF1A2B42).withAlpha(160),
            fontSize: 15,
            height: 1.5,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Carte Formulaire
// ══════════════════════════════════════════════════════════════════════════════

class _FormCard extends StatelessWidget {
  final GlobalKey<FormState>   formKey;
  final TextEditingController  controller;
  final VoidCallback           onLogin;

  const _FormCard({
    required this.formKey,
    required this.controller,
    required this.onLogin,
  });

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: const Color(0xFFD0E3F5),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: _kPrimary.withAlpha(25),
            blurRadius: 32,
            offset: const Offset(0, 12),
          ),
          BoxShadow(
            color: Colors.black.withAlpha(12),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(28, 30, 28, 30),
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // En-tête carte
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: _kPrimary,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.lock_open_rounded,
                      size: 18, color: Colors.white),
                ),
                const SizedBox(width: 12),
                Text(
                  loc.loginCardTitle,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1A2B42),
                    letterSpacing: -0.3,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 8),
            Text(
              loc.loginEnterCredentials,
              style: TextStyle(
                color: const Color(0xFF1A2B42).withAlpha(130),
                fontSize: 13,
              ),
            ),

            const SizedBox(height: 26),

            // Champ username
            _UsernameField(
              controller: controller,
              onSubmit: onLogin,
            ),

            const SizedBox(height: 28),

            // Bouton
            _LoginButton(onPressed: onLogin),
          ],
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Champ Nom d'utilisateur
// ══════════════════════════════════════════════════════════════════════════════

class _UsernameField extends StatefulWidget {
  final TextEditingController controller;
  final VoidCallback          onSubmit;
  const _UsernameField({required this.controller, required this.onSubmit});

  @override
  State<_UsernameField> createState() => _UsernameFieldState();
}

class _UsernameFieldState extends State<_UsernameField> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          loc.usernameLabel,
          style: TextStyle(
            color: const Color(0xFF1A2B42).withAlpha(180),
            fontSize: 13,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
          ),
        ),
        const SizedBox(height: 8),
        Focus(
          onFocusChange: (f) => setState(() => _focused = f),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              boxShadow: _focused
                  ? [
                      BoxShadow(
                        color: _kPrimary.withAlpha(50),
                        blurRadius: 12,
                        spreadRadius: 1,
                      ),
                    ]
                  : [],
            ),
            child: TextFormField(
              controller: widget.controller,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => widget.onSubmit(),
              style: const TextStyle(
                color: Color(0xFF1A2B42),
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
              decoration: InputDecoration(
                hintText: loc.usernameHint,
                hintStyle: TextStyle(color: const Color(0xFF1A2B42).withAlpha(90)),
                prefixIcon: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  child: Icon(
                    Icons.person_rounded,
                    color: _focused ? _kPrimary : const Color(0xFF1A2B42).withAlpha(100),
                    size: 20,
                  ),
                ),
                filled: true,
                fillColor: _focused ? _kPrimary.withAlpha(10) : const Color(0xFFF0F5FC),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                  borderSide: const BorderSide(
                    color: Color(0xFFCADDF0),
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                  borderSide: const BorderSide(color: _kPrimary, width: 1.8),
                ),
                errorBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                  borderSide: const BorderSide(color: _kRed),
                ),
                focusedErrorBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                  borderSide: const BorderSide(color: _kRed, width: 1.8),
                ),
                errorStyle: const TextStyle(
                  color: _kRed,
                  fontSize: 12,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 18,
                ),
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return loc.loginUsernameRequired;
                }
                return null;
              },
            ),
          ),
        ),
      ],
    );
  }
}


// ══════════════════════════════════════════════════════════════════════════════
// Bouton de connexion avec animation scale
// ══════════════════════════════════════════════════════════════════════════════

class _LoginButton extends StatefulWidget {
  final VoidCallback onPressed;
  const _LoginButton({required this.onPressed});

  @override
  State<_LoginButton> createState() => _LoginButtonState();
}

class _LoginButtonState extends State<_LoginButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _scaleCtrl;
  late final Animation<double>   _scaleAnim;

  @override
  void initState() {
    super.initState();
    _scaleCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 120),
      lowerBound: 0.0,
      upperBound: 1.0,
      value: 1.0,
    );
    _scaleAnim = Tween<double>(begin: 0.95, end: 1.0).animate(
      CurvedAnimation(parent: _scaleCtrl, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _scaleCtrl.dispose();
    super.dispose();
  }

  void _onTapDown(_) => _scaleCtrl.reverse();
  void _onTapUp(_)   => _scaleCtrl.forward();
  void _onTapCancel() => _scaleCtrl.forward();

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _scaleAnim,
      child: GestureDetector(
        onTapDown:    _onTapDown,
        onTapUp:      _onTapUp,
        onTapCancel:  _onTapCancel,
        onTap:        widget.onPressed,
        child: Container(
          height: 58,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [Color(0xFF2370C0), Color(0xFF2D7DD2), Color(0xFF5BA3D9)],
              stops: [0.0, 0.5, 1.0],
            ),
            borderRadius: BorderRadius.circular(25),
            boxShadow: [
              BoxShadow(
                color: _kPrimary.withAlpha(90),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
              BoxShadow(
                color: _kPrimary.withAlpha(40),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                AppLocalizations.of(context)!.loginSignIn,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.4,
                ),
              ),
              const SizedBox(width: 10),
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(30),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.arrow_forward_rounded,
                  color: Colors.white,
                  size: 17,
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
// Section biométrie
// ══════════════════════════════════════════════════════════════════════════════

class _BioSection extends StatelessWidget {
  final bool         loading;
  final bool         ready;
  final bool         running;
  final VoidCallback onTrigger;

  const _BioSection({
    required this.loading,
    required this.ready,
    required this.running,
    required this.onTrigger,
  });

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    // Pendant la vérification initiale
    if (loading) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: _kPrimary.withAlpha(140),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            loc.loginBiometricChecking,
            style: TextStyle(
              color:    const Color(0xFF1A2B42).withAlpha(130),
              fontSize: 13,
            ),
          ),
        ],
      );
    }

    // Device ne supporte pas la biométrie ou aucune session sauvée
    if (!ready) return const SizedBox.shrink();

    // Biométrie disponible → afficher le bouton fingerprint
    return Column(
      children: [
        // Séparateur
        Row(
          children: [
            Expanded(
              child: Divider(
                color:     const Color(0xFF1A2B42).withAlpha(40),
                thickness: 1,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                loc.loginOr,
                style: TextStyle(
                  color:    const Color(0xFF1A2B42).withAlpha(100),
                  fontSize: 13,
                ),
              ),
            ),
            Expanded(
              child: Divider(
                color:     const Color(0xFF1A2B42).withAlpha(40),
                thickness: 1,
              ),
            ),
          ],
        ),

        const SizedBox(height: 20),

        // Bouton empreinte
        GestureDetector(
          onTap: running ? null : onTrigger,
          child: AnimatedOpacity(
            opacity:  running ? 0.5 : 1.0,
            duration: const Duration(milliseconds: 200),
            child: Column(
              children: [
                // Icône avec halo
                Container(
                  width:  72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _kPrimary.withAlpha(18),
                    border: Border.all(
                      color: _kPrimary.withAlpha(100),
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color:      _kPrimary.withAlpha(50),
                        blurRadius: 16,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: running
                      ? const Padding(
                          padding: EdgeInsets.all(20),
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.white,
                          ),
                        )
                      : Icon(
                          Icons.fingerprint_rounded,
                          size:  36,
                          color: _kPrimary,
                        ),
                ),

                const SizedBox(height: 12),

                Text(
                  running
                      ? loc.loginBiometricAuthenticating
                      : loc.loginBiometricSignIn,
                  style: TextStyle(
                    color:      const Color(0xFF1A2B42).withAlpha(200),
                    fontSize:   14,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Fond dégradé
// ══════════════════════════════════════════════════════════════════════════════

class _GradientBackground extends StatelessWidget {
  const _GradientBackground();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: [0.0, 0.55, 1.0],
          colors: [_kBg1, _kBg2, _kBg3],
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Orbe de lumière décoratif
// ══════════════════════════════════════════════════════════════════════════════

class _GlowOrb extends StatelessWidget {
  final Color  color;
  final double size;
  const _GlowOrb({required this.color, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color.withAlpha(55), Colors.transparent],
        ),
      ),
    );
  }
}
