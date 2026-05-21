import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Industrial audit score mapping (Flutter-only). Backend keeps levels 1–4.

/// Fixed % markers on thermometer UIs (matches [levelToPercent] anchors 1–4).
const List<double> kIndustrialThermometerMilestones = [0, 35, 70, 100];

int _discretePercentStrict(int level) {
  return switch (level) {
    1 => 0,
    2 => 35,
    3 => 70,
    4 => 100,
    _ => 0,
  };
}

/// Maps a question level (1–4) to its industrial percentage.
/// Values outside 1–4 clamp to 0% below range and 100% above.
int levelToPercent(int level) {
  if (level < 1) {
    if (kDebugMode) {
      debugPrint('[SCORE_ENGINE] old=$level mapped=0');
    }
    return 0;
  }
  if (level > 4) {
    if (kDebugMode) {
      debugPrint('[SCORE_ENGINE] old=$level mapped=100');
    }
    return 100;
  }
  final mapped = _discretePercentStrict(level);
  if (kDebugMode) {
    debugPrint('[SCORE_ENGINE] old=$level mapped=$mapped');
  }
  return mapped;
}

/// Industrial maturity label for discrete level 1–4.
/// Use [english: true] for Elementary / Basic / Advanced / Excellent.
String levelLabel(int level, {String fallback = '—', bool english = false}) {
  if (level < 1 || level > 4) return fallback;
  if (english) {
    return switch (level) {
      1 => 'Elementary',
      2 => 'Basic',
      3 => 'Advanced',
      4 => 'Excellent',
      _ => fallback,
    };
  }
  return switch (level) {
    1 => 'Élémentaire',
    2 => 'Basique',
    3 => 'Avancé',
    4 => 'Excellent',
    _ => fallback,
  };
}

/// Libellé industriel pour bandes grossières (ex. historique : rouge / orange / vert).
/// [highThreshold] / [midThreshold] alignés sur les couleurs des cartes (p. ex. 80 / 50).
String coarseTierLabelFromPercent(
  double pct, {
  bool english = false,
  double highThreshold = 80,
  double midThreshold = 50,
}) {
  final level = pct >= highThreshold
      ? 4
      : pct >= midThreshold
          ? 2
          : 1;
  final label = levelLabel(level, english: english);
  if (kDebugMode) {
    debugPrint('[LABEL_ENGINE] level=$level label=$label');
  }
  return label;
}

/// Couleur industrielles (jauge / thermomètre): 1 rouge … 4 bleu.
Color industrialLevelColor(int level) {
  return switch (level.clamp(1, 4)) {
    1 => const Color(0xFFE53935),
    2 => const Color(0xFFF9A825),
    3 => const Color(0xFF43A047),
    4 => const Color(0xFF1E88E5),
    _ => const Color(0xFF90A4AE),
  };
}

/// Couleur de jauge pour un % affiché (paliers [industrialDiscreteLevelFromPercent]).
Color industrialGaugeColorForPercent(double pct) {
  if (pct.isNaN || pct.isInfinite) return industrialLevelColor(1);
  return industrialLevelColor(industrialDiscreteLevelFromPercent(pct));
}

/// Tier 1–4 from display %; same breakpoints as [getLevel] in `audit_logic.dart`.
int industrialDiscreteLevelFromPercent(double pct) {
  if (pct.isNaN || pct.isInfinite) return 1;
  if (pct < 40) return 1;
  if (pct < 70) return 2;
  if (pct < 90) return 3;
  return 4;
}

/// Readable maturity label from a 0–100 industrial display percentage.
String industrialMaturityLabelFromPercent(double pct,
    {bool english = false, bool logLabel = true}) {
  final level = industrialDiscreteLevelFromPercent(pct);
  final label = levelLabel(level, english: english);
  if (logLabel && kDebugMode) {
    debugPrint('[LABEL_ENGINE] level=$level label=$label');
  }
  return label;
}

/// Mean of industrial percentages for each answered level (empty → 0, no NaN).
/// Each level maps strictly: 1→0, 2→35, 3→70, 4→100 (no interpolation).
double averageIndustrialPercentFromLevels(Iterable<int> levels) {
  final list = levels.toList();
  if (kDebugMode) {
    final mapped = list
        .map((l) {
          if (l < 1) return 0;
          if (l > 4) return 100;
          return _discretePercentStrict(l);
        })
        .toList();
    final avg =
        list.isEmpty ? 0.0 : mapped.reduce((a, b) => a + b) / mapped.length;
    debugPrint(
      '[SCORE_DEBUG] averageIndustrialPercentFromLevels levels=$list '
      'mapped=$mapped average=$avg',
    );
  }
  if (list.isEmpty) return 0;
  var sum = 0;
  for (final l in list) {
    if (l < 1) {
      sum += 0;
    } else if (l > 4) {
      sum += 100;
    } else {
      sum += _discretePercentStrict(l);
    }
  }
  return sum / list.length;
}

/// Piecewise-linear mapping for an average level in \[1, 4\] onto industrial %.
/// **Legacy only** (API / historique sans liste de niveaux) — préférer
/// [averageIndustrialPercentFromLevels] dès que les réponses 1–4 sont connues.
double averageLevelToIndustrialPercent(double avgLevel) {
  if (avgLevel.isNaN || avgLevel.isInfinite) return 0;
  if (kDebugMode) {
    debugPrint(
      '[SCORE_DEBUG] averageLevelToIndustrialPercent (legacy interpolation) '
      'avgLevel=$avgLevel',
    );
  }
  if (avgLevel <= 1) return 0;
  if (avgLevel >= 4) return 100;
  final lo = avgLevel.floor();
  final hi = avgLevel.ceil();
  if (lo == hi) return _discretePercentStrict(lo).toDouble();
  final t = avgLevel - lo;
  final pLo = _discretePercentStrict(lo).toDouble();
  final pHi = _discretePercentStrict(hi).toDouble();
  return pLo + t * (pHi - pLo);
}

/// History items and similar: backend [score] is usually average level 0–4.
/// If [score] > 4, it is treated as an already-normalized 0–100 value.
double displayPercentFromHistoryScore(double score) {
  if (score.isNaN || score.isInfinite) return 0;
  if (score > 4) {
    final p = score.clamp(0.0, 100.0);
    if (kDebugMode) {
      debugPrint(
        '[SCORE_DEBUG] displayPercentFromHistoryScore raw=$score → $p (treated as %)');
    }
    return p;
  }
  if (score <= 0) return 0;
  final p = averageLevelToIndustrialPercent(score);
  if (kDebugMode) {
    debugPrint(
      '[SCORE_DEBUG] displayPercentFromHistoryScore raw=$score → $p '
      '(legacy interpolation)',
    );
  }
  return p;
}

/// Resolves global or axis display % from API [rawScore] (1–4 average).
/// **Legacy:** interpolates when [rawScore] ∈ [0,4]. Préférer
/// [averageIndustrialPercentFromLevels] côté UI après soumission.
double displayPercentFromEvaluationScore(
  double rawScore,
  double? jsonPercentage,
) {
  if (rawScore.isNaN || rawScore.isInfinite) return 0;
  if (rawScore > 4) {
    final p = (jsonPercentage ?? rawScore).clamp(0.0, 100.0);
    if (kDebugMode) {
      debugPrint(
        '[SCORE_DEBUG] displayPercentFromEvaluationScore rawScore=$rawScore '
        'jsonPct=$jsonPercentage → $p (raw treated as %)',
      );
    }
    return p;
  }
  final p =
      averageLevelToIndustrialPercent(rawScore.clamp(0.0, 4.0));
  if (kDebugMode) {
    debugPrint(
      '[SCORE_DEBUG] displayPercentFromEvaluationScore rawScore=$rawScore '
      'jsonPct=$jsonPercentage → $p (legacy interpolation)',
    );
  }
  return p;
}

/// "2.5/4" style string from backend average level.
String formatAverageLevelOutOf4(double averageLevel) {
  if (averageLevel.isNaN || averageLevel.isInfinite) return '0/4';
  final v = averageLevel.clamp(0.0, 4.0);
  final s = v % 1 == 0 ? v.toInt().toString() : v.toStringAsFixed(1);
  return '$s/4';
}
