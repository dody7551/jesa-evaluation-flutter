import 'package:flutter/material.dart';
import '../screens/login_screen.dart';

// ── Palette cohérente avec l'app ──────────────────────────────────────────────
const _kTextDark   = Color(0xFF1A2B42);
const _kTextMedium = Color(0xFF4A6080);
const _kCardBorder = Color(0xFFD0E3F5);
const _kPrimary    = Color(0xFF2D7DD2);
const _kRed        = Color(0xFFD95F5F);

/// Affiche un dialogue de confirmation de déconnexion, puis vide la pile de
/// navigation et redirige vers [LoginScreen] si l'utilisateur confirme.
///
/// Usage :
/// ```dart
/// LogoutHelper.confirm(context, username: widget.username);
/// ```
class LogoutHelper {
  LogoutHelper._();

  static Future<void> confirm(
    BuildContext context, {
    String? username,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withAlpha(120),
      builder: (_) => _LogoutDialog(username: username),
    );

    if (confirmed == true && context.mounted) {
      debugPrint('[LogoutHelper] Déconnexion de $username → LoginScreen');
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false, // vide toute la pile
      );
    }
  }
}

// ── Dialogue de confirmation ──────────────────────────────────────────────────

class _LogoutDialog extends StatelessWidget {
  final String? username;
  const _LogoutDialog({this.username});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 32),
      child: Container(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: _kCardBorder),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(15),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // ── Icône ────────────────────────────────────────────
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [_kRed.withAlpha(60), _kRed.withAlpha(20)],
                    ),
                    border: Border.all(color: _kRed.withAlpha(100), width: 1.5),
                    boxShadow: [
                      BoxShadow(
                        color: _kRed.withAlpha(70),
                        blurRadius: 20,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.logout_rounded,
                    color: _kRed,
                    size: 28,
                  ),
                ),
                const SizedBox(height: 20),

                // ── Titre ────────────────────────────────────────────
                const Text(
                  'Se déconnecter ?',
                  style: TextStyle(
                    color: _kTextDark,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 10),

                // ── Sous-titre ───────────────────────────────────────
                Text(
                  username != null && username!.isNotEmpty
                      ? 'Vous allez quitter la session de\n$username.'
                      : 'Vous allez quitter la session en cours.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: _kTextMedium,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 28),

                // ── Boutons ──────────────────────────────────────────
                Row(
                  children: [
                    // Annuler
                    Expanded(
                      child: _DialogButton(
                        label: 'Annuler',
                        onTap: () => Navigator.pop(context, false),
                        filled: false,
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Confirmer
                    Expanded(
                      child: _DialogButton(
                        label: 'Déconnecter',
                        onTap: () => Navigator.pop(context, true),
                        filled: true,
                        color: _kRed,
                      ),
                    ),
                  ],
                ),
              ],
            ),
      ),
    );
  }
}

class _DialogButton extends StatelessWidget {
  final String   label;
  final VoidCallback onTap;
  final bool     filled;
  final Color    color;

  const _DialogButton({
    required this.label,
    required this.onTap,
    required this.filled,
    this.color = _kPrimary,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: 48,
        decoration: BoxDecoration(
          color: filled ? color : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: filled ? color : _kCardBorder,
          ),
          boxShadow: filled
              ? [BoxShadow(color: color.withAlpha(60), blurRadius: 10)]
              : null,
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: filled ? Colors.white : _kTextMedium,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
        ),
      ),
    );
  }
}

/// Bouton d'action logout — à intégrer directement dans un header ou AppBar.
///
/// Usage :
/// ```dart
/// LogoutButton(username: widget.username)
/// ```
class LogoutButton extends StatelessWidget {
  final String? username;
  const LogoutButton({super.key, this.username});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Se déconnecter',
      child: InkWell(
        onTap: () => LogoutHelper.confirm(context, username: username),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: _kRed.withAlpha(20),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _kRed.withAlpha(80)),
          ),
          child: const Icon(
            Icons.logout_rounded,
            color: _kRed,
            size: 18,
          ),
        ),
      ),
    );
  }
}

/// Bouton logout pour SliverAppBar (actions list).
class LogoutIconButton extends StatelessWidget {
  final String? username;
  const LogoutIconButton({super.key, this.username});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.logout_rounded, color: _kRed),
      tooltip: 'Se déconnecter',
      onPressed: () => LogoutHelper.confirm(context, username: username),
    );
  }
}
