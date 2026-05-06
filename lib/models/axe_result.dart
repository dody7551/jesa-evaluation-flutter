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

  factory AxeResult.fromJson(Map<String, dynamic> json) {
    final rawScore  = (json['score']    as num?)?.toDouble() ?? 0.0;
    final rawMaxScore = (json['maxScore'] as num?)?.toDouble() ?? 0.0;

    // Accept "percentage" or "scorePercentage"; fall back to score×25.
    final pct = (json['percentage'] as num?)?.toDouble()
             ?? (json['scorePercentage'] as num?)?.toDouble()
             ?? rawScore * 25.0;

    return AxeResult(
      // Spring Boot may use "axeName" (new), "name" (English) or "nom" (French).
      name:       json['axeName'] as String?
               ?? json['name']   as String?
               ?? json['nom']    as String?
               ?? '',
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
