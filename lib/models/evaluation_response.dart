import 'dart:convert';

/// Réponse du backend pour GET /audit/evaluation?username=X&siteName=Y
/// et GET /api/audit/{id}.
///
/// Le backend peut renvoyer plusieurs formats de answersJson :
///   A) answersJson = "[{\"questionId\":1,\"level\":3},...]"   ← JSON string (Spring @Lob)
///   B) answersJson = [{...}]                                  ← déjà décodé
///   C) answersJson = {"1":3,"2":2}                           ← map string→int
///   D) answers     = [{questionId:1,level:3},...]            ← tableau direct
///   E) [{...}]     → liste à la racine
class EvaluationResponse {
  final int?    id;
  final String  username;
  final String  siteName;
  /// Optional mine / entity label from backend (audit continuation).
  final String? entityName;
  final double? score;
  final double? completionRate;

  /// Clé = questionId, valeur = niveau (1-4)
  final Map<int, int> answers;

  const EvaluationResponse({
    this.id,
    required this.username,
    required this.siteName,
    this.entityName,
    required this.answers,
    this.score,
    this.completionRate,
  });

  /// Construit un [EvaluationResponse] depuis n'importe quel format JSON
  /// renvoyé par le backend.
  factory EvaluationResponse.fromJson(dynamic json) {
    int?    id;
    String  username       = '';
    String  siteName       = '';
    String? entityName;
    double? score;
    double? completionRate;
    dynamic rawAnswersSource; // List or Map — resolved below

    if (json is List) {
      // Format E : liste de {questionId, level} à la racine
      rawAnswersSource = json;
    } else if (json is Map<String, dynamic>) {
      id             = (json['id'] as num?)?.toInt();
      username       = (json['username']       as String?) ?? '';
      siteName       = (json['siteName']       as String?) ?? '';
      entityName     = (json['entityName'] as String?) ??
          (json['entity'] as String?);
      score          = (json['score']          as num?)?.toDouble();
      completionRate = (json['completionRate'] as num?)?.toDouble();

      final raw = json['answersJson'] ?? json['answers'] ?? json['data'];

      if (raw is String && raw.isNotEmpty) {
        // Format A : answersJson est un JSON string → double-decode
        try {
          rawAnswersSource = jsonDecode(raw);
        } catch (_) {
          rawAnswersSource = [];
        }
      } else if (raw != null) {
        // Format B/D : déjà décodé
        rawAnswersSource = raw;
      } else {
        rawAnswersSource = [];
      }
    } else {
      rawAnswersSource = [];
    }

    final answersMap = _parseAnswers(rawAnswersSource);

    return EvaluationResponse(
      id:             id,
      username:       username,
      siteName:       siteName,
      entityName:     entityName,
      answers:        answersMap,
      score:          score,
      completionRate: completionRate,
    );
  }

  /// Convertit [source] (List ou Map) en Map<int, int> (questionId → niveau).
  /// Accepte tous les formats possibles depuis Spring Boot.
  static Map<int, int> _parseAnswers(dynamic source) {
    final map = <int, int>{};

    if (source is List) {
      // [{questionId:1, level:3}, ...] ou [{id:1, score:3}, ...]
      for (final item in source) {
        if (item is! Map) continue;
        final qId = item['questionId'] ?? item['id'];
        final lvl = item['level']      ?? item['score'] ?? item['value'];
        if (qId == null || lvl == null) continue;
        map[(qId as num).toInt()] = (lvl as num).toInt();
      }
    } else if (source is Map) {
      // {"1": 3, "2": 2, ...} ← clés en String, valeurs int
      for (final entry in source.entries) {
        final qId = int.tryParse(entry.key.toString());
        final lvl = (entry.value as num?)?.toInt();
        if (qId == null || lvl == null) continue;
        map[qId] = lvl;
      }
    }

    return map;
  }

  /// Indique si cette évaluation contient au moins une réponse.
  bool get hasAnswers => answers.isNotEmpty;

  @override
  String toString() =>
      'EvaluationResponse(id=$id, username=$username, siteName=$siteName, '
      'entityName=$entityName, '
      'answers=${answers.length} réponse(s), score=$score, '
      'completionRate=$completionRate)';
}
