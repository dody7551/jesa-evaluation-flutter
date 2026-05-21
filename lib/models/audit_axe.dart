class AuditQuestion {
  final int    id;
  final String axe;
  final String question;
  final String elementAVerifier;
  final String niveauElementaire;
  final String niveauBasique;
  final String niveauAvance;
  final String niveauExcellent;

  AuditQuestion({
    required this.id,
    required this.axe,
    required this.question,
    required this.elementAVerifier,
    required this.niveauElementaire,
    required this.niveauBasique,
    required this.niveauAvance,
    required this.niveauExcellent,
  });

  factory AuditQuestion.fromJson(Map<String, dynamic> json) {
    // id — required; throw if absent so the caller can log the faulty entry
    final rawId = json['id'] ?? json['questionId'];
    if (rawId == null) {
      throw FormatException(
        'AuditQuestion.fromJson: missing "id" in $json',
      );
    }
    return AuditQuestion(
      id: (rawId as num).toInt(),
      // axe / theme name
      axe: (json['axe']   as String?)
        ?? (json['theme'] as String?)
        ?? (json['nom']   as String?)
        ?? '',
      // question text
      question: (json['question']  as String?)
             ?? (json['libelle']   as String?)
             ?? (json['text']      as String?)
             ?? '',
      // criteria columns — accept camelCase or snake_case variants
      elementAVerifier: (json['elementAVerifier']   as String?)
                     ?? (json['element_a_verifier'] as String?)
                     ?? (json['element']            as String?)
                     ?? '',
      niveauElementaire: (json['niveauElementaire']    as String?)
                      ?? (json['niveau_elementaire']   as String?)
                      ?? (json['elementaire']          as String?)
                      ?? '',
      niveauBasique: (json['niveauBasique']   as String?)
                  ?? (json['niveau_basique']  as String?)
                  ?? (json['basique']         as String?)
                  ?? '',
      niveauAvance:  (json['niveauAvance']    as String?)
                  ?? (json['niveau_avance']   as String?)
                  ?? (json['avance']          as String?)
                  ?? '',
      niveauExcellent: (json['niveauExcellent']   as String?)
                    ?? (json['niveau_excellent']  as String?)
                    ?? (json['excellent']         as String?)
                    ?? '',
    );
  }

  @override
  String toString() => 'AuditQuestion(id=$id, axe=$axe, question=${question.substring(0, question.length.clamp(0, 30))})';
}

class AuditAxe {
  final String              nom;
  final List<AuditQuestion> questions;

  /// Backend-declared count for this axis (independent of lazy-loaded [questions]).
  /// Keys: questionCount, questionsCount, nbQuestions, nombreQuestions, …
  final int? declaredQuestionCount;

  AuditAxe({
    required this.nom,
    required this.questions,
    this.declaredQuestionCount,
  });

  static int? _declaredCountFromAxeJson(Map<String, dynamic> json) {
    final v = json['questionCount'] ??
        json['questionsCount'] ??
        json['nbQuestions'] ??
        json['nombreQuestions'] ??
        json['nombre_questions'] ??
        json['questionsTotal'] ??
        json['totalQuestionCount'];
    if (v is num) {
      final n = v.round();
      return n > 0 ? n : null;
    }
    if (v is String) {
      final n = int.tryParse(v.trim());
      if (n != null && n > 0) return n;
    }
    return null;
  }

  factory AuditAxe.fromJson(Map<String, dynamic> json) {
    // Accept several possible key names for the questions list
    final rawQuestions = (json['questions']
                       ?? json['questionList']
                       ?? json['questionsList']
                       ?? json['items']
                       ?? json['data']
                       ?? const []) as List<dynamic>;

    final parsed = <AuditQuestion>[];
    for (final q in rawQuestions) {
      if (q is Map<String, dynamic>) {
        try {
          parsed.add(AuditQuestion.fromJson(q));
        } catch (e) {
          // Skip individual malformed questions rather than crashing the whole axe
          assert(() {
            // ignore: avoid_print
            print('[AuditAxe] ⚠️ Skipped malformed question: $e\n  raw: $q');
            return true;
          }());
        }
      }
    }

    return AuditAxe(
      // Accept several possible key names for the axis name
      nom: (json['nom']   as String?)
        ?? (json['name']  as String?)
        ?? (json['axe']   as String?)
        ?? (json['theme'] as String?)
        ?? '',
      questions: parsed,
      declaredQuestionCount: _declaredCountFromAxeJson(json),
    );
  }

  @override
  String toString() => 'AuditAxe(nom=$nom, questions=${questions.length})';
}
