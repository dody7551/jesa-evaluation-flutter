import 'package:flutter/foundation.dart';

/// Représente une évaluation avec score, taux de complétude, statut et score total.
class Evaluation {
  final double score;
  final double completionRate;
  final String status;
  final int totalScore;

  Evaluation({
    required this.score,
    required this.completionRate,
    required this.status,
    required this.totalScore,
  });

  /// Crée une instance d'Evaluation à partir d'un objet JSON.
  factory Evaluation.fromJson(Map<String, dynamic> json) {
    return Evaluation(
      score: (json['score'] is int)
          ? (json['score'] as int).toDouble()
          : (json['score'] as double? ?? 0.0),
      completionRate: (json['completionRate'] is int)
          ? (json['completionRate'] as int).toDouble()
          : (json['completionRate'] as double? ?? 0.0),
      status: json['status'] as String? ?? 'unknown',
      totalScore: json['totalScore'] as int? ?? 0,
    );
  }

  /// Convertit l'Evaluation en objet JSON.
  Map<String, dynamic> toJson() {
    return {
      'score': score,
      'completionRate': completionRate,
      'status': status,
      'totalScore': totalScore,
    };
  }

  @override
  String toString() =>
      'Evaluation(score: $score, completionRate: $completionRate%, status: $status, totalScore: $totalScore)';
}
