import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Manages biometric authentication and the saved last-login username.
///
/// Flow:
///   First manual login → [saveSession] saves username + enables biometrics.
///   Next launch       → [isBiometricsReady] returns true
///                     → call [authenticate] → on success use [savedUsername]
///                     → navigate without typing username again.
class BiometricsService {
  static const _kEnabled  = 'bio_enabled';
  static const _kUsername = 'bio_username';

  static final _auth = LocalAuthentication();

  // ── Checks ────────────────────────────────────────────────────────────────

  /// Returns true when the device hardware can do biometrics AND the user has
  /// enrolled at least one fingerprint / face.
  static Future<bool> isDeviceSupported() async {
    try {
      final canCheck  = await _auth.canCheckBiometrics;
      final supported = await _auth.isDeviceSupported();
      return canCheck && supported;
    } catch (_) {
      return false;
    }
  }

  /// Returns true when the user previously enabled biometrics in this app
  /// AND a saved username exists.
  static Future<bool> isBiometricsReady() async {
    final prefs    = await SharedPreferences.getInstance();
    final enabled  = prefs.getBool(_kEnabled)  ?? false;
    final username = prefs.getString(_kUsername) ?? '';
    if (!enabled || username.isEmpty) return false;
    return isDeviceSupported();
  }

  // ── Auth ──────────────────────────────────────────────────────────────────

  /// Shows the system biometric prompt.
  /// Returns true on success, false on failure or cancellation.
  static Future<bool> authenticate() async {
    try {
      return await _auth.authenticate(
        localizedReason: 'Veuillez vous authentifier pour accéder à l\'application',
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth:    true,
        ),
      );
    } on PlatformException {
      // device not enrolled, locked out, etc.
      return false;
    } catch (_) {
      return false;
    }
  }

  // ── Persistence ───────────────────────────────────────────────────────────

  /// Saves the username and marks biometrics as enabled.
  /// Call this right after a successful manual login.
  static Future<void> saveSession(String username) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kUsername, username);
    await prefs.setBool(_kEnabled, true);
  }

  /// Returns the last saved username, or null.
  static Future<String?> savedUsername() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kUsername);
  }

  /// Disables biometric login (user chose to sign out or disable it).
  static Future<void> disable() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kEnabled);
    await prefs.remove(_kUsername);
  }
}
