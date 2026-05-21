import 'package:flutter/material.dart';
import 'package:evaluation_app_flutter/l10n/app_localizations.dart';

import 'audit_axes_screen.dart';
import 'scan_site_screen.dart';
import 'qr_scan_screen.dart';

// ── Palette ────────────────────────────────────────────────────────────────────
const _kPrimary    = Color(0xFF2D7DD2); // soft blue
const _kAccent     = Color(0xFF26A9D0); // teal-blue
const _kBg         = Color(0xFFF0F5FB); // very light blue-grey
const _kTextDark   = Color(0xFF1A2B42);
const _kTextMedium = Color(0xFF4A6080);

class SelectSiteScreen extends StatefulWidget {
  final String? username;

  const SelectSiteScreen({super.key, this.username});

  @override
  State<SelectSiteScreen> createState() => _SelectSiteScreenState();
}

class _SelectSiteScreenState extends State<SelectSiteScreen>
    with SingleTickerProviderStateMixin {
  // ── Données (inchangées) ───────────────────────────────────────────────────
  static const List<Map<String, dynamic>> _sites = [
    {'name': 'Site A', 'icon': Icons.factory_rounded,       'color': Color(0xFF2D8EBF)},
    {'name': 'Site B', 'icon': Icons.apartment_rounded,     'color': Color(0xFF3DAA6D)},
    {'name': 'Site C', 'icon': Icons.business_rounded,      'color': Color(0xFFE67E22)},
    {'name': 'Site D', 'icon': Icons.location_city_rounded, 'color': Color(0xFF7E57C2)},
  ];

  String? _selected;

  late final AnimationController _fadeCtrl;
  late final Animation<double>   _fadeAnim;

  @override
  void initState() {
    super.initState();
    _fadeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _fadeAnim = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);
    _fadeCtrl.forward();
  }

  @override
  void dispose() {
    _fadeCtrl.dispose();
    super.dispose();
  }

  // ── Logique (inchangée) ────────────────────────────────────────────────────
  void _onTap(String site) {
    setState(() => _selected = site);
    debugPrint('Selected site: $site');
    Future.delayed(const Duration(milliseconds: 200), () {
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => AuditAxesScreen(
            username:     widget.username,
            siteName:     site,
          ),
        ),
      );
    });
  }

  // ── Build ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: _kBg,
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeAnim,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── En-tête ──────────────────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Badge utilisateur
                    if (widget.username != null) ...[
                      _UserBadge(username: widget.username!),
                      const SizedBox(height: 20),
                    ] else
                      const SizedBox(height: 8),

                    Text(
                      loc.selectSiteHeadline,
                      style: const TextStyle(
                        color: _kTextDark,
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      loc.selectSiteSubtitle,
                      style: TextStyle(
                        color: _kTextMedium.withAlpha(200),
                        fontSize: 14,
                      ),
                    ),
                        const SizedBox(height: 20),

                        // ── Boutons détection auto ────────────────────
                        Row(
                          children: [
                            Expanded(
                              child: _GpsDetectButton(
                                label: loc.gpsAuto,
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => ScanSiteScreen(
                                        username: widget.username),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _QrScanButton(
                                label: loc.scanQr,
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => QrScanScreen(
                                        username: widget.username),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

              const SizedBox(height: 20),

              // ── Séparateur "ou choisissez manuellement" ───────
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  children: [
                    Expanded(
                      child: Divider(
                        color: _kTextMedium.withAlpha(60),
                        thickness: 1,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        loc.selectSiteManualOr,
                        style: TextStyle(
                          color: _kTextMedium.withAlpha(180),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Divider(
                        color: _kTextMedium.withAlpha(60),
                        thickness: 1,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // ── Liste des sites ───────────────────────────────
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                  itemCount: _sites.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 14),
                  itemBuilder: (context, index) {
                    final site  = _sites[index];
                    final name  = site['name']  as String;
                    final icon  = site['icon']  as IconData;
                    final color = site['color'] as Color;
                    return _SiteCard(
                      name:       name,
                      icon:       icon,
                      color:      color,
                      isSelected: _selected == name,
                      onTap:      () => _onTap(name),
                      tapHint:    loc.selectSiteTapHint,
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Badge utilisateur ─────────────────────────────────────────────────────────

class _UserBadge extends StatelessWidget {
  final String username;
  const _UserBadge({required this.username});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: _kPrimary,
          ),
          child: const Icon(Icons.person_rounded,
              size: 16, color: Colors.white),
        ),
        const SizedBox(width: 10),
        Text(
          username,
          style: TextStyle(
            color: _kTextDark.withAlpha(200),
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

// ── Carte site (glassmorphisme) ───────────────────────────────────────────────

class _SiteCard extends StatelessWidget {
  final String    name;
  final IconData  icon;
  final Color     color;
  final bool      isSelected;
  final VoidCallback onTap;
  final String    tapHint;

  const _SiteCard({
    required this.name,
    required this.icon,
    required this.color,
    required this.isSelected,
    required this.onTap,
    required this.tapHint,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: isSelected ? color.withAlpha(18) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isSelected ? color.withAlpha(160) : const Color(0xFFD0E3F5),
          width: isSelected ? 1.5 : 1,
        ),
        boxShadow: isSelected
            ? [
                BoxShadow(
                  color: color.withAlpha(60),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ]
            : [
                BoxShadow(
                  color: const Color(0xFF2D7DD2).withAlpha(12),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          splashColor: color.withAlpha(30),
          highlightColor: color.withAlpha(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            child: Row(
              children: [
                // ── Icône ─────────────────────────────────────
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: color.withAlpha(isSelected ? 200 : 30),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: color.withAlpha(60),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ]
                        : null,
                  ),
                  child: Icon(
                    icon,
                    color: isSelected ? Colors.white : color,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 18),

                // ── Texte ──────────────────────────────────────
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                          color: _kTextDark,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        tapHint,
                        style: TextStyle(
                          fontSize: 12,
                          color: _kTextMedium.withAlpha(180),
                        ),
                      ),
                    ],
                  ),
                ),

                // ── Indicateur de sélection ────────────────────
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isSelected ? color : const Color(0xFFEDF2F9),
                    border: Border.all(
                      color: isSelected ? color : const Color(0xFFCADDF0),
                    ),
                    boxShadow: isSelected
                        ? [BoxShadow(color: color.withAlpha(70), blurRadius: 6)]
                        : null,
                  ),
                  child: isSelected
                      ? const Icon(Icons.check_rounded,
                          size: 16, color: Colors.white)
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Bouton détection GPS ──────────────────────────────────────────────────────

class _GpsDetectButton extends StatelessWidget {
  final VoidCallback onPressed;
  final String label;
  const _GpsDetectButton({required this.onPressed, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 54,
      decoration: BoxDecoration(
        color: _kPrimary,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: _kPrimary.withAlpha(80),
            blurRadius: 14,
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
          splashColor: Colors.white.withAlpha(30),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.gps_fixed_rounded, color: Colors.white, size: 22),
              const SizedBox(height: 4),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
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

// ── Bouton QR Code ────────────────────────────────────────────────────────────

class _QrScanButton extends StatelessWidget {
  final VoidCallback onPressed;
  final String label;
  const _QrScanButton({required this.onPressed, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 54,
      decoration: BoxDecoration(
        color: _kAccent,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: _kAccent.withAlpha(80),
            blurRadius: 14,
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
          splashColor: Colors.white.withAlpha(30),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.qr_code_scanner_rounded,
                  color: Colors.white, size: 22),
              const SizedBox(height: 4),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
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

