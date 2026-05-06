/// Un enregistrement d'historique retourné par GET /audit/history?username=X
class HistoryItem {
  final int?    id;
  final String? username;
  final String? siteName;
  final double  score;
  final double  completionRate;
  final String  createdAt;
  final String? status; // EXCELLENT | MOYEN | FAIBLE | INCOMPLET (from backend)

  /// Nombre de réponses fournies lors de cette évaluation (optionnel selon backend)
  final int?    answersCount;

  const HistoryItem({
    this.id,
    this.username,
    this.siteName,
    required this.score,
    required this.completionRate,
    required this.createdAt,
    this.status,
    this.answersCount,
  });

  factory HistoryItem.fromJson(Map<String, dynamic> json) {
    return HistoryItem(
      id:             json['id'] as int?,
      username:       json['username']  as String?,
      siteName:       json['siteName']  as String?,
      score:          (json['score']          as num?)?.toDouble() ?? 0.0,
      completionRate: (json['completionRate'] as num?)?.toDouble() ?? 0.0,
      createdAt:      json['createdAt']?.toString() ?? '',
      status:         json['status'] as String?,
      answersCount:   json['answersCount'] as int?,
    );
  }

  /// Taux de complétion exprimé en pourcentage (0-100).
  double get completionPct => (completionRate * 100).clamp(0.0, 100.0);

  /// Score arrondi pour l'affichage.
  String get scoreDisplay => score.toStringAsFixed(2);

  @override
  String toString() =>
      'HistoryItem(id=$id, site=$siteName, score=$score, '
      'completionRate=$completionRate, createdAt=$createdAt)';
}
