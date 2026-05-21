/// One answer for an audit question (local + UI; backend still uses score only for now).
class QuestionAnswer {
  /// Score niveau 1–4
  final int score;

  /// Commentaire libre optionnel (Flutter / brouillon local uniquement pour l’instant).
  final String comment;

  /// Chemins locaux vers des photos copiées dans le répertoire documents de l’app.
  final List<String> photoPaths;

  const QuestionAnswer({
    required this.score,
    this.comment = '',
    this.photoPaths = const [],
  });

  factory QuestionAnswer.scoreOnly(int score) => QuestionAnswer(
        score: score,
        comment: '',
        photoPaths: const [],
      );

  factory QuestionAnswer.fromJson(Map<String, dynamic> json) {
    final raw = json['score'];
    final s = raw is int ? raw : (raw as num).toInt();
    final c = json['comment'];
    final paths = <String>[];
    final rawPaths = json['photoPaths'] ?? json['photos'];
    if (rawPaths is List) {
      for (final p in rawPaths) {
        if (p is String && p.isNotEmpty) paths.add(p);
      }
    }
    return QuestionAnswer(
      score: s,
      comment: c is String ? c : (c?.toString() ?? ''),
      photoPaths: paths,
    );
  }

  Map<String, dynamic> toJson() => {
        'score': score,
        'comment': comment,
        'photoPaths': photoPaths,
      };

  /// Corps attendu par le backend (Map questionId → score uniquement).
  static Map<int, int> toScoreMap(Map<int, QuestionAnswer> answers) => {
        for (final e in answers.entries) e.key: e.value.score,
      };
}
