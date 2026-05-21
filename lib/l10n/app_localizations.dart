import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_fr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('fr'),
  ];

  /// Application title for window/task switcher
  ///
  /// In en, this message translates to:
  /// **'AI Audit'**
  String get appTitle;

  /// No description provided for @generateReport.
  ///
  /// In en, this message translates to:
  /// **'Generate AI Report'**
  String get generateReport;

  /// No description provided for @generateReportDisabled.
  ///
  /// In en, this message translates to:
  /// **'Answer questions first'**
  String get generateReportDisabled;

  /// No description provided for @finishAudit.
  ///
  /// In en, this message translates to:
  /// **'Finish Audit'**
  String get finishAudit;

  /// No description provided for @finishAuditQuestions.
  ///
  /// In en, this message translates to:
  /// **'Finish audit (partial submission allowed)'**
  String get finishAuditQuestions;

  /// No description provided for @axesAudit.
  ///
  /// In en, this message translates to:
  /// **'Audit axes'**
  String get axesAudit;

  /// No description provided for @assistantIA.
  ///
  /// In en, this message translates to:
  /// **'AI Assistant'**
  String get assistantIA;

  /// No description provided for @assistantSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Control the UI in natural language'**
  String get assistantSubtitle;

  /// No description provided for @clearConversation.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clearConversation;

  /// No description provided for @summary.
  ///
  /// In en, this message translates to:
  /// **'Summary'**
  String get summary;

  /// No description provided for @strengths.
  ///
  /// In en, this message translates to:
  /// **'Strengths'**
  String get strengths;

  /// No description provided for @weaknesses.
  ///
  /// In en, this message translates to:
  /// **'Weaknesses'**
  String get weaknesses;

  /// No description provided for @recommendations.
  ///
  /// In en, this message translates to:
  /// **'Recommendations'**
  String get recommendations;

  /// No description provided for @conclusion.
  ///
  /// In en, this message translates to:
  /// **'Conclusion'**
  String get conclusion;

  /// No description provided for @aiReportTitle.
  ///
  /// In en, this message translates to:
  /// **'AI Report'**
  String get aiReportTitle;

  /// No description provided for @aiReportCardSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Generate an intelligent analysis of your audits'**
  String get aiReportCardSubtitle;

  /// No description provided for @submitAuditDisabledHint.
  ///
  /// In en, this message translates to:
  /// **'Answer at least one question'**
  String get submitAuditDisabledHint;

  /// No description provided for @languageFrench.
  ///
  /// In en, this message translates to:
  /// **'French'**
  String get languageFrench;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @loginWelcome.
  ///
  /// In en, this message translates to:
  /// **'Welcome'**
  String get loginWelcome;

  /// Login screen subtitle, two lines
  ///
  /// In en, this message translates to:
  /// **'Sign in to start\nthe assessment'**
  String get loginSubtitle;

  /// No description provided for @loginCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Login'**
  String get loginCardTitle;

  /// No description provided for @loginEnterCredentials.
  ///
  /// In en, this message translates to:
  /// **'Enter your credentials to continue'**
  String get loginEnterCredentials;

  /// No description provided for @usernameLabel.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get usernameLabel;

  /// No description provided for @usernameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. john.doe'**
  String get usernameHint;

  /// No description provided for @loginUsernameRequired.
  ///
  /// In en, this message translates to:
  /// **'Username is required'**
  String get loginUsernameRequired;

  /// No description provided for @loginOr.
  ///
  /// In en, this message translates to:
  /// **'or'**
  String get loginOr;

  /// No description provided for @loginSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get loginSignIn;

  /// No description provided for @loginBiometricChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking biometrics…'**
  String get loginBiometricChecking;

  /// No description provided for @loginBiometricSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in with fingerprint'**
  String get loginBiometricSignIn;

  /// No description provided for @loginBiometricAuthenticating.
  ///
  /// In en, this message translates to:
  /// **'Authenticating…'**
  String get loginBiometricAuthenticating;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get loading;

  /// No description provided for @continueLabel.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueLabel;

  /// No description provided for @appBrandShort.
  ///
  /// In en, this message translates to:
  /// **'AI'**
  String get appBrandShort;

  /// No description provided for @greetingMorning.
  ///
  /// In en, this message translates to:
  /// **'Good morning'**
  String get greetingMorning;

  /// No description provided for @greetingAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon'**
  String get greetingAfternoon;

  /// No description provided for @greetingEvening.
  ///
  /// In en, this message translates to:
  /// **'Good evening'**
  String get greetingEvening;

  /// No description provided for @dashboardTitle.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get dashboardTitle;

  /// No description provided for @dashboardSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Overview of your evaluations'**
  String get dashboardSubtitle;

  /// No description provided for @refreshTooltip.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refreshTooltip;

  /// No description provided for @metricTotal.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get metricTotal;

  /// No description provided for @metricAverage.
  ///
  /// In en, this message translates to:
  /// **'Average'**
  String get metricAverage;

  /// No description provided for @metricBest.
  ///
  /// In en, this message translates to:
  /// **'Best'**
  String get metricBest;

  /// No description provided for @metricDash.
  ///
  /// In en, this message translates to:
  /// **'—'**
  String get metricDash;

  /// No description provided for @scoreGlobalLabel.
  ///
  /// In en, this message translates to:
  /// **'Global score'**
  String get scoreGlobalLabel;

  /// No description provided for @chartScoreEvolution.
  ///
  /// In en, this message translates to:
  /// **'Score evolution'**
  String get chartScoreEvolution;

  /// No description provided for @chartScorePerAxis.
  ///
  /// In en, this message translates to:
  /// **'Score per axis'**
  String get chartScorePerAxis;

  /// No description provided for @evaluationsCountShort.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 evaluation} other{{count} evaluations}}'**
  String evaluationsCountShort(int count);

  /// No description provided for @legendExcellentThreshold.
  ///
  /// In en, this message translates to:
  /// **'Excellent  ≥ 75%'**
  String get legendExcellentThreshold;

  /// No description provided for @legendMediumThreshold.
  ///
  /// In en, this message translates to:
  /// **'Basic  ≥ 50%'**
  String get legendMediumThreshold;

  /// No description provided for @legendWeakThreshold.
  ///
  /// In en, this message translates to:
  /// **'Elementary  < 50%'**
  String get legendWeakThreshold;

  /// No description provided for @detailPerAxis.
  ///
  /// In en, this message translates to:
  /// **'Detail by axis'**
  String get detailPerAxis;

  /// No description provided for @axesCountLabel.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 axis} other{{count} axes}}'**
  String axesCountLabel(int count);

  /// No description provided for @historyAuditsTitle.
  ///
  /// In en, this message translates to:
  /// **'Audit history'**
  String get historyAuditsTitle;

  /// No description provided for @evaluationsCompletedSummary.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No evaluations recorded} one{1 evaluation completed} other{{count} evaluations completed}}'**
  String evaluationsCompletedSummary(int count);

  /// No description provided for @emptyEvaluationsTitle.
  ///
  /// In en, this message translates to:
  /// **'No evaluations yet'**
  String get emptyEvaluationsTitle;

  /// No description provided for @emptyEvaluationsHint.
  ///
  /// In en, this message translates to:
  /// **'Complete your first evaluation\nto see your results here.'**
  String get emptyEvaluationsHint;

  /// No description provided for @statusExcellent.
  ///
  /// In en, this message translates to:
  /// **'EXCELLENT'**
  String get statusExcellent;

  /// No description provided for @statusMedium.
  ///
  /// In en, this message translates to:
  /// **'BASIC'**
  String get statusMedium;

  /// No description provided for @statusWeak.
  ///
  /// In en, this message translates to:
  /// **'ELEMENTARY'**
  String get statusWeak;

  /// No description provided for @statusIncomplete.
  ///
  /// In en, this message translates to:
  /// **'INCOMPLETE'**
  String get statusIncomplete;

  /// No description provided for @statusGood.
  ///
  /// In en, this message translates to:
  /// **'ADVANCED'**
  String get statusGood;

  /// No description provided for @selectSiteHeadline.
  ///
  /// In en, this message translates to:
  /// **'Choose\na site'**
  String get selectSiteHeadline;

  /// No description provided for @selectSiteSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Select the site to assess'**
  String get selectSiteSubtitle;

  /// No description provided for @selectSiteManualOr.
  ///
  /// In en, this message translates to:
  /// **'or choose manually'**
  String get selectSiteManualOr;

  /// No description provided for @selectSiteTapHint.
  ///
  /// In en, this message translates to:
  /// **'Tap to select'**
  String get selectSiteTapHint;

  /// No description provided for @gpsAuto.
  ///
  /// In en, this message translates to:
  /// **'GPS Auto'**
  String get gpsAuto;

  /// No description provided for @scanQr.
  ///
  /// In en, this message translates to:
  /// **'Scan QR'**
  String get scanQr;

  /// No description provided for @auditStartHeadline.
  ///
  /// In en, this message translates to:
  /// **'Start\nan audit'**
  String get auditStartHeadline;

  /// No description provided for @auditStartSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Select your company and site\nbefore you begin.'**
  String get auditStartSubtitle;

  /// No description provided for @fieldAuditorName.
  ///
  /// In en, this message translates to:
  /// **'Auditor name'**
  String get fieldAuditorName;

  /// No description provided for @fieldAuditorHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. John Smith'**
  String get fieldAuditorHint;

  /// No description provided for @fieldAuditorRequired.
  ///
  /// In en, this message translates to:
  /// **'Auditor name is required'**
  String get fieldAuditorRequired;

  /// No description provided for @fieldCompany.
  ///
  /// In en, this message translates to:
  /// **'Company'**
  String get fieldCompany;

  /// No description provided for @fieldSite.
  ///
  /// In en, this message translates to:
  /// **'Site'**
  String get fieldSite;

  /// No description provided for @loadingCompanies.
  ///
  /// In en, this message translates to:
  /// **'Loading companies…'**
  String get loadingCompanies;

  /// No description provided for @noCompanyAvailable.
  ///
  /// In en, this message translates to:
  /// **'No company available'**
  String get noCompanyAvailable;

  /// No description provided for @hintSelectCompany.
  ///
  /// In en, this message translates to:
  /// **'Select a company'**
  String get hintSelectCompany;

  /// No description provided for @loadingSites.
  ///
  /// In en, this message translates to:
  /// **'Loading sites…'**
  String get loadingSites;

  /// No description provided for @noSitesForCompany.
  ///
  /// In en, this message translates to:
  /// **'No site for this company'**
  String get noSitesForCompany;

  /// No description provided for @hintSelectSiteOptional.
  ///
  /// In en, this message translates to:
  /// **'Select a site (optional)'**
  String get hintSelectSiteOptional;

  /// No description provided for @fieldEntity.
  ///
  /// In en, this message translates to:
  /// **'Entity'**
  String get fieldEntity;

  /// No description provided for @hintSelectEntity.
  ///
  /// In en, this message translates to:
  /// **'Select an entity'**
  String get hintSelectEntity;

  /// No description provided for @selectEntityRequired.
  ///
  /// In en, this message translates to:
  /// **'Please select an entity.'**
  String get selectEntityRequired;

  /// No description provided for @questionCommentHint.
  ///
  /// In en, this message translates to:
  /// **'Comment (optional)'**
  String get questionCommentHint;

  /// No description provided for @questionPhotosLabel.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get questionPhotosLabel;

  /// No description provided for @questionPhotosCamera.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get questionPhotosCamera;

  /// No description provided for @questionPhotosGallery.
  ///
  /// In en, this message translates to:
  /// **'Gallery'**
  String get questionPhotosGallery;

  /// No description provided for @questionPhotosNeedScore.
  ///
  /// In en, this message translates to:
  /// **'Choose a level for this question first to add photos.'**
  String get questionPhotosNeedScore;

  /// No description provided for @buttonNewAudit.
  ///
  /// In en, this message translates to:
  /// **'New audit'**
  String get buttonNewAudit;

  /// No description provided for @buttonContinueAudit.
  ///
  /// In en, this message translates to:
  /// **'Continue an audit'**
  String get buttonContinueAudit;

  /// No description provided for @restoringProgress.
  ///
  /// In en, this message translates to:
  /// **'Restoring progress…'**
  String get restoringProgress;

  /// No description provided for @globalProgressQuestions.
  ///
  /// In en, this message translates to:
  /// **'{answered} / {total} questions answered  •  {pct}%'**
  String globalProgressQuestions(int answered, int total, int pct);

  /// No description provided for @axesStaleWarning.
  ///
  /// In en, this message translates to:
  /// **'Axes not refreshed — showing last known version.'**
  String get axesStaleWarning;

  /// No description provided for @loadAxesErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Unable to load axes'**
  String get loadAxesErrorTitle;

  /// No description provided for @axesAuditedCaption.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 audited axis} other{{count} audited axes}}'**
  String axesAuditedCaption(int count);

  /// No description provided for @noAxesFromServer.
  ///
  /// In en, this message translates to:
  /// **'No axes received from the server.'**
  String get noAxesFromServer;

  /// No description provided for @axisStatusCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get axisStatusCompleted;

  /// No description provided for @axisStatusInProgress.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get axisStatusInProgress;

  /// No description provided for @axisStatusNotStarted.
  ///
  /// In en, this message translates to:
  /// **'Not started'**
  String get axisStatusNotStarted;

  /// No description provided for @axisProgressLine.
  ///
  /// In en, this message translates to:
  /// **'{answered} / {total} questions  •  {pct}%'**
  String axisProgressLine(int answered, int total, int pct);

  /// No description provided for @questionsRemainingCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} question remaining} other{{count} questions remaining}}'**
  String questionsRemainingCount(int count);

  /// No description provided for @inProgressChip.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get inProgressChip;

  /// No description provided for @relativeTimeJustNow.
  ///
  /// In en, this message translates to:
  /// **'just now'**
  String get relativeTimeJustNow;

  /// No description provided for @relativeTimeMinutes.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min ago'**
  String relativeTimeMinutes(int minutes);

  /// No description provided for @quizLevelElementary.
  ///
  /// In en, this message translates to:
  /// **'Elementary'**
  String get quizLevelElementary;

  /// No description provided for @quizLevelBasic.
  ///
  /// In en, this message translates to:
  /// **'Basic'**
  String get quizLevelBasic;

  /// No description provided for @quizLevelAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get quizLevelAdvanced;

  /// No description provided for @quizLevelExcellent.
  ///
  /// In en, this message translates to:
  /// **'Excellent'**
  String get quizLevelExcellent;

  /// No description provided for @ratingPoor.
  ///
  /// In en, this message translates to:
  /// **'Elementary'**
  String get ratingPoor;

  /// No description provided for @ratingFair.
  ///
  /// In en, this message translates to:
  /// **'Basic'**
  String get ratingFair;

  /// No description provided for @ratingGood.
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get ratingGood;

  /// No description provided for @ratingExcellent.
  ///
  /// In en, this message translates to:
  /// **'Excellent'**
  String get ratingExcellent;

  /// No description provided for @auditSavedSnack.
  ///
  /// In en, this message translates to:
  /// **'Audit saved'**
  String get auditSavedSnack;

  /// No description provided for @submitErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Send error'**
  String get submitErrorTitle;

  /// No description provided for @saveButtonDefault.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get saveButtonDefault;

  /// No description provided for @finishAuditDefault.
  ///
  /// In en, this message translates to:
  /// **'Finish audit'**
  String get finishAuditDefault;

  /// No description provided for @completionRateLabel.
  ///
  /// In en, this message translates to:
  /// **'Completion rate'**
  String get completionRateLabel;

  /// No description provided for @questionsAnsweredOf.
  ///
  /// In en, this message translates to:
  /// **'{answered} / {total} questions'**
  String questionsAnsweredOf(int answered, int total);

  /// No description provided for @agentFeedbackUnknown.
  ///
  /// In en, this message translates to:
  /// **'Action \"{action}\" not recognized.'**
  String agentFeedbackUnknown(String action);

  /// No description provided for @agentFeedbackUpdateWidget.
  ///
  /// In en, this message translates to:
  /// **'Widget \"{target}\" updated ({props}).'**
  String agentFeedbackUpdateWidget(String target, String props);

  /// No description provided for @agentFeedbackChangeChart.
  ///
  /// In en, this message translates to:
  /// **'Chart changed: {type}{colorPart}.'**
  String agentFeedbackChangeChart(String type, String colorPart);

  /// No description provided for @agentFeedbackExecuted.
  ///
  /// In en, this message translates to:
  /// **'Action \"{action}\" executed.'**
  String agentFeedbackExecuted(String action);

  /// No description provided for @resultEvaluationTitle.
  ///
  /// In en, this message translates to:
  /// **'Evaluation results'**
  String get resultEvaluationTitle;

  /// No description provided for @resultAxisNumber.
  ///
  /// In en, this message translates to:
  /// **'Axis {index}'**
  String resultAxisNumber(int index);

  /// No description provided for @resultScoreGlobal.
  ///
  /// In en, this message translates to:
  /// **'Global score'**
  String get resultScoreGlobal;

  /// No description provided for @resultStatAvgShort.
  ///
  /// In en, this message translates to:
  /// **'Avg. score'**
  String get resultStatAvgShort;

  /// No description provided for @resultStatLevel.
  ///
  /// In en, this message translates to:
  /// **'Level'**
  String get resultStatLevel;

  /// No description provided for @resultStatPoints.
  ///
  /// In en, this message translates to:
  /// **'Points earned'**
  String get resultStatPoints;

  /// No description provided for @resultStatGlobalScore.
  ///
  /// In en, this message translates to:
  /// **'Global score'**
  String get resultStatGlobalScore;

  /// No description provided for @resultStatCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get resultStatCompleted;

  /// No description provided for @resultGaugeAxisScore.
  ///
  /// In en, this message translates to:
  /// **'Axis score'**
  String get resultGaugeAxisScore;

  /// No description provided for @resultGaugeCompletion.
  ///
  /// In en, this message translates to:
  /// **'Completion rate'**
  String get resultGaugeCompletion;

  /// No description provided for @resultByAxis.
  ///
  /// In en, this message translates to:
  /// **'Results by axis'**
  String get resultByAxis;

  /// No description provided for @resultGlobalSummary.
  ///
  /// In en, this message translates to:
  /// **'Global results'**
  String get resultGlobalSummary;

  /// No description provided for @resultBackHome.
  ///
  /// In en, this message translates to:
  /// **'Back to home'**
  String get resultBackHome;

  /// No description provided for @resultViewHistory.
  ///
  /// In en, this message translates to:
  /// **'View history'**
  String get resultViewHistory;

  /// No description provided for @resultCompletionSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Audit completion'**
  String get resultCompletionSectionTitle;

  /// No description provided for @resultCompletionAnsweredLine.
  ///
  /// In en, this message translates to:
  /// **'{answered} / {total} questions answered'**
  String resultCompletionAnsweredLine(int answered, int total);

  /// No description provided for @resultCompletionPercentLine.
  ///
  /// In en, this message translates to:
  /// **'{pct}% completed'**
  String resultCompletionPercentLine(int pct);

  /// No description provided for @resultCompletionDetailsUnknown.
  ///
  /// In en, this message translates to:
  /// **'Detailed counts unavailable — showing overall completion rate.'**
  String get resultCompletionDetailsUnknown;

  /// No description provided for @distributionLevels.
  ///
  /// In en, this message translates to:
  /// **'Level distribution'**
  String get distributionLevels;

  /// No description provided for @scoreObtainedVsPotential.
  ///
  /// In en, this message translates to:
  /// **'Score obtained vs potential'**
  String get scoreObtainedVsPotential;

  /// No description provided for @scoreReached.
  ///
  /// In en, this message translates to:
  /// **'Score reached'**
  String get scoreReached;

  /// No description provided for @potentialRemaining.
  ///
  /// In en, this message translates to:
  /// **'Potential\nremaining'**
  String get potentialRemaining;

  /// No description provided for @rawScore.
  ///
  /// In en, this message translates to:
  /// **'Raw score'**
  String get rawScore;

  /// No description provided for @pointsAbbr.
  ///
  /// In en, this message translates to:
  /// **'pts'**
  String get pointsAbbr;

  /// No description provided for @radarProfileByAxis.
  ///
  /// In en, this message translates to:
  /// **'Radar profile by axis'**
  String get radarProfileByAxis;

  /// No description provided for @radarMinThreeThemesHint.
  ///
  /// In en, this message translates to:
  /// **'At least 3 themes are required to display the radar profile.'**
  String get radarMinThreeThemesHint;

  /// No description provided for @axisRadarTapHint.
  ///
  /// In en, this message translates to:
  /// **'Tap a point on the radar to see the diagnostic.'**
  String get axisRadarTapHint;

  /// No description provided for @axisRadarFallbackMessage.
  ///
  /// In en, this message translates to:
  /// **'This axis does not have enough categories to show a detailed radar.'**
  String get axisRadarFallbackMessage;

  /// No description provided for @axisRadarFallbackWeakHeading.
  ///
  /// In en, this message translates to:
  /// **'Priority — weak or missing answers'**
  String get axisRadarFallbackWeakHeading;

  /// No description provided for @axisRadarFallbackNoWeak.
  ///
  /// In en, this message translates to:
  /// **'No weak or missing answers on this axis. Open the questionnaire to review or adjust any response.'**
  String get axisRadarFallbackNoWeak;

  /// No description provided for @axisRadarFallbackEmptyAxis.
  ///
  /// In en, this message translates to:
  /// **'No questions were loaded for this axis yet. Open the questionnaire to load and answer them.'**
  String get axisRadarFallbackEmptyAxis;

  /// No description provided for @axisDiagnosticTitle.
  ///
  /// In en, this message translates to:
  /// **'Diagnostic'**
  String get axisDiagnosticTitle;

  /// No description provided for @axisDiagnosticSelectPrompt.
  ///
  /// In en, this message translates to:
  /// **'Select a category on the radar to see related questions.'**
  String get axisDiagnosticSelectPrompt;

  /// No description provided for @axisDiagnosticNoQuestions.
  ///
  /// In en, this message translates to:
  /// **'No questions are associated with this category.'**
  String get axisDiagnosticNoQuestions;

  /// No description provided for @axisAnswerLabel.
  ///
  /// In en, this message translates to:
  /// **'Answer: {level} ({label})'**
  String axisAnswerLabel(int level, String label);

  /// No description provided for @axisAnswerNotRecorded.
  ///
  /// In en, this message translates to:
  /// **'Not answered'**
  String get axisAnswerNotRecorded;

  /// No description provided for @axisOpenInQuestionnaire.
  ///
  /// In en, this message translates to:
  /// **'Open in questionnaire'**
  String get axisOpenInQuestionnaire;

  /// No description provided for @axisDetailRadarLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading category radar…'**
  String get axisDetailRadarLoading;

  /// No description provided for @axisDetailNoThemeData.
  ///
  /// In en, this message translates to:
  /// **'No category breakdown is available for this axis.'**
  String get axisDetailNoThemeData;

  /// No description provided for @globalProgressAnswersOnly.
  ///
  /// In en, this message translates to:
  /// **'{count} answers recorded'**
  String globalProgressAnswersOnly(int count);

  /// No description provided for @axisProgressNoAxisTotal.
  ///
  /// In en, this message translates to:
  /// **'{answered} responses on this axis'**
  String axisProgressNoAxisTotal(int answered);

  /// No description provided for @pieUnavailableZeros.
  ///
  /// In en, this message translates to:
  /// **'All percentages zero — pie chart unavailable.'**
  String get pieUnavailableZeros;

  /// No description provided for @scoreWord.
  ///
  /// In en, this message translates to:
  /// **'score'**
  String get scoreWord;

  /// No description provided for @na.
  ///
  /// In en, this message translates to:
  /// **'N/A'**
  String get na;

  /// No description provided for @aiSectionEmpty.
  ///
  /// In en, this message translates to:
  /// **'No content available for this section.'**
  String get aiSectionEmpty;

  /// No description provided for @aiHeroTitle.
  ///
  /// In en, this message translates to:
  /// **'Smart analysis'**
  String get aiHeroTitle;

  /// No description provided for @aiHeroSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Generate a full report based\non your audit data.'**
  String get aiHeroSubtitle;

  /// No description provided for @aiEmptyReport.
  ///
  /// In en, this message translates to:
  /// **'The generated report contains\nno data.'**
  String get aiEmptyReport;

  /// No description provided for @chartTypeRadar.
  ///
  /// In en, this message translates to:
  /// **'Radar'**
  String get chartTypeRadar;

  /// No description provided for @chartTypeBar.
  ///
  /// In en, this message translates to:
  /// **'Bars'**
  String get chartTypeBar;

  /// No description provided for @chartTypeLine.
  ///
  /// In en, this message translates to:
  /// **'Line'**
  String get chartTypeLine;

  /// No description provided for @chartTypePie.
  ///
  /// In en, this message translates to:
  /// **'Pie'**
  String get chartTypePie;

  /// No description provided for @historyFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get historyFilterAll;

  /// No description provided for @historyFilterInProgress.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get historyFilterInProgress;

  /// No description provided for @historyFilterCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get historyFilterCompleted;

  /// No description provided for @historyStatusExcellent.
  ///
  /// In en, this message translates to:
  /// **'Excellent'**
  String get historyStatusExcellent;

  /// No description provided for @historyStatusMedium.
  ///
  /// In en, this message translates to:
  /// **'Basic'**
  String get historyStatusMedium;

  /// No description provided for @historyStatusWeak.
  ///
  /// In en, this message translates to:
  /// **'Elementary'**
  String get historyStatusWeak;

  /// No description provided for @dateEmDash.
  ///
  /// In en, this message translates to:
  /// **'—'**
  String get dateEmDash;

  /// No description provided for @resumeAuditTitle.
  ///
  /// In en, this message translates to:
  /// **'Audit in progress'**
  String get resumeAuditTitle;

  /// No description provided for @resumeAuditPrompt.
  ///
  /// In en, this message translates to:
  /// **'You have an audit in progress. Continue?'**
  String get resumeAuditPrompt;

  /// No description provided for @resumeRestart.
  ///
  /// In en, this message translates to:
  /// **'Start over'**
  String get resumeRestart;

  /// No description provided for @answersSavedCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} answer saved} other{{count} answers saved}}'**
  String answersSavedCount(int count);

  /// No description provided for @relativeTimeHours.
  ///
  /// In en, this message translates to:
  /// **'{hours} h ago'**
  String relativeTimeHours(int hours);

  /// No description provided for @relativeTimeDays.
  ///
  /// In en, this message translates to:
  /// **'{days} d ago'**
  String relativeTimeDays(int days);

  /// No description provided for @errorPrefix.
  ///
  /// In en, this message translates to:
  /// **'Error: '**
  String get errorPrefix;

  /// No description provided for @questionsAnsweredThisAxis.
  ///
  /// In en, this message translates to:
  /// **'{answered} / {total} questions (this axis)'**
  String questionsAnsweredThisAxis(int answered, int total);

  /// No description provided for @averageScoreAbbrev.
  ///
  /// In en, this message translates to:
  /// **'Avg. {value}'**
  String averageScoreAbbrev(String value);

  /// No description provided for @aiGenerationError.
  ///
  /// In en, this message translates to:
  /// **'Generation error'**
  String get aiGenerationError;

  /// No description provided for @historyDetailScore.
  ///
  /// In en, this message translates to:
  /// **'Score'**
  String get historyDetailScore;

  /// No description provided for @historyDetailCompletion.
  ///
  /// In en, this message translates to:
  /// **'Completion'**
  String get historyDetailCompletion;

  /// No description provided for @resultSummaryRadarAxesLegendTitle.
  ///
  /// In en, this message translates to:
  /// **'Audit axes'**
  String get resultSummaryRadarAxesLegendTitle;

  /// No description provided for @actionPlanSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Action plan'**
  String get actionPlanSectionTitle;

  /// No description provided for @actionPlanAddAction.
  ///
  /// In en, this message translates to:
  /// **'Add action'**
  String get actionPlanAddAction;

  /// No description provided for @actionPlanHighMaturityHint.
  ///
  /// In en, this message translates to:
  /// **'This axis already shows a strong maturity level. Few corrective actions are needed.'**
  String get actionPlanHighMaturityHint;

  /// No description provided for @actionPlanEmptyState.
  ///
  /// In en, this message translates to:
  /// **'No actions yet. Add a recommendation to track follow-up.'**
  String get actionPlanEmptyState;

  /// No description provided for @actionPlanRecommendation.
  ///
  /// In en, this message translates to:
  /// **'Recommendation'**
  String get actionPlanRecommendation;

  /// No description provided for @actionPlanRecommendationHint.
  ///
  /// In en, this message translates to:
  /// **'Describe the recommended action…'**
  String get actionPlanRecommendationHint;

  /// No description provided for @actionPlanResponsible.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get actionPlanResponsible;

  /// No description provided for @actionPlanResponsibleHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Maintenance manager'**
  String get actionPlanResponsibleHint;

  /// No description provided for @actionPlanDeadline.
  ///
  /// In en, this message translates to:
  /// **'Due date'**
  String get actionPlanDeadline;

  /// No description provided for @actionPlanSelectDate.
  ///
  /// In en, this message translates to:
  /// **'Select a date'**
  String get actionPlanSelectDate;

  /// No description provided for @actionPlanProgress.
  ///
  /// In en, this message translates to:
  /// **'Progress'**
  String get actionPlanProgress;

  /// No description provided for @actionPlanProgressPercent.
  ///
  /// In en, this message translates to:
  /// **'{percent}%'**
  String actionPlanProgressPercent(int percent);

  /// No description provided for @actionPlanEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get actionPlanEdit;

  /// No description provided for @actionPlanSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get actionPlanSave;

  /// No description provided for @actionPlanRemove.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get actionPlanRemove;

  /// No description provided for @actionPlanDeleteConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this action?'**
  String get actionPlanDeleteConfirmTitle;

  /// No description provided for @actionPlanDeleteConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This action will be removed from the local plan. This cannot be undone.'**
  String get actionPlanDeleteConfirmBody;

  /// No description provided for @actionPlanSaved.
  ///
  /// In en, this message translates to:
  /// **'Changes saved.'**
  String get actionPlanSaved;

  /// No description provided for @historyDeleteAuditTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this audit?'**
  String get historyDeleteAuditTitle;

  /// No description provided for @historyDeleteAuditMessage.
  ///
  /// In en, this message translates to:
  /// **'This audit will be removed from your history.'**
  String get historyDeleteAuditMessage;

  /// No description provided for @historyDeleteAuditConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get historyDeleteAuditConfirm;

  /// No description provided for @historyDeleteAuditFinalTitle.
  ///
  /// In en, this message translates to:
  /// **'Final confirmation'**
  String get historyDeleteAuditFinalTitle;

  /// No description provided for @historyDeleteAuditFinalMessage.
  ///
  /// In en, this message translates to:
  /// **'This action cannot be undone. Do you really want to permanently delete this audit?'**
  String get historyDeleteAuditFinalMessage;

  /// No description provided for @historyDeleteAuditFinalBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get historyDeleteAuditFinalBack;

  /// No description provided for @historyDeleteAuditFinalConfirm.
  ///
  /// In en, this message translates to:
  /// **'Yes, delete'**
  String get historyDeleteAuditFinalConfirm;

  /// No description provided for @historyAuditDeletedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Audit deleted successfully'**
  String get historyAuditDeletedSuccess;

  /// No description provided for @historyEmptySavedTitle.
  ///
  /// In en, this message translates to:
  /// **'No saved audits'**
  String get historyEmptySavedTitle;

  /// No description provided for @historyEmptySavedHint.
  ///
  /// In en, this message translates to:
  /// **'Start an audit to see it here.'**
  String get historyEmptySavedHint;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'fr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'fr':
      return AppLocalizationsFr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
