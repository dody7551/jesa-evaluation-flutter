/// Score d'un thème dans le radar par axe.
/// Reçu depuis GET /api/radar/axe?name=...
class ThemeScore {
  final String nom;
  final double score; // 0–100 (percentage) or raw score

  const ThemeScore({required this.nom, required this.score});

  factory ThemeScore.fromJson(Map<String, dynamic> json) {
    return ThemeScore(
      nom:   (json['nom']  as String?)
          ?? (json['name'] as String?)
          ?? (json['theme'] as String?)
          ?? '',
      score: (json['score'] as num?)?.toDouble()
          ?? (json['percentage'] as num?)?.toDouble()
          ?? 0.0,
    );
  }

  @override
  String toString() => 'ThemeScore(nom=$nom, score=$score)';
}
