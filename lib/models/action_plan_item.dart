import 'package:flutter/foundation.dart';

/// Local action plan row for an audit axis / pillar (V1 — offline).
///
/// JSON shape aligns with a future Spring Boot resource, e.g.:
/// `{ id, axeName, recommendation, responsible, deadline, completionPercent, createdAt }`.
@immutable
class ActionPlanItem {
  const ActionPlanItem({
    required this.id,
    required this.axeName,
    required this.recommendation,
    required this.responsible,
    required this.deadline,
    required this.completionPercent,
    required this.createdAt,
    this.pendingFirstSave = false,
  }) : assert(completionPercent >= 0 && completionPercent <= 100);

  final String id;
  final String axeName;
  final String recommendation;
  final String responsible;
  final DateTime deadline;

  /// One of 0, 25, 50, 75, 100 (industrial UX tiers).
  final int completionPercent;
  final DateTime createdAt;

  /// True until first successful [ActionPlanLocalRepository.update] (new row UX).
  final bool pendingFirstSave;

  /// Allowed completion steps for UI / persistence validation.
  static const List<int> completionSteps = [0, 25, 50, 75, 100];

  static int normalizeCompletion(int value) {
    if (value <= 12) return 0;
    if (value <= 37) return 25;
    if (value <= 62) return 50;
    if (value <= 87) return 75;
    return 100;
  }

  factory ActionPlanItem.fromJson(Map<String, dynamic> json) {
    return ActionPlanItem(
      id: json['id'] as String? ?? '',
      axeName: json['axeName'] as String? ?? '',
      recommendation: json['recommendation'] as String? ?? '',
      responsible: json['responsible'] as String? ?? '',
      deadline: DateTime.tryParse(json['deadline'] as String? ?? '') ??
          DateTime.now(),
      completionPercent:
          normalizeCompletion((json['completionPercent'] as num?)?.toInt() ?? 0),
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      pendingFirstSave: json['pendingFirstSave'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'axeName': axeName,
        'recommendation': recommendation,
        'responsible': responsible,
        'deadline': deadline.toIso8601String(),
        'completionPercent': completionPercent,
        'createdAt': createdAt.toIso8601String(),
        'pendingFirstSave': pendingFirstSave,
      };

  ActionPlanItem copyWith({
    String? id,
    String? axeName,
    String? recommendation,
    String? responsible,
    DateTime? deadline,
    int? completionPercent,
    DateTime? createdAt,
    bool? pendingFirstSave,
  }) {
    return ActionPlanItem(
      id: id ?? this.id,
      axeName: axeName ?? this.axeName,
      recommendation: recommendation ?? this.recommendation,
      responsible: responsible ?? this.responsible,
      deadline: deadline ?? this.deadline,
      completionPercent: completionPercent != null
          ? normalizeCompletion(completionPercent)
          : this.completionPercent,
      createdAt: createdAt ?? this.createdAt,
      pendingFirstSave: pendingFirstSave ?? this.pendingFirstSave,
    );
  }
}
