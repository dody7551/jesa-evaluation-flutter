import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'audit_axes_screen.dart';
import 'select_site_screen.dart';

// ── Palette ───────────────────────────────────────────────────────────────────
const _kPrimary    = Color(0xFF2D7DD2);
const _kBg         = Color(0xFFF0F5FB);
const _kTextDark   = Color(0xFF1A2B42);
const _kTextMedium = Color(0xFF4A6080);
const _kCardBorder = Color(0xFFD0E3F5);
const _kPurple = Color(0xFF7E57C2);
const _kGreen  = Color(0xFF3DAA6D);
const _kRed    = Color(0xFFD95F5F);
const _kOrange = Color(0xFFE67E22);

// ── Définition des sites GPS ──────────────────────────────────────────────────

class _SiteLocation {
  final String name;
  final double lat;
  final double lng;
  const _SiteLocation({required this.name, required this.lat, required this.lng});
}

const _kSites = [
  _SiteLocation(name: 'Site A', lat: 33.5731, lng: -7.5898),
  _SiteLocation(name: 'Site B', lat: 34.0209, lng: -6.8416),
];

// Rayon de détection en mètres
const _kDetectionRadius = 500.0;

// ── TEST MODE ─────────────────────────────────────────────────────────────────
// Mettre isTestMode = false pour revenir au vrai GPS
const bool   isTestMode = true;
const String testSite   = 'Site A';

// ── Résultat de la détection ──────────────────────────────────────────────────

enum _ScanStatus { scanning, detected, notFound, permissionDenied, error }

class _ScanResult {
  final _ScanStatus status;
  final String?     siteName;
  final double?     distanceMeters;
  final String?     errorMessage;

  const _ScanResult({
    required this.status,
    this.siteName,
    this.distanceMeters,
    this.errorMessage,
  });
}

// ── Screen ────────────────────────────────────────────────────────────────────

class ScanSiteScreen extends StatefulWidget {
  final String? username;
  const ScanSiteScreen({super.key, this.username});

  @override
  State<ScanSiteScreen> createState() => _ScanSiteScreenState();
}

class _ScanSiteScreenState extends State<ScanSiteScreen>
    with TickerProviderStateMixin {
  _ScanResult _result = const _ScanResult(status: _ScanStatus.scanning);

  // ── Animations ───────────────────────────────────────────────────────────────

  late final AnimationController _pulseCtrl;
  late final AnimationController _fadeCtrl;
  late final AnimationController _rotateCtrl;
  late final Animation<double>   _pulseAnim;
  late final Animation<double>   _fadeAnim;

  @override
  void initState() {
    super.initState();

    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    _rotateCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat();

    _fadeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );

    _pulseAnim = CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut);
    _fadeAnim  = CurvedAnimation(parent: _fadeCtrl,  curve: Curves.easeOut);

    _fadeCtrl.forward();
    _startScan();
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _rotateCtrl.dispose();
    _fadeCtrl.dispose();
    super.dispose();
  }

  // ── Logique GPS ───────────────────────────────────────────────────────────────

  Future<void> _startScan() async {
    // ── TEST MODE ─────────────────────────────────────────────────────────────
    if (isTestMode) {
      debugPrint('TEST MODE ACTIVE');
      debugPrint('Simulated site: $testSite');
      await Future.delayed(const Duration(milliseconds: 800));
      _setResult(const _ScanResult(
        status:         _ScanStatus.detected,
        siteName:       testSite,
        distanceMeters: 0,
      ));
      return;
    }

    // ── 1. Vérifier si le service GPS est actif ───────────────────────────────
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      _setResult(const _ScanResult(
        status: _ScanStatus.error,
        errorMessage:
            'Le service de localisation est désactivé.\nActivez le GPS dans les paramètres.',
      ));
      return;
    }

    // ── 2. Vérifier / demander la permission ─────────────────────────────────
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      _setResult(_ScanResult(
        status: _ScanStatus.permissionDenied,
        errorMessage: permission == LocationPermission.deniedForever
            ? 'Permission refusée définitivement.\nActivez-la dans les paramètres de l\'application.'
            : 'Permission de localisation refusée.',
      ));
      return;
    }

    // ── 3. Obtenir la position courante ───────────────────────────────────────
    Position position;
    try {
      position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
    } catch (e) {
      _setResult(_ScanResult(
        status: _ScanStatus.error,
        errorMessage: 'Impossible d\'obtenir la position.\n${_friendlyGpsError(e)}',
      ));
      return;
    }

    // ── 4. Trouver le site le plus proche ─────────────────────────────────────
    _SiteLocation? closest;
    double minDist = double.infinity;

    for (final site in _kSites) {
      final dist = Geolocator.distanceBetween(
        position.latitude,
        position.longitude,
        site.lat,
        site.lng,
      );
      debugPrint('Distance to ${site.name}: ${dist.toStringAsFixed(0)} m');
      if (dist < minDist) {
        minDist  = dist;
        closest  = site;
      }
    }

    // ── 5. Décider selon le rayon ─────────────────────────────────────────────
    if (closest != null && minDist <= _kDetectionRadius) {
      debugPrint('Detected site: ${closest.name} (${minDist.toStringAsFixed(0)} m)');
      _setResult(_ScanResult(
        status:         _ScanStatus.detected,
        siteName:       closest.name,
        distanceMeters: minDist,
      ));
    } else {
      debugPrint('No site within radius. Closest: ${closest?.name} (${minDist.toStringAsFixed(0)} m)');
      _setResult(_ScanResult(
        status:         _ScanStatus.notFound,
        distanceMeters: minDist,
        siteName:       closest?.name,
      ));
    }
  }

  void _setResult(_ScanResult result) {
    if (!mounted) return;
    _pulseCtrl.stop();
    _rotateCtrl.stop();
    setState(() => _result = result);

    // Auto-navigate after a short display delay
    Future.delayed(const Duration(seconds: 2), _navigate);
  }

  void _navigate() {
    if (!mounted) return;
    if (_result.status == _ScanStatus.detected) {
      debugPrint('Selected site: ${_result.siteName}');
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => AuditAxesScreen(
            username:     widget.username,
            siteName:     _result.siteName!,
          ),
        ),
      );
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => SelectSiteScreen(username: widget.username),
        ),
      );
    }
  }

  String _friendlyGpsError(Object e) {
    final msg = e.toString().toLowerCase();
    if (msg.contains('timeout')) return 'Délai dépassé. Vérifiez le signal GPS.';
    if (msg.contains('permission')) return 'Permission refusée.';
    return 'Erreur GPS inattendue.';
  }

  // ── Build ─────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        backgroundColor: _kBg,
        appBar: _buildAppBar(),
        body: FadeTransition(
          opacity: _fadeAnim,
          child: SafeArea(
            child: _buildBody(),
          ),
        ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return PreferredSize(
      preferredSize: const Size.fromHeight(kToolbarHeight),
      child: AppBar(
            backgroundColor: Colors.white,
            elevation: 0,
            surfaceTintColor: Colors.transparent,
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Container(height: 1, color: _kCardBorder),
            ),
            title: const Text(
              'Détection de site',
              style: TextStyle(
                color: _kTextDark,
                fontWeight: FontWeight.w700,
                fontSize: 17,
              ),
            ),
            centerTitle: true,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_rounded, color: _kTextDark),
              onPressed: () => Navigator.pop(context),
            ),
      ),
    );
  }

  Widget _buildBody() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // ── Indicateur visuel ──────────────────────────────────────────
            _buildScanVisual(),
            const SizedBox(height: 40),

            // ── Titre ──────────────────────────────────────────────────────
            _buildStatusTitle(),
            const SizedBox(height: 14),

            // ── Sous-titre / message ───────────────────────────────────────
            _buildStatusSubtitle(),
            const SizedBox(height: 36),

            // ── Bouton d'action contextuel ─────────────────────────────────
            _buildActionButton(),
          ],
        ),
      ),
    );
  }

  // ── Indicateur visuel central ─────────────────────────────────────────────

  Widget _buildScanVisual() {
    switch (_result.status) {
      case _ScanStatus.scanning:
        return _PulsingRadar(
          pulseAnim:  _pulseAnim,
          rotateAnim: _rotateCtrl,
        );
      case _ScanStatus.detected:
        return _StatusOrb(
          color: _kGreen,
          icon:  Icons.location_on_rounded,
        );
      case _ScanStatus.notFound:
        return _StatusOrb(
          color: _kOrange,
          icon:  Icons.location_off_rounded,
        );
      case _ScanStatus.permissionDenied:
        return _StatusOrb(
          color: _kRed,
          icon:  Icons.lock_rounded,
        );
      case _ScanStatus.error:
        return _StatusOrb(
          color: _kRed,
          icon:  Icons.gps_off_rounded,
        );
    }
  }

  // ── Texte de statut ───────────────────────────────────────────────────────

  Widget _buildStatusTitle() {
    final (text, color) = switch (_result.status) {
      _ScanStatus.scanning         => ('Localisation en cours…', _kTextDark),
      _ScanStatus.detected         => ('Site détecté !', _kGreen),
      _ScanStatus.notFound         => ('Aucun site détecté', _kOrange),
      _ScanStatus.permissionDenied => ('Permission refusée', _kRed),
      _ScanStatus.error            => ('Erreur GPS', _kRed),
    };

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      child: Text(
        text,
        key: ValueKey(_result.status),
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          color: color,
          letterSpacing: -0.3,
        ),
      ),
    );
  }

  Widget _buildStatusSubtitle() {
    final text = switch (_result.status) {
      _ScanStatus.scanning => 'Recherche des sites à proximité…',
      _ScanStatus.detected =>
        'Site : ${_result.siteName}\n'
        'Distance : ${_result.distanceMeters!.toStringAsFixed(0)} m\n'
        'Redirection vers le quiz…',
      _ScanStatus.notFound =>
        'Aucun site dans un rayon de ${_kDetectionRadius.toInt()} m.\n'
        '${_result.siteName != null ? 'Plus proche : ${_result.siteName} (${_result.distanceMeters!.toStringAsFixed(0)} m)' : ''}\n'
        'Retour à la sélection manuelle…',
      _ScanStatus.permissionDenied => _result.errorMessage ?? '',
      _ScanStatus.error            => _result.errorMessage ?? '',
    };

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      child: Text(
        text,
        key: ValueKey(_result.status),
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 14,
          height: 1.6,
          color: _kTextMedium,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  // ── Bouton contextuel ─────────────────────────────────────────────────────

  Widget _buildActionButton() {
    if (_result.status == _ScanStatus.scanning) {
      return const SizedBox.shrink();
    }

    final bool isRetry = _result.status == _ScanStatus.error ||
        _result.status == _ScanStatus.permissionDenied;

    return Column(
      children: [
        // Réessayer / Sélection manuelle
        _GradientButton(
          icon:  isRetry ? Icons.refresh_rounded : Icons.list_rounded,
          label: isRetry ? 'Réessayer' : 'Sélection manuelle',
          color1: isRetry ? _kPurple : _kPrimary,
          color2: isRetry ? _kPrimary : _kPurple,
          onPressed: () {
            if (isRetry) {
              setState(() {
                _result = const _ScanResult(status: _ScanStatus.scanning);
              });
              _pulseCtrl.repeat(reverse: true);
              _rotateCtrl.repeat();
              _startScan();
            } else {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (_) => SelectSiteScreen(username: widget.username),
                ),
              );
            }
          },
        ),

        // Si site détecté, aussi proposer la sélection manuelle
        if (_result.status == _ScanStatus.detected) ...[
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (_) => SelectSiteScreen(username: widget.username),
              ),
            ),
            child: const Text(
              'Choisir un site manuellement',
              style: TextStyle(
                color: _kTextMedium,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// ── Widget : Radar animé (pendant le scan) ────────────────────────────────────

class _PulsingRadar extends StatelessWidget {
  final Animation<double> pulseAnim;
  final AnimationController rotateAnim;

  const _PulsingRadar({
    required this.pulseAnim,
    required this.rotateAnim,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 180,
      height: 180,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // ── Anneaux concentriques pulsants ────────────────────────
          AnimatedBuilder(
            animation: pulseAnim,
            builder: (_, __) => Stack(
              alignment: Alignment.center,
              children: [
                _Ring(size: 180, opacity: 0.08 + 0.06 * pulseAnim.value),
                _Ring(size: 130, opacity: 0.13 + 0.08 * pulseAnim.value),
                _Ring(size: 80,  opacity: 0.20 + 0.10 * pulseAnim.value),
              ],
            ),
          ),

          // ── Balayage rotatif ──────────────────────────────────────
          AnimatedBuilder(
            animation: rotateAnim,
            builder: (_, __) => Transform.rotate(
              angle: rotateAnim.value * 2 * math.pi,
              child: CustomPaint(
                size: const Size(160, 160),
                painter: _RadarSweepPainter(),
              ),
            ),
          ),

          // ── Icône centrale ────────────────────────────────────────
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _kPrimary,
              boxShadow: [
                BoxShadow(
                  color: _kPrimary.withAlpha(80),
                  blurRadius: 18,
                ),
              ],
            ),
            child: const Icon(
              Icons.gps_fixed_rounded,
              color: Colors.white,
              size: 26,
            ),
          ),
        ],
      ),
    );
  }
}

class _Ring extends StatelessWidget {
  final double size;
  final double opacity;
  const _Ring({required this.size, required this.opacity});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: _kPrimary.withOpacity(opacity),
          width: 1.5,
        ),
      ),
    );
  }
}

class _RadarSweepPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final rect   = Rect.fromCircle(center: center, radius: radius);

    final gradient = SweepGradient(
      colors: [
        Colors.transparent,
        _kPrimary.withAlpha(0),
        _kPrimary.withAlpha(80),
      ],
      stops: const [0.0, 0.6, 1.0],
    );

    canvas.drawArc(
      rect,
      -math.pi / 2,
      2 * math.pi,
      true,
      Paint()..shader = gradient.createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_RadarSweepPainter _) => false;
}

// ── Widget : Orb de résultat (succès / erreur) ────────────────────────────────

class _StatusOrb extends StatefulWidget {
  final Color    color;
  final IconData icon;
  const _StatusOrb({required this.color, required this.icon});

  @override
  State<_StatusOrb> createState() => _StatusOrbState();
}

class _StatusOrbState extends State<_StatusOrb>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double>   _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _scale = CurvedAnimation(parent: _ctrl, curve: Curves.elasticOut);
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _scale,
      child: Container(
        width: 120,
        height: 120,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              widget.color.withAlpha(80),
              widget.color.withAlpha(25),
            ],
          ),
          border: Border.all(
            color: widget.color.withAlpha(150),
            width: 2,
          ),
          boxShadow: [
            BoxShadow(
              color: widget.color.withAlpha(100),
              blurRadius: 30,
              spreadRadius: 4,
            ),
          ],
        ),
        child: Icon(widget.icon, color: Colors.white, size: 52),
      ),
    );
  }
}

// ── Bouton dégradé ────────────────────────────────────────────────────────────

class _GradientButton extends StatelessWidget {
  final IconData icon;
  final String   label;
  final Color    color1;
  final Color    color2;
  final VoidCallback onPressed;

  const _GradientButton({
    required this.icon,
    required this.label,
    required this.color1,
    required this.color2,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 54,
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [color1, color2]),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: color1.withAlpha(90),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
