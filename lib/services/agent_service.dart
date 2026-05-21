import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../agent/screen_context.dart';
import '../config/app_config.dart';
import '../models/agent_action.dart';

/// Calls the Spring AI agent endpoint and returns a parsed [AgentAction].
///
/// Backend endpoint: `POST /api/agent/interpret`
/// Request body:     `{ "prompt": "<enriched context + user command>" }`
class AgentService {
  AgentService._();

  static const _timeout = Duration(seconds: 30);
  static const _url     = '${AppConfig.backendUrl}/api/agent/interpret';

  // ── Public API ────────────────────────────────────────────────────────────

  /// Sends [userPrompt] enriched with [screenContext] to the agent endpoint.
  ///
  /// When [screenContext] is provided the prompt is prefixed with the full
  /// widget registry so Gemini can select targets semantically.
  static Future<AgentAction> interpretCommand(
    String userPrompt, {
    ScreenContext? screenContext,
  }) async {
    final trimmed = userPrompt.trim();
    if (trimmed.isEmpty) {
      throw Exception('La commande ne peut pas être vide.');
    }

    final enriched = _buildEnrichedPrompt(trimmed, screenContext);
    final body     = jsonEncode({'prompt': enriched});
    final headers  = {'Content-Type': 'application/json'};

    debugPrint('');
    debugPrint('══════════════ AgentService.interpretCommand ══════════════');
    debugPrint('[AgentService] POST $_url');
    debugPrint('[AgentService] screen : ${screenContext?.screenName ?? 'unknown'}');
    debugPrint('[AgentService] user   : "$trimmed"');
    debugPrint('[AgentService] enriched prompt length: ${enriched.length} chars');
    debugPrint('═══════════════════════════════════════════════════════════');

    try {
      final resp = await http
          .post(Uri.parse(_url), headers: headers, body: body)
          .timeout(_timeout);

      debugPrint('[AgentService] status  : ${resp.statusCode}');
      debugPrint('[AgentService] response: ${resp.body}');

      if (resp.statusCode != 200 && resp.statusCode != 201) {
        throw Exception(
            'Serveur : erreur ${resp.statusCode} — ${resp.body}');
      }

      final decoded = jsonDecode(resp.body);
      if (decoded is! Map<String, dynamic>) {
        throw Exception('Format de réponse inattendu.');
      }

      final action = AgentAction.fromJson(decoded);
      debugPrint('[AgentService] parsed action: $action');
      return action;

    } on SocketException catch (e) {
      debugPrint('[AgentService] SocketException: $e');
      throw Exception(
          'Impossible de se connecter au serveur. Vérifiez votre réseau.');
    } on TimeoutException {
      debugPrint('[AgentService] TimeoutException');
      throw Exception('Le serveur ne répond pas. Veuillez réessayer.');
    } on FormatException catch (e) {
      debugPrint('[AgentService] FormatException: $e');
      throw Exception('Réponse invalide reçue du serveur.');
    } catch (e) {
      debugPrint('[AgentService] ERROR: $e');
      if (e is Exception) rethrow;
      throw Exception(e.toString());
    }
  }

  // ── Private helpers ───────────────────────────────────────────────────────

  /// Builds a structured prompt that teaches Gemini:
  /// - which screen is active
  /// - what widgets are available (with descriptions and supported properties)
  /// - what JSON format to produce
  /// - concrete examples of command → action mapping
  ///
  /// Falls back to the raw [userPrompt] when no context is available.
  static String _buildEnrichedPrompt(
    String userPrompt,
    ScreenContext? ctx,
  ) {
    if (ctx == null ||
        (ctx.widgetDescriptors.isEmpty && ctx.visibleWidgets.isEmpty)) {
      return userPrompt;
    }

    final sb = StringBuffer();

    // ── Screen context block ──────────────────────────────────────────────
    sb.writeln('=== CONTEXTE ÉCRAN ===');
    sb.writeln('Écran actif: ${ctx.screenName}');
    sb.writeln();

    if (ctx.widgetDescriptors.isNotEmpty) {
      sb.writeln('Widgets disponibles (utilise UNIQUEMENT ces IDs pour "target"):');
      for (final w in ctx.widgetDescriptors) {
        sb.write('  • ${w.id} — ${w.description}');
        if (w.properties.isNotEmpty) {
          sb.write(' [props supportées: ${w.properties.join(', ')}]');
        }
        sb.writeln();
      }
    } else {
      sb.writeln('Widgets visibles: ${ctx.visibleWidgets.join(', ')}');
    }

    if (ctx.activeCharts.isNotEmpty) {
      sb.writeln();
      sb.writeln('Graphiques actifs: ${ctx.activeCharts.join(', ')}');
    }

    // ── Instruction block ─────────────────────────────────────────────────
    sb.writeln();
    sb.writeln('=== RÈGLES STRICTES ===');
    sb.writeln('1. Tu es un assistant UI. Tu dois mapper la commande utilisateur au widget le plus pertinent SÉMANTIQUEMENT.');
    sb.writeln('2. Utilise UNIQUEMENT les IDs de widgets listés ci-dessus dans "target".');
    sb.writeln('3. Retourne UNIQUEMENT du JSON valide, aucun texte supplémentaire.');
    sb.writeln('4. Si une couleur est demandée pour du texte, utilise "textColor". Pour un fond, utilise "backgroundColor".');
    sb.writeln('5. Les valeurs de couleur doivent être en HEX (#RRGGBB) ou nom simple (red, green, blue, etc.).');
    sb.writeln();
    sb.writeln('Actions supportées:');
    sb.writeln('  UPDATE_WIDGET: {"action":"UPDATE_WIDGET","success":true,"data":{"target":"<widgetId>","properties":{"<prop>":"<valeur>"}}}');
    sb.writeln('  CHANGE_CHART:  {"action":"CHANGE_CHART","success":true,"data":{"target":"<chartId optionnel>","chartType":"RADAR|BAR|LINE|PIE","color":"<couleur optionnel>"}}');
    sb.writeln('  chartId doit être parmi les "Graphiques actifs" ci-dessus '
        '(radarChart = popup 👁️ ; aiReportRadarChart = rapport IA ; '
        'auditSummaryRadarChart = synthèse « Profil radar par axe » après audit). '
        'Si "target" est omis ou "mainChart", le premier graphique actif est utilisé.');

    // ── Chart vocabulary block (only when charts are active on screen) ────
    if (ctx.activeCharts.isNotEmpty) {
      sb.writeln();
      sb.writeln('=== VOCABULAIRE GRAPHIQUES ===');
      sb.writeln('RÈGLE CRITIQUE: Pour changer le TYPE de graphique, utilise TOUJOURS CHANGE_CHART, JAMAIS UPDATE_WIDGET.');
      sb.writeln('Vocabulaire français → valeur chartType:');
      sb.writeln('  "araignée" / "radar" / "toile" / "graphe araignée"        → RADAR');
      sb.writeln('  "barre" / "barres" / "histogramme" / "en barre" / "bar"   → BAR');
      sb.writeln('  "courbe" / "ligne" / "évolution" / "tendance" / "line"    → LINE');
      sb.writeln('  "camembert" / "circulaire" / "secteurs" / "tarte" / "pie" → PIE');
      sb.writeln('Couleurs: "vert"→green, "rouge"→red, "bleu"→blue, "orange"→orange, "violet"→purple');
    }

    // ── Worked examples ───────────────────────────────────────────────────
    sb.writeln();
    sb.writeln('=== EXEMPLES ===');
    sb.writeln('"mets le bouton continuer en vert"');
    sb.writeln('→ {"action":"UPDATE_WIDGET","success":true,"data":{"target":"continueButton","properties":{"backgroundColor":"#22C55E"}}}');
    sb.writeln();
    sb.writeln('"mets axes d\'audit en rouge"');
    sb.writeln('→ {"action":"UPDATE_WIDGET","success":true,"data":{"target":"auditAxesTitle","properties":{"textColor":"#EF4444"}}}');
    sb.writeln();
    sb.writeln('"cache la carte de score"');
    sb.writeln('→ {"action":"UPDATE_WIDGET","success":true,"data":{"target":"scoreCard","properties":{"visible":false}}}');
    sb.writeln();
    sb.writeln('"agrandis le graphique du rapport IA"');
    sb.writeln('→ {"action":"UPDATE_WIDGET","success":true,"data":{"target":"aiReportRadarChart","properties":{"scale":1.3}}}');
    sb.writeln();
    sb.writeln('"agrandis le graphe du popup détail axe"');
    sb.writeln('→ {"action":"UPDATE_WIDGET","success":true,"data":{"target":"radarChart","properties":{"scale":1.15}}}');
    sb.writeln();
    sb.writeln('"dans le popup détail axe, mets ce radar en camembert"');
    sb.writeln('→ {"action":"CHANGE_CHART","success":true,"data":{"chartType":"PIE"}}');
    sb.writeln();
    sb.writeln('"dans le popup détail axe, cible explicite"');
    sb.writeln('→ {"action":"CHANGE_CHART","success":true,"data":{"target":"radarChart","chartType":"BAR"}}');
    sb.writeln();
    sb.writeln('"transforme ce graphe araignée en barre"');
    sb.writeln('→ {"action":"CHANGE_CHART","success":true,"data":{"chartType":"BAR"}}');
    sb.writeln();
    sb.writeln('"sur le rapport IA, camembert vert"');
    sb.writeln('→ {"action":"CHANGE_CHART","success":true,"data":{"target":"aiReportRadarChart","chartType":"PIE","color":"green"}}');
    sb.writeln();
    sb.writeln('"affiche un camembert vert"');
    sb.writeln('→ {"action":"CHANGE_CHART","success":true,"data":{"chartType":"PIE","color":"green"}}');
    sb.writeln();
    sb.writeln('"mets le graphique en courbe bleue"');
    sb.writeln('→ {"action":"CHANGE_CHART","success":true,"data":{"chartType":"LINE","color":"blue"}}');
    sb.writeln();
    sb.writeln('"sur l\'écran résultat synthèse, mets le profil radar en camembert"');
    sb.writeln('→ {"action":"CHANGE_CHART","success":true,"data":{"target":"auditSummaryRadarChart","chartType":"PIE"}}');

    // ── User command block ────────────────────────────────────────────────
    sb.writeln();
    sb.writeln('=== COMMANDE UTILISATEUR ===');
    sb.write(userPrompt);

    return sb.toString();
  }
}
