import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/question_answer.dart';
import 'audit_photo_storage.dart';

/// Snapshot of an in-progress audit persisted locally.
class AuditProgress {
  final String                        username;
  final String                        site;
  final String?                       entity;
  final Map<int, QuestionAnswer>      answers;
  /// Commentaires saisis pour des questions pas encore notées (clé = questionId).
  final Map<int, String>              pendingComments;
  final DateTime?                     savedAt;

  const AuditProgress({
    required this.username,
    required this.site,
    this.entity,
    required this.answers,
    this.pendingComments = const {},
    this.savedAt,
  });

  bool get isEmpty => answers.isEmpty && pendingComments.isEmpty;
}

/// Persists in-progress audit answers to SharedPreferences so the user
/// can resume an unfinished audit after leaving the app.
class AuditProgressService {
  static const _kUsername = 'audit_pg_username';
  static const _kSite     = 'audit_pg_site';
  static const _kEntity   = 'audit_pg_entity';
  static const _kAnswers  = 'audit_pg_answers';
  static const _kPending  = 'audit_pg_pending_comments';
  static const _kSavedAt  = 'audit_pg_saved_at';

  static Map<String, dynamic> _encodeAnswers(Map<int, QuestionAnswer> answers) {
    return {
      for (final e in answers.entries)
        e.key.toString(): e.value.toJson(),
    };
  }

  static Map<int, QuestionAnswer> _decodeAnswers(Map<String, dynamic> raw) {
    final out = <int, QuestionAnswer>{};
    for (final entry in raw.entries) {
      final id = int.tryParse(entry.key);
      if (id == null) continue;
      final v = entry.value;
      if (v is num) {
        out[id] = QuestionAnswer.scoreOnly(v.toInt());
      } else if (v is Map) {
        out[id] = QuestionAnswer.fromJson(Map<String, dynamic>.from(v));
      }
    }
    return out;
  }

  static Map<int, String> _decodePending(String? raw) {
    if (raw == null || raw.isEmpty) return {};
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      final out = <int, String>{};
      for (final e in m.entries) {
        final id = int.tryParse(e.key);
        if (id == null) continue;
        final v = e.value;
        if (v is String && v.isNotEmpty) {
          out[id] = v;
        }
      }
      return out;
    } catch (_) {
      return {};
    }
  }

  /// Saves current answers. Safe to call without await (fire-and-forget).
  ///
  /// [pendingComments] : brouillons pour questions sans score (optionnel).
  static Future<void> save({
    required String                    username,
    required String                    site,
    String?                            entity,
    required Map<int, QuestionAnswer>  answers,
    Map<int, String>                   pendingComments = const {},
  }) async {
    if (answers.isEmpty && pendingComments.isEmpty) return;
    try {
      final prefs   = await SharedPreferences.getInstance();
      final encoded = jsonEncode(_encodeAnswers(answers));
      await prefs.setString(_kUsername, username);
      await prefs.setString(_kSite,     site);
      if (entity != null && entity.isNotEmpty) {
        await prefs.setString(_kEntity, entity);
      } else {
        await prefs.remove(_kEntity);
      }
      await prefs.setString(_kAnswers,  encoded);
      await prefs.setString(_kSavedAt,  DateTime.now().toIso8601String());

      if (pendingComments.isNotEmpty) {
        await prefs.setString(
          _kPending,
          jsonEncode({
            for (final e in pendingComments.entries)
              if (e.value.isNotEmpty) e.key.toString(): e.value,
          }),
        );
      } else {
        await prefs.remove(_kPending);
      }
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
      final entity   = prefs.getString(_kEntity);
      final pendingRaw = prefs.getString(_kPending);

      if (username == null || site == null) return null;

      final pendingComments = _decodePending(pendingRaw);

      Map<int, QuestionAnswer> answers = {};
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        answers = _decodeAnswers(decoded);
      }

      if (answers.isEmpty && pendingComments.isEmpty) return null;

      return AuditProgress(
        username: username,
        site:     site,
        entity:   (entity != null && entity.isNotEmpty) ? entity : null,
        answers:  answers,
        pendingComments: pendingComments,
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
      await prefs.remove(_kEntity);
      await prefs.remove(_kAnswers);
      await prefs.remove(_kPending);
      await prefs.remove(_kSavedAt);
    } catch (e) {
      debugPrint('[AuditProgressService] clear error: $e');
    }
  }

  /// Clears in-progress data when it matches the deleted audit context.
  static Future<void> clearIfMatching({
    required String username,
    required String site,
    String? entity,
  }) async {
    try {
      final progress = await load();
      if (progress == null) return;
      if (progress.username != username || progress.site != site) return;
      if ((progress.entity ?? '') != (entity ?? '')) return;

      for (final answer in progress.answers.values) {
        for (final path in answer.photoPaths) {
          await AuditPhotoStorage.deleteFileIfExists(path);
        }
      }
      await clear();
    } catch (e) {
      debugPrint('[AuditProgressService] clearIfMatching error: $e');
    }
  }
}
