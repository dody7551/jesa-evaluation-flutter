// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'AI Audit';

  @override
  String get generateReport => 'Generate AI Report';

  @override
  String get generateReportDisabled => 'Answer questions first';

  @override
  String get finishAudit => 'Finish Audit';

  @override
  String get finishAuditQuestions =>
      'Finish audit (partial submission allowed)';

  @override
  String get axesAudit => 'Audit axes';

  @override
  String get assistantIA => 'AI Assistant';

  @override
  String get assistantSubtitle => 'Control the UI in natural language';

  @override
  String get clearConversation => 'Clear';

  @override
  String get summary => 'Summary';

  @override
  String get strengths => 'Strengths';

  @override
  String get weaknesses => 'Weaknesses';

  @override
  String get recommendations => 'Recommendations';

  @override
  String get conclusion => 'Conclusion';

  @override
  String get aiReportTitle => 'AI Report';

  @override
  String get aiReportCardSubtitle =>
      'Generate an intelligent analysis of your audits';

  @override
  String get submitAuditDisabledHint => 'Answer at least one question';

  @override
  String get languageFrench => 'French';

  @override
  String get languageEnglish => 'English';

  @override
  String get loginWelcome => 'Welcome';

  @override
  String get loginSubtitle => 'Sign in to start\nthe assessment';

  @override
  String get loginCardTitle => 'Login';

  @override
  String get loginEnterCredentials => 'Enter your credentials to continue';

  @override
  String get usernameLabel => 'Username';

  @override
  String get usernameHint => 'e.g. john.doe';

  @override
  String get loginUsernameRequired => 'Username is required';

  @override
  String get loginOr => 'or';

  @override
  String get loginSignIn => 'Sign in';

  @override
  String get loginBiometricChecking => 'Checking biometrics…';

  @override
  String get loginBiometricSignIn => 'Sign in with fingerprint';

  @override
  String get loginBiometricAuthenticating => 'Authenticating…';

  @override
  String get retry => 'Retry';

  @override
  String get cancel => 'Cancel';

  @override
  String get loading => 'Loading…';

  @override
  String get continueLabel => 'Continue';

  @override
  String get appBrandShort => 'AI';

  @override
  String get greetingMorning => 'Good morning';

  @override
  String get greetingAfternoon => 'Good afternoon';

  @override
  String get greetingEvening => 'Good evening';

  @override
  String get dashboardTitle => 'Dashboard';

  @override
  String get dashboardSubtitle => 'Overview of your evaluations';

  @override
  String get refreshTooltip => 'Refresh';

  @override
  String get metricTotal => 'Total';

  @override
  String get metricAverage => 'Average';

  @override
  String get metricBest => 'Best';

  @override
  String get metricDash => '—';

  @override
  String get scoreGlobalLabel => 'Global score';

  @override
  String get chartScoreEvolution => 'Score evolution';

  @override
  String get chartScorePerAxis => 'Score per axis';

  @override
  String evaluationsCountShort(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count evaluations',
      one: '1 evaluation',
    );
    return '$_temp0';
  }

  @override
  String get legendExcellentThreshold => 'Excellent  ≥ 75%';

  @override
  String get legendMediumThreshold => 'Basic  ≥ 50%';

  @override
  String get legendWeakThreshold => 'Elementary  < 50%';

  @override
  String get detailPerAxis => 'Detail by axis';

  @override
  String axesCountLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count axes',
      one: '1 axis',
    );
    return '$_temp0';
  }

  @override
  String get historyAuditsTitle => 'Audit history';

  @override
  String evaluationsCompletedSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count evaluations completed',
      one: '1 evaluation completed',
      zero: 'No evaluations recorded',
    );
    return '$_temp0';
  }

  @override
  String get emptyEvaluationsTitle => 'No evaluations yet';

  @override
  String get emptyEvaluationsHint =>
      'Complete your first evaluation\nto see your results here.';

  @override
  String get statusExcellent => 'EXCELLENT';

  @override
  String get statusMedium => 'BASIC';

  @override
  String get statusWeak => 'ELEMENTARY';

  @override
  String get statusIncomplete => 'INCOMPLETE';

  @override
  String get statusGood => 'ADVANCED';

  @override
  String get selectSiteHeadline => 'Choose\na site';

  @override
  String get selectSiteSubtitle => 'Select the site to assess';

  @override
  String get selectSiteManualOr => 'or choose manually';

  @override
  String get selectSiteTapHint => 'Tap to select';

  @override
  String get gpsAuto => 'GPS Auto';

  @override
  String get scanQr => 'Scan QR';

  @override
  String get auditStartHeadline => 'Start\nan audit';

  @override
  String get auditStartSubtitle =>
      'Select your company and site\nbefore you begin.';

  @override
  String get fieldAuditorName => 'Auditor name';

  @override
  String get fieldAuditorHint => 'e.g. John Smith';

  @override
  String get fieldAuditorRequired => 'Auditor name is required';

  @override
  String get fieldCompany => 'Company';

  @override
  String get fieldSite => 'Site';

  @override
  String get loadingCompanies => 'Loading companies…';

  @override
  String get noCompanyAvailable => 'No company available';

  @override
  String get hintSelectCompany => 'Select a company';

  @override
  String get loadingSites => 'Loading sites…';

  @override
  String get noSitesForCompany => 'No site for this company';

  @override
  String get hintSelectSiteOptional => 'Select a site (optional)';

  @override
  String get fieldEntity => 'Entity';

  @override
  String get hintSelectEntity => 'Select an entity';

  @override
  String get selectEntityRequired => 'Please select an entity.';

  @override
  String get questionCommentHint => 'Comment (optional)';

  @override
  String get questionPhotosLabel => 'Photos';

  @override
  String get questionPhotosCamera => 'Camera';

  @override
  String get questionPhotosGallery => 'Gallery';

  @override
  String get questionPhotosNeedScore =>
      'Choose a level for this question first to add photos.';

  @override
  String get buttonNewAudit => 'New audit';

  @override
  String get buttonContinueAudit => 'Continue an audit';

  @override
  String get restoringProgress => 'Restoring progress…';

  @override
  String globalProgressQuestions(int answered, int total, int pct) {
    return '$answered / $total questions answered  •  $pct%';
  }

  @override
  String get axesStaleWarning =>
      'Axes not refreshed — showing last known version.';

  @override
  String get loadAxesErrorTitle => 'Unable to load axes';

  @override
  String axesAuditedCaption(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count audited axes',
      one: '1 audited axis',
    );
    return '$_temp0';
  }

  @override
  String get noAxesFromServer => 'No axes received from the server.';

  @override
  String get axisStatusCompleted => 'Completed';

  @override
  String get axisStatusInProgress => 'In progress';

  @override
  String get axisStatusNotStarted => 'Not started';

  @override
  String axisProgressLine(int answered, int total, int pct) {
    return '$answered / $total questions  •  $pct%';
  }

  @override
  String questionsRemainingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count questions remaining',
      one: '$count question remaining',
    );
    return '$_temp0';
  }

  @override
  String get inProgressChip => 'In progress';

  @override
  String get relativeTimeJustNow => 'just now';

  @override
  String relativeTimeMinutes(int minutes) {
    return '$minutes min ago';
  }

  @override
  String get quizLevelElementary => 'Elementary';

  @override
  String get quizLevelBasic => 'Basic';

  @override
  String get quizLevelAdvanced => 'Advanced';

  @override
  String get quizLevelExcellent => 'Excellent';

  @override
  String get ratingPoor => 'Elementary';

  @override
  String get ratingFair => 'Basic';

  @override
  String get ratingGood => 'Advanced';

  @override
  String get ratingExcellent => 'Excellent';

  @override
  String get auditSavedSnack => 'Audit saved';

  @override
  String get submitErrorTitle => 'Send error';

  @override
  String get saveButtonDefault => 'Save';

  @override
  String get finishAuditDefault => 'Finish audit';

  @override
  String get completionRateLabel => 'Completion rate';

  @override
  String questionsAnsweredOf(int answered, int total) {
    return '$answered / $total questions';
  }

  @override
  String agentFeedbackUnknown(String action) {
    return 'Action \"$action\" not recognized.';
  }

  @override
  String agentFeedbackUpdateWidget(String target, String props) {
    return 'Widget \"$target\" updated ($props).';
  }

  @override
  String agentFeedbackChangeChart(String type, String colorPart) {
    return 'Chart changed: $type$colorPart.';
  }

  @override
  String agentFeedbackExecuted(String action) {
    return 'Action \"$action\" executed.';
  }

  @override
  String get resultEvaluationTitle => 'Evaluation results';

  @override
  String resultAxisNumber(int index) {
    return 'Axis $index';
  }

  @override
  String get resultScoreGlobal => 'Global score';

  @override
  String get resultStatAvgShort => 'Avg. score';

  @override
  String get resultStatLevel => 'Level';

  @override
  String get resultStatPoints => 'Points earned';

  @override
  String get resultStatGlobalScore => 'Global score';

  @override
  String get resultStatCompleted => 'Completed';

  @override
  String get resultGaugeAxisScore => 'Axis score';

  @override
  String get resultGaugeCompletion => 'Completion rate';

  @override
  String get resultByAxis => 'Results by axis';

  @override
  String get resultGlobalSummary => 'Global results';

  @override
  String get resultBackHome => 'Back to home';

  @override
  String get resultViewHistory => 'View history';

  @override
  String get resultCompletionSectionTitle => 'Audit completion';

  @override
  String resultCompletionAnsweredLine(int answered, int total) {
    return '$answered / $total questions answered';
  }

  @override
  String resultCompletionPercentLine(int pct) {
    return '$pct% completed';
  }

  @override
  String get resultCompletionDetailsUnknown =>
      'Detailed counts unavailable — showing overall completion rate.';

  @override
  String get distributionLevels => 'Level distribution';

  @override
  String get scoreObtainedVsPotential => 'Score obtained vs potential';

  @override
  String get scoreReached => 'Score reached';

  @override
  String get potentialRemaining => 'Potential\nremaining';

  @override
  String get rawScore => 'Raw score';

  @override
  String get pointsAbbr => 'pts';

  @override
  String get radarProfileByAxis => 'Radar profile by axis';

  @override
  String get radarMinThreeThemesHint =>
      'At least 3 themes are required to display the radar profile.';

  @override
  String get axisRadarTapHint =>
      'Tap a point on the radar to see the diagnostic.';

  @override
  String get axisRadarFallbackMessage =>
      'This axis does not have enough categories to show a detailed radar.';

  @override
  String get axisRadarFallbackWeakHeading =>
      'Priority — weak or missing answers';

  @override
  String get axisRadarFallbackNoWeak =>
      'No weak or missing answers on this axis. Open the questionnaire to review or adjust any response.';

  @override
  String get axisRadarFallbackEmptyAxis =>
      'No questions were loaded for this axis yet. Open the questionnaire to load and answer them.';

  @override
  String get axisDiagnosticTitle => 'Diagnostic';

  @override
  String get axisDiagnosticSelectPrompt =>
      'Select a category on the radar to see related questions.';

  @override
  String get axisDiagnosticNoQuestions =>
      'No questions are associated with this category.';

  @override
  String axisAnswerLabel(int level, String label) {
    return 'Answer: $level ($label)';
  }

  @override
  String get axisAnswerNotRecorded => 'Not answered';

  @override
  String get axisOpenInQuestionnaire => 'Open in questionnaire';

  @override
  String get axisDetailRadarLoading => 'Loading category radar…';

  @override
  String get axisDetailNoThemeData =>
      'No category breakdown is available for this axis.';

  @override
  String globalProgressAnswersOnly(int count) {
    return '$count answers recorded';
  }

  @override
  String axisProgressNoAxisTotal(int answered) {
    return '$answered responses on this axis';
  }

  @override
  String get pieUnavailableZeros =>
      'All percentages zero — pie chart unavailable.';

  @override
  String get scoreWord => 'score';

  @override
  String get na => 'N/A';

  @override
  String get aiSectionEmpty => 'No content available for this section.';

  @override
  String get aiHeroTitle => 'Smart analysis';

  @override
  String get aiHeroSubtitle =>
      'Generate a full report based\non your audit data.';

  @override
  String get aiEmptyReport => 'The generated report contains\nno data.';

  @override
  String get chartTypeRadar => 'Radar';

  @override
  String get chartTypeBar => 'Bars';

  @override
  String get chartTypeLine => 'Line';

  @override
  String get chartTypePie => 'Pie';

  @override
  String get historyFilterAll => 'All';

  @override
  String get historyFilterInProgress => 'In progress';

  @override
  String get historyFilterCompleted => 'Completed';

  @override
  String get historyStatusExcellent => 'Excellent';

  @override
  String get historyStatusMedium => 'Basic';

  @override
  String get historyStatusWeak => 'Elementary';

  @override
  String get dateEmDash => '—';

  @override
  String get resumeAuditTitle => 'Audit in progress';

  @override
  String get resumeAuditPrompt => 'You have an audit in progress. Continue?';

  @override
  String get resumeRestart => 'Start over';

  @override
  String answersSavedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count answers saved',
      one: '$count answer saved',
    );
    return '$_temp0';
  }

  @override
  String relativeTimeHours(int hours) {
    return '$hours h ago';
  }

  @override
  String relativeTimeDays(int days) {
    return '$days d ago';
  }

  @override
  String get errorPrefix => 'Error: ';

  @override
  String questionsAnsweredThisAxis(int answered, int total) {
    return '$answered / $total questions (this axis)';
  }

  @override
  String averageScoreAbbrev(String value) {
    return 'Avg. $value';
  }

  @override
  String get aiGenerationError => 'Generation error';

  @override
  String get historyDetailScore => 'Score';

  @override
  String get historyDetailCompletion => 'Completion';

  @override
  String get resultSummaryRadarAxesLegendTitle => 'Audit axes';

  @override
  String get actionPlanSectionTitle => 'Action plan';

  @override
  String get actionPlanAddAction => 'Add action';

  @override
  String get actionPlanHighMaturityHint =>
      'This axis already shows a strong maturity level. Few corrective actions are needed.';

  @override
  String get actionPlanEmptyState =>
      'No actions yet. Add a recommendation to track follow-up.';

  @override
  String get actionPlanRecommendation => 'Recommendation';

  @override
  String get actionPlanRecommendationHint => 'Describe the recommended action…';

  @override
  String get actionPlanResponsible => 'Owner';

  @override
  String get actionPlanResponsibleHint => 'e.g. Maintenance manager';

  @override
  String get actionPlanDeadline => 'Due date';

  @override
  String get actionPlanSelectDate => 'Select a date';

  @override
  String get actionPlanProgress => 'Progress';

  @override
  String actionPlanProgressPercent(int percent) {
    return '$percent%';
  }

  @override
  String get actionPlanEdit => 'Edit';

  @override
  String get actionPlanSave => 'Save';

  @override
  String get actionPlanRemove => 'Delete';

  @override
  String get actionPlanDeleteConfirmTitle => 'Delete this action?';

  @override
  String get actionPlanDeleteConfirmBody =>
      'This action will be removed from the local plan. This cannot be undone.';

  @override
  String get actionPlanSaved => 'Changes saved.';

  @override
  String get historyDeleteAuditTitle => 'Delete this audit?';

  @override
  String get historyDeleteAuditMessage =>
      'This audit will be removed from your history.';

  @override
  String get historyDeleteAuditConfirm => 'Delete';

  @override
  String get historyDeleteAuditFinalTitle => 'Final confirmation';

  @override
  String get historyDeleteAuditFinalMessage =>
      'This action cannot be undone. Do you really want to permanently delete this audit?';

  @override
  String get historyDeleteAuditFinalBack => 'Back';

  @override
  String get historyDeleteAuditFinalConfirm => 'Yes, delete';

  @override
  String get historyAuditDeletedSuccess => 'Audit deleted successfully';

  @override
  String get historyEmptySavedTitle => 'No saved audits';

  @override
  String get historyEmptySavedHint => 'Start an audit to see it here.';
}
