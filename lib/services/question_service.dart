import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';
import '../models/ai_report.dart';
import '../models/audit_axe.dart';
import '../models/company_site_entry.dart';
import '../models/evaluation_response.dart';
import '../models/evaluation.dart';
import '../models/evaluation_result.dart';
import '../models/grouped_questions_load_result.dart';
import '../models/history_item.dart';
import '../models/theme_score.dart';
import '../models/user.dart';

/// Parses audit-wide total from grouped-questions JSON object root.
int? parseGroupedRootTotalQuestions(Map<String, dynamic> map) {
  final v = map['totalQuestions'] ??
      map['auditTotalQuestions'] ??
      map['auditTotalQuestionCount'] ??
      map['total_question_count'] ??
      map['totalQuestionCount'];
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

/// Root total from metadata, else sum of [AuditAxe.declaredQuestionCount] if all axes declare it.
int? mergeAuditTotalQuestions(List<AuditAxe> axes, int? rootTotal) {
  if (rootTotal != null && rootTotal > 0) {
    if (kDebugMode) {
      debugPrint(
        '[QuestionService] auditTotalQuestions from grouped root metadata: $rootTotal',
      );
    }
    return rootTotal;
  }
  if (axes.isEmpty) return null;
  var sum = 0;
  for (final a in axes) {
    final c = a.declaredQuestionCount;
    if (c == null) {
      if (kDebugMode) {
        debugPrint(
          '[QuestionService] auditTotalQuestions: cannot sum — missing '
          'declaredQuestionCount on axis "${a.nom}" (and no root total).',
        );
      }
      return null;
    }
    sum += c;
  }
  if (sum <= 0) return null;
  if (kDebugMode) {
    debugPrint(
      '[QuestionService] auditTotalQuestions from per-axis metadata sum: $sum',
    );
  }
  return sum;
}

/// Traduit toute exception réseau en message lisible par l'utilisateur.
String friendlyError(Object e) {
  if (e is SocketException || e is HttpException) {
    return 'Impossible de se connecter au serveur.\nVérifiez votre connexion réseau.';
  }
  if (e is TimeoutException) {
    return 'Le serveur ne répond pas.\nVeuillez réessayer.';
  }
  if (e is FormatException) {
    return 'Réponse invalide reçue du serveur.';
  }
  final msg = e.toString().replaceFirst('Exception: ', '');
  if (msg.contains('Failed host lookup') ||
      msg.contains('Connection refused')) {
    return 'Impossible de se connecter au serveur.\nVérifiez votre connexion réseau.';
  }
  return msg;
}

class QuestionService {
  // ── URL de base — changer AppConfig.backendUrl pour mettre à jour l'IP ──
  static const String _host = AppConfig.backendUrl;

  static const String _groupedUrl = '$_host/audit/questions/grouped';
  static const String _resultsUrl = '$_host/questions/result';
  static const String _evaluationsUrl = '$_host/audit/evaluation';
  static const Duration _timeout = Duration(seconds: 10);
  // Longer timeout for write operations (submit) — server may be slow to persist
  static const Duration _submitTimeout = Duration(seconds: 20);
  // /audit/questions/grouped peut être lent (requête BDD volumineuse)
  static const Duration _groupedTimeout = Duration(seconds: 30);

  Future<User> login(String username) async {
    final url = '$_host/login';
    debugPrint(
      '[QuestionService] ════════════════════════════════════════════',
    );
    debugPrint('[QuestionService] login START');
    debugPrint('[QuestionService] Full URL: $url');
    debugPrint('[QuestionService] Endpoint: /login (POST)');
    debugPrint('[QuestionService] Username: $username');
    debugPrint(
      '[QuestionService] ════════════════════════════════════════════',
    );
    try {
      final response = await http
          .post(
            Uri.parse(url),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'username': username}),
          )
          .timeout(_timeout);

      debugPrint('[QuestionService] Status: ${response.statusCode}');
      debugPrint('[QuestionService] Body: ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        debugPrint('[QuestionService] ✓ Login successful');
        return User.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
      }
      debugPrint(
        '[QuestionService] ⚠️ Invalid credentials (status ${response.statusCode})',
      );
      throw Exception('Identifiant incorrect (${response.statusCode})');
    } catch (e) {
      debugPrint('[QuestionService] ❌ login error: $e');
      if (e is Exception && e.toString().contains('Identifiant')) rethrow;
      throw Exception(friendlyError(e));
    }
  }

  // ── Restauration de la progression ─────────────────────────────────────────

  /// Charge la dernière évaluation sauvegardée depuis le backend.
  ///
  /// Retourne un [EvaluationResponse] typé si une évaluation existe,
  /// ou `null` si aucune progression n'est trouvée (404, body vide, erreur).
  static Future<EvaluationResponse?> getLastEvaluation({
    required String username,
    required String site,
  }) async {
    // Utilise `siteName` pour rester cohérent avec le corps du POST
    final url = Uri.parse(
      _evaluationsUrl,
    ).replace(queryParameters: {'username': username, 'site': site});

    debugPrint('[QuestionService] getLastEvaluation → $url');

    try {
      final response = await http.get(url).timeout(_timeout);

      debugPrint(
        '[QuestionService] getLastEvaluation status : ${response.statusCode}',
      );
      debugPrint(
        '[QuestionService] getLastEvaluation body   : ${response.body}',
      );

      // Aucune progression → silencieux
      if (response.statusCode == 404 ||
          response.body.isEmpty ||
          response.body == 'null' ||
          response.body == '[]') {
        debugPrint(
          '[QuestionService] Aucune évaluation trouvée pour $username / $site',
        );
        return null;
      }

      if (response.statusCode == 200) {
        final evaluation = EvaluationResponse.fromJson(
          jsonDecode(response.body),
        );
        debugPrint(
          '[QuestionService] getLastEvaluation restauré : ${evaluation.answers.length} réponse(s)',
        );
        return evaluation;
      }

      debugPrint(
        '[QuestionService] getLastEvaluation code inattendu : ${response.statusCode}',
      );
      return null;
    } catch (e) {
      debugPrint('[QuestionService] getLastEvaluation erreur (ignorée) : $e');
      return null;
    }
  }

  /// Raccourci vers [getLastEvaluation] qui retourne directement un [Map<int,int>].
  ///
  /// Utilisé en interne par [AuditAxesScreen] pour peupler [_globalAnswers].
  Future<Map<int, int>> fetchEvaluationProgress({
    required String username,
    required String site,
  }) async {
    final evaluation = await QuestionService.getLastEvaluation(
      username: username,
      site: site,
    );
    return evaluation?.answers ?? {};
  }

  // ── Historique des évaluations (nouveau flux audit) ───────────────────────

  /// Récupère l'historique des évaluations d'un utilisateur depuis le backend.
  ///
  /// Appel : GET /audit/history?username=[username]
  /// Backend: Spring Boot WITHOUT "/api" prefix
  /// Retourne une liste vide en cas d'erreur ou d'absence de données.
  Future<List<HistoryItem>> getUserHistory(String username) async {
    final url = Uri.parse(
      '$_host/audit/history',
    ).replace(queryParameters: {'username': username});

    debugPrint(
      '[QuestionService] ════════════════════════════════════════════',
    );
    debugPrint('[QuestionService] getUserHistory START');
    debugPrint('[QuestionService] Full URL: $url');
    debugPrint('[QuestionService] Host: $_host');
    debugPrint('[QuestionService] Endpoint: /audit/history');
    debugPrint('[QuestionService] Query param - username: $username');
    debugPrint('[QuestionService] Timeout: ${_timeout.inSeconds}s');
    debugPrint(
      '[QuestionService] ════════════════════════════════════════════',
    );

    try {
      final response = await http.get(url).timeout(_timeout);

      debugPrint('[QuestionService] ─ RESPONSE RECEIVED ─');
      debugPrint('[QuestionService] Status Code: ${response.statusCode}');
      debugPrint('[QuestionService] Headers: ${response.headers}');
      debugPrint(
        '[QuestionService] Body Length: ${response.body.length} bytes',
      );
      debugPrint('[QuestionService] Body: ${response.body}');

      // Vérifier les cas d'erreur ou de réponse vide
      if (response.statusCode == 404) {
        debugPrint(
          '[QuestionService] ⚠️ 404 NOT FOUND - Endpoint may not exist on backend',
        );
        debugPrint('[QuestionService] Verify backend has: GET /audit/history');
        return [];
      }

      if (response.body.isEmpty) {
        debugPrint(
          '[QuestionService] ⚠️ EMPTY BODY - Server returned empty response',
        );
        return [];
      }

      if (response.body == 'null') {
        debugPrint(
          '[QuestionService] ⚠️ NULL response - Backend returned null',
        );
        return [];
      }

      if (response.body == '[]') {
        debugPrint(
          '[QuestionService] ℹ️ EMPTY ARRAY - No history records for user: $username',
        );
        return [];
      }

      if (response.statusCode == 200) {
        debugPrint('[QuestionService] ✓ Parsing JSON response...');
        final decoded = jsonDecode(response.body);
        debugPrint('[QuestionService] JSON decoded successfully');
        debugPrint('[QuestionService] JSON type: ${decoded.runtimeType}');

        // Le backend peut renvoyer un tableau ou un objet {"data":[...]}
        final List<dynamic> raw = decoded is List
            ? decoded
            : (decoded['data'] ?? decoded['history'] ?? []) as List<dynamic>;

        debugPrint('[QuestionService] Raw items count: ${raw.length}');

        // Convertir chaque item et log d'erreurs si nécessaire
        final items = <HistoryItem>[];
        for (final rawItem in raw) {
          try {
            if (rawItem is! Map<String, dynamic>) {
              debugPrint(
                '[QuestionService] ⚠️ Item is not a Map: ${rawItem.runtimeType}',
              );
              continue;
            }
            final item = HistoryItem.fromJson(rawItem);
            items.add(item);
            debugPrint('[QuestionService] ✓ Parsed item: $item');
          } catch (e) {
            debugPrint('[QuestionService] ❌ Error parsing item: $rawItem');
            debugPrint('[QuestionService]    Error detail: $e');
          }
        }

        debugPrint(
          '[QuestionService] ✓ Successfully loaded ${items.length} history items',
        );
        debugPrint('[QuestionService] getUserHistory COMPLETED');
        debugPrint(
          '[QuestionService] ════════════════════════════════════════════',
        );
        return items;
      }

      debugPrint(
        '[QuestionService] ⚠️ Unexpected status code: ${response.statusCode}',
      );
      debugPrint(
        '[QuestionService] User may not have permission or backend error',
      );
      return [];
    } catch (e, stack) {
      debugPrint('[QuestionService] ❌ EXCEPTION in getUserHistory');
      debugPrint('[QuestionService] Exception: $e');
      debugPrint('[QuestionService] Stack trace:');
      debugPrint('[QuestionService] $stack');
      debugPrint(
        '[QuestionService] ════════════════════════════════════════════',
      );

      // Diagnose common network errors
      if (e.toString().contains('Failed host lookup')) {
        debugPrint(
          '[QuestionService] ❌ Network Issue: Cannot reach host $_host',
        );
        debugPrint('[QuestionService] Check: Is backend running? Correct IP?');
      }
      if (e.toString().contains('Connection refused')) {
        debugPrint(
          '[QuestionService] ❌ Connection Refused: Backend not listening on port 8080',
        );
      }
      if (e is TimeoutException) {
        debugPrint(
          '[QuestionService] ❌ Timeout: Backend took > ${_timeout.inSeconds}s to respond',
        );
      }

      return [];
    }
  }

  Future<GroupedQuestionsLoadResult> fetchGroupedQuestions() async {
    debugPrint(
      '[QuestionService] ════════════════════════════════════════════',
    );
    debugPrint('[QuestionService] fetchGroupedQuestions START');
    debugPrint('[QuestionService] Full URL: $_groupedUrl');
    debugPrint('[QuestionService] Endpoint: /audit/questions/grouped');
    debugPrint('[QuestionService] Timeout: ${_groupedTimeout.inSeconds}s');
    debugPrint(
      '[QuestionService] ════════════════════════════════════════════',
    );

    // ── 1. Appel réseau ────────────────────────────────────────────────────
    late http.Response response;
    try {
      response = await http
          .get(Uri.parse(_groupedUrl))
          .timeout(_groupedTimeout);
    } on TimeoutException {
      debugPrint(
        '❌ ERROR fetchGroupedQuestions: TIMEOUT after ${_groupedTimeout.inSeconds}s',
      );
      debugPrint('   Backend took too long to respond');
      debugPrint('   Check: Is backend running? Is network stable?');
      throw Exception(
        'Le serveur met trop de temps à répondre (timeout ${_groupedTimeout.inSeconds}s).\n'
        'Vérifiez que le backend est démarré et accessible sur $_host',
      );
    } catch (e, stack) {
      debugPrint('❌ ERROR fetchGroupedQuestions (network): $e');
      debugPrint('Stack: $stack');
      if (e.toString().contains('Failed host lookup')) {
        debugPrint('   → Cannot reach host: $_host');
      }
      if (e.toString().contains('Connection refused')) {
        debugPrint('   → Backend not listening on port 8080');
      }
      throw Exception(friendlyError(e));
    }

    // ── 2. Log de la réponse brute ─────────────────────────────────────────
    debugPrint('[QuestionService] ─ RESPONSE RECEIVED ─');
    debugPrint('STATUS fetchGroupedQuestions: ${response.statusCode}');
    debugPrint('HEADERS: ${response.headers}');
    debugPrint('BODY LENGTH: ${response.body.length} bytes');
    debugPrint(
      'BODY: ${response.body.substring(0, (response.body.length < 500) ? response.body.length : 500)}${response.body.length > 500 ? '... (truncated)' : ''}',
    );

    if (response.statusCode != 200) {
      debugPrint('❌ ERROR: Status code ${response.statusCode} (expected 200)');
      debugPrint('   Backend response: ${response.body}');
      throw Exception(
        'Erreur serveur (${response.statusCode}) — '
        'body: ${response.body}',
      );
    }

    // ── 3. Parsing JSON dans un bloc séparé ────────────────────────────────
    try {
      debugPrint('[QuestionService] Parsing JSON response...');
      final decoded = jsonDecode(response.body);
      debugPrint('[QuestionService] JSON decoded successfully');
      debugPrint('[QuestionService] JSON root type: ${decoded.runtimeType}');

      int? rootTotal;
      // Le backend peut renvoyer un tableau ou un objet {"axes":[...], "totalQuestions": N}
      final List<dynamic> jsonList = decoded is List
          ? decoded
          : () {
              final m = decoded as Map<String, dynamic>;
              rootTotal = parseGroupedRootTotalQuestions(m);
              return (m['axes'] ?? m['data'] ?? []) as List<dynamic>;
            }();

      debugPrint('[QuestionService] Items count: ${jsonList.length}');

      final axes = <AuditAxe>[];
      for (final json in jsonList) {
        try {
          final axe = AuditAxe.fromJson(json as Map<String, dynamic>);
          axes.add(axe);
          debugPrint(
            '[QuestionService] ✓ Parsed axe: ${axe.nom} '
            '(${axe.questions.length} questions in payload; '
            'declaredCount=${axe.declaredQuestionCount})',
          );
        } catch (e) {
          debugPrint('[QuestionService] ⚠️ Error parsing axe: $json');
          debugPrint('[QuestionService]    Error: $e');
        }
      }

      final auditTotal = mergeAuditTotalQuestions(axes, rootTotal);

      debugPrint(
        '[QuestionService] ✓ fetchGroupedQuestions: ${axes.length} axe(s) parsed; '
        'auditTotalQuestions=$auditTotal',
      );
      debugPrint('[QuestionService] fetchGroupedQuestions COMPLETED');
      debugPrint(
        '[QuestionService] ════════════════════════════════════════════',
      );
      return GroupedQuestionsLoadResult(
        axes: axes,
        auditTotalQuestions: auditTotal,
      );
    } catch (e, stack) {
      debugPrint('❌ JSON PARSE ERROR fetchGroupedQuestions: $e');
      debugPrint('STACK: $stack');
      throw Exception('Format JSON invalide reçu du serveur.\nDétail: $e');
    }
  }

  Future<void> sendResult({
    required int score,
    required String entity,
    required String auditorName,
  }) async {
    debugPrint(
      '[QuestionService] sendResult → entity=$entity score=$score auditorName=$auditorName',
    );
    try {
      final response = await http
          .post(
            Uri.parse(_resultsUrl),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'score': score,
              'entity': entity,
              'auditorName': auditorName,
            }),
          )
          .timeout(_timeout);

      debugPrint('[QuestionService] sendResult status: ${response.statusCode}');

      if (response.statusCode != 200 && response.statusCode != 201) {
        throw Exception('Échec de l\'envoi (${response.statusCode})');
      }
    } catch (e) {
      if (e is Exception && e.toString().contains('Échec')) rethrow;
      throw Exception(friendlyError(e));
    }
  }

  Future<Map<String, dynamic>> fetchStats({String? auditorName}) async {
    final url = auditorName != null && auditorName.isNotEmpty
        ? '$_host/evaluations/stats?auditorName=${Uri.encodeComponent(auditorName)}'
        : '$_host/evaluations/stats';
    debugPrint(
      '[QuestionService] ════════════════════════════════════════════',
    );
    debugPrint('[QuestionService] fetchStats START');
    debugPrint('[QuestionService] Full URL: $url');
    debugPrint('[QuestionService] Endpoint: /evaluations/stats');
    debugPrint('[QuestionService] Auditor filter: ${auditorName ?? '(none)'}');
    debugPrint(
      '[QuestionService] ════════════════════════════════════════════',
    );
    try {
      final response = await http.get(Uri.parse(url)).timeout(_timeout);

      debugPrint('[QuestionService] Status: ${response.statusCode}');
      debugPrint(
        '[QuestionService] Body (first 300 chars): ${response.body.substring(0, (response.body.length < 300) ? response.body.length : 300)}',
      );

      if (response.statusCode == 200) {
        debugPrint('[QuestionService] ✓ fetchStats successful');
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      debugPrint('[QuestionService] ⚠️ Error status: ${response.statusCode}');
      throw Exception('Erreur stats (${response.statusCode})');
    } catch (e) {
      debugPrint('[QuestionService] ❌ fetchStats error: $e');
      if (e is Exception && e.toString().contains('Erreur stats')) rethrow;
      throw Exception(friendlyError(e));
    }
  }

  /// Récupère la liste des évaluations depuis le backend.
  ///
  /// Appel : GET /evaluations
  /// Retourne une liste typée d'Evaluation.
  Future<List<Evaluation>> getEvaluations({String? auditorName}) async {
    final url = auditorName != null && auditorName.isNotEmpty
        ? '$_host/evaluations?auditorName=${Uri.encodeComponent(auditorName)}'
        : '$_host/evaluations';
    debugPrint(
      '[QuestionService] ════════════════════════════════════════════',
    );
    debugPrint('[QuestionService] getEvaluations START');
    debugPrint('[QuestionService] Full URL: $url');
    debugPrint('[QuestionService] Endpoint: /evaluations');
    debugPrint('[QuestionService] Auditor filter: ${auditorName ?? '(none)'}');
    debugPrint(
      '[QuestionService] ════════════════════════════════════════════',
    );

    try {
      final response = await http.get(Uri.parse(url)).timeout(_timeout);

      debugPrint('[QuestionService] Status: ${response.statusCode}');
      debugPrint(
        '[QuestionService] Body (first 300 chars): ${response.body.substring(0, (response.body.length < 300) ? response.body.length : 300)}',
      );

      if (response.statusCode == 404) {
        debugPrint(
          '[QuestionService] ⚠️ 404 NOT FOUND - Endpoint /evaluations may not exist',
        );
        return [];
      }

      if (response.body.isEmpty) {
        debugPrint(
          '[QuestionService] ⚠️ EMPTY BODY - Server returned empty response',
        );
        return [];
      }

      if (response.statusCode == 200) {
        debugPrint('[QuestionService] Parsing JSON response...');
        final decoded = jsonDecode(response.body);
        debugPrint('[QuestionService] JSON decoded successfully');
        debugPrint('[QuestionService] JSON root type: ${decoded.runtimeType}');

        // Backend peut renvoyer un tableau ou un objet {"data":[...], "evaluations":[...]}
        final List<dynamic> raw = decoded is List
            ? decoded
            : (decoded['data'] ??
                      decoded['evaluations'] ??
                      decoded['results'] ??
                      [])
                  as List<dynamic>;

        debugPrint('[QuestionService] Raw items count: ${raw.length}');

        final evaluations = <Evaluation>[];
        for (final rawItem in raw) {
          try {
            if (rawItem is! Map<String, dynamic>) {
              debugPrint(
                '[QuestionService] ⚠️ Item is not a Map: ${rawItem.runtimeType}',
              );
              continue;
            }
            final evaluation = Evaluation.fromJson(rawItem);
            evaluations.add(evaluation);
            debugPrint('[QuestionService] ✓ Parsed evaluation: $evaluation');
          } catch (e) {
            debugPrint(
              '[QuestionService] ❌ Error parsing evaluation: $rawItem',
            );
            debugPrint('[QuestionService]    Error detail: $e');
          }
        }

        debugPrint(
          '[QuestionService] ✓ Successfully loaded ${evaluations.length} evaluations',
        );
        debugPrint('[QuestionService] getEvaluations COMPLETED');
        debugPrint(
          '[QuestionService] ════════════════════════════════════════════',
        );
        return evaluations;
      }

      debugPrint(
        '[QuestionService] ⚠️ Unexpected status code: ${response.statusCode}',
      );
      return [];
    } catch (e, stack) {
      debugPrint('[QuestionService] ❌ EXCEPTION in getEvaluations');
      debugPrint('[QuestionService] Exception: $e');
      debugPrint('[QuestionService] Stack trace: $stack');

      if (e.toString().contains('Failed host lookup')) {
        debugPrint(
          '[QuestionService] ❌ Network Issue: Cannot reach host $_host',
        );
      }
      if (e.toString().contains('Connection refused')) {
        debugPrint(
          '[QuestionService] ❌ Connection Refused: Backend not listening',
        );
      }
      if (e is TimeoutException) {
        debugPrint(
          '[QuestionService] ❌ Timeout: Backend took > ${_timeout.inSeconds}s',
        );
      }

      return [];
    }
  }

  Future<List<dynamic>> fetchEvaluations({String? auditorName}) async {
    final url = auditorName != null && auditorName.isNotEmpty
        ? '$_host/evaluations?auditorName=${Uri.encodeComponent(auditorName)}'
        : '$_host/evaluations';
    debugPrint(
      '[QuestionService] ════════════════════════════════════════════',
    );
    debugPrint('[QuestionService] fetchEvaluations START');
    debugPrint('[QuestionService] Full URL: $url');
    debugPrint('[QuestionService] Endpoint: /evaluations');
    debugPrint('[QuestionService] Auditor filter: ${auditorName ?? '(none)'}');
    debugPrint(
      '[QuestionService] ════════════════════════════════════════════',
    );
    try {
      final response = await http.get(Uri.parse(url)).timeout(_timeout);

      debugPrint('[QuestionService] Status: ${response.statusCode}');
      debugPrint(
        '[QuestionService] Body (first 300 chars): ${response.body.substring(0, (response.body.length < 300) ? response.body.length : 300)}',
      );

      if (response.statusCode == 200) {
        final result = jsonDecode(response.body) as List<dynamic>;
        debugPrint(
          '[QuestionService] ✓ fetchEvaluations loaded ${result.length} records',
        );
        return result;
      }
      debugPrint('[QuestionService] ⚠️ Error status: ${response.statusCode}');
      throw Exception('Erreur évaluations (${response.statusCode})');
    } catch (e) {
      debugPrint('[QuestionService] ❌ fetchEvaluations error: $e');
      if (e is Exception && e.toString().contains('Erreur évaluations')) {
        rethrow;
      }
      throw Exception(friendlyError(e));
    }
  }

  Future<EvaluationResult> submitEvaluation({
    required String username,
    required String site,
    required Map<int, int> answers,
    int? auditId,
    String? entity,
  }) async {
    final payload = <String, dynamic>{
      if (auditId != null) 'auditId': auditId,
      'username': username,
      'site': site,
      'answers': answers.entries
          .map((e) => {'questionId': e.key, 'score': e.value})
          .toList(),
    };
    if (entity != null && entity.isNotEmpty) {
      payload['entity'] = entity;
    }

    final body = jsonEncode(payload);

    debugPrint('[QuestionService] submitEvaluation → $username / $site '
        '(${answers.length} answers)'
        '${(entity != null && entity.isNotEmpty) ? ' entity=$entity' : ''}');

    try {
      final response = await http
          .post(
            Uri.parse(_evaluationsUrl),
            headers: {'Content-Type': 'application/json'},
            body: body,
          )
          .timeout(_submitTimeout);

      debugPrint(
        '[QuestionService] submitEvaluation status: ${response.statusCode}',
      );
      debugPrint(
        '[QuestionService] submitEvaluation body: ${response.body}',
      );

      if (response.statusCode != 200 && response.statusCode != 201) {
        throw Exception(
          'Échec de l\'envoi de l\'évaluation (${response.statusCode})',
        );
      }

      // Parse the result returned by the backend.
      // If the body is empty or not a JSON object, return an empty result
      // so the app never crashes (the backend may not yet return axes).
      if (response.body.isEmpty || response.body == 'null') {
        return EvaluationResult.empty;
      }
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          return EvaluationResult.fromJson(decoded);
        }
      } catch (parseError) {
        debugPrint('[QuestionService] submitEvaluation parse error: $parseError');
      }
      return EvaluationResult.empty;
    } catch (e) {
      if (e is Exception && e.toString().contains('Échec')) rethrow;
      throw Exception(friendlyError(e));
    }
  }

  Future<void> submitResult({
    required String entity,
    required int score,
    required int maxScore,
    required String auditorName,
  }) async {
    debugPrint(
      '[QuestionService] submitResult → entity=$entity score=$score/$maxScore auditorName=$auditorName',
    );
    try {
      final response = await http
          .post(
            Uri.parse(_resultsUrl),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'entity': entity,
              'score': score,
              'maxScore': maxScore,
              'auditorName': auditorName,
            }),
          )
          .timeout(_submitTimeout);

      debugPrint(
        '[QuestionService] submitResult status: ${response.statusCode}',
      );

      if (response.statusCode != 200 && response.statusCode != 201) {
        throw Exception(
          'Échec de l\'envoi du résultat (${response.statusCode})',
        );
      }
    } catch (e) {
      if (e is Exception && e.toString().contains('Échec')) rethrow;
      throw Exception(friendlyError(e));
    }
  }

  // ── Questions par axe ──────────────────────────────────────────────────────

  /// GET /audit/questions?axe={axeName}
  ///
  /// Fetches questions for one specific axis directly from the backend.
  /// Use this as fallback when [fetchGroupedQuestions] returns an axe
  /// whose [AuditAxe.questions] list is empty (e.g. because the grouped
  /// endpoint returned a different JSON structure).
  ///
  /// The endpoint can return either:
  ///   • a raw List of question objects, or
  ///   • a single AuditAxe-shaped object  { nom, questions: [...] }
  static Future<AuditAxe> fetchQuestionsByAxe(String axeName) async {
    final uri = Uri.parse('$_host/audit/questions').replace(
      queryParameters: {'axe': axeName},
    );

    debugPrint('[QuestionService] ────────────────────────────────────────────');
    debugPrint('[QuestionService] fetchQuestionsByAxe START');
    debugPrint('[QuestionService] URL  : $uri');           // ← URL visible en log
    debugPrint('[QuestionService] Axe  : $axeName');
    debugPrint('[QuestionService] ────────────────────────────────────────────');

    try {
      final resp = await http.get(uri).timeout(_timeout);

      debugPrint('[QuestionService] fetchQuestionsByAxe status : ${resp.statusCode}');
      debugPrint(
        '[QuestionService] fetchQuestionsByAxe body   : '
        '${resp.body.substring(0, resp.body.length.clamp(0, 400))}'
        '${resp.body.length > 400 ? '…(tronqué)' : ''}',
      );

      if (resp.statusCode != 200) {
        throw Exception('Serveur : erreur ${resp.statusCode}');
      }

      final data = jsonDecode(resp.body) as dynamic;

      // ── Case 1 : the endpoint returns a plain list of questions ──────────
      if (data is List) {
        final questions = data
            .whereType<Map<String, dynamic>>()
            .map(AuditQuestion.fromJson)
            .toList();
        debugPrint(
          '[QuestionService] fetchQuestionsByAxe → ${questions.length} question(s) (list mode)',
        );
        return AuditAxe(
          nom: axeName,
          questions: questions,
          declaredQuestionCount: questions.isEmpty ? null : questions.length,
        );
      }

      // ── Case 2 : the endpoint returns an AuditAxe-shaped object ─────────
      if (data is Map<String, dynamic>) {
        final axe = AuditAxe.fromJson(data);
        debugPrint(
          '[QuestionService] fetchQuestionsByAxe → ${axe.questions.length} question(s) (object mode)',
        );
        return axe;
      }

      debugPrint('[QuestionService] fetchQuestionsByAxe → unexpected format: ${data.runtimeType}');
      return AuditAxe(nom: axeName, questions: []);
    } catch (e) {
      debugPrint('[QuestionService] fetchQuestionsByAxe ERROR: $e');
      if (e is Exception && e.toString().contains('Serveur')) rethrow;
      throw Exception(friendlyError(e));
    }
  }

  // ── Radar par axe ───────────────────────────────────────────────────────────

  /// GET /api/radar/axe?name={axeName}
  ///
  /// Returns the list of [ThemeScore]s for one axis so the caller can
  /// render a per-axis radar chart.
  ///
  /// The name is encoded with [Uri.encodeComponent] so that spaces and
  /// accented characters (é, è, â …) are transmitted correctly.
  static Future<List<ThemeScore>> fetchAxeRadar(String axeName) async {
    // ── 1. Build URL with explicit percent-encoding ──────────────────────────
    //
    // Using Uri.encodeComponent instead of Uri.replace(queryParameters:…)
    // because the latter may encode spaces as '+' which some backends reject.
    final encodedName = Uri.encodeComponent(axeName.trim());
    final url         = '$_host/api/radar/axe?name=$encodedName';
    final uri         = Uri.parse(url);

    debugPrint('[QuestionService] ────────────────────────────────────────────');
    debugPrint('[QuestionService] fetchAxeRadar START');
    debugPrint('[QuestionService] AXE NAME : "$axeName"');   // exact name sent
    debugPrint('[QuestionService] ENCODED  : "$encodedName"');
    debugPrint('[QuestionService] URL      : $url');
    debugPrint('[QuestionService] ────────────────────────────────────────────');

    try {
      final resp = await http.get(uri).timeout(_timeout);

      debugPrint('[QuestionService] fetchAxeRadar status : ${resp.statusCode}');
      debugPrint(
        '[QuestionService] fetchAxeRadar body   : '
        '${resp.body.substring(0, resp.body.length.clamp(0, 500))}'
        '${resp.body.length > 500 ? "…(tronqué)" : ""}',
      );

      if (resp.statusCode != 200) {
        throw Exception('Serveur : erreur ${resp.statusCode}');
      }

      // ── 2. Parse — handle several possible response shapes ─────────────────
      final data = jsonDecode(resp.body) as dynamic;

      List<dynamic> rawList;

      if (data is List) {
        // Shape A : [ { nom, score }, … ]
        rawList = data;
      } else if (data is Map<String, dynamic>) {
        // Shape B : { "themes": [ … ] }  or  { "data": [ … ] }
        rawList = (data['themes']
                ?? data['data']
                ?? data['scores']
                ?? data['results']
                ?? const []) as List<dynamic>;
      } else {
        rawList = const [];
      }

      final themes = rawList
          .whereType<Map<String, dynamic>>()
          .map(ThemeScore.fromJson)
          .toList();

      debugPrint('[QuestionService] fetchAxeRadar → ${themes.length} thème(s) parsé(s)');
      for (final t in themes) {
        debugPrint('[QuestionService]   • ${t.nom} = ${t.score}');
      }

      if (themes.isEmpty) {
        debugPrint(
          '[QuestionService] ⚠️  Liste vide — vérifiez que le nom '
          '"$axeName" correspond EXACTEMENT à celui du backend.',
        );
      }

      return themes;
    } catch (e) {
      debugPrint('[QuestionService] fetchAxeRadar ERROR: $e');
      if (e is Exception && e.toString().contains('Serveur')) {
        rethrow;
      }
      throw Exception(friendlyError(e));
    }
  }

  // ── Rapport IA ──────────────────────────────────────────────────────────────

  /// POST /api/ai/report
  ///
  /// Generates an AI-powered audit report and returns an [AiReport].
  /// [body] must contain all fields required by AuditReportRequestDTO:
  ///   username, siteName, globalScore, maxScore, percentage, status, axes.
  static Future<AiReport> fetchAiReport([
    Map<String, dynamic> body = const {},
  ]) async {
    const url = '$_host/api/ai/report';

    // ── Sanitize: replace null values with safe defaults ──────────────────
    final sanitized = <String, dynamic>{
      'username':    (body['username']    as String?)?.isNotEmpty == true
                         ? body['username'] : '',
      'siteName':    (body['siteName']    as String?)?.isNotEmpty == true
                         ? body['siteName'] : 'Site inconnu',
      'globalScore': (body['globalScore'] as num?)?.toDouble() ?? 0.0,
      'maxScore':    (body['maxScore']    as num?)?.toDouble() ?? 4.0,
      'percentage':  (body['percentage']  as num?)?.toDouble() ?? 0.0,
      'status':      (body['status']      as String?)?.isNotEmpty == true
                         ? body['status'] : 'FAIBLE',
      'axes':        (body['axes'] as List<dynamic>?) ?? <dynamic>[],
    };

    final encoded = jsonEncode(sanitized);

    // ── Debug logs ─────────────────────────────────────────────────────────
    debugPrint('');
    debugPrint('═══════════════════ fetchAiReport ═══════════════════');
    debugPrint('[QuestionService] POST $url');
    debugPrint('[QuestionService] siteName    : ${sanitized['siteName']}');
    debugPrint('[QuestionService] username    : ${sanitized['username']}');
    debugPrint('[QuestionService] globalScore : ${sanitized['globalScore']}');
    debugPrint('[QuestionService] percentage  : ${sanitized['percentage']}%');
    debugPrint('[QuestionService] status      : ${sanitized['status']}');
    debugPrint('[QuestionService] axes count  : '
        '${(sanitized['axes'] as List).length}');
    debugPrint('[QuestionService] JSON body   : '
        '${encoded.substring(0, encoded.length.clamp(0, 600))}'
        '${encoded.length > 600 ? "…(tronqué)" : ""}');
    debugPrint('═════════════════════════════════════════════════════');
    debugPrint('');

    try {
      final resp = await http
          .post(
            Uri.parse(url),
            headers: {'Content-Type': 'application/json'},
            body: encoded,
          )
          // Gemini generation can take up to 60 s
          .timeout(const Duration(seconds: 90));

      debugPrint('[QuestionService] fetchAiReport status : ${resp.statusCode}');
      debugPrint(
        '[QuestionService] fetchAiReport response: '
        '${resp.body.substring(0, resp.body.length.clamp(0, 400))}'
        '${resp.body.length > 400 ? "…(tronqué)" : ""}',
      );

      if (resp.statusCode != 200 && resp.statusCode != 201) {
        throw Exception('Serveur : erreur ${resp.statusCode} — ${resp.body}');
      }

      final data = jsonDecode(resp.body);
      if (data is! Map) {
        throw Exception('Format de réponse inattendu');
      }
      final root = Map<String, dynamic>.fromEntries(
        data.entries.map(
          (e) => MapEntry(e.key.toString(), e.value),
        ),
      );
      return AiReport.fromJson(root);
    } catch (e) {
      debugPrint('[QuestionService] fetchAiReport ERROR: $e');
      if (e is Exception && e.toString().contains('Serveur')) rethrow;
      throw Exception(friendlyError(e));
    }
  }

  // ── Companies & Sites ──────────────────────────────────────────────────────

  /// GET /api/companies → List<String>
  Future<List<String>> getCompanies() async {
    final uri = Uri.parse('$_host/api/companies');
    debugPrint('[QuestionService] getCompanies → $uri');
    try {
      final resp = await http.get(uri).timeout(_timeout);
      if (resp.statusCode == 200) {
        final list = jsonDecode(resp.body) as List<dynamic>;
        return list.map((e) => e.toString()).toList();
      }
      throw Exception('Erreur serveur ${resp.statusCode}');
    } catch (e) {
      debugPrint('[QuestionService] getCompanies ERROR: $e');
      throw Exception(friendlyError(e));
    }
  }

  /// GET /api/companies/{company}/sites — list of [CompanySiteEntry].
  Future<List<CompanySiteEntry>> getSites(String company) async {
    final uri = Uri.parse(
      '$_host/api/companies/${Uri.encodeComponent(company)}/sites',
    );
    debugPrint('[QuestionService] getSites($company) → $uri');
    try {
      final resp = await http.get(uri).timeout(_timeout);
      if (resp.statusCode == 200) {
        final list = jsonDecode(resp.body) as List<dynamic>;
        return list
            .map(CompanySiteEntry.fromJson)
            .where((e) => e.site.isNotEmpty)
            .toList();
      }
      throw Exception('Erreur serveur ${resp.statusCode}');
    } catch (e) {
      debugPrint('[QuestionService] getSites ERROR: $e');
      throw Exception(friendlyError(e));
    }
  }

  /// GET /audit/history/by-company?company= → List<HistoryItem>
  Future<List<HistoryItem>> getAuditHistoryByCompany(String company) async {
    final uri = Uri.parse('$_host/audit/history/by-company')
        .replace(queryParameters: {'company': company});
    debugPrint('[QuestionService] getAuditHistoryByCompany → $uri');
    try {
      final resp = await http.get(uri).timeout(_timeout);
      if (resp.statusCode == 200) {
        final list = jsonDecode(resp.body) as List<dynamic>;
        return list
            .map((e) => HistoryItem.fromJson(e as Map<String, dynamic>))
            .toList();
      }
      throw Exception('Erreur serveur ${resp.statusCode}');
    } catch (e) {
      debugPrint('[QuestionService] getAuditHistoryByCompany ERROR: $e');
      throw Exception(friendlyError(e));
    }
  }

  // ── Audit par ID ───────────────────────────────────────────────────────────

  /// GET /api/audit/{id}
  ///
  /// Retourne l'évaluation complète (avec ses réponses) pour continuer un audit.
  /// La réponse est le même JSON qu'un [AuditEvaluation] Spring Boot, dont on
  /// extrait [EvaluationResponse.answers] (Map<int, int>) pour pré-remplir l'UI.
  /// DELETE /api/audit/{id}
  ///
  /// Best-effort removal on the backend. Returns `true` when the audit is
  /// gone (200/204/404). Failures are logged and return `false` so local
  /// cleanup can still proceed offline.
  Future<bool> deleteAudit(int id) async {
    final uri = Uri.parse('$_host/api/audit/$id');
    debugPrint('[QuestionService] deleteAudit($id) → $uri');
    try {
      final resp = await http.delete(uri).timeout(_timeout);
      debugPrint('[QuestionService] deleteAudit status : ${resp.statusCode}');
      return resp.statusCode == 200 ||
          resp.statusCode == 204 ||
          resp.statusCode == 404;
    } catch (e) {
      debugPrint('[QuestionService] deleteAudit ERROR: $e');
      return false;
    }
  }

  Future<EvaluationResponse> getAuditById(int id) async {
    final uri = Uri.parse('$_host/api/audit/$id');
    debugPrint('[QuestionService] getAuditById($id) → $uri');
    try {
      final resp = await http.get(uri).timeout(_timeout);
      debugPrint('[QuestionService] getAuditById status : ${resp.statusCode}');
      debugPrint(
        '[QuestionService] getAuditById body   : '
        '${resp.body.substring(0, resp.body.length.clamp(0, 400))}'
        '${resp.body.length > 400 ? "…(tronqué)" : ""}',
      );
      if (resp.statusCode != 200) {
        throw Exception('Erreur serveur ${resp.statusCode}');
      }
      final data = jsonDecode(resp.body);
      return EvaluationResponse.fromJson(data);
    } catch (e) {
      debugPrint('[QuestionService] getAuditById ERROR: $e');
      if (e is Exception && e.toString().contains('Erreur serveur')) rethrow;
      throw Exception(friendlyError(e));
    }
  }
}
