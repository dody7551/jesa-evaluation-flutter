import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'audit_axes_screen.dart';

// ── Palette ───────────────────────────────────────────────────────────────────
const _kPrimary    = Color(0xFF2D7DD2);
const _kBg         = Color(0xFFF0F5FB);
const _kTextDark   = Color(0xFF1A2B42);
const _kTextMedium = Color(0xFF4A6080);
const _kCardBorder = Color(0xFFD0E3F5);
const _kPurple = Color(0xFF7E57C2);
const _kGreen  = Color(0xFF3DAA6D);
const _kRed    = Color(0xFFD95F5F);

// Valeurs normalisées acceptées (lowercase + trim)
const _kValidSitesNorm = {'site a', 'site b', 'site c', 'site d'};

// Mapping lowercase → nom d'affichage canonique
const _kSiteDisplayName = {
  'site a': 'Site A',
  'site b': 'Site B',
  'site c': 'Site C',
  'site d': 'Site D',
};

// ── Screen ────────────────────────────────────────────────────────────────────

class QrScanScreen extends StatefulWidget {
  final String? username;
  const QrScanScreen({super.key, this.username});

  @override
  State<QrScanScreen> createState() => _QrScanScreenState();
}

class _QrScanScreenState extends State<QrScanScreen>
    with SingleTickerProviderStateMixin {
  late final MobileScannerController _scanCtrl;
  late final AnimationController     _fadeCtrl;
  late final Animation<double>       _fadeAnim;

  // Verrou SYNCHRONE — posé avant tout await pour bloquer les appels concurrents
  bool   _isDetected   = false;
  bool   _detected     = false;
  bool   _hasError     = false;
  String _errorMsg     = '';
  String _detectedSite = '';

  @override
  void initState() {
    super.initState();

    _scanCtrl = MobileScannerController(
      detectionSpeed: DetectionSpeed.normal,
      facing: CameraFacing.back,
      torchEnabled: false,
    );

    _fadeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _fadeAnim = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);
    _fadeCtrl.forward();

    // Démarrage explicite du scanner après le premier frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scanCtrl.start();
    });
  }

  @override
  void dispose() {
    _scanCtrl.dispose();
    _fadeCtrl.dispose();
    super.dispose();
  }

  // ── Callback synchrone — appelé par MobileScanner ─────────────────────────

  void _onDetect(BarcodeCapture capture) {
    // Verrou synchrone posé EN PREMIER, avant tout traitement
    if (_isDetected) return;
    _isDetected = true;

    final rawValue = capture.barcodes.firstOrNull?.rawValue ?? '';
    debugPrint('RAW QR VALUE: [$rawValue]');

    if (rawValue.isEmpty) {
      _isDetected = false; // annuler le verrou si valeur vide
      return;
    }

    // Déléguer la logique async à une méthode séparée
    _handleQRCode(rawValue);
  }

  // ── Traitement asynchrone après détection ─────────────────────────────────

  Future<void> _handleQRCode(String rawValue) async {
    // ── Logs de diagnostic ────────────────────────────────────────────────────
    debugPrint('RAW QR: [$rawValue]');
    debugPrint('RAW chars: ${rawValue.codeUnits}');

    // ── Normalisation robuste ─────────────────────────────────────────────────
    // toLowerCase + suppression de tous les espaces/tabs/sauts de ligne multiples
    final normalized = rawValue
        .toLowerCase()
        .trim()
        .replaceAll(RegExp(r'\s+'), ' '); // espaces multiples → un seul espace

    debugPrint('NORMALIZED QR: [$normalized]');

    // Résoudre le nom d'affichage via comparaisons directes
    final String? displayName = _resolveDisplayName(normalized);

    // Arrêter le scanner
    await _scanCtrl.stop();
    if (!mounted) return;

    if (displayName != null) {
      // ── QR valide ──────────────────────────────────────────────────────────
      debugPrint('QR VALIDE: $normalized → "$displayName"');

      setState(() {
        _detected     = true;
        _detectedSite = displayName;
      });

      await Future.delayed(const Duration(milliseconds: 800));
      if (!mounted) return;

      debugPrint('Selected site: $displayName');
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => AuditAxesScreen(
            username:     widget.username,
            siteName:     displayName,
          ),
        ),
      );
    } else {
      // ── QR invalide — autoriser un nouveau scan ────────────────────────────
      debugPrint('QR INVALIDE: [$normalized]');

      _isDetected = false; // lever le verrou pour permettre un retry

      setState(() {
        _hasError = true;
        _errorMsg = 'QR invalide : "$rawValue"';
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'QR invalide : "$rawValue"\nSites valides : Site A, B, C, D',
          ),
          backgroundColor: _kRed,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          duration: const Duration(seconds: 3),
        ),
      );

      await Future.delayed(const Duration(seconds: 3));
      if (!mounted) return;

      setState(() {
        _hasError = false;
        _errorMsg = '';
      });
      await _scanCtrl.start();
    }
  }

  // ── Résolution du nom d'affichage depuis la valeur normalisée ────────────────
  // Accepte : "site a", "site-a", "site_a", "sitea" et variantes
  String? _resolveDisplayName(String normalized) {
    // Correspondance exacte (cas nominaux)
    if (normalized == 'site a') return 'Site A';
    if (normalized == 'site b') return 'Site B';
    if (normalized == 'site c') return 'Site C';
    if (normalized == 'site d') return 'Site D';

    // Correspondance flexible : supprimer séparateurs (-, _, espace)
    final compact = normalized.replaceAll(RegExp(r'[\s\-_]'), '');
    if (compact == 'sitea') return 'Site A';
    if (compact == 'siteb') return 'Site B';
    if (compact == 'sitec') return 'Site C';
    if (compact == 'sited') return 'Site D';

    // Correspondance via le dictionnaire pour tout autre format déjà connu
    return _kSiteDisplayName[normalized];
  }

  void _toggleTorch() => _scanCtrl.toggleTorch();

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        backgroundColor: _kBg,
        appBar: _buildAppBar(),
        body: FadeTransition(
          opacity: _fadeAnim,
          child: SafeArea(child: _buildBody()),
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
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_rounded, color: _kTextDark),
              onPressed: () => Navigator.pop(context),
            ),
            title: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.qr_code_scanner_rounded, color: _kPrimary, size: 22),
                SizedBox(width: 8),
                Text(
                  'Scan QR Code',
                  style: TextStyle(
                    color: _kTextDark,
                    fontWeight: FontWeight.w700,
                    fontSize: 17,
                  ),
                ),
              ],
            ),
            centerTitle: true,
            actions: [
              IconButton(
                tooltip: 'Torche',
                icon: const Icon(Icons.flashlight_on_rounded,
                    color: _kTextMedium, size: 22),
                onPressed: _toggleTorch,
              ),
            ],
      ),
    );
  }

  Widget _buildBody() {
    return Column(
      children: [
        // ── Instruction ──────────────────────────────────────────────────
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: const Text(
            'Pointez la caméra vers le QR code du site',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _kTextMedium,
              fontSize: 14,
              fontWeight: FontWeight.w500,
              height: 1.5,
            ),
          ),
        ),
        const SizedBox(height: 20),

        // ── Aperçu caméra avec overlay ───────────────────────────────────
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Caméra
              ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: MobileScanner(
                  controller: _scanCtrl,
                  onDetect: _onDetect,
                ),
              ),

              // Overlay scanneur (IgnorePointer = ne bloque aucun événement)
              IgnorePointer(
                child: _ScanOverlay(
                  detected: _detected,
                  hasError: _hasError,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // ── Bandeau de statut ────────────────────────────────────────────
        _buildStatusBanner(),

        const SizedBox(height: 28),
      ],
    );
  }

  Widget _buildStatusBanner() {
    if (_detected) {
      return _StatusBanner(
        color: _kGreen,
        icon:  Icons.check_circle_rounded,
        text:  'Site détecté : $_detectedSite',
        subText: 'Redirection en cours…',
      );
    }
    if (_hasError) {
      return _StatusBanner(
        color:   _kRed,
        icon:    Icons.error_rounded,
        text:    _errorMsg,
        subText: 'Veuillez scanner un QR code valide',
      );
    }
    return const _StatusBanner(
      color:   _kPrimary,
      icon:    Icons.qr_code_rounded,
      text:    'En attente d\'un QR code…',
      subText: 'Sites valides : Site A, B, C, D',
    );
  }
}

// ── Overlay de visée ──────────────────────────────────────────────────────────

class _ScanOverlay extends StatefulWidget {
  final bool detected;
  final bool hasError;
  const _ScanOverlay({required this.detected, required this.hasError});

  @override
  State<_ScanOverlay> createState() => _ScanOverlayState();
}

class _ScanOverlayState extends State<_ScanOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _lineCtrl;
  late final Animation<double>   _lineAnim;

  @override
  void initState() {
    super.initState();
    _lineCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    _lineAnim = CurvedAnimation(parent: _lineCtrl, curve: Curves.easeInOut);
  }

  @override
  void dispose() {
    _lineCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final frameColor = widget.detected
        ? _kGreen
        : widget.hasError
            ? _kRed
            : _kPrimary;

    return LayoutBuilder(
      builder: (context, constraints) {
        final size   = constraints.maxWidth * 0.7;
        final left   = (constraints.maxWidth  - size) / 2;
        final top    = (constraints.maxHeight - size) / 2;

        return Stack(
          children: [
            // Fond semi-transparent autour du cadre
            CustomPaint(
              size: Size(constraints.maxWidth, constraints.maxHeight),
              painter: _OverlayDimPainter(
                frameRect: Rect.fromLTWH(left, top, size, size),
                radius: 20,
              ),
            ),

            // Cadre de scan animé
            Positioned(
              left: left,
              top:  top,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 400),
                width:  size,
                height: size,
                child: CustomPaint(
                  painter: _FramePainter(color: frameColor),
                ),
              ),
            ),

            // Ligne de balayage animée
            if (!widget.detected && !widget.hasError)
              AnimatedBuilder(
                animation: _lineAnim,
                builder: (_, __) => Positioned(
                  left: left + 12,
                  top:  top + 12 + (size - 24) * _lineAnim.value,
                  child: Container(
                    width: size - 24,
                    height: 2,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.transparent,
                          _kPrimary.withAlpha(220),
                          Colors.transparent,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(1),
                    ),
                  ),
                ),
              ),

            // Icône centrale si détecté
            if (widget.detected)
              Positioned(
                left: left,
                top:  top,
                child: SizedBox(
                  width:  size,
                  height: size,
                  child: Center(
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _kGreen.withAlpha(220),
                        boxShadow: [
                          BoxShadow(
                            color: _kGreen.withAlpha(120),
                            blurRadius: 20,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 36,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

// ── Peintres personnalisés ────────────────────────────────────────────────────

class _OverlayDimPainter extends CustomPainter {
  final Rect   frameRect;
  final double radius;
  const _OverlayDimPainter({required this.frameRect, required this.radius});

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(frameRect, Radius.circular(radius));
    final path  = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height))
      ..addRRect(rrect)
      ..fillType = PathFillType.evenOdd;

    canvas.drawPath(
      path,
      Paint()..color = Colors.black.withAlpha(130),
    );
  }

  @override
  bool shouldRepaint(_OverlayDimPainter old) =>
      old.frameRect != frameRect || old.radius != radius;
}

class _FramePainter extends CustomPainter {
  final Color color;
  const _FramePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color       = color
      ..style       = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap   = StrokeCap.round;

    const corner = 28.0;
    final w = size.width;
    final h = size.height;

    // Coin supérieur gauche
    canvas
      ..drawLine(const Offset(0, corner), const Offset(0, 0), paint)
      ..drawLine(const Offset(0, 0), Offset(corner, 0), paint)
      // Coin supérieur droit
      ..drawLine(Offset(w - corner, 0), Offset(w, 0), paint)
      ..drawLine(Offset(w, 0), Offset(w, corner), paint)
      // Coin inférieur droit
      ..drawLine(Offset(w, h - corner), Offset(w, h), paint)
      ..drawLine(Offset(w, h), Offset(w - corner, h), paint)
      // Coin inférieur gauche
      ..drawLine(Offset(corner, h), Offset(0, h), paint)
      ..drawLine(Offset(0, h), Offset(0, h - corner), paint);
  }

  @override
  bool shouldRepaint(_FramePainter old) => old.color != color;
}

// ── Bandeau de statut ─────────────────────────────────────────────────────────

class _StatusBanner extends StatelessWidget {
  final Color    color;
  final IconData icon;
  final String   text;
  final String   subText;

  const _StatusBanner({
    required this.color,
    required this.icon,
    required this.text,
    required this.subText,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 350),
      child: Padding(
        key: ValueKey(text),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: BoxDecoration(
                color:        Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: color.withAlpha(100)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withAlpha(8),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Icon(icon, color: color, size: 26),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          text,
                          style: TextStyle(
                            color:      color,
                            fontWeight: FontWeight.w700,
                            fontSize:   14,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subText,
                          style: const TextStyle(
                            color:    _kTextMedium,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
        ),
      ),
    );
  }
}
