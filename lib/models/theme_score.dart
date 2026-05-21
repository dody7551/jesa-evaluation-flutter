import 'package:flutter/foundation.dart';

import '../utils/score_engine.dart';

/// Score d'un thème dans le radar par axe.
/// Reçu depuis GET /api/radar/axe?name=...
class ThemeScore {
  final String nom;
  final double score; // 0–100, industrial % (radar API ≤4 → mappé)

  const ThemeScore({required this.nom, required this.score});

  factory ThemeScore.fromJson(Map<String, dynamic> json) {
    final raw = (json['score'] as num?)?.toDouble()
        ?? (json['percentage'] as num?)?.toDouble()
        ?? 0.0;
    final normalized = raw > 4
        ? raw.clamp(0.0, 100.0)
        : (raw <= 0 ? 0.0 : averageLevelToIndustrialPercent(raw.clamp(0.0, 4.0)));
    if (kDebugMode) {
      debugPrint(
        '[SCORE_DEBUG] ThemeScore.fromJson raw=$raw normalized=$normalized '
        '(legacy interpolation if raw≤4)',
      );
    }
    return ThemeScore(
      nom:   (json['nom']  as String?)
          ?? (json['name'] as String?)
          ?? (json['theme'] as String?)
          ?? '',
      score: normalized,
    );
  }

  @override
  String toString() => 'ThemeScore(nom=$nom, score=$score)';
}
