import 'dart:convert';

import 'package:flutter/foundation.dart';

/// Model for the AI-generated audit report.
/// Received from POST /api/ai/report.
class AiReport {
  final String resume;
  final String pointsForts;
  final String pointsFaibles;
  final String recommandations;
  final String conclusion;

  const AiReport({
    required this.resume,
    required this.pointsForts,
    required this.pointsFaibles,
    required this.recommandations,
    required this.conclusion,
  });

  /// Full parser: merges top-level fields with `rawResponse` / `raw_response`
  /// (markdown ```json … ``` blocks, plain JSON strings, or embedded maps).
  factory AiReport.fromJson(Map<String, dynamic> json) =>
      AiReport.fromHttpResponseMap(json);

  /// Same as [fromJson] — explicit name for service-layer calls.
  factory AiReport.fromHttpResponseMap(Map<String, dynamic> root) {
    final merged = <String, dynamic>{};

    for (final e in root.entries) {
      if (_isRawResponseEnvelopeKey(e.key)) continue;
      merged[e.key] = e.value;
    }

    final inner = _parseEmbeddedReportJson(root['rawResponse'] ?? root['raw_response']);
    if (inner != null) {
      merged.addAll(inner);
    }

    return AiReport._fromFlexibleFieldMap(merged, unmappedHintKeys: merged.keys.toList());
  }

  bool get isEmpty =>
      resume.isEmpty &&
      pointsForts.isEmpty &&
      pointsFaibles.isEmpty &&
      recommandations.isEmpty &&
      conclusion.isEmpty;

  @override
  String toString() =>
      'AiReport(resume=${resume.length} chars, '
      'pointsForts=${pointsForts.length} chars)';

  // ── Parsing helpers ───────────────────────────────────────────────────

  static bool _isRawResponseEnvelopeKey(String k) =>
      k == 'rawResponse' || k == 'raw_response';

  /// Removes leading ```json / ``` and trailing ``` from an LLM-style payload.
  static String unwrapMarkdownJsonBlock(String raw) {
    String s = raw.trim();
    if (s.isEmpty) return s;

    final startFence = RegExp(r'^```(?:json)?\s*\n?', caseSensitive: false);
    final endFence = RegExp(r'\n?```\s*$', caseSensitive: false);

    if (startFence.hasMatch(s)) {
      s = s.replaceFirst(startFence, '').trim();
    }
    if (endFence.hasMatch(s)) {
      s = s.replaceFirst(endFence, '').trim();
    }

    while (s.endsWith('```')) {
      s = s.substring(0, s.length - 3).trim();
    }
    if (s.startsWith('```')) {
      final nl = s.indexOf('\n');
      if (nl != -1) {
        final first = s.substring(0, nl).replaceAll('`', '').trim().toLowerCase();
        if (first.isEmpty || first == 'json') {
          s = s.substring(nl + 1).trim();
        }
      }
    }
    while (s.endsWith('```')) {
      s = s.substring(0, s.length - 3).trim();
    }
    return s.trim();
  }

  static Map<String, dynamic>? _parseEmbeddedReportJson(dynamic raw) {
    if (raw == null) return null;

    if (raw is Map<String, dynamic>) {
      return Map<String, dynamic>.from(raw);
    }
    if (raw is Map) {
      return Map<String, dynamic>.fromEntries(
        raw.entries.map(
          (e) => MapEntry(e.key.toString(), e.value),
        ),
      );
    }

    if (raw is! String) return null;

    String cleaned = unwrapMarkdownJsonBlock(raw);
    if (cleaned.isEmpty) return null;

    final preview = cleaned.length > 800
        ? '${cleaned.substring(0, 800)}…'
        : cleaned;
    debugPrint('[AI_REPORT] cleaned json: $preview');

    try {
      final decoded = jsonDecode(cleaned);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
    } catch (e) {
      debugPrint('[AI_REPORT] jsonDecode(rawResponse) failed: $e');
    }
    return null;
  }

  static String _normalizeKeyForLookup(String key) {
    var s = key.trim();
    s = s.replaceAllMapped(
      RegExp(r'([a-z])([A-Z])'),
      (m) => '${m[1]}_${m[2]}',
    );
    s = s.replaceAll(RegExp(r'[\s-]+'), '_');
    s = s.toUpperCase();
    return s
        .replaceAll('É', 'E')
        .replaceAll('È', 'E')
        .replaceAll('Ê', 'E')
        .replaceAll('Ë', 'E')
        .replaceAll('À', 'A')
        .replaceAll('Â', 'A')
        .replaceAll('Ä', 'A')
        .replaceAll('Ô', 'O')
        .replaceAll('Ö', 'O')
        .replaceAll('Ù', 'U')
        .replaceAll('Û', 'U')
        .replaceAll('Ü', 'U')
        .replaceAll('Ç', 'C')
        .replaceAll('Î', 'I')
        .replaceAll('Ï', 'I');
  }

  /// Maps normalized key → canonical field name (resume, pointsForts, …).
  static String? _canonicalFieldForKey(String norm) {
    switch (norm) {
      case 'RESUME':
      case 'SUMMARY':
      case 'SYNOPSIS':
      case 'APERCEU':
      case 'APERCU':
      case 'OVERVIEW':
      case 'INTRO':
      case 'INTRODUCTION':
        return 'resume';

      case 'POINTS_FORTS':
      case 'POINTS_FORT':
      case 'POINT_FORTS':
      case 'POINTSFORTS':
      case 'POINTS_FORCES':
      case 'FORCES':
      case 'STRENGTHS':
        return 'pointsForts';

      case 'POINTS_FAIBLES':
      case 'POINTS_FAIBLE':
      case 'POINT_FAIBLES':
      case 'POINTSFAIBLES':
      case 'FAIBLESSES':
      case 'WEAKNESSES':
      case 'LACUNES':
        return 'pointsFaibles';

      case 'RECOMMANDATIONS':
      case 'RECOMMANDATION':
      case 'RECOMMENDATIONS':
      case 'RECOMMENDATION':
      case 'RECO':
      case 'RECOS':
      case 'SUGGESTIONS':
        return 'recommandations';

      case 'CONCLUSION':
      case 'CONCLUSIONS':
      case 'CLOSING':
        return 'conclusion';
      default:
        return null;
    }
  }

  static String _coerceFieldValue(dynamic v) {
    if (v == null) return '';
    if (v is String) return v.trim();
    if (v is num || v is bool) return v.toString();
    if (v is List) {
      final buf = <String>[];
      for (final item in v) {
        final s = _coerceFieldValue(item);
        if (s.isNotEmpty) buf.add(s);
      }
      return buf.join('\n');
    }
    if (v is Map) {
      return v.entries
          .map((e) => '${e.key}: ${_coerceFieldValue(e.value)}')
          .join('\n');
    }
    return v.toString();
  }

  factory AiReport._fromFlexibleFieldMap(
    Map<String, dynamic> merged, {
    List<String>? unmappedHintKeys,
  }) {
    var resume = '';
    var pointsForts = '';
    var pointsFaibles = '';
    var recommandations = '';
    var conclusion = '';

    void put(String canon, String value) {
      if (value.isEmpty) return;
      if (canon == 'resume') {
        resume = value;
      } else if (canon == 'pointsForts') {
        pointsForts = value;
      } else if (canon == 'pointsFaibles') {
        pointsFaibles = value;
      } else if (canon == 'recommandations') {
        recommandations = value;
      } else if (canon == 'conclusion') {
        conclusion = value;
      }
    }

    var sawField = false;
    for (final e in merged.entries) {
      final norm = _normalizeKeyForLookup(e.key);
      final canon = _canonicalFieldForKey(norm);
      if (canon == null) continue;
      sawField = true;
      final text = _coerceFieldValue(e.value);
      if (text.isEmpty) continue;
      put(canon, text);
    }

    if (!sawField && unmappedHintKeys != null && unmappedHintKeys.isNotEmpty) {
      debugPrint(
        '[AI_REPORT] ⚠ no known report keys matched; '
        'input keys: ${unmappedHintKeys.join(", ")}',
      );
    }

    final r = AiReport(
      resume:          resume,
      pointsForts:     pointsForts,
      pointsFaibles:   pointsFaibles,
      recommandations: recommandations,
      conclusion:      conclusion,
    );

    if (r.resume.isNotEmpty) {
      debugPrint('[AI_REPORT] parsed resume OK (${r.resume.length} chars)');
    }
    if (r.pointsForts.isNotEmpty) {
      debugPrint('[AI_REPORT] parsed pointsForts OK (${r.pointsForts.length} chars)');
    }
    if (r.pointsFaibles.isNotEmpty) {
      debugPrint('[AI_REPORT] parsed pointsFaibles OK (${r.pointsFaibles.length} chars)');
    }
    if (r.recommandations.isNotEmpty) {
      debugPrint(
        '[AI_REPORT] parsed recommandations OK (${r.recommandations.length} chars)',
      );
    }
    if (r.conclusion.isNotEmpty) {
      debugPrint('[AI_REPORT] parsed conclusion OK (${r.conclusion.length} chars)');
    }

    return r;
  }
}
