import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Snapshot of an in-progress audit persisted locally.
class AuditProgress {
  final String        username;
  final String        site;
  final Map<int, int> answers;
  final DateTime?     savedAt;

  const AuditProgress({
    required this.username,
    required this.site,
    required this.answers,
    this.savedAt,
  });

  bool get isEmpty => answers.isEmpty;
}

/// Persists in-progress audit answers to SharedPreferences so the user
/// can resume an unfinished audit after leaving the app.
class AuditProgressService {
  static const _kUsername = 'audit_pg_username';
  static const _kSite     = 'audit_pg_site';
  static const _kAnswers  = 'audit_pg_answers';
  static const _kSavedAt  = 'audit_pg_saved_at';

  /// Saves current answers. Safe to call without await (fire-and-forget).
  static Future<void> save({
    required String         username,
    required String         site,
    required Map<int, int>  answers,
  }) async {
    if (answers.isEmpty) return;
    try {
      final prefs   = await SharedPreferences.getInstance();
      final encoded = jsonEncode(
        answers.map((k, v) => MapEntry(k.toString(), v)),
      );
      await prefs.setString(_kUsername, username);
      await prefs.setString(_kSite,     site);
      await prefs.setString(_kAnswers,  encoded);
      await prefs.setString(_kSavedAt,  DateTime.now().toIso8601String());
    } catch (e) {
      debugPrint('[AuditProgressService] save error: $e');
    }
  }

  /// Returns the saved progress, or null if nothing is saved.
  static Future<AuditProgress?> load() async {
    try {
      final prefs    = await SharedPreferences.getInstance();
      final username = prefs.getString(_kUsername);
      final site     = prefs.getString(_kSite);
      final raw      = prefs.getString(_kAnswers);
      final tsStr    = prefs.getString(_kSavedAt);

      if (username == null || site == null || raw == null) return null;

      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final answers = decoded.map(
        (k, v) => MapEntry(int.parse(k), (v as num).toInt()),
      );

      return AuditProgress(
        username: username,
        site:     site,
        answers:  answers,
        savedAt:  tsStr != null ? DateTime.tryParse(tsStr) : null,
      );
    } catch (e) {
      debugPrint('[AuditProgressService] load error: $e');
      return null;
    }
  }

  /// Removes all saved progress (call after successful submission).
  static Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kUsername);
      await prefs.remove(_kSite);
      await prefs.remove(_kAnswers);
      await prefs.remove(_kSavedAt);
    } catch (e) {
      debugPrint('[AuditProgressService] clear error: $e');
    }
  }
}
