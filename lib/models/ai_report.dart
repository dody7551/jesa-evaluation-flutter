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

  factory AiReport.fromJson(Map<String, dynamic> json) {
    String s(String key) =>
        (json[key] as String?)?.trim() ?? '';

    return AiReport(
      resume:          s('resume'),
      pointsForts:     s('pointsForts'),
      pointsFaibles:   s('pointsFaibles'),
      recommandations: s('recommandations'),
      conclusion:      s('conclusion'),
    );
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
}
