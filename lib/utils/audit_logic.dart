import 'package:flutter/material.dart';

import 'score_engine.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Niveaux de maturité
// ─────────────────────────────────────────────────────────────────────────────

enum AuditLevel { faible, moyen, bon, excellent }

/// Convertit une moyenne 1–4 en pourcentage industriel ; si [score] > 4, traité comme % déjà calibré.
/// **Préférer [averageIndustrialPercentFromLevels] avec la liste des niveaux réels.**
@Deprecated('Utiliser averageIndustrialPercentFromLevels(levels) ou displayPercentFromHistoryScore')
double scoreToPct(double score) {
  if (score.isNaN || score.isInfinite) return 0;
  if (score > 4) return score.clamp(0.0, 100.0);
  if (score <= 0) return 0;
  return averageLevelToIndustrialPercent(score);
}

/// Détermine le niveau (enum) à partir d'un pourcentage (0-100).
///
/// Seuils alignés sur les paliers d'affichage ; les libellés UI utilisent
/// [AuditLevelX.label] → terminologie industrielle (Élémentaire…Excellent).
AuditLevel getLevel(double pct) {
  final n = industrialDiscreteLevelFromPercent(pct);
  return switch (n) {
    1 => AuditLevel.faible,
    2 => AuditLevel.moyen,
    3 => AuditLevel.bon,
    4 => AuditLevel.excellent,
    _ => AuditLevel.faible,
  };
}

// ── Accesseurs par niveau ────────────────────────────────────────────────────

extension AuditLevelX on AuditLevel {
  String get label => levelLabel(switch (this) {
        AuditLevel.faible => 1,
        AuditLevel.moyen => 2,
        AuditLevel.bon => 3,
        AuditLevel.excellent => 4,
      });

  Color get color => switch (this) {
        AuditLevel.faible    => const Color(0xFFD95F5F), // rouge doux
        AuditLevel.moyen     => const Color(0xFFE67E22), // orange doux
        AuditLevel.bon       => const Color(0xFF2D7DD2), // bleu doux
        AuditLevel.excellent => const Color(0xFF3DAA6D), // vert doux
      };

  IconData get icon => switch (this) {
        AuditLevel.faible    => Icons.warning_amber_rounded,
        AuditLevel.moyen     => Icons.trending_up_rounded,
        AuditLevel.bon       => Icons.thumb_up_rounded,
        AuditLevel.excellent => Icons.verified_rounded,
      };

  /// Description courte affichée dans les badges.
  String get description => switch (this) {
        AuditLevel.faible =>
          'Niveau élémentaire — des actions correctives sont à prévoir.',
        AuditLevel.moyen =>
          'Niveau basique — des améliorations ciblées sont possibles.',
        AuditLevel.bon =>
          'Niveau avancé — solide maîtrise, continuez à progresser.',
        AuditLevel.excellent =>
          'Niveau excellent — performance exemplaire, maintenez le cap !',
      };
}

// ─────────────────────────────────────────────────────────────────────────────
// Recommandations
// ─────────────────────────────────────────────────────────────────────────────

/// Retourne une liste de recommandations en fonction du score (0-100).
List<String> getRecommendations(double pct) {
  if (pct < 50) {
    return [
      'Améliorer la planification de la maintenance',
      'Mettre en place des procédures standards',
      'Former les équipes aux bonnes pratiques',
      'Définir des indicateurs de performance clairs',
    ];
  }
  if (pct <= 80) {
    return [
      'Optimiser les processus existants',
      'Renforcer le suivi des KPI',
      'Améliorer la communication interne',
      'Documenter les procédures pour pérenniser les acquis',
    ];
  }
  return [
    'Maintenir les bonnes pratiques en place',
    'Automatiser davantage les processus',
    'Partager les bonnes pratiques entre équipes',
    'Explorer des axes d\'innovation continue',
  ];
}

// ─────────────────────────────────────────────────────────────────────────────
// Widget : Badge de niveau
// ─────────────────────────────────────────────────────────────────────────────

/// Affiche un badge coloré indiquant le niveau de maturité.
class AuditLevelBadge extends StatelessWidget {
  final AuditLevel level;
  final bool       large;

  const AuditLevelBadge({super.key, required this.level, this.large = false});

  @override
  Widget build(BuildContext context) {
    final color    = level.color;
    final fontSize = large ? 13.0 : 11.0;
    final iconSize = large ? 16.0 : 13.0;
    final hPad     = large ? 14.0 : 10.0;
    final vPad     = large ? 7.0  : 5.0;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: EdgeInsets.symmetric(horizontal: hPad, vertical: vPad),
      decoration: BoxDecoration(
        color: color.withAlpha(28),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withAlpha(120), width: 1.5),
        boxShadow: [BoxShadow(color: color.withAlpha(60), blurRadius: 10)],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(level.icon, color: color, size: iconSize),
          const SizedBox(width: 5),
          Text(
            level.label.toUpperCase(),
            style: TextStyle(
              color:       color,
              fontSize:    fontSize,
              fontWeight:  FontWeight.w800,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Widget : Section recommandations
// ─────────────────────────────────────────────────────────────────────────────

class RecommendationsCard extends StatelessWidget {
  final double scorePct;

  const RecommendationsCard({super.key, required this.scorePct});

  @override
  Widget build(BuildContext context) {
    final items = getRecommendations(scorePct);
    final level = getLevel(scorePct);
    final color = level.color;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withAlpha(80)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(10),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Titre
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color.withAlpha(30),
                  border: Border.all(color: color.withAlpha(80)),
                ),
                child: Icon(Icons.lightbulb_rounded, color: color, size: 16),
              ),
              const SizedBox(width: 10),
              const Text(
                'Recommandations',
                style: TextStyle(
                  color: Color(0xFF1A2B42),
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  letterSpacing: -0.2,
                ),
              ),
              const Spacer(),
              AuditLevelBadge(level: level),
            ],
          ),
          const SizedBox(height: 14),

          // Liste des recommandations
          ...items.asMap().entries.map(
            (entry) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: color.withAlpha(40),
                    ),
                    child: Center(
                      child: Text(
                        '${entry.key + 1}',
                        style: TextStyle(
                          color: color,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      entry.value,
                      style: const TextStyle(
                        color: Color(0xFF4A6080),
                        fontSize: 13,
                        height: 1.4,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
