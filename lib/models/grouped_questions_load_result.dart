import 'audit_axe.dart';

/// Outcome of GET /audit/questions/grouped — axis list plus audit-wide question total
/// from backend metadata (never derived from lazy-loaded [AuditAxe.questions]).
class GroupedQuestionsLoadResult {
  final List<AuditAxe> axes;

  /// Total questions in the audit (all axes), from JSON root or sum of per-axis
  /// [AuditAxe.declaredQuestionCount] when all axes declare it.
  final int? auditTotalQuestions;

  const GroupedQuestionsLoadResult({
    required this.axes,
    this.auditTotalQuestions,
  });
}
