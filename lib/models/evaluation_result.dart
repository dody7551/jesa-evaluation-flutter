import 'package:flutter/foundation.dart';
import 'axe_result.dart';
import '../utils/score_engine.dart';

/// Full evaluation result returned by POST /audit/evaluation.
///
/// Expected JSON shape (Spring Boot):
/// {
///   "score":          2.5,
///   "percentage":     62.5,
///   "status":         "MOYEN",
///   "totalScore":     85,
///   "completionRate": 80.0,
///   "axes": [
///     { "name": "...", "score": 3.2, "percentage": 80.0, "status": "EXCELLENT" },
///     ...
///   ]
/// }
class EvaluationResult {
  final double          score;          // 0–4 average score
  final double          percentage;     // 0–100 global percentage
  final String          status;         // EXCELLENT | MOYEN | FAIBLE | INCOMPLET
  final int             totalScore;     // raw point total
  final double          completionRate; // 0–1  (e.g. 0.02 = 2 %)
  final List<AxeResult> axes;

  const EvaluationResult({
    required this.score,
    required this.percentage,
    required this.status,
    required this.totalScore,
    required this.completionRate,
    required this.axes,
  });

  factory EvaluationResult.fromJson(Map<String, dynamic> json) {
    // Backend may use "globalScore" (new) or "score" (old).
    final rawScore = (json['globalScore'] as num?)?.toDouble()
                  ?? (json['score']       as num?)?.toDouble()
                  ?? 0.0;

    final jsonPct = (json['percentage'] as num?)?.toDouble()
        ?? (json['scorePercentage'] as num?)?.toDouble();
    // 1–4 average → industrial %; optional JSON % used only if score is not 0–4.
    final pct = displayPercentFromEvaluationScore(rawScore, jsonPct);

    if (kDebugMode) {
      debugPrint(
        '[SCORE_DEBUG] EvaluationResult.fromJson rawScore=$rawScore '
        'jsonPct=$jsonPct parsedPercentage=$pct',
      );
    }

    // Accept various list field names used by different backend versions.
    final rawAxes =
        (json['axes'] ?? json['axeResults'] ?? json['axisResults'] ?? [])
            as List<dynamic>;

    return EvaluationResult(
      score:          rawScore,
      percentage:     pct.clamp(0.0, 100.0),
      status:         (json['status']       as String?) ?? 'INCOMPLET',
      totalScore:     (json['totalScore']   as num?)?.toInt() ?? 0,
      completionRate: (json['completionRate'] as num?)?.toDouble() ?? 0.0,
      axes: rawAxes
          .whereType<Map<String, dynamic>>()
          .map(AxeResult.fromJson)
          .toList(),
    );
  }

  /// Convenience: an empty result used when the backend returns no body.
  static const EvaluationResult empty = EvaluationResult(
    score: 0,
    percentage: 0,
    status: 'INCOMPLET',
    totalScore: 0,
    completionRate: 0,
    axes: [],
  );

  @override
  String toString() =>
      'EvaluationResult(score=$score, pct=$percentage%, status=$status, '
      'axes=${axes.length})';
}
