// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get appTitle => 'Audit IA';

  @override
  String get generateReport => 'Générer rapport IA';

  @override
  String get generateReportDisabled => 'Répondez d\'abord aux questions';

  @override
  String get finishAudit => 'Terminer audit';

  @override
  String get finishAuditQuestions => 'Terminer l\'audit (partiel possible)';

  @override
  String get axesAudit => 'Axes d\'audit';

  @override
  String get assistantIA => 'Assistant IA';

  @override
  String get assistantSubtitle => 'Commandez l\'interface en langage naturel';

  @override
  String get clearConversation => 'Effacer';

  @override
  String get summary => 'Résumé';

  @override
  String get strengths => 'Points forts';

  @override
  String get weaknesses => 'Points faibles';

  @override
  String get recommendations => 'Recommandations';

  @override
  String get conclusion => 'Conclusion';

  @override
  String get aiReportTitle => 'Rapport IA';

  @override
  String get aiReportCardSubtitle =>
      'Générer une analyse intelligente de vos audits';

  @override
  String get submitAuditDisabledHint => 'Répondre à au moins une question';

  @override
  String get languageFrench => 'Français';

  @override
  String get languageEnglish => 'Anglais';

  @override
  String get loginWelcome => 'Bienvenue';

  @override
  String get loginSubtitle => 'Connectez-vous pour commencer\nl\'évaluation';

  @override
  String get loginCardTitle => 'Connexion';

  @override
  String get loginEnterCredentials => 'Entrez vos identifiants pour accéder';

  @override
  String get usernameLabel => 'Nom d\'utilisateur';

  @override
  String get usernameHint => 'ex: jean.dupont';

  @override
  String get loginUsernameRequired => 'Le nom d\'utilisateur est requis';

  @override
  String get loginOr => 'ou';

  @override
  String get loginSignIn => 'Se connecter';

  @override
  String get loginBiometricChecking => 'Vérification biométrique…';

  @override
  String get loginBiometricSignIn => 'Se connecter avec empreinte';

  @override
  String get loginBiometricAuthenticating => 'Authentification…';

  @override
  String get retry => 'Réessayer';

  @override
  String get cancel => 'Annuler';

  @override
  String get loading => 'Chargement…';

  @override
  String get continueLabel => 'Continuer';

  @override
  String get appBrandShort => 'IA';

  @override
  String get greetingMorning => 'Bonjour';

  @override
  String get greetingAfternoon => 'Bon après-midi';

  @override
  String get greetingEvening => 'Bonsoir';

  @override
  String get dashboardTitle => 'Tableau de bord';

  @override
  String get dashboardSubtitle => 'Vue d\'ensemble de vos évaluations';

  @override
  String get refreshTooltip => 'Actualiser';

  @override
  String get metricTotal => 'Total';

  @override
  String get metricAverage => 'Moyenne';

  @override
  String get metricBest => 'Meilleur';

  @override
  String get metricDash => '—';

  @override
  String get scoreGlobalLabel => 'Score global';

  @override
  String get chartScoreEvolution => 'Évolution des scores';

  @override
  String get chartScorePerAxis => 'Score par axe';

  @override
  String evaluationsCountShort(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count évaluations',
      one: '1 évaluation',
    );
    return '$_temp0';
  }

  @override
  String get legendExcellentThreshold => 'Excellent  ≥ 75 %';

  @override
  String get legendMediumThreshold => 'Basique  ≥ 50 %';

  @override
  String get legendWeakThreshold => 'Élémentaire  < 50 %';

  @override
  String get detailPerAxis => 'Détail par axe';

  @override
  String axesCountLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count axes',
      one: '1 axe',
    );
    return '$_temp0';
  }

  @override
  String get historyAuditsTitle => 'Historique des Audits';

  @override
  String evaluationsCompletedSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count évaluations effectuées',
      one: '1 évaluation effectuée',
      zero: 'Aucune évaluation enregistrée',
    );
    return '$_temp0';
  }

  @override
  String get emptyEvaluationsTitle => 'Aucune évaluation pour l\'instant';

  @override
  String get emptyEvaluationsHint =>
      'Complétez votre première évaluation\npour voir vos résultats ici.';

  @override
  String get statusExcellent => 'EXCELLENT';

  @override
  String get statusMedium => 'BASIQUE';

  @override
  String get statusWeak => 'ÉLÉMENTAIRE';

  @override
  String get statusIncomplete => 'INCOMPLET';

  @override
  String get statusGood => 'AVANCÉ';

  @override
  String get selectSiteHeadline => 'Choisissez\nun site';

  @override
  String get selectSiteSubtitle => 'Sélectionnez le site à évaluer';

  @override
  String get selectSiteManualOr => 'ou choisissez manuellement';

  @override
  String get selectSiteTapHint => 'Appuyer pour sélectionner';

  @override
  String get gpsAuto => 'GPS Auto';

  @override
  String get scanQr => 'Scan QR';

  @override
  String get auditStartHeadline => 'Démarrer\nun audit';

  @override
  String get auditStartSubtitle =>
      'Sélectionnez votre société et votre site\navant de commencer.';

  @override
  String get fieldAuditorName => 'Nom de l\'auditeur';

  @override
  String get fieldAuditorHint => 'ex: Jean Dupont';

  @override
  String get fieldAuditorRequired => 'Le nom de l\'auditeur est requis';

  @override
  String get fieldCompany => 'Société';

  @override
  String get fieldSite => 'Site';

  @override
  String get loadingCompanies => 'Chargement des sociétés…';

  @override
  String get noCompanyAvailable => 'Aucune société disponible';

  @override
  String get hintSelectCompany => 'Sélectionner une société';

  @override
  String get loadingSites => 'Chargement des sites…';

  @override
  String get noSitesForCompany => 'Aucun site pour cette société';

  @override
  String get hintSelectSiteOptional => 'Sélectionner un site (optionnel)';

  @override
  String get fieldEntity => 'Entité';

  @override
  String get hintSelectEntity => 'Sélectionner une entité';

  @override
  String get selectEntityRequired => 'Veuillez sélectionner une entité.';

  @override
  String get questionCommentHint => 'Commentaire (optionnel)';

  @override
  String get questionPhotosLabel => 'Photos';

  @override
  String get questionPhotosCamera => 'Caméra';

  @override
  String get questionPhotosGallery => 'Galerie';

  @override
  String get questionPhotosNeedScore =>
      'Choisissez d’abord un niveau pour cette question afin d’ajouter des photos.';

  @override
  String get buttonNewAudit => 'Nouveau audit';

  @override
  String get buttonContinueAudit => 'Continuer un audit';

  @override
  String get restoringProgress => 'Restauration de la progression…';

  @override
  String globalProgressQuestions(int answered, int total, int pct) {
    return '$answered / $total questions répondues  •  $pct %';
  }

  @override
  String get axesStaleWarning =>
      'Axes non actualisés — affichage de la dernière version connue.';

  @override
  String get loadAxesErrorTitle => 'Impossible de charger les axes';

  @override
  String axesAuditedCaption(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count axes audités',
      one: '1 axe audité',
    );
    return '$_temp0';
  }

  @override
  String get noAxesFromServer => 'Aucun axe reçu du serveur.';

  @override
  String get axisStatusCompleted => 'Terminé';

  @override
  String get axisStatusInProgress => 'En cours';

  @override
  String get axisStatusNotStarted => 'Non démarré';

  @override
  String axisProgressLine(int answered, int total, int pct) {
    return '$answered / $total questions  •  $pct %';
  }

  @override
  String questionsRemainingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count restantes',
      one: '$count restante',
    );
    return '$_temp0';
  }

  @override
  String get inProgressChip => 'En cours';

  @override
  String get relativeTimeJustNow => 'à l\'instant';

  @override
  String relativeTimeMinutes(int minutes) {
    return 'il y a $minutes min';
  }

  @override
  String get quizLevelElementary => 'Élémentaire';

  @override
  String get quizLevelBasic => 'Basique';

  @override
  String get quizLevelAdvanced => 'Avancé';

  @override
  String get quizLevelExcellent => 'Excellent';

  @override
  String get ratingPoor => 'Élémentaire';

  @override
  String get ratingFair => 'Basique';

  @override
  String get ratingGood => 'Avancé';

  @override
  String get ratingExcellent => 'Excellent';

  @override
  String get auditSavedSnack => 'Audit sauvegardé';

  @override
  String get submitErrorTitle => 'Erreur d\'envoi';

  @override
  String get saveButtonDefault => 'Sauvegarder';

  @override
  String get finishAuditDefault => 'Terminer l\'audit';

  @override
  String get completionRateLabel => 'Taux de complétude';

  @override
  String questionsAnsweredOf(int answered, int total) {
    return '$answered / $total questions';
  }

  @override
  String agentFeedbackUnknown(String action) {
    return 'Action « $action » non reconnue.';
  }

  @override
  String agentFeedbackUpdateWidget(String target, String props) {
    return 'Widget « $target » mis à jour ($props).';
  }

  @override
  String agentFeedbackChangeChart(String type, String colorPart) {
    return 'Graphique changé : $type$colorPart.';
  }

  @override
  String agentFeedbackExecuted(String action) {
    return 'Action « $action » exécutée.';
  }

  @override
  String get resultEvaluationTitle => 'Résultats de l\'Évaluation';

  @override
  String resultAxisNumber(int index) {
    return 'Axe $index';
  }

  @override
  String get resultScoreGlobal => 'Score global';

  @override
  String get resultStatAvgShort => 'Score moy.';

  @override
  String get resultStatLevel => 'Niveau';

  @override
  String get resultStatPoints => 'Pts obtenus';

  @override
  String get resultStatGlobalScore => 'Score global';

  @override
  String get resultStatCompleted => 'Complété';

  @override
  String get resultGaugeAxisScore => 'Score de l\'axe';

  @override
  String get resultGaugeCompletion => 'Taux de complétude';

  @override
  String get resultByAxis => 'Résultats par axe';

  @override
  String get resultGlobalSummary => 'Résultats globaux';

  @override
  String get resultBackHome => 'Retour à l\'accueil';

  @override
  String get resultViewHistory => 'Voir l\'historique';

  @override
  String get resultCompletionSectionTitle => 'Complétion de l’audit';

  @override
  String resultCompletionAnsweredLine(int answered, int total) {
    return '$answered / $total questions répondues';
  }

  @override
  String resultCompletionPercentLine(int pct) {
    return '$pct% complété';
  }

  @override
  String get resultCompletionDetailsUnknown =>
      'Détail des questions indisponible — affichage du taux global de complétion.';

  @override
  String get distributionLevels => 'Distribution des niveaux';

  @override
  String get scoreObtainedVsPotential => 'Score obtenu vs potentiel';

  @override
  String get scoreReached => 'Score atteint';

  @override
  String get potentialRemaining => 'Potentiel\nrestant';

  @override
  String get rawScore => 'Score brut';

  @override
  String get pointsAbbr => 'pts';

  @override
  String get radarProfileByAxis => 'Profil radar par axe';

  @override
  String get radarMinThreeThemesHint =>
      'Au moins 3 thèmes sont nécessaires pour afficher le profil radar.';

  @override
  String get axisRadarTapHint =>
      'Touchez un point du radar pour voir le diagnostic.';

  @override
  String get axisRadarFallbackMessage =>
      'Cet axe ne possède pas assez de catégories pour générer un radar détaillé.';

  @override
  String get axisRadarFallbackWeakHeading =>
      'Priorité — réponses faibles ou manquantes';

  @override
  String get axisRadarFallbackNoWeak =>
      'Aucune réponse faible ou manquante sur cet axe. Ouvrez le questionnaire pour revoir ou ajuster une réponse.';

  @override
  String get axisRadarFallbackEmptyAxis =>
      'Aucune question n\'est encore chargée pour cet axe. Ouvrez le questionnaire pour les charger et y répondre.';

  @override
  String get axisDiagnosticTitle => 'Diagnostic';

  @override
  String get axisDiagnosticSelectPrompt =>
      'Sélectionnez une catégorie sur le radar pour afficher les questions associées.';

  @override
  String get axisDiagnosticNoQuestions =>
      'Aucune question associée à cette catégorie.';

  @override
  String axisAnswerLabel(int level, String label) {
    return 'Réponse : $level ($label)';
  }

  @override
  String get axisAnswerNotRecorded => 'Non répondue';

  @override
  String get axisOpenInQuestionnaire => 'Voir dans le questionnaire';

  @override
  String get axisDetailRadarLoading => 'Chargement du radar des catégories…';

  @override
  String get axisDetailNoThemeData =>
      'Aucune répartition par catégories n\'est disponible pour cet axe.';

  @override
  String globalProgressAnswersOnly(int count) {
    return '$count réponses enregistrées';
  }

  @override
  String axisProgressNoAxisTotal(int answered) {
    return '$answered réponses sur cet axe';
  }

  @override
  String get pieUnavailableZeros =>
      'Pourcentages nuls — camembert indisponible.';

  @override
  String get scoreWord => 'score';

  @override
  String get na => 'N/A';

  @override
  String get aiSectionEmpty => 'Aucun contenu disponible pour cette section.';

  @override
  String get aiHeroTitle => 'Analyse intelligente';

  @override
  String get aiHeroSubtitle =>
      'Génération d\'un rapport complet basé\nsur vos données d\'audit.';

  @override
  String get aiEmptyReport => 'Le rapport généré ne contient\naucune donnée.';

  @override
  String get chartTypeRadar => 'Radar';

  @override
  String get chartTypeBar => 'Barres';

  @override
  String get chartTypeLine => 'Courbe';

  @override
  String get chartTypePie => 'Camembert';

  @override
  String get historyFilterAll => 'Tous';

  @override
  String get historyFilterInProgress => 'En cours';

  @override
  String get historyFilterCompleted => 'Terminés';

  @override
  String get historyStatusExcellent => 'Excellent';

  @override
  String get historyStatusMedium => 'Basique';

  @override
  String get historyStatusWeak => 'Élémentaire';

  @override
  String get dateEmDash => '—';

  @override
  String get resumeAuditTitle => 'Audit en cours';

  @override
  String get resumeAuditPrompt =>
      'Vous avez un audit en cours. Voulez-vous continuer ?';

  @override
  String get resumeRestart => 'Recommencer';

  @override
  String answersSavedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count réponses sauvegardées',
      one: '$count réponse sauvegardée',
    );
    return '$_temp0';
  }

  @override
  String relativeTimeHours(int hours) {
    return 'il y a $hours h';
  }

  @override
  String relativeTimeDays(int days) {
    return 'il y a $days j';
  }

  @override
  String get errorPrefix => 'Erreur : ';

  @override
  String questionsAnsweredThisAxis(int answered, int total) {
    return '$answered / $total questions (cet axe)';
  }

  @override
  String averageScoreAbbrev(String value) {
    return 'Moy. $value';
  }

  @override
  String get aiGenerationError => 'Erreur de génération';

  @override
  String get historyDetailScore => 'Score';

  @override
  String get historyDetailCompletion => 'Complétion';

  @override
  String get resultSummaryRadarAxesLegendTitle => 'Axes de l\'audit';

  @override
  String get actionPlanSectionTitle => 'Plan d\'action';

  @override
  String get actionPlanAddAction => 'Ajouter une action';

  @override
  String get actionPlanHighMaturityHint =>
      'Cet axe présente déjà un très bon niveau de maturité. Peu d\'actions correctives sont nécessaires.';

  @override
  String get actionPlanEmptyState =>
      'Aucune action pour l\'instant. Ajoutez une recommandation pour le suivi.';

  @override
  String get actionPlanRecommendation => 'Recommandation';

  @override
  String get actionPlanRecommendationHint => 'Décrire l\'action recommandée…';

  @override
  String get actionPlanResponsible => 'Responsable';

  @override
  String get actionPlanResponsibleHint => 'Ex. Chef maintenance';

  @override
  String get actionPlanDeadline => 'Échéance';

  @override
  String get actionPlanSelectDate => 'Choisir une date';

  @override
  String get actionPlanProgress => 'Avancement';

  @override
  String actionPlanProgressPercent(int percent) {
    return '$percent %';
  }

  @override
  String get actionPlanEdit => 'Modifier';

  @override
  String get actionPlanSave => 'Sauvegarder';

  @override
  String get actionPlanRemove => 'Supprimer';

  @override
  String get actionPlanDeleteConfirmTitle => 'Supprimer cette action ?';

  @override
  String get actionPlanDeleteConfirmBody =>
      'Cette action sera retirée du plan local. Cette opération ne peut pas être annulée.';

  @override
  String get actionPlanSaved => 'Modifications enregistrées.';

  @override
  String get historyDeleteAuditTitle => 'Supprimer cet audit ?';

  @override
  String get historyDeleteAuditMessage =>
      'Cet audit sera retiré de votre historique.';

  @override
  String get historyDeleteAuditConfirm => 'Supprimer';

  @override
  String get historyDeleteAuditFinalTitle => 'Confirmation définitive';

  @override
  String get historyDeleteAuditFinalMessage =>
      'Cette action est irréversible. Voulez-vous vraiment supprimer définitivement cet audit ?';

  @override
  String get historyDeleteAuditFinalBack => 'Retour';

  @override
  String get historyDeleteAuditFinalConfirm => 'Oui, supprimer';

  @override
  String get historyAuditDeletedSuccess => 'Audit supprimé avec succès';

  @override
  String get historyEmptySavedTitle => 'Aucun audit sauvegardé';

  @override
  String get historyEmptySavedHint =>
      'Commencez un audit pour le retrouver ici.';
}
