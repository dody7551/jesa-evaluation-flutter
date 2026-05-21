import 'package:flutter/foundation.dart';
import '../utils/score_engine.dart';

/// Result for a single audit axe, returned by POST /audit/evaluation.
///
/// Expected JSON shape (Spring Boot):
/// {
///   "name":       "1.Leadership...",
///   "score":      2.8,
///   "percentage": 70.0,
///   "status":     "MOYEN"
/// }
class AxeResult {
  final String name;
  final double score;       // raw weighted score
  final double maxScore;    // maximum possible score for this axe
  final double percentage;  // 0–100
  final String status;      // EXCELLENT | MOYEN | FAIBLE | INCOMPLET

  const AxeResult({
    required this.name,
    required this.score,
    required this.maxScore,
    required this.percentage,
    required this.status,
  });

  AxeResult copyWith({
    String? name,
    double? score,
    double? maxScore,
    double? percentage,
    String? status,
  }) {
    return AxeResult(
      name:       name ?? this.name,
      score:      score ?? this.score,
      maxScore:   maxScore ?? this.maxScore,
      percentage: percentage ?? this.percentage,
      status:     status ?? this.status,
    );
  }

  factory AxeResult.fromJson(Map<String, dynamic> json) {
    final rawScore  = (json['score']    as num?)?.toDouble() ?? 0.0;
    final rawMaxScore = (json['maxScore'] as num?)?.toDouble() ?? 0.0;

    final jsonPct = (json['percentage'] as num?)?.toDouble()
        ?? (json['scorePercentage'] as num?)?.toDouble();
    final pct = displayPercentFromEvaluationScore(rawScore, jsonPct);

    final resolvedName = json['axeName'] as String?
        ?? json['name'] as String?
        ?? json['nom'] as String?
        ?? '';

    if (kDebugMode) {
      debugPrint(
        '[SCORE_DEBUG] AxeResult.fromJson name="$resolvedName" rawScore=$rawScore '
        'jsonPct=$jsonPct parsedPercentage=$pct',
      );
    }

    return AxeResult(
      // Spring Boot may use "axeName" (new), "name" (English) or "nom" (French).
      name:       resolvedName,
      score:      rawScore,
      maxScore:   rawMaxScore,
      percentage: pct.clamp(0.0, 100.0),
      status:     (json['status'] as String?) ?? 'INCOMPLET',
    );
  }

  @override
  String toString() =>
      'AxeResult(name=$name, score=$score, maxScore=$maxScore, '
      'pct=$percentage%, status=$status)';
}
