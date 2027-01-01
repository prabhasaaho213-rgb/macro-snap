import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_de.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_hi.dart';
import 'app_localizations_pt.dart';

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
    Locale('ar'),
    Locale('de'),
    Locale('es'),
    Locale('fr'),
    Locale('hi'),
    Locale('pt'),
  ];

  /// No description provided for @scanPhotoMode.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get scanPhotoMode;

  /// No description provided for @scanBarcodeMode.
  ///
  /// In en, this message translates to:
  /// **'Barcode'**
  String get scanBarcodeMode;

  /// No description provided for @scanTextMode.
  ///
  /// In en, this message translates to:
  /// **'Text log'**
  String get scanTextMode;

  /// No description provided for @textVoiceLogTitle.
  ///
  /// In en, this message translates to:
  /// **'Text & voice log'**
  String get textVoiceLogTitle;

  /// No description provided for @estimatedTotals.
  ///
  /// In en, this message translates to:
  /// **'Estimated totals'**
  String get estimatedTotals;

  /// No description provided for @reviewEditBeforeLogging.
  ///
  /// In en, this message translates to:
  /// **'Review and edit before logging'**
  String get reviewEditBeforeLogging;

  /// No description provided for @speakAction.
  ///
  /// In en, this message translates to:
  /// **'Speak'**
  String get speakAction;

  /// No description provided for @estimateAction.
  ///
  /// In en, this message translates to:
  /// **'Estimate'**
  String get estimateAction;

  /// No description provided for @caloriesLabel.
  ///
  /// In en, this message translates to:
  /// **'Calories'**
  String get caloriesLabel;

  /// No description provided for @aiCameraLabel.
  ///
  /// In en, this message translates to:
  /// **'AI Camera'**
  String get aiCameraLabel;

  /// No description provided for @scanMealTitle.
  ///
  /// In en, this message translates to:
  /// **'Scan meal'**
  String get scanMealTitle;

  /// No description provided for @servingCup.
  ///
  /// In en, this message translates to:
  /// **'cup'**
  String get servingCup;

  /// No description provided for @servingSlice.
  ///
  /// In en, this message translates to:
  /// **'slice'**
  String get servingSlice;

  /// No description provided for @home.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get home;

  /// No description provided for @scan.
  ///
  /// In en, this message translates to:
  /// **'Scan'**
  String get scan;

  /// No description provided for @habits.
  ///
  /// In en, this message translates to:
  /// **'Habits'**
  String get habits;

  /// No description provided for @health.
  ///
  /// In en, this message translates to:
  /// **'Health'**
  String get health;

  /// No description provided for @admin.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get admin;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @profile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profile;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @systemDefault.
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get systemDefault;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @continueLabel.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueLabel;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @googleLogin.
  ///
  /// In en, this message translates to:
  /// **'Log in with Google'**
  String get googleLogin;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signIn;

  /// No description provided for @monthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get monthly;

  /// No description provided for @yearly.
  ///
  /// In en, this message translates to:
  /// **'Yearly'**
  String get yearly;

  /// No description provided for @cancelAnytime.
  ///
  /// In en, this message translates to:
  /// **'Cancel anytime'**
  String get cancelAnytime;

  /// No description provided for @nutrition.
  ///
  /// In en, this message translates to:
  /// **'Nutrition'**
  String get nutrition;

  /// No description provided for @analysis.
  ///
  /// In en, this message translates to:
  /// **'Analysis'**
  String get analysis;

  /// No description provided for @diet.
  ///
  /// In en, this message translates to:
  /// **'Diet'**
  String get diet;

  /// No description provided for @protein.
  ///
  /// In en, this message translates to:
  /// **'Protein'**
  String get protein;

  /// No description provided for @carbs.
  ///
  /// In en, this message translates to:
  /// **'Carbs'**
  String get carbs;

  /// No description provided for @fats.
  ///
  /// In en, this message translates to:
  /// **'Fats'**
  String get fats;

  /// No description provided for @water.
  ///
  /// In en, this message translates to:
  /// **'Water'**
  String get water;

  /// No description provided for @steps.
  ///
  /// In en, this message translates to:
  /// **'Steps'**
  String get steps;

  /// No description provided for @weight.
  ///
  /// In en, this message translates to:
  /// **'Weight'**
  String get weight;

  /// No description provided for @height.
  ///
  /// In en, this message translates to:
  /// **'Height'**
  String get height;

  /// No description provided for @age.
  ///
  /// In en, this message translates to:
  /// **'Age'**
  String get age;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @newHabit.
  ///
  /// In en, this message translates to:
  /// **'New habit'**
  String get newHabit;

  /// No description provided for @inviteFriends.
  ///
  /// In en, this message translates to:
  /// **'Invite friends'**
  String get inviteFriends;

  /// No description provided for @privacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get privacy;

  /// No description provided for @terms.
  ///
  /// In en, this message translates to:
  /// **'Terms'**
  String get terms;

  /// No description provided for @leaderboard.
  ///
  /// In en, this message translates to:
  /// **'Leaderboard'**
  String get leaderboard;

  /// No description provided for @dietPlan.
  ///
  /// In en, this message translates to:
  /// **'Diet plan'**
  String get dietPlan;

  /// No description provided for @logMeal.
  ///
  /// In en, this message translates to:
  /// **'Log meal'**
  String get logMeal;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @monthlyPlan.
  ///
  /// In en, this message translates to:
  /// **'Monthly plan'**
  String get monthlyPlan;

  /// No description provided for @yearlyPlan.
  ///
  /// In en, this message translates to:
  /// **'Yearly plan'**
  String get yearlyPlan;

  /// No description provided for @textLog.
  ///
  /// In en, this message translates to:
  /// **'Type a meal'**
  String get textLog;

  /// No description provided for @speakLog.
  ///
  /// In en, this message translates to:
  /// **'Speak a meal'**
  String get speakLog;

  /// No description provided for @consent.
  ///
  /// In en, this message translates to:
  /// **'Privacy choices'**
  String get consent;

  /// No description provided for @exportData.
  ///
  /// In en, this message translates to:
  /// **'Export data'**
  String get exportData;

  /// No description provided for @maybeLater.
  ///
  /// In en, this message translates to:
  /// **'Maybe later'**
  String get maybeLater;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @leave.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get leave;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// No description provided for @skip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get skip;

  /// No description provided for @apply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get apply;

  /// No description provided for @dashboard.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get dashboard;

  /// No description provided for @activityAnalysis.
  ///
  /// In en, this message translates to:
  /// **'Activity analysis'**
  String get activityAnalysis;

  /// No description provided for @subscriptions.
  ///
  /// In en, this message translates to:
  /// **'Subscriptions'**
  String get subscriptions;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// No description provided for @dailyStepTarget.
  ///
  /// In en, this message translates to:
  /// **'Daily step target'**
  String get dailyStepTarget;

  /// No description provided for @bmiWeightTrend.
  ///
  /// In en, this message translates to:
  /// **'BMI & weight trend'**
  String get bmiWeightTrend;

  /// No description provided for @chooseYourAvatar.
  ///
  /// In en, this message translates to:
  /// **'Choose your avatar'**
  String get chooseYourAvatar;

  /// No description provided for @activityLevel.
  ///
  /// In en, this message translates to:
  /// **'Activity level'**
  String get activityLevel;

  /// No description provided for @exportYourData.
  ///
  /// In en, this message translates to:
  /// **'Export your data'**
  String get exportYourData;

  /// No description provided for @friendsLeague.
  ///
  /// In en, this message translates to:
  /// **'Friends league'**
  String get friendsLeague;

  /// No description provided for @connectHealthConnect.
  ///
  /// In en, this message translates to:
  /// **'Connect Health Connect'**
  String get connectHealthConnect;

  /// No description provided for @scanBarcode.
  ///
  /// In en, this message translates to:
  /// **'Scan Barcode'**
  String get scanBarcode;

  /// No description provided for @pointCameraAtBarcode.
  ///
  /// In en, this message translates to:
  /// **'Point camera at barcode'**
  String get pointCameraAtBarcode;

  /// No description provided for @enterItManually.
  ///
  /// In en, this message translates to:
  /// **'Enter it manually'**
  String get enterItManually;

  /// No description provided for @productMatched.
  ///
  /// In en, this message translates to:
  /// **'Product matched'**
  String get productMatched;

  /// No description provided for @portionEaten.
  ///
  /// In en, this message translates to:
  /// **'Portion eaten'**
  String get portionEaten;

  /// No description provided for @customPortion.
  ///
  /// In en, this message translates to:
  /// **'Custom portion'**
  String get customPortion;

  /// No description provided for @applyPortion.
  ///
  /// In en, this message translates to:
  /// **'Apply portion'**
  String get applyPortion;

  /// No description provided for @bmiCalculator.
  ///
  /// In en, this message translates to:
  /// **'BMI calculator'**
  String get bmiCalculator;

  /// No description provided for @yourBmi.
  ///
  /// In en, this message translates to:
  /// **'Your BMI'**
  String get yourBmi;

  /// No description provided for @bodyMassIndex.
  ///
  /// In en, this message translates to:
  /// **'Body mass index'**
  String get bodyMassIndex;

  /// No description provided for @yourTrend.
  ///
  /// In en, this message translates to:
  /// **'Your trend'**
  String get yourTrend;

  /// No description provided for @yourNumbers.
  ///
  /// In en, this message translates to:
  /// **'Your numbers'**
  String get yourNumbers;

  /// No description provided for @nutritionAssistant.
  ///
  /// In en, this message translates to:
  /// **'Nutrition assistant'**
  String get nutritionAssistant;

  /// No description provided for @seePlans.
  ///
  /// In en, this message translates to:
  /// **'See plans'**
  String get seePlans;

  /// No description provided for @yourDetails.
  ///
  /// In en, this message translates to:
  /// **'Your Details'**
  String get yourDetails;

  /// No description provided for @male.
  ///
  /// In en, this message translates to:
  /// **'Male'**
  String get male;

  /// No description provided for @female.
  ///
  /// In en, this message translates to:
  /// **'Female'**
  String get female;

  /// No description provided for @foodPreference.
  ///
  /// In en, this message translates to:
  /// **'Food Preference'**
  String get foodPreference;

  /// No description provided for @calculateSave.
  ///
  /// In en, this message translates to:
  /// **'Calculate & Save'**
  String get calculateSave;

  /// No description provided for @suggestedDay.
  ///
  /// In en, this message translates to:
  /// **'Suggested day'**
  String get suggestedDay;

  /// No description provided for @join.
  ///
  /// In en, this message translates to:
  /// **'Join'**
  String get join;

  /// No description provided for @joinWithCode.
  ///
  /// In en, this message translates to:
  /// **'Join with code'**
  String get joinWithCode;

  /// No description provided for @createLeague.
  ///
  /// In en, this message translates to:
  /// **'Create league'**
  String get createLeague;

  /// No description provided for @privacyRequests.
  ///
  /// In en, this message translates to:
  /// **'Privacy requests'**
  String get privacyRequests;

  /// No description provided for @aiNutritionProcessing.
  ///
  /// In en, this message translates to:
  /// **'AI nutrition processing'**
  String get aiNutritionProcessing;

  /// No description provided for @toEstimateNutritionMacrosnapSendsTheMealPhotoOrDescriptionToItsServerAndGoogleGeminiYouCanDeclineAndLogNutritionManuallyChangeThisChoiceInSettingsPrivacyChoices.
  ///
  /// In en, this message translates to:
  /// **'To estimate nutrition, MacroSnap sends the meal photo or description to its server and Google Gemini. You can decline and log nutrition manually. Change this choice in Settings → Privacy choices.'**
  String
  get toEstimateNutritionMacrosnapSendsTheMealPhotoOrDescriptionToItsServerAndGoogleGeminiYouCanDeclineAndLogNutritionManuallyChangeThisChoiceInSettingsPrivacyChoices;

  /// No description provided for @decline.
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get decline;

  /// No description provided for @allowAiProcessing.
  ///
  /// In en, this message translates to:
  /// **'Allow AI processing'**
  String get allowAiProcessing;

  /// No description provided for @allowAiNutritionProcessing.
  ///
  /// In en, this message translates to:
  /// **'Allow AI nutrition processing'**
  String get allowAiNutritionProcessing;

  /// No description provided for @sendMealPhotosOrDescriptionsToGoogleGeminiForEstimates.
  ///
  /// In en, this message translates to:
  /// **'Send meal photos or descriptions to Google Gemini for estimates.'**
  String get sendMealPhotosOrDescriptionsToGoogleGeminiForEstimates;

  /// No description provided for @whatDidYouEat.
  ///
  /// In en, this message translates to:
  /// **'What did you eat?'**
  String get whatDidYouEat;

  /// No description provided for @estimateNutrition.
  ///
  /// In en, this message translates to:
  /// **'Estimate nutrition'**
  String get estimateNutrition;

  /// No description provided for @servingUnits.
  ///
  /// In en, this message translates to:
  /// **'Serving units'**
  String get servingUnits;

  /// No description provided for @grams.
  ///
  /// In en, this message translates to:
  /// **'Grams'**
  String get grams;

  /// No description provided for @ouncesWeight.
  ///
  /// In en, this message translates to:
  /// **'Ounces (weight)'**
  String get ouncesWeight;

  /// No description provided for @cups.
  ///
  /// In en, this message translates to:
  /// **'Cups'**
  String get cups;

  /// No description provided for @slices.
  ///
  /// In en, this message translates to:
  /// **'Slices'**
  String get slices;

  /// No description provided for @amount.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get amount;

  /// No description provided for @aiCoachingAndMealPlans.
  ///
  /// In en, this message translates to:
  /// **'AI coaching and meal plans'**
  String get aiCoachingAndMealPlans;

  /// No description provided for @guruAndAiMealPlansSendYourMessagesAndRelevantNutritionActivityAndProfileDetailsThroughMacrosnapToGoogleGeminiYouCanDeclineOrChangeThisChoiceInSettingsPrivacyChoices.
  ///
  /// In en, this message translates to:
  /// **'Guru and AI meal plans send your messages and relevant nutrition, activity and profile details through MacroSnap to Google Gemini. You can decline or change this choice in Settings → Privacy choices.'**
  String
  get guruAndAiMealPlansSendYourMessagesAndRelevantNutritionActivityAndProfileDetailsThroughMacrosnapToGoogleGeminiYouCanDeclineOrChangeThisChoiceInSettingsPrivacyChoices;

  /// No description provided for @allowAiCoachingAndMealPlans.
  ///
  /// In en, this message translates to:
  /// **'Allow AI coaching and meal plans'**
  String get allowAiCoachingAndMealPlans;

  /// No description provided for @shareRelevantProfileAndNutritionDataWithGoogleGemini.
  ///
  /// In en, this message translates to:
  /// **'Share relevant profile and nutrition data with Google Gemini.'**
  String get shareRelevantProfileAndNutritionDataWithGoogleGemini;

  /// No description provided for @uiRequestAccess.
  ///
  /// In en, this message translates to:
  /// **'Request access'**
  String get uiRequestAccess;

  /// No description provided for @uiRequestCorrection.
  ///
  /// In en, this message translates to:
  /// **'Request correction'**
  String get uiRequestCorrection;

  /// No description provided for @uiRequestDeletion.
  ///
  /// In en, this message translates to:
  /// **'Request deletion'**
  String get uiRequestDeletion;

  /// No description provided for @uiOptOutOfSaleOrSharing.
  ///
  /// In en, this message translates to:
  /// **'Opt out of sale or sharing'**
  String get uiOptOutOfSaleOrSharing;

  /// No description provided for @uiLimitUseOfSensitiveData.
  ///
  /// In en, this message translates to:
  /// **'Limit use of sensitive data'**
  String get uiLimitUseOfSensitiveData;

  /// No description provided for @uiRequestDataPortability.
  ///
  /// In en, this message translates to:
  /// **'Request data portability'**
  String get uiRequestDataPortability;

  /// No description provided for @uiRequestRestriction.
  ///
  /// In en, this message translates to:
  /// **'Request restriction'**
  String get uiRequestRestriction;

  /// No description provided for @uiOpenEmailApp.
  ///
  /// In en, this message translates to:
  /// **'Open email app'**
  String get uiOpenEmailApp;

  /// No description provided for @uiCopyEmailAddress.
  ///
  /// In en, this message translates to:
  /// **'Copy email address'**
  String get uiCopyEmailAddress;

  /// No description provided for @uiChooseARequest.
  ///
  /// In en, this message translates to:
  /// **'Choose a request'**
  String get uiChooseARequest;

  /// No description provided for @uiEmailAppUnavailableYouCanCopyTheAddressInstead.
  ///
  /// In en, this message translates to:
  /// **'Email app unavailable. You can copy the address instead.'**
  String get uiEmailAppUnavailableYouCanCopyTheAddressInstead;

  /// No description provided for @uiDailyEstimateLimitReached.
  ///
  /// In en, this message translates to:
  /// **'Daily estimate limit reached.'**
  String get uiDailyEstimateLimitReached;

  /// No description provided for @uiAProSubscriptionIsRequiredForEstimates.
  ///
  /// In en, this message translates to:
  /// **'A Pro subscription is required for estimates.'**
  String get uiAProSubscriptionIsRequiredForEstimates;

  /// No description provided for @uiCouldNotEstimateThisMealCheckYourConnectionOrRetry.
  ///
  /// In en, this message translates to:
  /// **'Could not estimate this meal. Check your connection or retry.'**
  String get uiCouldNotEstimateThisMealCheckYourConnectionOrRetry;

  /// No description provided for @uiEnterYourEmailFirst.
  ///
  /// In en, this message translates to:
  /// **'Enter your email first.'**
  String get uiEnterYourEmailFirst;

  /// No description provided for @uiEnterTheNutritionTotalsForTheWholeMeal.
  ///
  /// In en, this message translates to:
  /// **'Enter the nutrition totals for the whole meal.'**
  String get uiEnterTheNutritionTotalsForTheWholeMeal;

  /// No description provided for @uiReviewAndEditTheEstimatedTotalsBeforeLogging.
  ///
  /// In en, this message translates to:
  /// **'Review and edit the estimated totals before logging.'**
  String get uiReviewAndEditTheEstimatedTotalsBeforeLogging;

  /// No description provided for @uiVoiceInput.
  ///
  /// In en, this message translates to:
  /// **'Voice input'**
  String get uiVoiceInput;

  /// No description provided for @uiYourDeviceSpeechServiceMayProcessAudioOnlineContinueToTheSystemSpeechScreen.
  ///
  /// In en, this message translates to:
  /// **'Your device speech service may process audio online. Continue to the system speech screen?'**
  String
  get uiYourDeviceSpeechServiceMayProcessAudioOnlineContinueToTheSystemSpeechScreen;

  /// No description provided for @uiWhatShouldWeCallYou.
  ///
  /// In en, this message translates to:
  /// **'What should we call you?'**
  String get uiWhatShouldWeCallYou;

  /// No description provided for @uiFirstNameOrNickname.
  ///
  /// In en, this message translates to:
  /// **'First name or nickname'**
  String get uiFirstNameOrNickname;

  /// No description provided for @ui60SecSetup.
  ///
  /// In en, this message translates to:
  /// **'60-sec setup'**
  String get ui60SecSetup;

  /// No description provided for @uiPersonalized.
  ///
  /// In en, this message translates to:
  /// **'Personalized'**
  String get uiPersonalized;

  /// No description provided for @uiYourBodyGoal.
  ///
  /// In en, this message translates to:
  /// **'Your body & goal'**
  String get uiYourBodyGoal;

  /// No description provided for @uiPrimaryGoal.
  ///
  /// In en, this message translates to:
  /// **'Primary goal'**
  String get uiPrimaryGoal;

  /// No description provided for @uiActivityDiet.
  ///
  /// In en, this message translates to:
  /// **'Activity & diet'**
  String get uiActivityDiet;

  /// No description provided for @uiDietPreference.
  ///
  /// In en, this message translates to:
  /// **'Diet preference'**
  String get uiDietPreference;

  /// No description provided for @uiMoreOptions.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get uiMoreOptions;

  /// No description provided for @uiMoreDetails.
  ///
  /// In en, this message translates to:
  /// **'More details'**
  String get uiMoreDetails;

  /// No description provided for @uiSexForCalorieEstimates.
  ///
  /// In en, this message translates to:
  /// **'Sex for calorie estimates'**
  String get uiSexForCalorieEstimates;

  /// No description provided for @uiEverythingInPro.
  ///
  /// In en, this message translates to:
  /// **'Everything in Pro'**
  String get uiEverythingInPro;

  /// No description provided for @uiNothingLoggedYetToday.
  ///
  /// In en, this message translates to:
  /// **'Nothing logged yet today'**
  String get uiNothingLoggedYetToday;

  /// No description provided for @uiWaterIntake.
  ///
  /// In en, this message translates to:
  /// **'Water intake'**
  String get uiWaterIntake;

  /// No description provided for @uiNoDailyHabitsYet.
  ///
  /// In en, this message translates to:
  /// **'No daily habits yet'**
  String get uiNoDailyHabitsYet;

  /// No description provided for @uiMissionName.
  ///
  /// In en, this message translates to:
  /// **'Mission name'**
  String get uiMissionName;

  /// No description provided for @uiChooseAnIcon.
  ///
  /// In en, this message translates to:
  /// **'Choose an icon'**
  String get uiChooseAnIcon;

  /// No description provided for @uiFrequency.
  ///
  /// In en, this message translates to:
  /// **'Frequency'**
  String get uiFrequency;

  /// No description provided for @uiWeeklyDay.
  ///
  /// In en, this message translates to:
  /// **'Weekly day'**
  String get uiWeeklyDay;

  /// No description provided for @uiDailyReminder.
  ///
  /// In en, this message translates to:
  /// **'Daily reminder'**
  String get uiDailyReminder;

  /// No description provided for @uiHealthConnect.
  ///
  /// In en, this message translates to:
  /// **'Health Connect'**
  String get uiHealthConnect;

  /// No description provided for @uiHealthConnectSyncFailed.
  ///
  /// In en, this message translates to:
  /// **'Health Connect sync failed'**
  String get uiHealthConnectSyncFailed;

  /// No description provided for @uiOpenAppPermissions.
  ///
  /// In en, this message translates to:
  /// **'Open app permissions'**
  String get uiOpenAppPermissions;

  /// No description provided for @uiDailyStepLimitReached.
  ///
  /// In en, this message translates to:
  /// **'Daily step limit reached'**
  String get uiDailyStepLimitReached;

  /// No description provided for @uiContactSupport.
  ///
  /// In en, this message translates to:
  /// **'Contact support'**
  String get uiContactSupport;

  /// No description provided for @uiRateUs.
  ///
  /// In en, this message translates to:
  /// **'Rate us'**
  String get uiRateUs;

  /// No description provided for @uiExportCSV.
  ///
  /// In en, this message translates to:
  /// **'Export CSV'**
  String get uiExportCSV;

  /// No description provided for @uiExportJSON.
  ///
  /// In en, this message translates to:
  /// **'Export JSON'**
  String get uiExportJSON;

  /// No description provided for @uiSignOutOfMacroSnap.
  ///
  /// In en, this message translates to:
  /// **'Sign out of MacroSnap?'**
  String get uiSignOutOfMacroSnap;

  /// No description provided for @uiKeepTheBarcodeInsideTheFrame.
  ///
  /// In en, this message translates to:
  /// **'Keep the barcode inside the frame'**
  String get uiKeepTheBarcodeInsideTheFrame;

  /// No description provided for @uiTheCameraIsNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'The camera is not available'**
  String get uiTheCameraIsNotAvailable;

  /// No description provided for @uiEnterNutritionLabelManually.
  ///
  /// In en, this message translates to:
  /// **'Enter nutrition label manually'**
  String get uiEnterNutritionLabelManually;

  /// No description provided for @uiPersonalizedMealPlan.
  ///
  /// In en, this message translates to:
  /// **'Personalized Meal Plan'**
  String get uiPersonalizedMealPlan;

  /// No description provided for @uiGeneratingYourPlan.
  ///
  /// In en, this message translates to:
  /// **'Generating your plan…'**
  String get uiGeneratingYourPlan;

  /// No description provided for @uiEnterValidWeightHeightAge.
  ///
  /// In en, this message translates to:
  /// **'Enter valid weight, height & age'**
  String get uiEnterValidWeightHeightAge;

  /// No description provided for @uiFriendsLeague.
  ///
  /// In en, this message translates to:
  /// **'Friends League'**
  String get uiFriendsLeague;

  /// No description provided for @uiInviteCode.
  ///
  /// In en, this message translates to:
  /// **'Invite code'**
  String get uiInviteCode;

  /// No description provided for @uiChooseARequestToPrepareAnEmailToOurPrivacyContactYouCanAlsoEmailUsDirectlyWithoutSigningIn.
  ///
  /// In en, this message translates to:
  /// **'Choose a request to prepare an email to our privacy contact. You can also email us directly without signing in.'**
  String
  get uiChooseARequestToPrepareAnEmailToOurPrivacyContactYouCanAlsoEmailUsDirectlyWithoutSigningIn;

  /// No description provided for @uiDashboardUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Dashboard unavailable'**
  String get uiDashboardUnavailable;

  /// No description provided for @uiNoRevenueDataForThisRange.
  ///
  /// In en, this message translates to:
  /// **'No revenue data for this range'**
  String get uiNoRevenueDataForThisRange;

  /// No description provided for @uiGooglePlayUsers.
  ///
  /// In en, this message translates to:
  /// **'Google Play users'**
  String get uiGooglePlayUsers;

  /// No description provided for @uiAdminTools.
  ///
  /// In en, this message translates to:
  /// **'Admin tools'**
  String get uiAdminTools;

  /// No description provided for @uiManageLeaderboardUsers.
  ///
  /// In en, this message translates to:
  /// **'Manage leaderboard users'**
  String get uiManageLeaderboardUsers;

  /// No description provided for @uiNoAlertsYet.
  ///
  /// In en, this message translates to:
  /// **'No alerts yet'**
  String get uiNoAlertsYet;

  /// No description provided for @uiAcknowledge.
  ///
  /// In en, this message translates to:
  /// **'Acknowledge'**
  String get uiAcknowledge;

  /// No description provided for @uiConfirmModeration.
  ///
  /// In en, this message translates to:
  /// **'Confirm moderation'**
  String get uiConfirmModeration;

  /// No description provided for @uiWeeklyPointsReset.
  ///
  /// In en, this message translates to:
  /// **'Weekly points reset'**
  String get uiWeeklyPointsReset;

  /// No description provided for @uiSuspendedFromLeaderboard.
  ///
  /// In en, this message translates to:
  /// **'Suspended from leaderboard'**
  String get uiSuspendedFromLeaderboard;

  /// No description provided for @uiResetWeeklyPoints.
  ///
  /// In en, this message translates to:
  /// **'Reset weekly points'**
  String get uiResetWeeklyPoints;

  /// No description provided for @uiRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get uiRetry;

  /// No description provided for @uiConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get uiConfirm;

  /// No description provided for @uiLeaveThisLeague.
  ///
  /// In en, this message translates to:
  /// **'Leave this league?'**
  String get uiLeaveThisLeague;

  /// No description provided for @uiStay.
  ///
  /// In en, this message translates to:
  /// **'Stay'**
  String get uiStay;

  /// No description provided for @uiScanToJoin.
  ///
  /// In en, this message translates to:
  /// **'Scan to join'**
  String get uiScanToJoin;

  /// No description provided for @uiFriendsLeagueIsAProFeature.
  ///
  /// In en, this message translates to:
  /// **'Friends league is a Pro feature'**
  String get uiFriendsLeagueIsAProFeature;

  /// No description provided for @uiSeeProPlans.
  ///
  /// In en, this message translates to:
  /// **'See Pro plans'**
  String get uiSeeProPlans;

  /// No description provided for @uiNoActiveLeagues.
  ///
  /// In en, this message translates to:
  /// **'No active leagues'**
  String get uiNoActiveLeagues;

  /// No description provided for @uiThisWeek.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get uiThisWeek;

  /// No description provided for @uiResetsMonday.
  ///
  /// In en, this message translates to:
  /// **'Resets Monday'**
  String get uiResetsMonday;

  /// No description provided for @uiMissions.
  ///
  /// In en, this message translates to:
  /// **'Missions'**
  String get uiMissions;

  /// No description provided for @uiStepsToday.
  ///
  /// In en, this message translates to:
  /// **'Steps today'**
  String get uiStepsToday;

  /// No description provided for @uiFreeLimit.
  ///
  /// In en, this message translates to:
  /// **'Free limit'**
  String get uiFreeLimit;

  /// No description provided for @uiUnlockUnlimitedSteps.
  ///
  /// In en, this message translates to:
  /// **'Unlock unlimited steps'**
  String get uiUnlockUnlimitedSteps;

  /// No description provided for @uiAddHealthConnect.
  ///
  /// In en, this message translates to:
  /// **'Add Health Connect'**
  String get uiAddHealthConnect;

  /// No description provided for @uiAddHydrationOrProteinGoals.
  ///
  /// In en, this message translates to:
  /// **'Add hydration or protein goals'**
  String get uiAddHydrationOrProteinGoals;

  /// No description provided for @uiNothingLoggedThisDay.
  ///
  /// In en, this message translates to:
  /// **'Nothing logged this day'**
  String get uiNothingLoggedThisDay;

  /// No description provided for @uiHabitLimitReached.
  ///
  /// In en, this message translates to:
  /// **'Habit limit reached'**
  String get uiHabitLimitReached;

  /// No description provided for @uiColor.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get uiColor;

  /// No description provided for @uiSetTime.
  ///
  /// In en, this message translates to:
  /// **'Set time'**
  String get uiSetTime;

  /// No description provided for @uiReminderTime.
  ///
  /// In en, this message translates to:
  /// **'Reminder time'**
  String get uiReminderTime;

  /// No description provided for @uiDaily.
  ///
  /// In en, this message translates to:
  /// **'Daily'**
  String get uiDaily;

  /// No description provided for @uiPeriod.
  ///
  /// In en, this message translates to:
  /// **'Period'**
  String get uiPeriod;

  /// No description provided for @uiEditMeal.
  ///
  /// In en, this message translates to:
  /// **'Edit meal'**
  String get uiEditMeal;

  /// No description provided for @uiPickANickname.
  ///
  /// In en, this message translates to:
  /// **'Pick a nickname'**
  String get uiPickANickname;

  /// No description provided for @uiWaterGoal.
  ///
  /// In en, this message translates to:
  /// **'Water goal'**
  String get uiWaterGoal;

  /// No description provided for @uiCustomAmount.
  ///
  /// In en, this message translates to:
  /// **'Custom amount'**
  String get uiCustomAmount;

  /// No description provided for @uiSaveGoal.
  ///
  /// In en, this message translates to:
  /// **'Save goal'**
  String get uiSaveGoal;

  /// No description provided for @uiWeightLossIsNotSafeAtThisWeight.
  ///
  /// In en, this message translates to:
  /// **'Weight loss is not safe at this weight'**
  String get uiWeightLossIsNotSafeAtThisWeight;

  /// No description provided for @uiUseMaintain.
  ///
  /// In en, this message translates to:
  /// **'Use Maintain'**
  String get uiUseMaintain;

  /// No description provided for @uiFormClearedYourSavedPlanIsUnchanged.
  ///
  /// In en, this message translates to:
  /// **'Form cleared — your saved plan is unchanged'**
  String get uiFormClearedYourSavedPlanIsUnchanged;

  /// No description provided for @uiBalancingProteinAndCaloriesForYourGoal.
  ///
  /// In en, this message translates to:
  /// **'Balancing protein and calories for your goal'**
  String get uiBalancingProteinAndCaloriesForYourGoal;

  /// No description provided for @uiGuruIsAProFeatureUpgradeToKeepChatting.
  ///
  /// In en, this message translates to:
  /// **'Guru is a Pro feature. Upgrade to keep chatting.'**
  String get uiGuruIsAProFeatureUpgradeToKeepChatting;

  /// No description provided for @uiCouldNotExportYourDataTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Could not export your data. Try again.'**
  String get uiCouldNotExportYourDataTryAgain;

  /// No description provided for @uiCouldNotOpenGooglePlay.
  ///
  /// In en, this message translates to:
  /// **'Could not open Google Play.'**
  String get uiCouldNotOpenGooglePlay;

  /// No description provided for @uiSignOutAgain.
  ///
  /// In en, this message translates to:
  /// **'Sign out again'**
  String get uiSignOutAgain;

  /// No description provided for @uiOWNERCONSOLEa80af8.
  ///
  /// In en, this message translates to:
  /// **'OWNER CONSOLE'**
  String get uiOWNERCONSOLEa80af8;

  /// No description provided for @uiAdminNotificationsAreOff115960.
  ///
  /// In en, this message translates to:
  /// **'Admin notifications are off'**
  String get uiAdminNotificationsAreOff115960;

  /// No description provided for @uiOpenAndroidNotificationSettingsToEnableAdmin2c1e68.
  ///
  /// In en, this message translates to:
  /// **'Open Android notification settings to enable Admin alerts.'**
  String get uiOpenAndroidNotificationSettingsToEnableAdmin2c1e68;

  /// No description provided for @uiRECORDEDGROSSREVENUE725aa3.
  ///
  /// In en, this message translates to:
  /// **'RECORDED GROSS REVENUE'**
  String get uiRECORDEDGROSSREVENUE725aa3;

  /// No description provided for @uiPlayInstallTotalsArriveInGoogleReports47284b.
  ///
  /// In en, this message translates to:
  /// **'Play install totals arrive in Google reports with a delay. Active, Free and Pro count signed-in Play users. Install alerts fire on first app launch.'**
  String get uiPlayInstallTotalsArriveInGoogleReports47284b;

  /// No description provided for @uiAdminAlerts1db2f2.
  ///
  /// In en, this message translates to:
  /// **'Admin alerts'**
  String get uiAdminAlerts1db2f2;

  /// No description provided for @uiCouldNotAcknowledgeTheAlerte496e7.
  ///
  /// In en, this message translates to:
  /// **'Could not acknowledge the alert.'**
  String get uiCouldNotAcknowledgeTheAlerte496e7;

  /// No description provided for @uiCouldnTLoadAlertsRetrybd4bae.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t load alerts. Retry'**
  String get uiCouldnTLoadAlertsRetrybd4bae;

  /// No description provided for @uiAcknowledgedd87cdf.
  ///
  /// In en, this message translates to:
  /// **'Acknowledged'**
  String get uiAcknowledgedd87cdf;

  /// No description provided for @uiAlertsModerationcebfe7.
  ///
  /// In en, this message translates to:
  /// **'Alerts & moderation'**
  String get uiAlertsModerationcebfe7;

  /// No description provided for @uiEnterHowManyGramsYouAte1e4e24c.
  ///
  /// In en, this message translates to:
  /// **'Enter how many grams you ate (1–2000)'**
  String get uiEnterHowManyGramsYouAte1e4e24c;

  /// No description provided for @uiViewProPlans04a50a.
  ///
  /// In en, this message translates to:
  /// **'View Pro plans'**
  String get uiViewProPlans04a50a;

  /// No description provided for @uiKcaladda11.
  ///
  /// In en, this message translates to:
  /// **'kcal'**
  String get uiKcaladda11;

  /// No description provided for @uiEnterYourWeightAndHeightToReplaceede34b.
  ///
  /// In en, this message translates to:
  /// **'Enter your weight and height to replace any sample values.'**
  String get uiEnterYourWeightAndHeightToReplaceede34b;

  /// No description provided for @uiResend1f9484.
  ///
  /// In en, this message translates to:
  /// **'Resend'**
  String get uiResend1f9484;

  /// No description provided for @uiGuru061d8a.
  ///
  /// In en, this message translates to:
  /// **'Guru'**
  String get uiGuru061d8a;

  /// No description provided for @uiPRO7821a0.
  ///
  /// In en, this message translates to:
  /// **'PRO'**
  String get uiPRO7821a0;

  /// No description provided for @uiDAILYTARGET65da7b.
  ///
  /// In en, this message translates to:
  /// **'DAILY TARGET'**
  String get uiDAILYTARGET65da7b;

  /// No description provided for @uiJoinOpenDistrictSquad059bc8.
  ///
  /// In en, this message translates to:
  /// **'Join open district squad'**
  String get uiJoinOpenDistrictSquad059bc8;

  /// No description provided for @uiOWNER0559aa.
  ///
  /// In en, this message translates to:
  /// **'OWNER'**
  String get uiOWNER0559aa;

  /// No description provided for @uiNoPointsYetLogMealsOrHabitsfd3acf.
  ///
  /// In en, this message translates to:
  /// **'No points yet. Log meals or habits to start ranking.'**
  String get uiNoPointsYetLogMealsOrHabitsfd3acf;

  /// No description provided for @uiPointsUseTheSameMealHabitWaterb77b7d.
  ///
  /// In en, this message translates to:
  /// **'Points use the same meal, habit, water, weigh-in and step rules as the public board.'**
  String get uiPointsUseTheSameMealHabitWaterb77b7d;

  /// No description provided for @uiDAILYMISSIONSd0b610.
  ///
  /// In en, this message translates to:
  /// **'DAILY MISSIONS'**
  String get uiDAILYMISSIONSd0b610;

  /// No description provided for @uiTODAYSPROGRESS48284b.
  ///
  /// In en, this message translates to:
  /// **'TODAY’S PROGRESS'**
  String get uiTODAYSPROGRESS48284b;

  /// No description provided for @uiHabitLimit33125a.
  ///
  /// In en, this message translates to:
  /// **'Habit Limit'**
  String get uiHabitLimit33125a;

  /// No description provided for @uiActive923406.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get uiActive923406;

  /// No description provided for @uiMoreTargetsce9b6d.
  ///
  /// In en, this message translates to:
  /// **'More targets'**
  String get uiMoreTargetsce9b6d;

  /// No description provided for @uiACTIVITYENERGYd3083b.
  ///
  /// In en, this message translates to:
  /// **'ACTIVITY & ENERGY'**
  String get uiACTIVITYENERGYd3083b;

  /// No description provided for @uiFirstMealLoggedTodayNiceStart830d9d.
  ///
  /// In en, this message translates to:
  /// **'First meal logged today — nice start 🔥'**
  String get uiFirstMealLoggedTodayNiceStart830d9d;

  /// No description provided for @uiTODAYea4171.
  ///
  /// In en, this message translates to:
  /// **'TODAY'**
  String get uiTODAYea4171;

  /// No description provided for @uiTodaySMealse42a6c.
  ///
  /// In en, this message translates to:
  /// **'Today\'s meals'**
  String get uiTodaySMealse42a6c;

  /// No description provided for @uiNobodyHasScoredOnThisBoardThis0a0d93.
  ///
  /// In en, this message translates to:
  /// **'Nobody has scored on this board this week yet.'**
  String get uiNobodyHasScoredOnThisBoardThis0a0d93;

  /// No description provided for @uiYou08b041.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get uiYou08b041;

  /// No description provided for @uiLeague7f06ea.
  ///
  /// In en, this message translates to:
  /// **'League'**
  String get uiLeague7f06ea;

  /// No description provided for @uiChooseYourArea46a483.
  ///
  /// In en, this message translates to:
  /// **'Choose your area'**
  String get uiChooseYourArea46a483;

  /// No description provided for @uiRankOnYourLocalStateAndCountry467cb6.
  ///
  /// In en, this message translates to:
  /// **'Rank on your local, state and country boards.'**
  String get uiRankOnYourLocalStateAndCountry467cb6;

  /// No description provided for @uiSaveAreadf702d.
  ///
  /// In en, this message translates to:
  /// **'Save area'**
  String get uiSaveAreadf702d;

  /// No description provided for @uiChangeAreaac0223.
  ///
  /// In en, this message translates to:
  /// **'Change area'**
  String get uiChangeAreaac0223;

  /// No description provided for @uiChooseMyAreac9ac8f.
  ///
  /// In en, this message translates to:
  /// **'Choose my area'**
  String get uiChooseMyAreac9ac8f;

  /// No description provided for @uiViewMore267e55.
  ///
  /// In en, this message translates to:
  /// **'View more'**
  String get uiViewMore267e55;

  /// No description provided for @uiChangec0bf75.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get uiChangec0bf75;

  /// No description provided for @uiLogMealsOrHabitsToStartEarning482964.
  ///
  /// In en, this message translates to:
  /// **'Log meals or habits to start earning points.'**
  String get uiLogMealsOrHabitsToStartEarning482964;

  /// No description provided for @uiDayWisePointsa30077.
  ///
  /// In en, this message translates to:
  /// **'Day-wise points'**
  String get uiDayWisePointsa30077;

  /// No description provided for @uiMonSun1c67f5.
  ///
  /// In en, this message translates to:
  /// **'Mon–Sun'**
  String get uiMonSun1c67f5;

  /// No description provided for @uiTodaySPoints6323e3.
  ///
  /// In en, this message translates to:
  /// **'Today\'s points'**
  String get uiTodaySPoints6323e3;

  /// No description provided for @uiAPrivateWeeklyBoardForThePeopleaa4da5.
  ///
  /// In en, this message translates to:
  /// **'A private weekly board for the people you invite'**
  String get uiAPrivateWeeklyBoardForThePeopleaa4da5;

  /// No description provided for @uiHowPointsWork22c0f1.
  ///
  /// In en, this message translates to:
  /// **'How points work'**
  String get uiHowPointsWork22c0f1;

  /// No description provided for @uiUnlockMacroSnapPro83edbf.
  ///
  /// In en, this message translates to:
  /// **'Unlock MacroSnap Pro'**
  String get uiUnlockMacroSnapPro83edbf;

  /// No description provided for @uiNotNowa0e63d.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get uiNotNowa0e63d;

  /// No description provided for @uiSubmissionFailedRetryOrTurnOffSharing220544.
  ///
  /// In en, this message translates to:
  /// **'Submission failed. Retry or turn off sharing to use these values locally.'**
  String get uiSubmissionFailedRetryOrTurnOffSharing220544;

  /// No description provided for @uiAddThisProduct285d2d.
  ///
  /// In en, this message translates to:
  /// **'Add this product'**
  String get uiAddThisProduct285d2d;

  /// No description provided for @uiUnknownBarcode4c9c86.
  ///
  /// In en, this message translates to:
  /// **'Unknown barcode'**
  String get uiUnknownBarcode4c9c86;

  /// No description provided for @uiSubmitProductForReviewb947b4.
  ///
  /// In en, this message translates to:
  /// **'Submit product for review'**
  String get uiSubmitProductForReviewb947b4;

  /// No description provided for @uiShareTheBarcodeNameAndNutritionValues7ef7f5.
  ///
  /// In en, this message translates to:
  /// **'Share the barcode, name and nutrition values with MacroSnap.'**
  String get uiShareTheBarcodeNameAndNutritionValues7ef7f5;

  /// No description provided for @uiUseTheseValuesba1740.
  ///
  /// In en, this message translates to:
  /// **'Use these values'**
  String get uiUseTheseValuesba1740;

  /// No description provided for @uiWeUseYourNameForDailyCheck727e45.
  ///
  /// In en, this message translates to:
  /// **'We use your name for daily check-ins and your personalized calorie targets.'**
  String get uiWeUseYourNameForDailyCheck727e45;

  /// No description provided for @uiMACROSNAPeb2be1.
  ///
  /// In en, this message translates to:
  /// **'MACROSNAP'**
  String get uiMACROSNAPeb2be1;

  /// No description provided for @uiUsedToCalculateYourDailyCalorieAnd1a4a75.
  ///
  /// In en, this message translates to:
  /// **'Used to calculate your daily calorie and protein targets.'**
  String get uiUsedToCalculateYourDailyCalorieAnd1a4a75;

  /// No description provided for @uiFinalStepToTailorYourDailyCaloriee2bcc5.
  ///
  /// In en, this message translates to:
  /// **'Final step to tailor your daily calorie and macro targets.'**
  String get uiFinalStepToTailorYourDailyCaloriee2bcc5;

  /// No description provided for @uiYOURDAILYTARGET089b55.
  ///
  /// In en, this message translates to:
  /// **'YOUR DAILY TARGET'**
  String get uiYOURDAILYTARGET089b55;

  /// No description provided for @uiLoseWeightIsNotSafeAtThis40f43b.
  ///
  /// In en, this message translates to:
  /// **'Lose Weight is not safe at this BMI'**
  String get uiLoseWeightIsNotSafeAtThis40f43b;

  /// No description provided for @uiGoBackb8d99d.
  ///
  /// In en, this message translates to:
  /// **'Go Back'**
  String get uiGoBackb8d99d;

  /// No description provided for @uiUseMaintainWeight5a1e51.
  ///
  /// In en, this message translates to:
  /// **'Use Maintain Weight'**
  String get uiUseMaintainWeight5a1e51;

  /// No description provided for @uiSavingSetup0e97f9.
  ///
  /// In en, this message translates to:
  /// **'Saving setup'**
  String get uiSavingSetup0e97f9;

  /// No description provided for @uiYouRePro154efe.
  ///
  /// In en, this message translates to:
  /// **'You\'re Pro'**
  String get uiYouRePro154efe;

  /// No description provided for @uiUnlockedFeaturesf05f79.
  ///
  /// In en, this message translates to:
  /// **'Unlocked features'**
  String get uiUnlockedFeaturesf05f79;

  /// No description provided for @uiPaymentDidNotGoThrough13214e.
  ///
  /// In en, this message translates to:
  /// **'Payment did not go through'**
  String get uiPaymentDidNotGoThrough13214e;

  /// No description provided for @uiNotConfirmedYetThisCanTakeA8c919d.
  ///
  /// In en, this message translates to:
  /// **'Not confirmed yet — this can take a few minutes.'**
  String get uiNotConfirmedYetThisCanTakeA8c919d;

  /// No description provided for @uiILlCheckLater29b8bf.
  ///
  /// In en, this message translates to:
  /// **'I\'ll check later'**
  String get uiILlCheckLater29b8bf;

  /// No description provided for @uiConfirmingYourPayment0c78a0.
  ///
  /// In en, this message translates to:
  /// **'Confirming your payment'**
  String get uiConfirmingYourPayment0c78a0;

  /// No description provided for @uiSignedInSomeAccountDataIsStillb2cb26.
  ///
  /// In en, this message translates to:
  /// **'Signed in. Some account data is still syncing and will retry.'**
  String get uiSignedInSomeAccountDataIsStillb2cb26;

  /// No description provided for @uiWelcomeToMacroSnap86bd20.
  ///
  /// In en, this message translates to:
  /// **'Welcome to MacroSnap'**
  String get uiWelcomeToMacroSnap86bd20;

  /// No description provided for @uiSnapAPhotoGetYourMacrosSync61a300.
  ///
  /// In en, this message translates to:
  /// **'Snap a photo, get your macros. Sync meals, streaks, and weight trends across your devices.'**
  String get uiSnapAPhotoGetYourMacrosSync61a300;

  /// No description provided for @uiAutomaticCloudBackupProRestoree9ac83.
  ///
  /// In en, this message translates to:
  /// **'Automatic cloud backup & Pro restore'**
  String get uiAutomaticCloudBackupProRestoree9ac83;

  /// No description provided for @uiEditName28c6cb.
  ///
  /// In en, this message translates to:
  /// **'Edit Name'**
  String get uiEditName28c6cb;

  /// No description provided for @uiBodyMetrics3cedee.
  ///
  /// In en, this message translates to:
  /// **'Body metrics'**
  String get uiBodyMetrics3cedee;

  /// No description provided for @uiTrophies8a925d.
  ///
  /// In en, this message translates to:
  /// **'Trophies'**
  String get uiTrophies8a925d;

  /// No description provided for @uiPlanMetricsdec78c.
  ///
  /// In en, this message translates to:
  /// **'Plan & metrics'**
  String get uiPlanMetricsdec78c;

  /// No description provided for @uiClearAllRecentFoods5cac91.
  ///
  /// In en, this message translates to:
  /// **'Clear All Recent Foods'**
  String get uiClearAllRecentFoods5cac91;

  /// No description provided for @uiThisWillRemoveAllSavedFoodsAre234a7b.
  ///
  /// In en, this message translates to:
  /// **'This will remove all saved foods. Are you sure?'**
  String get uiThisWillRemoveAllSavedFoodsAre234a7b;

  /// No description provided for @uiClear83b12c.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get uiClear83b12c;

  /// No description provided for @uiRecentFoodsb2686b.
  ///
  /// In en, this message translates to:
  /// **'Recent Foods'**
  String get uiRecentFoodsb2686b;

  /// No description provided for @uiRemoveFood38f5f4.
  ///
  /// In en, this message translates to:
  /// **'Remove food?'**
  String get uiRemoveFood38f5f4;

  /// No description provided for @uiRemovec3812f.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get uiRemovec3812f;

  /// No description provided for @uiCouldNotCopyTheAppLink06f6b8.
  ///
  /// In en, this message translates to:
  /// **'Could not copy the app link.'**
  String get uiCouldNotCopyTheAppLink06f6b8;

  /// No description provided for @uiCouldNotOpenTheShareSheetf73521.
  ///
  /// In en, this message translates to:
  /// **'Could not open the share sheet.'**
  String get uiCouldNotOpenTheShareSheetf73521;

  /// No description provided for @uiINVITE96bfc8.
  ///
  /// In en, this message translates to:
  /// **'INVITE'**
  String get uiINVITE96bfc8;

  /// No description provided for @uiInviteFriendsToMacroSnapdf30aa.
  ///
  /// In en, this message translates to:
  /// **'Invite friends to MacroSnap'**
  String get uiInviteFriendsToMacroSnapdf30aa;

  /// No description provided for @uiShareMacroSnapWithFriendsToTrackMealsd4fad0.
  ///
  /// In en, this message translates to:
  /// **'Share MacroSnap with friends to track meals, habits, and steps together.'**
  String get uiShareMacroSnapWithFriendsToTrackMealsd4fad0;

  /// No description provided for @uiAPPDOWNLOADLINK1bc2df.
  ///
  /// In en, this message translates to:
  /// **'APP DOWNLOAD LINK'**
  String get uiAPPDOWNLOADLINK1bc2df;

  /// No description provided for @uiPlayGoogleCom8e08d6.
  ///
  /// In en, this message translates to:
  /// **'play.google.com'**
  String get uiPlayGoogleCom8e08d6;

  /// No description provided for @uiCouldNotRecheckThePhotoYourPrevious66f25a.
  ///
  /// In en, this message translates to:
  /// **'Could not recheck the photo. Your previous result is still here. Please try again.'**
  String get uiCouldNotRecheckThePhotoYourPrevious66f25a;

  /// No description provided for @uiCorrectItemNameb69516.
  ///
  /// In en, this message translates to:
  /// **'Correct item name'**
  String get uiCorrectItemNameb69516;

  /// No description provided for @uiRecheckPhoto361614.
  ///
  /// In en, this message translates to:
  /// **'Recheck photo'**
  String get uiRecheckPhoto361614;

  /// No description provided for @uiDeleteThisMeal9999cb.
  ///
  /// In en, this message translates to:
  /// **'Delete this meal?'**
  String get uiDeleteThisMeal9999cb;

  /// No description provided for @uiHowDidItTaste991947.
  ///
  /// In en, this message translates to:
  /// **'How did it taste?'**
  String get uiHowDidItTaste991947;

  /// No description provided for @uiDishName26d227.
  ///
  /// In en, this message translates to:
  /// **'Dish name'**
  String get uiDishName26d227;

  /// No description provided for @uiHealthScore8263ae.
  ///
  /// In en, this message translates to:
  /// **'Health Score'**
  String get uiHealthScore8263ae;

  /// No description provided for @uiWhatIsTastiness6fd274.
  ///
  /// In en, this message translates to:
  /// **'What is Tastiness?'**
  String get uiWhatIsTastiness6fd274;

  /// No description provided for @uiGotIt5ad3db.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get uiGotIt5ad3db;

  /// No description provided for @uiManualEntry167125.
  ///
  /// In en, this message translates to:
  /// **'Manual Entry'**
  String get uiManualEntry167125;

  /// No description provided for @uiEnterTheFoodDetailsYourself42cc1e.
  ///
  /// In en, this message translates to:
  /// **'Enter the food details yourself'**
  String get uiEnterTheFoodDetailsYourself42cc1e;

  /// No description provided for @uiAdd9fd728.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get uiAdd9fd728;

  /// No description provided for @uiEditNutritiona6918a.
  ///
  /// In en, this message translates to:
  /// **'Edit Nutrition'**
  String get uiEditNutritiona6918a;

  /// No description provided for @uiPortionbb8a7d.
  ///
  /// In en, this message translates to:
  /// **'Portion'**
  String get uiPortionbb8a7d;

  /// No description provided for @uiNutritionDetailsf5f30b.
  ///
  /// In en, this message translates to:
  /// **'Nutrition Details'**
  String get uiNutritionDetailsf5f30b;

  /// No description provided for @uiDetectedItems522cf6.
  ///
  /// In en, this message translates to:
  /// **'Detected items'**
  String get uiDetectedItems522cf6;

  /// No description provided for @uiTapEditToFixbb4281.
  ///
  /// In en, this message translates to:
  /// **'Tap edit to fix'**
  String get uiTapEditToFixbb4281;

  /// No description provided for @uiWhichDrinkIsIta18d4c.
  ///
  /// In en, this message translates to:
  /// **'Which drink is it?'**
  String get uiWhichDrinkIsIta18d4c;

  /// No description provided for @uiHotMilkDrinksCanLookAlikeChoosece0a24.
  ///
  /// In en, this message translates to:
  /// **'Hot milk drinks can look alike. Choose the closest match.'**
  String get uiHotMilkDrinksCanLookAlikeChoosece0a24;

  /// No description provided for @uiAddedSugarChangesTheEstimate15e351.
  ///
  /// In en, this message translates to:
  /// **'Added sugar changes the estimate'**
  String get uiAddedSugarChangesTheEstimate15e351;

  /// No description provided for @uiDrinkAmounta651f7.
  ///
  /// In en, this message translates to:
  /// **'Drink amount'**
  String get uiDrinkAmounta651f7;

  /// No description provided for @uiEstimatedPer100MlMilkRecipesAnd9373cc.
  ///
  /// In en, this message translates to:
  /// **'Estimated per 100 ml. Milk, recipes and Boost brands vary. This change uses no extra AI scan.'**
  String get uiEstimatedPer100MlMilkRecipesAnd9373cc;

  /// No description provided for @uiFoodNotIdentifiedClearly8012ee.
  ///
  /// In en, this message translates to:
  /// **'Food not identified clearly'**
  String get uiFoodNotIdentifiedClearly8012ee;

  /// No description provided for @uiTheAICouldnTIdentifyThisFood458dd8.
  ///
  /// In en, this message translates to:
  /// **'The AI couldn\'t identify this food clearly. It won\'t be added to your food log, but this AI attempt uses one of today\'s Pro scans.'**
  String get uiTheAICouldnTIdentifyThisFood458dd8;

  /// No description provided for @uiRetryPhotod703fb.
  ///
  /// In en, this message translates to:
  /// **'Retry Photo'**
  String get uiRetryPhotod703fb;

  /// No description provided for @uiEnterManuallye1dac6.
  ///
  /// In en, this message translates to:
  /// **'Enter Manually'**
  String get uiEnterManuallye1dac6;

  /// No description provided for @uiServingWeight710b69.
  ///
  /// In en, this message translates to:
  /// **'Serving weight'**
  String get uiServingWeight710b69;

  /// No description provided for @uiTRYAGAINd31d3e.
  ///
  /// In en, this message translates to:
  /// **'TRY AGAIN'**
  String get uiTRYAGAINd31d3e;

  /// No description provided for @uiEnterFoodManually1e1563.
  ///
  /// In en, this message translates to:
  /// **'Enter Food Manually'**
  String get uiEnterFoodManually1e1563;

  /// No description provided for @uiCouldNotSaveMealPleaseTryAgainbee054.
  ///
  /// In en, this message translates to:
  /// **'Could not save meal. Please try again.'**
  String get uiCouldNotSaveMealPleaseTryAgainbee054;

  /// No description provided for @uiScanHistoryfdd344.
  ///
  /// In en, this message translates to:
  /// **'Scan history'**
  String get uiScanHistoryfdd344;

  /// No description provided for @uiCouldNotLoadHistoryc4dfa2.
  ///
  /// In en, this message translates to:
  /// **'Could not load history'**
  String get uiCouldNotLoadHistoryc4dfa2;

  /// No description provided for @uiYourLoggedScansWillAppearHere678b5e.
  ///
  /// In en, this message translates to:
  /// **'Your successful scans will appear here.'**
  String get uiYourLoggedScansWillAppearHere678b5e;

  /// No description provided for @uiReLogc33535.
  ///
  /// In en, this message translates to:
  /// **'Log meal'**
  String get uiReLogc33535;

  /// No description provided for @uiCouldNotPrepareThatPhotoTryAnother407b7a.
  ///
  /// In en, this message translates to:
  /// **'Could not prepare that photo. Try another image.'**
  String get uiCouldNotPrepareThatPhotoTryAnother407b7a;

  /// No description provided for @uiScanningRequiresPro9c6fda.
  ///
  /// In en, this message translates to:
  /// **'Scanning requires Pro'**
  String get uiScanningRequiresPro9c6fda;

  /// No description provided for @uiCameraUnavailable06cc3b.
  ///
  /// In en, this message translates to:
  /// **'Camera unavailable'**
  String get uiCameraUnavailable06cc3b;

  /// No description provided for @uiAllowCameraAccessToScanYourMealscd7fb6.
  ///
  /// In en, this message translates to:
  /// **'Allow camera access to scan your meals.'**
  String get uiAllowCameraAccessToScanYourMealscd7fb6;

  /// No description provided for @uiOpenSettings3f9401.
  ///
  /// In en, this message translates to:
  /// **'Open Settings'**
  String get uiOpenSettings3f9401;

  /// No description provided for @uiGrantCameraAccessfb2304.
  ///
  /// In en, this message translates to:
  /// **'Grant Camera Access'**
  String get uiGrantCameraAccessfb2304;

  /// No description provided for @uiChooseFromGalleryaa682b.
  ///
  /// In en, this message translates to:
  /// **'Choose from Gallery'**
  String get uiChooseFromGalleryaa682b;

  /// No description provided for @uiTapAnywhereToContinueb069fb.
  ///
  /// In en, this message translates to:
  /// **'Tap anywhere to continue'**
  String get uiTapAnywhereToContinueb069fb;

  /// No description provided for @uiMealPhoto457d40.
  ///
  /// In en, this message translates to:
  /// **'Meal photo'**
  String get uiMealPhoto457d40;

  /// No description provided for @uiBarcodea401f3.
  ///
  /// In en, this message translates to:
  /// **'Barcode'**
  String get uiBarcodea401f3;

  /// No description provided for @uiChooseFromGallery763abb.
  ///
  /// In en, this message translates to:
  /// **'Choose from gallery'**
  String get uiChooseFromGallery763abb;

  /// No description provided for @uiCenterYourPlateInFrameForInstant80ba24.
  ///
  /// In en, this message translates to:
  /// **'Center your plate in frame for instant macro estimates'**
  String get uiCenterYourPlateInFrameForInstant80ba24;

  /// No description provided for @uiAccountUpgradedYourDataIsNowLinked74cef4.
  ///
  /// In en, this message translates to:
  /// **'Account upgraded! Your data is now linked to your Google account.'**
  String get uiAccountUpgradedYourDataIsNowLinked74cef4;

  /// No description provided for @uiSignInAgainToAccessYourAccount2d5e20.
  ///
  /// In en, this message translates to:
  /// **'Sign in again to access your account.'**
  String get uiSignInAgainToAccessYourAccount2d5e20;

  /// No description provided for @uiPrivacyPolicyba445c.
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get uiPrivacyPolicyba445c;

  /// No description provided for @uiMealLogAndNutritionfcc655.
  ///
  /// In en, this message translates to:
  /// **'Meal log and nutrition'**
  String get uiMealLogAndNutritionfcc655;

  /// No description provided for @uiMealsHabitsWaterWeightAndDietProfileb197f6.
  ///
  /// In en, this message translates to:
  /// **'Meals, habits, water, weight and diet profile stored on this device'**
  String get uiMealsHabitsWaterWeightAndDietProfileb197f6;

  /// No description provided for @uiMacroSnapProa3d4b3.
  ///
  /// In en, this message translates to:
  /// **'MacroSnap Pro'**
  String get uiMacroSnapProa3d4b3;

  /// No description provided for @uiWhatSNew135e91.
  ///
  /// In en, this message translates to:
  /// **'What\'s new'**
  String get uiWhatSNew135e91;

  /// No description provided for @uiLatest8730d3.
  ///
  /// In en, this message translates to:
  /// **'Latest'**
  String get uiLatest8730d3;

  /// No description provided for @uiPlayStore36da3a.
  ///
  /// In en, this message translates to:
  /// **'Play Store'**
  String get uiPlayStore36da3a;

  /// No description provided for @uiMacroSnapIsUpToDateb00a01.
  ///
  /// In en, this message translates to:
  /// **'MacroSnap is up to date'**
  String get uiMacroSnapIsUpToDateb00a01;

  /// No description provided for @uiAllowCameraAccessInSettingsToScan1a1608.
  ///
  /// In en, this message translates to:
  /// **'Allow camera access in Settings to scan a barcode, or use the button below to type the label numbers instead.'**
  String get uiAllowCameraAccessInSettingsToScan1a1608;

  /// No description provided for @uiCreateAPrivateWeeklyBoardAndInvite5012a3.
  ///
  /// In en, this message translates to:
  /// **'Create a private weekly board and invite the people you actually compete with. Only members see the names and points on it.'**
  String get uiCreateAPrivateWeeklyBoardAndInvite5012a3;

  /// No description provided for @uiCreateAPrivateWeeklyLeagueJoinWith269eb9.
  ///
  /// In en, this message translates to:
  /// **'Create a private weekly league, join with an invite code, or match into an open district squad. Only names and points are shared.'**
  String get uiCreateAPrivateWeeklyLeagueJoinWith269eb9;

  /// No description provided for @uiOptionalIncludesAWatchSStepsAnde4da45.
  ///
  /// In en, this message translates to:
  /// **'Optional. Includes a watch\'s steps and the calories you burn — your phone\'s own counter already works without it.'**
  String get uiOptionalIncludesAWatchSStepsAnde4da45;

  /// No description provided for @uiPointTheCameraAtYourPlateCalories076a35.
  ///
  /// In en, this message translates to:
  /// **'Point the camera at your plate — calories and macros land here in a few seconds.'**
  String get uiPointTheCameraAtYourPlateCalories076a35;

  /// No description provided for @uiJoinedOnThisDeviceYourScoreWill67d11e.
  ///
  /// In en, this message translates to:
  /// **'Joined on this device. Your score will appear on the board once you are back online.'**
  String get uiJoinedOnThisDeviceYourScoreWill67d11e;

  /// No description provided for @uiCouldNotLeaveTheLeaderboardCheckYourf48d31.
  ///
  /// In en, this message translates to:
  /// **'Could not leave the leaderboard. Check your connection and try again.'**
  String get uiCouldNotLeaveTheLeaderboardCheckYourf48d31;

  /// No description provided for @uiYouCanLeaveAnyTimeLeavingRemovesc71577.
  ///
  /// In en, this message translates to:
  /// **'You can leave any time; leaving removes your entry from the current week\'s boards.'**
  String get uiYouCanLeaveAnyTimeLeavingRemovesc71577;

  /// No description provided for @uiSignInWithGoogleToSeeThe23d8d1.
  ///
  /// In en, this message translates to:
  /// **'Sign in with Google to see the board and join it. Until then your points stay private on this phone.'**
  String get uiSignInWithGoogleToSeeThe23d8d1;

  /// No description provided for @uiOnlyYourNameAndWeeklyPointsAre7376e5.
  ///
  /// In en, this message translates to:
  /// **'Only your name and weekly points are shared — never your meals, health data or contact details.'**
  String get uiOnlyYourNameAndWeeklyPointsAre7376e5;

  /// No description provided for @uiScoresAreCalculatedOnTheServerFromc49420.
  ///
  /// In en, this message translates to:
  /// **'Scores are calculated on the server from your logged meals, habits and steps.'**
  String get uiScoresAreCalculatedOnTheServerFromc49420;

  /// No description provided for @uiPointsAreForDoingTheHabitsNotc3c420.
  ///
  /// In en, this message translates to:
  /// **'Points are for doing the habits, not for eating less or losing weight. Editing or deleting a logged action never pays twice.'**
  String get uiPointsAreForDoingTheHabitsNotc3c420;

  /// No description provided for @uiNothingIsChargedTwiceIfMoneyWase81f2f.
  ///
  /// In en, this message translates to:
  /// **'Nothing is charged twice. If money was deducted, Pro switches on by itself within a few minutes.'**
  String get uiNothingIsChargedTwiceIfMoneyWase81f2f;

  /// No description provided for @uiCouldNotTakeThePhotoTryAgain50079f.
  ///
  /// In en, this message translates to:
  /// **'Could not take the photo. Try again, or pick one from your gallery.'**
  String get uiCouldNotTakeThePhotoTryAgain50079f;

  /// No description provided for @uiPhrase9bd3036c459d.
  ///
  /// In en, this message translates to:
  /// **'{value0} recorded INR payments'**
  String uiPhrase9bd3036c459d(String value0);

  /// No description provided for @uiPhrasee8ec4298ce42.
  ///
  /// In en, this message translates to:
  /// **'Updated {value0} at {value1}'**
  String uiPhrasee8ec4298ce42(String value0, String value1);

  /// No description provided for @uiPhrasedef5b03d7ffb.
  ///
  /// In en, this message translates to:
  /// **'Week {value0}'**
  String uiPhrasedef5b03d7ffb(String value0);

  /// No description provided for @uiPhrase39a571af2db2.
  ///
  /// In en, this message translates to:
  /// **'Could not start scan: {value0}'**
  String uiPhrase39a571af2db2(String value0);

  /// No description provided for @uiPhrase79331dfbc132.
  ///
  /// In en, this message translates to:
  /// **'{value0} kcal / 100g'**
  String uiPhrase79331dfbc132(String value0);

  /// No description provided for @uiPhrasea005a12dd6e3.
  ///
  /// In en, this message translates to:
  /// **'Log {value0}g · {value1} kcal'**
  String uiPhrasea005a12dd6e3(String value0, String value1);

  /// No description provided for @uiPhrasefe6d1aea6c87.
  ///
  /// In en, this message translates to:
  /// **'Looking up {value0}'**
  String uiPhrasefe6d1aea6c87(String value0);

  /// No description provided for @uiPhraseed485dc06a19.
  ///
  /// In en, this message translates to:
  /// **'Healthy range: {value0}'**
  String uiPhraseed485dc06a19(String value0);

  /// No description provided for @uiPhrasecadce213366e.
  ///
  /// In en, this message translates to:
  /// **'{value0} kcal'**
  String uiPhrasecadce213366e(String value0);

  /// No description provided for @uiPhrase0c663c6bfddf.
  ///
  /// In en, this message translates to:
  /// **'Leave {value0}'**
  String uiPhrase0c663c6bfddf(String value0);

  /// No description provided for @uiPhrase6d3cc6e7c38d.
  ///
  /// In en, this message translates to:
  /// **'{value0}-day meal streak'**
  String uiPhrase6d3cc6e7c38d(String value0);

  /// No description provided for @uiPhraseec5c88311eb9.
  ///
  /// In en, this message translates to:
  /// **'{value0} pts'**
  String uiPhraseec5c88311eb9(String value0);

  /// No description provided for @uiPhrase12dde4ad71ab.
  ///
  /// In en, this message translates to:
  /// **'{value0}-day streak'**
  String uiPhrase12dde4ad71ab(String value0);

  /// No description provided for @uiPhrase1cea6ca47555.
  ///
  /// In en, this message translates to:
  /// **'Water goal set to {value0} glasses'**
  String uiPhrase1cea6ca47555(String value0);

  /// No description provided for @uiPhrase3de2977c8ba3.
  ///
  /// In en, this message translates to:
  /// **'{value0}/{value1} glasses'**
  String uiPhrase3de2977c8ba3(String value0, String value1);

  /// No description provided for @uiPhrase9d2b3f47428e.
  ///
  /// In en, this message translates to:
  /// **'Streak reset for {value0}'**
  String uiPhrase9d2b3f47428e(String value0);

  /// No description provided for @uiPhrase42355b98ccb3.
  ///
  /// In en, this message translates to:
  /// **'{value0}/{value1} habits completed'**
  String uiPhrase42355b98ccb3(String value0, String value1);

  /// No description provided for @uiPhrase083d964f8448.
  ///
  /// In en, this message translates to:
  /// **'Best {value0}'**
  String uiPhrase083d964f8448(String value0);

  /// No description provided for @uiPhrasebcc7ab3bb6a9.
  ///
  /// In en, this message translates to:
  /// **'{value0} steps'**
  String uiPhrasebcc7ab3bb6a9(String value0);

  /// No description provided for @uiPhrase23beaa633f97.
  ///
  /// In en, this message translates to:
  /// **'Free records up to {value0} steps a day.'**
  String uiPhrase23beaa633f97(String value0);

  /// No description provided for @uiPhrase0cc16fbf9fc1.
  ///
  /// In en, this message translates to:
  /// **'{value0} left of {value1} kcal goal'**
  String uiPhrase0cc16fbf9fc1(String value0, String value1);

  /// No description provided for @uiPhrase8632d180d8ca.
  ///
  /// In en, this message translates to:
  /// **'{value0} logged'**
  String uiPhrase8632d180d8ca(String value0);

  /// No description provided for @uiPhraseffd34ade9168.
  ///
  /// In en, this message translates to:
  /// **'Removed {value0}'**
  String uiPhraseffd34ade9168(String value0);

  /// No description provided for @uiPhrase511947233965.
  ///
  /// In en, this message translates to:
  /// **'Updated {value0}'**
  String uiPhrase511947233965(String value0);

  /// No description provided for @uiPhrase1ba9257aa74f.
  ///
  /// In en, this message translates to:
  /// **'Top {value0} · weekly ranking'**
  String uiPhrase1ba9257aa74f(String value0);

  /// No description provided for @uiPhrase547e826c07cf.
  ///
  /// In en, this message translates to:
  /// **'No match for \"{value0}\".'**
  String uiPhrase547e826c07cf(String value0);

  /// No description provided for @uiPhrase3150f360a075.
  ///
  /// In en, this message translates to:
  /// **'Your rank: {value0}'**
  String uiPhrase3150f360a075(String value0);

  /// No description provided for @uiPhrasedbb5d421ffd3.
  ///
  /// In en, this message translates to:
  /// **'SUBSCRIBE · {value0}/mo · {value1}/yr'**
  String uiPhrasedbb5d421ffd3(String value0, String value1);

  /// No description provided for @uiPhrasef4e5ff6db72d.
  ///
  /// In en, this message translates to:
  /// **'Barcode {value0}. Enter the nutrition values per 100 g from the product label.'**
  String uiPhrasef4e5ff6db72d(String value0);

  /// No description provided for @uiPhrase22825b28ba3c.
  ///
  /// In en, this message translates to:
  /// **'{value0} years'**
  String uiPhrase22825b28ba3c(String value0);

  /// No description provided for @uiPhrase1e4158c6b01c.
  ///
  /// In en, this message translates to:
  /// **'Change unit ({value0})'**
  String uiPhrase1e4158c6b01c(String value0);

  /// No description provided for @uiPhraseeb0fea7e437e.
  ///
  /// In en, this message translates to:
  /// **'Step {value0} of {value1}'**
  String uiPhraseeb0fea7e437e(String value0, String value1);

  /// No description provided for @uiPhrase260ba924defd.
  ///
  /// In en, this message translates to:
  /// **'{value0} unlocked'**
  String uiPhrase260ba924defd(String value0);

  /// No description provided for @uiPhrasef37d7a67b7cc.
  ///
  /// In en, this message translates to:
  /// **'✅ Logged \"{value0}\" ({value1} kcal)'**
  String uiPhrasef37d7a67b7cc(String value0, String value1);

  /// No description provided for @uiPhrasec87b383232c9.
  ///
  /// In en, this message translates to:
  /// **'Removed \"{value0}\"'**
  String uiPhrasec87b383232c9(String value0);

  /// No description provided for @uiPhrase48bed1f501ae.
  ///
  /// In en, this message translates to:
  /// **'Remove \"{value0}\" from recent foods?'**
  String uiPhrase48bed1f501ae(String value0);

  /// No description provided for @uiPhrase2c12ff06bb4a.
  ///
  /// In en, this message translates to:
  /// **'{value0} {value1} · per 100 {value2} values'**
  String uiPhrase2c12ff06bb4a(String value0, String value1, String value2);

  /// No description provided for @uiPhrased5763cc0e2ce.
  ///
  /// In en, this message translates to:
  /// **'AI confidence {value0}%'**
  String uiPhrased5763cc0e2ce(String value0);

  /// No description provided for @uiPhrase8adc75c2bba6.
  ///
  /// In en, this message translates to:
  /// **'✦ Score {value0}/{value1}'**
  String uiPhrase8adc75c2bba6(String value0, String value1);

  /// No description provided for @uiPhrasecda46eabe3b7.
  ///
  /// In en, this message translates to:
  /// **'{value0} logged for today'**
  String uiPhrasecda46eabe3b7(String value0);

  /// No description provided for @uiPhrase421c5425cb21.
  ///
  /// In en, this message translates to:
  /// **'{value0} scans'**
  String uiPhrase421c5425cb21(String value0);

  /// No description provided for @uiPhrasebb11f0797dcb.
  ///
  /// In en, this message translates to:
  /// **'{value0} · {value1} kcal · {value2}g P'**
  String uiPhrasebb11f0797dcb(String value0, String value1, String value2);

  /// No description provided for @uiPhrase8142d5e91a58.
  ///
  /// In en, this message translates to:
  /// **'AI scans and typed estimates share {value0} uses per day. Barcode lookups are separate.'**
  String uiPhrase8142d5e91a58(String value0);

  /// No description provided for @uiPhrase2e46d8960f35.
  ///
  /// In en, this message translates to:
  /// **'Get up to {value0} shared AI scans daily, 3 Guru chats daily and 4 AI diet plans monthly. Cancel anytime.'**
  String uiPhrase2e46d8960f35(String value0);

  /// No description provided for @uiPhrase7aeb0b235730.
  ///
  /// In en, this message translates to:
  /// **'Serving: {value0} g'**
  String uiPhrase7aeb0b235730(String value0);

  /// No description provided for @playPriceLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading price…'**
  String get playPriceLoading;

  /// No description provided for @billingRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore purchases'**
  String get billingRestore;

  /// No description provided for @billingRetryPlay.
  ///
  /// In en, this message translates to:
  /// **'Retry Google Play'**
  String get billingRetryPlay;

  /// No description provided for @billingCheckingPlay.
  ///
  /// In en, this message translates to:
  /// **'Checking Google Play…'**
  String get billingCheckingPlay;

  /// No description provided for @billingSubscribePlay.
  ///
  /// In en, this message translates to:
  /// **'Subscribe · Google Play'**
  String get billingSubscribePlay;

  /// No description provided for @billingLoginContinue.
  ///
  /// In en, this message translates to:
  /// **'Log in to continue'**
  String get billingLoginContinue;

  /// No description provided for @playPriceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Price unavailable'**
  String get playPriceUnavailable;

  /// No description provided for @razorpayTemporarilyUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Razorpay is unavailable right now. Please try again later.'**
  String get razorpayTemporarilyUnavailable;

  /// No description provided for @choosePaymentMethod.
  ///
  /// In en, this message translates to:
  /// **'Choose payment method'**
  String get choosePaymentMethod;

  /// No description provided for @uiLabel1d9605ff4a17.
  ///
  /// In en, this message translates to:
  /// **'Hydration'**
  String get uiLabel1d9605ff4a17;

  /// No description provided for @uiLabel49ba63e89af6.
  ///
  /// In en, this message translates to:
  /// **'Movement'**
  String get uiLabel49ba63e89af6;

  /// No description provided for @uiLabel8044eea3f80f.
  ///
  /// In en, this message translates to:
  /// **'Weight trend'**
  String get uiLabel8044eea3f80f;

  /// No description provided for @uiLabeld612730f16f6.
  ///
  /// In en, this message translates to:
  /// **'Refresh dashboard'**
  String get uiLabeld612730f16f6;

  /// No description provided for @uiLabela002e72ab6bc.
  ///
  /// In en, this message translates to:
  /// **'Total users'**
  String get uiLabela002e72ab6bc;

  /// No description provided for @uiLabeld8fc11b03820.
  ///
  /// In en, this message translates to:
  /// **'Active users'**
  String get uiLabeld8fc11b03820;

  /// No description provided for @uiLabel053ff3c74e20.
  ///
  /// In en, this message translates to:
  /// **'Free users'**
  String get uiLabel053ff3c74e20;

  /// No description provided for @uiLabel16047f055af4.
  ///
  /// In en, this message translates to:
  /// **'Pro on Google Play'**
  String get uiLabel16047f055af4;

  /// No description provided for @uiLabel163f3464fb46.
  ///
  /// In en, this message translates to:
  /// **'Active Pro users'**
  String get uiLabel163f3464fb46;

  /// No description provided for @uiLabel1124d8709e05.
  ///
  /// In en, this message translates to:
  /// **'Paid or time-limited Pro access across all installs'**
  String get uiLabel1124d8709e05;

  /// No description provided for @uiLabel4cb867898cb2.
  ///
  /// In en, this message translates to:
  /// **'Active subscribers'**
  String get uiLabel4cb867898cb2;

  /// No description provided for @uiLabel635dfeab48e2.
  ///
  /// In en, this message translates to:
  /// **'Current subscriptions across all installs'**
  String get uiLabel635dfeab48e2;

  /// No description provided for @uiLabel294c5b578e26.
  ///
  /// In en, this message translates to:
  /// **'Find user by email'**
  String get uiLabel294c5b578e26;

  /// No description provided for @uiLabel6aadac2f2b7a.
  ///
  /// In en, this message translates to:
  /// **'Go back'**
  String get uiLabel6aadac2f2b7a;

  /// No description provided for @uiLabel494ca78f7374.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get uiLabel494ca78f7374;

  /// No description provided for @uiLabelc23bdf1aff4d.
  ///
  /// In en, this message translates to:
  /// **'Grams eaten'**
  String get uiLabelc23bdf1aff4d;

  /// No description provided for @uiLabel2140495bf224.
  ///
  /// In en, this message translates to:
  /// **'Save weigh-in'**
  String get uiLabel2140495bf224;

  /// No description provided for @uiLabel7d9eb7acb13e.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get uiLabel7d9eb7acb13e;

  /// No description provided for @uiLabel925a8f6f8a36.
  ///
  /// In en, this message translates to:
  /// **'Ask Guru about food or macros…'**
  String get uiLabel925a8f6f8a36;

  /// No description provided for @uiLabel93a26b1eaff9.
  ///
  /// In en, this message translates to:
  /// **'Send message'**
  String get uiLabel93a26b1eaff9;

  /// No description provided for @uiLabeld9f321f3b33b.
  ///
  /// In en, this message translates to:
  /// **'Weight unit'**
  String get uiLabeld9f321f3b33b;

  /// No description provided for @uiLabelf9182a8b076b.
  ///
  /// In en, this message translates to:
  /// **'Height unit'**
  String get uiLabelf9182a8b076b;

  /// No description provided for @uiLabela04630ef8bc3.
  ///
  /// In en, this message translates to:
  /// **'Gender'**
  String get uiLabela04630ef8bc3;

  /// No description provided for @uiLabelcdbf6975e8a3.
  ///
  /// In en, this message translates to:
  /// **'Goal'**
  String get uiLabelcdbf6975e8a3;

  /// No description provided for @uiLabeldf420dc736c0.
  ///
  /// In en, this message translates to:
  /// **'Activity Level'**
  String get uiLabeldf420dc736c0;

  /// No description provided for @uiLabel4a20405c5308.
  ///
  /// In en, this message translates to:
  /// **' kcal / day'**
  String get uiLabel4a20405c5308;

  /// No description provided for @uiLabel0aec613d3e51.
  ///
  /// In en, this message translates to:
  /// **'Clear form'**
  String get uiLabel0aec613d3e51;

  /// No description provided for @uiLabel94d182472b12.
  ///
  /// In en, this message translates to:
  /// **'Name your league'**
  String get uiLabel94d182472b12;

  /// No description provided for @uiLabela676db9f1168.
  ///
  /// In en, this message translates to:
  /// **'Join a league'**
  String get uiLabela676db9f1168;

  /// No description provided for @uiLabelb91e7fd2501e.
  ///
  /// In en, this message translates to:
  /// **'Create or join a league'**
  String get uiLabelb91e7fd2501e;

  /// No description provided for @uiLabel0e9161011702.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get uiLabel0e9161011702;

  /// No description provided for @uiLabel49a0053f3b0d.
  ///
  /// In en, this message translates to:
  /// **'Copy code'**
  String get uiLabel49a0053f3b0d;

  /// No description provided for @uiLabel08a1fcf27700.
  ///
  /// In en, this message translates to:
  /// **'Show invite QR'**
  String get uiLabel08a1fcf27700;

  /// No description provided for @uiLabela8da10e56a1d.
  ///
  /// In en, this message translates to:
  /// **'Share invite'**
  String get uiLabela8da10e56a1d;

  /// No description provided for @uiLabel69eb49bbc19a.
  ///
  /// In en, this message translates to:
  /// **'Decrease water by 1 glass'**
  String get uiLabel69eb49bbc19a;

  /// No description provided for @uiLabel4afc383e3544.
  ///
  /// In en, this message translates to:
  /// **'Add 1 glass of water'**
  String get uiLabel4afc383e3544;

  /// No description provided for @uiLabelc97808d81c0c.
  ///
  /// In en, this message translates to:
  /// **'Edit Habit'**
  String get uiLabelc97808d81c0c;

  /// No description provided for @uiLabel4a54dd5f70d7.
  ///
  /// In en, this message translates to:
  /// **'Change name, icon, schedule or reminder'**
  String get uiLabel4a54dd5f70d7;

  /// No description provided for @uiLabeld64c471b2263.
  ///
  /// In en, this message translates to:
  /// **'Reset Streak'**
  String get uiLabeld64c471b2263;

  /// No description provided for @uiLabele525602ff3d3.
  ///
  /// In en, this message translates to:
  /// **'Clear all progress, keep the habit'**
  String get uiLabele525602ff3d3;

  /// No description provided for @uiLabel28ea1ed45a93.
  ///
  /// In en, this message translates to:
  /// **'Reset streak?'**
  String get uiLabel28ea1ed45a93;

  /// No description provided for @uiLabel708c43b1a13b.
  ///
  /// In en, this message translates to:
  /// **'Delete Habit'**
  String get uiLabel708c43b1a13b;

  /// No description provided for @uiLabeldade0ca42c20.
  ///
  /// In en, this message translates to:
  /// **'Remove this habit permanently'**
  String get uiLabeldade0ca42c20;

  /// No description provided for @uiLabel318062f3d18b.
  ///
  /// In en, this message translates to:
  /// **'Delete habit?'**
  String get uiLabel318062f3d18b;

  /// No description provided for @uiLabeled3198efc923.
  ///
  /// In en, this message translates to:
  /// **'What do you want to build?'**
  String get uiLabeled3198efc923;

  /// No description provided for @uiLabel230586b6013b.
  ///
  /// In en, this message translates to:
  /// **'Calories eaten'**
  String get uiLabel230586b6013b;

  /// No description provided for @uiLabel8ae0bda7a85a.
  ///
  /// In en, this message translates to:
  /// **' kcal'**
  String get uiLabel8ae0bda7a85a;

  /// No description provided for @uiLabela8283ade3185.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get uiLabela8283ade3185;

  /// No description provided for @uiLabel701d021d08c5.
  ///
  /// In en, this message translates to:
  /// **'Country'**
  String get uiLabel701d021d08c5;

  /// No description provided for @uiLabelc21e469a5d63.
  ///
  /// In en, this message translates to:
  /// **'State or region'**
  String get uiLabelc21e469a5d63;

  /// No description provided for @uiLabel77ee0008acca.
  ///
  /// In en, this message translates to:
  /// **'City or local area'**
  String get uiLabel77ee0008acca;

  /// No description provided for @uiLabel2dc20da43cf8.
  ///
  /// In en, this message translates to:
  /// **'City, district or county'**
  String get uiLabel2dc20da43cf8;

  /// No description provided for @uiLabel02931f30c24f.
  ///
  /// In en, this message translates to:
  /// **'District or city'**
  String get uiLabel02931f30c24f;

  /// No description provided for @uiLabel9490c5172717.
  ///
  /// In en, this message translates to:
  /// **'Enter a district or city'**
  String get uiLabel9490c5172717;

  /// No description provided for @uiLabel3b7ea51793e9.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get uiLabel3b7ea51793e9;

  /// No description provided for @uiLabel8c32e612bdc2.
  ///
  /// In en, this message translates to:
  /// **'pts'**
  String get uiLabel8c32e612bdc2;

  /// No description provided for @uiLabel6ccaa6415b5e.
  ///
  /// In en, this message translates to:
  /// **'Body'**
  String get uiLabel6ccaa6415b5e;

  /// No description provided for @uiLabelb5fa534ee9f0.
  ///
  /// In en, this message translates to:
  /// **'Walk 5,000 steps'**
  String get uiLabelb5fa534ee9f0;

  /// No description provided for @uiLabel286a326e6191.
  ///
  /// In en, this message translates to:
  /// **'Log a meal'**
  String get uiLabel286a326e6191;

  /// No description provided for @uiLabela79fea5a62ad.
  ///
  /// In en, this message translates to:
  /// **'Meet your calorie goal'**
  String get uiLabela79fea5a62ad;

  /// No description provided for @uiLabelf233a7cd6b00.
  ///
  /// In en, this message translates to:
  /// **'Complete a habit'**
  String get uiLabelf233a7cd6b00;

  /// No description provided for @uiLabel5bef02a2aee3.
  ///
  /// In en, this message translates to:
  /// **'Record a weigh-in'**
  String get uiLabel5bef02a2aee3;

  /// No description provided for @uiLabel0171e180a043.
  ///
  /// In en, this message translates to:
  /// **'Reach your water goal'**
  String get uiLabel0171e180a043;

  /// No description provided for @uiLabel5b0a10d3ce82.
  ///
  /// In en, this message translates to:
  /// **'Log a glass of water'**
  String get uiLabel5b0a10d3ce82;

  /// No description provided for @uiLabel9a9269cb981f.
  ///
  /// In en, this message translates to:
  /// **'Food name'**
  String get uiLabel9a9269cb981f;

  /// No description provided for @uiLabel13aa30b185d5.
  ///
  /// In en, this message translates to:
  /// **'e.g. Masala oats'**
  String get uiLabel13aa30b185d5;

  /// No description provided for @uiLabeldc2bd3b08313.
  ///
  /// In en, this message translates to:
  /// **'Calories (kcal per 100 g)'**
  String get uiLabeldc2bd3b08313;

  /// No description provided for @uiLabel127b293e30b2.
  ///
  /// In en, this message translates to:
  /// **'Protein (g per 100 g)'**
  String get uiLabel127b293e30b2;

  /// No description provided for @uiLabel03fd3bdab42c.
  ///
  /// In en, this message translates to:
  /// **'Carbs (g per 100 g)'**
  String get uiLabel03fd3bdab42c;

  /// No description provided for @uiLabel638cc81d1c23.
  ///
  /// In en, this message translates to:
  /// **'Fats (g per 100 g)'**
  String get uiLabel638cc81d1c23;

  /// No description provided for @uiLabel824f5a19f7fe.
  ///
  /// In en, this message translates to:
  /// **'Fiber (g per 100 g) — optional'**
  String get uiLabel824f5a19f7fe;

  /// No description provided for @uiLabel321730892ca3.
  ///
  /// In en, this message translates to:
  /// **'AI scans'**
  String get uiLabel321730892ca3;

  /// No description provided for @uiLabel27445f6ab61d.
  ///
  /// In en, this message translates to:
  /// **'Targets'**
  String get uiLabel27445f6ab61d;

  /// No description provided for @uiLabel0421de120444.
  ///
  /// In en, this message translates to:
  /// **'Enter your name'**
  String get uiLabel0421de120444;

  /// No description provided for @uiLabel5caef3292fa5.
  ///
  /// In en, this message translates to:
  /// **'Edit age and sex for calorie estimates'**
  String get uiLabel5caef3292fa5;

  /// No description provided for @uiLabel318c1da8d9da.
  ///
  /// In en, this message translates to:
  /// **'Previous step'**
  String get uiLabel318c1da8d9da;

  /// No description provided for @uiLabelb34695e55127.
  ///
  /// In en, this message translates to:
  /// **'Start using MacroSnap'**
  String get uiLabelb34695e55127;

  /// No description provided for @uiLabel21c021cbc8a3.
  ///
  /// In en, this message translates to:
  /// **'Up to 8 AI scans and estimates per day'**
  String get uiLabel21c021cbc8a3;

  /// No description provided for @uiLabel15e982cac19a.
  ///
  /// In en, this message translates to:
  /// **'Guru chat and AI meal plans'**
  String get uiLabel15e982cac19a;

  /// No description provided for @uiLabelfb7099ad8e81.
  ///
  /// In en, this message translates to:
  /// **'Check again'**
  String get uiLabelfb7099ad8e81;

  /// No description provided for @uiLabel44365ddf6a75.
  ///
  /// In en, this message translates to:
  /// **'By continuing you agree to MacroSnap Terms & '**
  String get uiLabel44365ddf6a75;

  /// No description provided for @uiLabel69bf3d52abd7.
  ///
  /// In en, this message translates to:
  /// **'Your name (max 15 chars)'**
  String get uiLabel69bf3d52abd7;

  /// No description provided for @uiLabel15c4aa13037e.
  ///
  /// In en, this message translates to:
  /// **'Edit profile'**
  String get uiLabel15c4aa13037e;

  /// No description provided for @uiLabel732392eed462.
  ///
  /// In en, this message translates to:
  /// **'Change avatar'**
  String get uiLabel732392eed462;

  /// No description provided for @uiLabel8caa38b4f079.
  ///
  /// In en, this message translates to:
  /// **'7d Streak'**
  String get uiLabel8caa38b4f079;

  /// No description provided for @uiLabel866dcd98eca7.
  ///
  /// In en, this message translates to:
  /// **'Macros'**
  String get uiLabel866dcd98eca7;

  /// No description provided for @uiLabel3d504833e213.
  ///
  /// In en, this message translates to:
  /// **'10k Steps'**
  String get uiLabel3d504833e213;

  /// No description provided for @uiLabeleeb72416b148.
  ///
  /// In en, this message translates to:
  /// **'30d Club'**
  String get uiLabeleeb72416b148;

  /// No description provided for @uiLabel11d0c48ca814.
  ///
  /// In en, this message translates to:
  /// **'Personal details & goals'**
  String get uiLabel11d0c48ca814;

  /// No description provided for @uiLabelebe65e37480d.
  ///
  /// In en, this message translates to:
  /// **'Daily calorie & macro target'**
  String get uiLabelebe65e37480d;

  /// No description provided for @uiLabel5d1b60c6f30e.
  ///
  /// In en, this message translates to:
  /// **'BMI & weight log'**
  String get uiLabel5d1b60c6f30e;

  /// No description provided for @uiLabel29a390f9237e.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get uiLabel29a390f9237e;

  /// No description provided for @uiLabele455fd8ea084.
  ///
  /// In en, this message translates to:
  /// **'Search recent foods...'**
  String get uiLabele455fd8ea084;

  /// No description provided for @uiLabel0ca86defa1e7.
  ///
  /// In en, this message translates to:
  /// **'Food item'**
  String get uiLabel0ca86defa1e7;

  /// No description provided for @uiLabel79d87b8f40e6.
  ///
  /// In en, this message translates to:
  /// **'Enter the correct food name'**
  String get uiLabel79d87b8f40e6;

  /// No description provided for @uiLabela60475e6a3a8.
  ///
  /// In en, this message translates to:
  /// **'Delete meal'**
  String get uiLabela60475e6a3a8;

  /// No description provided for @uiLabel39bb61d568d5.
  ///
  /// In en, this message translates to:
  /// **'Rechecking your photo…'**
  String get uiLabel39bb61d568d5;

  /// No description provided for @uiLabelbf394d89c61d.
  ///
  /// In en, this message translates to:
  /// **'Edit meal name'**
  String get uiLabelbf394d89c61d;

  /// No description provided for @uiLabel42b7dd56746d.
  ///
  /// In en, this message translates to:
  /// **'Calories'**
  String get uiLabel42b7dd56746d;

  /// No description provided for @uiLabeldcd1d5223f73.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get uiLabeldcd1d5223f73;

  /// No description provided for @uiLabel967bf691ba91.
  ///
  /// In en, this message translates to:
  /// **'Food Name'**
  String get uiLabel967bf691ba91;

  /// No description provided for @uiLabelbafda194dde3.
  ///
  /// In en, this message translates to:
  /// **'Calories (kcal)'**
  String get uiLabelbafda194dde3;

  /// No description provided for @uiLabel99ba4bd57b57.
  ///
  /// In en, this message translates to:
  /// **'Protein (g)'**
  String get uiLabel99ba4bd57b57;

  /// No description provided for @uiLabel693a2d91fa60.
  ///
  /// In en, this message translates to:
  /// **'Carbs (g)'**
  String get uiLabel693a2d91fa60;

  /// No description provided for @uiLabelaf3545ae715c.
  ///
  /// In en, this message translates to:
  /// **'Fats (g)'**
  String get uiLabelaf3545ae715c;

  /// No description provided for @uiLabel2e3218eab1f5.
  ///
  /// In en, this message translates to:
  /// **'Decrease drink amount'**
  String get uiLabel2e3218eab1f5;

  /// No description provided for @uiLabel600596eef136.
  ///
  /// In en, this message translates to:
  /// **'Increase drink amount'**
  String get uiLabel600596eef136;

  /// No description provided for @uiLabel1b0a569b7d74.
  ///
  /// In en, this message translates to:
  /// **'Log meal to today'**
  String get uiLabel1b0a569b7d74;

  /// No description provided for @uiLabeld5a3b5aa3093.
  ///
  /// In en, this message translates to:
  /// **'Decrease serving size'**
  String get uiLabeld5a3b5aa3093;

  /// No description provided for @uiLabel6a41f85ef3dd.
  ///
  /// In en, this message translates to:
  /// **'Increase serving size'**
  String get uiLabel6a41f85ef3dd;

  /// No description provided for @uiLabel3e72f51b3e9b.
  ///
  /// In en, this message translates to:
  /// **'Edit total serving weight in grams'**
  String get uiLabel3e72f51b3e9b;

  /// No description provided for @uiLabel3d6bd917e41a.
  ///
  /// In en, this message translates to:
  /// **'Recent foods'**
  String get uiLabel3d6bd917e41a;

  /// No description provided for @uiLabelf02041fe47c6.
  ///
  /// In en, this message translates to:
  /// **'View monthly and yearly plans'**
  String get uiLabelf02041fe47c6;

  /// No description provided for @uiLabel929d4aafa630.
  ///
  /// In en, this message translates to:
  /// **'Close scanner'**
  String get uiLabel929d4aafa630;

  /// No description provided for @uiLabel5a3a41d42914.
  ///
  /// In en, this message translates to:
  /// **'Starting camera...'**
  String get uiLabel5a3a41d42914;

  /// No description provided for @uiLabel6347465d2a86.
  ///
  /// In en, this message translates to:
  /// **'Use this photo'**
  String get uiLabel6347465d2a86;

  /// No description provided for @uiLabelc5e00c629e92.
  ///
  /// In en, this message translates to:
  /// **'Analyzing your meal...'**
  String get uiLabelc5e00c629e92;

  /// No description provided for @uiLabelb49a466690fd.
  ///
  /// In en, this message translates to:
  /// **'AI CAMERA'**
  String get uiLabelb49a466690fd;

  /// No description provided for @uiLabele59fc2607a18.
  ///
  /// In en, this message translates to:
  /// **'Scan meal'**
  String get uiLabele59fc2607a18;

  /// No description provided for @uiLabelca381c1e76e6.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get uiLabelca381c1e76e6;

  /// No description provided for @uiLabel7100ac9979a6.
  ///
  /// In en, this message translates to:
  /// **'Take photo'**
  String get uiLabel7100ac9979a6;

  /// No description provided for @uiLabel2d0a71427cbe.
  ///
  /// In en, this message translates to:
  /// **'Clear All Data?'**
  String get uiLabel2d0a71427cbe;

  /// No description provided for @uiLabel2b349464ade6.
  ///
  /// In en, this message translates to:
  /// **'Delete Account?'**
  String get uiLabel2b349464ade6;

  /// No description provided for @uiLabelfb39125df6db.
  ///
  /// In en, this message translates to:
  /// **'More settings'**
  String get uiLabelfb39125df6db;

  /// No description provided for @uiLabel4e45378ad62f.
  ///
  /// In en, this message translates to:
  /// **'Account & Pro'**
  String get uiLabel4e45378ad62f;

  /// No description provided for @uiLabeldcf5aff4a28c.
  ///
  /// In en, this message translates to:
  /// **'Release notes and update history'**
  String get uiLabeldcf5aff4a28c;

  /// No description provided for @uiLabel2dbf56d247fc.
  ///
  /// In en, this message translates to:
  /// **'Save your account'**
  String get uiLabel2dbf56d247fc;

  /// No description provided for @uiLabelf3c67a5c5bca.
  ///
  /// In en, this message translates to:
  /// **'Link Google to keep your data permanently'**
  String get uiLabelf3c67a5c5bca;

  /// No description provided for @uiLabelbb501d7877eb.
  ///
  /// In en, this message translates to:
  /// **'Community'**
  String get uiLabelbb501d7877eb;

  /// No description provided for @uiLabel54dd172cf5e1.
  ///
  /// In en, this message translates to:
  /// **'Share MacroSnap with your friends'**
  String get uiLabel54dd172cf5e1;

  /// No description provided for @uiLabel66962f72a088.
  ///
  /// In en, this message translates to:
  /// **'Preferences'**
  String get uiLabel66962f72a088;

  /// No description provided for @uiLabel867738361b77.
  ///
  /// In en, this message translates to:
  /// **'Back up meal photos'**
  String get uiLabel867738361b77;

  /// No description provided for @uiLabelefb52e7172b7.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get uiLabelefb52e7172b7;

  /// No description provided for @uiLabel5aac96f20bd7.
  ///
  /// In en, this message translates to:
  /// **'Obsidian dark'**
  String get uiLabel5aac96f20bd7;

  /// No description provided for @uiLabel693f0c8eb905.
  ///
  /// In en, this message translates to:
  /// **'Diet & calorie targets'**
  String get uiLabel693f0c8eb905;

  /// No description provided for @uiLabel8547c08a5dbe.
  ///
  /// In en, this message translates to:
  /// **'Manage your nutrition goals'**
  String get uiLabel8547c08a5dbe;

  /// No description provided for @uiLabela2e20a335700.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get uiLabela2e20a335700;

  /// No description provided for @uiLabelb743932eb79d.
  ///
  /// In en, this message translates to:
  /// **'8 shared AI scans daily'**
  String get uiLabelb743932eb79d;

  /// No description provided for @uiLabel52c2241e1cf1.
  ///
  /// In en, this message translates to:
  /// **'Guru nutrition AI'**
  String get uiLabel52c2241e1cf1;

  /// No description provided for @uiLabel853f5b499b65.
  ///
  /// In en, this message translates to:
  /// **'BMI calculator & AI diet plans'**
  String get uiLabel853f5b499b65;

  /// No description provided for @uiLabelc9aa80d78edb.
  ///
  /// In en, this message translates to:
  /// **'Unlimited habits & private leagues'**
  String get uiLabelc9aa80d78edb;

  /// No description provided for @uiLabele759385f69ea.
  ///
  /// In en, this message translates to:
  /// **'e.g. 2 slices of toast and 1 cup of coffee'**
  String get uiLabele759385f69ea;

  /// No description provided for @uiLabel10dceb6abf4a.
  ///
  /// In en, this message translates to:
  /// **'ACHIEVEMENTS'**
  String get uiLabel10dceb6abf4a;

  /// No description provided for @uiLabel458ce294b935.
  ///
  /// In en, this message translates to:
  /// **'Consistency map'**
  String get uiLabel458ce294b935;

  /// No description provided for @uiLabel6a2769502a5d.
  ///
  /// In en, this message translates to:
  /// **'Previous month'**
  String get uiLabel6a2769502a5d;

  /// No description provided for @uiLabel74e53211fef4.
  ///
  /// In en, this message translates to:
  /// **'Next month'**
  String get uiLabel74e53211fef4;

  /// No description provided for @uiLabelc07c72fa7072.
  ///
  /// In en, this message translates to:
  /// **'Create habits to see your consistency map'**
  String get uiLabelc07c72fa7072;

  /// No description provided for @uiLabelae5239ec63f2.
  ///
  /// In en, this message translates to:
  /// **'Less'**
  String get uiLabelae5239ec63f2;

  /// No description provided for @uiLabeld47d7cb0e4f8.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get uiLabeld47d7cb0e4f8;

  /// No description provided for @uiLabelc50b756eb871.
  ///
  /// In en, this message translates to:
  /// **'Meal name'**
  String get uiLabelc50b756eb871;

  /// No description provided for @uiLabelf55e53f9f5d1.
  ///
  /// In en, this message translates to:
  /// **'Serving'**
  String get uiLabelf55e53f9f5d1;

  /// No description provided for @uiLabeldd0ae7a5cbcf.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get uiLabeldd0ae7a5cbcf;

  /// No description provided for @uiLabel2c0979e16cee.
  ///
  /// In en, this message translates to:
  /// **'e.g. MacroChamp 💪'**
  String get uiLabel2c0979e16cee;

  /// No description provided for @uiLabel6c00f2a268bd.
  ///
  /// In en, this message translates to:
  /// **'Health Score: '**
  String get uiLabel6c00f2a268bd;

  /// No description provided for @uiLabel73b6e48a1b55.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get uiLabel73b6e48a1b55;

  /// No description provided for @uiLabel7569c02cadc2.
  ///
  /// In en, this message translates to:
  /// **'Pro feature'**
  String get uiLabel7569c02cadc2;

  /// No description provided for @uiLabelf0063b808736.
  ///
  /// In en, this message translates to:
  /// **'Hour'**
  String get uiLabelf0063b808736;

  /// No description provided for @uiLabel4b78665bec78.
  ///
  /// In en, this message translates to:
  /// **'Minute'**
  String get uiLabel4b78665bec78;

  /// No description provided for @uiLabel283eed2876c3.
  ///
  /// In en, this message translates to:
  /// **'Use the label or weigh one unit.'**
  String get uiLabel283eed2876c3;

  /// No description provided for @uiLabel735518f9c9c4.
  ///
  /// In en, this message translates to:
  /// **'MacroSnap is starting'**
  String get uiLabel735518f9c9c4;

  /// No description provided for @uiLabelc318051f5660.
  ///
  /// In en, this message translates to:
  /// **'Snap your plate. Master your macros.'**
  String get uiLabelc318051f5660;

  /// No description provided for @uiLabelc43553bab613.
  ///
  /// In en, this message translates to:
  /// **'Decrease water goal'**
  String get uiLabelc43553bab613;

  /// No description provided for @uiLabel0c1130763027.
  ///
  /// In en, this message translates to:
  /// **'Increase water goal'**
  String get uiLabel0c1130763027;

  /// No description provided for @uiLabel50bf8851c631.
  ///
  /// In en, this message translates to:
  /// **'No meals logged today'**
  String get uiLabel50bf8851c631;

  /// No description provided for @uiLabel98df9a59f064.
  ///
  /// In en, this message translates to:
  /// **'Snap'**
  String get uiLabel98df9a59f064;

  /// No description provided for @uiLabela4130d7d2c3a.
  ///
  /// In en, this message translates to:
  /// **'Rank'**
  String get uiLabela4130d7d2c3a;

  /// No description provided for @uiLabel80c9a552aaf6.
  ///
  /// In en, this message translates to:
  /// **'Could not verify scan access. Check your connection and try again.'**
  String get uiLabel80c9a552aaf6;

  /// No description provided for @uiLabelcb42314955f4.
  ///
  /// In en, this message translates to:
  /// **'Daily scan limit reached'**
  String get uiLabelcb42314955f4;

  /// No description provided for @uiLabelf354303f4cb8.
  ///
  /// In en, this message translates to:
  /// **'Barcode scanning is Pro'**
  String get uiLabelf354303f4cb8;

  /// No description provided for @uiLabel5c785a4fc3d3.
  ///
  /// In en, this message translates to:
  /// **'Non-veg'**
  String get uiLabel5c785a4fc3d3;

  /// No description provided for @uiLabel13ba7f842b23.
  ///
  /// In en, this message translates to:
  /// **'The AI meal plan is a Pro feature. Upgrade to build your plan.'**
  String get uiLabel13ba7f842b23;

  /// No description provided for @uiLabel6872d3a58b9d.
  ///
  /// In en, this message translates to:
  /// **'Too many plan requests. Wait a minute and try again.'**
  String get uiLabel6872d3a58b9d;

  /// No description provided for @uiLabel2c4ec8aa1b97.
  ///
  /// In en, this message translates to:
  /// **'The plan service is down right now. Try again in a few minutes.'**
  String get uiLabel2c4ec8aa1b97;

  /// No description provided for @uiLabel37fc85c6fcdb.
  ///
  /// In en, this message translates to:
  /// **'Upgrade to Pro for unlimited habits'**
  String get uiLabel37fc85c6fcdb;

  /// No description provided for @uiLabelb44790761aa5.
  ///
  /// In en, this message translates to:
  /// **'Phone step sensor unavailable'**
  String get uiLabelb44790761aa5;

  /// No description provided for @uiLabelfc2068b143d4.
  ///
  /// In en, this message translates to:
  /// **'Enable step counting'**
  String get uiLabelfc2068b143d4;

  /// No description provided for @uiLabelb234bb456806.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the first reading…'**
  String get uiLabelb234bb456806;

  /// No description provided for @uiLabelaab6f4ec0936.
  ///
  /// In en, this message translates to:
  /// **'Enter a name to personalize your check-ins.'**
  String get uiLabelaab6f4ec0936;

  /// No description provided for @uiLabelad406f65c17b.
  ///
  /// In en, this message translates to:
  /// **'Current avatar'**
  String get uiLabelad406f65c17b;

  /// No description provided for @uiLabel4ac602ecf289.
  ///
  /// In en, this message translates to:
  /// **'Lose weight'**
  String get uiLabel4ac602ecf289;

  /// No description provided for @uiLabel09f27c4f1841.
  ///
  /// In en, this message translates to:
  /// **'Steady calorie deficit with high protein'**
  String get uiLabel09f27c4f1841;

  /// No description provided for @uiLabelcbb096466f0b.
  ///
  /// In en, this message translates to:
  /// **'Maintain weight'**
  String get uiLabelcbb096466f0b;

  /// No description provided for @uiLabel2f9b6851399f.
  ///
  /// In en, this message translates to:
  /// **'Balanced macros for daily energy'**
  String get uiLabel2f9b6851399f;

  /// No description provided for @uiLabel442ea366393f.
  ///
  /// In en, this message translates to:
  /// **'Build muscle'**
  String get uiLabel442ea366393f;

  /// No description provided for @uiLabel3a116d2248c3.
  ///
  /// In en, this message translates to:
  /// **'Lean surplus focused on recovery'**
  String get uiLabel3a116d2248c3;

  /// No description provided for @uiLabelc95965cac6c5.
  ///
  /// In en, this message translates to:
  /// **'Lightly active'**
  String get uiLabelc95965cac6c5;

  /// No description provided for @uiLabel67c6ef3f6182.
  ///
  /// In en, this message translates to:
  /// **'Desk job with 1–2 light workouts a week'**
  String get uiLabel67c6ef3f6182;

  /// No description provided for @uiLabela6dd2e93f0b1.
  ///
  /// In en, this message translates to:
  /// **'Moderately active'**
  String get uiLabela6dd2e93f0b1;

  /// No description provided for @uiLabelcc36b8d00739.
  ///
  /// In en, this message translates to:
  /// **'Training 3–5 days a week or 8k+ steps'**
  String get uiLabelcc36b8d00739;

  /// No description provided for @uiLabel57c2aae3372d.
  ///
  /// In en, this message translates to:
  /// **'Very active'**
  String get uiLabel57c2aae3372d;

  /// No description provided for @uiLabela751bf1de34d.
  ///
  /// In en, this message translates to:
  /// **'Daily intense training or physical work'**
  String get uiLabela751bf1de34d;

  /// No description provided for @uiLabel44caab438353.
  ///
  /// In en, this message translates to:
  /// **'Mostly seated'**
  String get uiLabel44caab438353;

  /// No description provided for @uiLabel29fdf7711d40.
  ///
  /// In en, this message translates to:
  /// **'Active job or training'**
  String get uiLabel29fdf7711d40;

  /// No description provided for @uiLabelf0c23d4373c2.
  ///
  /// In en, this message translates to:
  /// **'Mostly seated with little exercise'**
  String get uiLabelf0c23d4373c2;

  /// No description provided for @uiLabel549ef76ed167.
  ///
  /// In en, this message translates to:
  /// **'Regular training or an active job'**
  String get uiLabel549ef76ed167;

  /// No description provided for @uiLabelacb320d7f3e3.
  ///
  /// In en, this message translates to:
  /// **'Upgrade to Pro'**
  String get uiLabelacb320d7f3e3;

  /// No description provided for @uiLabel59f15787398d.
  ///
  /// In en, this message translates to:
  /// **'My subscription'**
  String get uiLabel59f15787398d;

  /// No description provided for @uiLabel9041c6aa2c3d.
  ///
  /// In en, this message translates to:
  /// **'Manage subscription'**
  String get uiLabel9041c6aa2c3d;

  /// No description provided for @uiLabel1c1242097e7d.
  ///
  /// In en, this message translates to:
  /// **'AI processing and privacy rights'**
  String get uiLabel1c1242097e7d;

  /// No description provided for @uiLabel872fba086200.
  ///
  /// In en, this message translates to:
  /// **'Meal & habit reminders'**
  String get uiLabel872fba086200;

  /// No description provided for @uiLabel8276fc8f3d9a.
  ///
  /// In en, this message translates to:
  /// **'Notifications are blocked'**
  String get uiLabel8276fc8f3d9a;

  /// No description provided for @uiLabel34a3bb6f0e08.
  ///
  /// In en, this message translates to:
  /// **'Manage notification access'**
  String get uiLabel34a3bb6f0e08;

  /// No description provided for @uiLabel81a99ae2146e.
  ///
  /// In en, this message translates to:
  /// **'PRO MEMBERSHIP'**
  String get uiLabel81a99ae2146e;

  /// No description provided for @uiLabelf9d1b47223ef.
  ///
  /// In en, this message translates to:
  /// **'All Pro features, free forever.'**
  String get uiLabelf9d1b47223ef;

  /// No description provided for @uiLabel487c6132867e.
  ///
  /// In en, this message translates to:
  /// **'Your subscription is active and renews on its selected plan.'**
  String get uiLabel487c6132867e;

  /// No description provided for @uiLabel99baa06a4554.
  ///
  /// In en, this message translates to:
  /// **'Enjoy all Pro features.'**
  String get uiLabel99baa06a4554;

  /// No description provided for @uiLabel90a90a48e23d.
  ///
  /// In en, this message translates to:
  /// **'Good morning'**
  String get uiLabel90a90a48e23d;

  /// No description provided for @uiLabeld325e1bbfd1c.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon'**
  String get uiLabeld325e1bbfd1c;

  /// No description provided for @uiLabel15a421e4cf76.
  ///
  /// In en, this message translates to:
  /// **'Good evening'**
  String get uiLabel15a421e4cf76;

  /// No description provided for @uiLabel52ec2049477e.
  ///
  /// In en, this message translates to:
  /// **'Pro only'**
  String get uiLabel52ec2049477e;

  /// No description provided for @uiLabelc84c2f465c67.
  ///
  /// In en, this message translates to:
  /// **'MacroSnap Pro required to scan'**
  String get uiLabelc84c2f465c67;

  /// No description provided for @uiLabel7aa4251e2563.
  ///
  /// In en, this message translates to:
  /// **'Add your height & weight'**
  String get uiLabel7aa4251e2563;

  /// No description provided for @uiLabelb15bde49eba1.
  ///
  /// In en, this message translates to:
  /// **'Tap to calculate'**
  String get uiLabelb15bde49eba1;

  /// No description provided for @uiLabel659929899c1c.
  ///
  /// In en, this message translates to:
  /// **'Open calculator'**
  String get uiLabel659929899c1c;

  /// No description provided for @uiLabel41f9d57c3c4a.
  ///
  /// In en, this message translates to:
  /// **'No change'**
  String get uiLabel41f9d57c3c4a;

  /// No description provided for @homeCaloriesOver.
  ///
  /// In en, this message translates to:
  /// **'{amount} over your {target} kcal goal'**
  String homeCaloriesOver(String amount, String target);

  /// No description provided for @goalProgressPercent.
  ///
  /// In en, this message translates to:
  /// **'{percent}% of goal'**
  String goalProgressPercent(String percent);

  /// No description provided for @caloriesLeft.
  ///
  /// In en, this message translates to:
  /// **'{amount} kcal left'**
  String caloriesLeft(String amount);

  /// No description provided for @homeScansRemaining.
  ///
  /// In en, this message translates to:
  /// **'{count} of {limit} scans left today'**
  String homeScansRemaining(String count, String limit);

  /// No description provided for @settingsWhatsNew.
  ///
  /// In en, this message translates to:
  /// **'What\'s new in v{version}'**
  String settingsWhatsNew(String version);

  /// No description provided for @settingsProUntil.
  ///
  /// In en, this message translates to:
  /// **'Pro until {date}'**
  String settingsProUntil(String date);

  /// No description provided for @settingsSubscribedSince.
  ///
  /// In en, this message translates to:
  /// **'Subscribed since {date}'**
  String settingsSubscribedSince(String date);

  /// No description provided for @settingsLifetimePro.
  ///
  /// In en, this message translates to:
  /// **'Lifetime Pro · free forever'**
  String get settingsLifetimePro;

  /// No description provided for @settingsUnlockPro.
  ///
  /// In en, this message translates to:
  /// **'Unlock AI meal plans & more'**
  String get settingsUnlockPro;

  /// No description provided for @settingsProActive.
  ///
  /// In en, this message translates to:
  /// **'Pro membership active'**
  String get settingsProActive;

  /// No description provided for @subscribeMonthly.
  ///
  /// In en, this message translates to:
  /// **'Subscribe for {price}/month'**
  String subscribeMonthly(String price);

  /// No description provided for @subscribeYearly.
  ///
  /// In en, this message translates to:
  /// **'Subscribe for {price}/year'**
  String subscribeYearly(String price);

  /// No description provided for @uiLabel913d33c7fd39.
  ///
  /// In en, this message translates to:
  /// **'Breakfast'**
  String get uiLabel913d33c7fd39;

  /// No description provided for @uiLabel74b7de10d879.
  ///
  /// In en, this message translates to:
  /// **'Lunch'**
  String get uiLabel74b7de10d879;

  /// No description provided for @uiLabel92b105b5c8d9.
  ///
  /// In en, this message translates to:
  /// **'Evening snack'**
  String get uiLabel92b105b5c8d9;

  /// No description provided for @uiLabel216713d08860.
  ///
  /// In en, this message translates to:
  /// **'Dinner'**
  String get uiLabel216713d08860;

  /// No description provided for @uiLabel27feb6873e6f.
  ///
  /// In en, this message translates to:
  /// **'Tofu scramble & mixed vegetables'**
  String get uiLabel27feb6873e6f;

  /// No description provided for @uiLabel9b61b7d3ac93.
  ///
  /// In en, this message translates to:
  /// **'Tofu scramble, roti & fruit'**
  String get uiLabel9b61b7d3ac93;

  /// No description provided for @uiLabel1803786bc1ee.
  ///
  /// In en, this message translates to:
  /// **'Egg whites, roti & curd'**
  String get uiLabel1803786bc1ee;

  /// No description provided for @uiLabel7d8019ba63cf.
  ///
  /// In en, this message translates to:
  /// **'Roti, curd & mixed vegetables'**
  String get uiLabel7d8019ba63cf;

  /// No description provided for @uiLabel48de044cf51a.
  ///
  /// In en, this message translates to:
  /// **'Eggs, roti, sprouts & banana'**
  String get uiLabel48de044cf51a;

  /// No description provided for @uiLabela4f6a5c0caca.
  ///
  /// In en, this message translates to:
  /// **'Paneer, sprouts & banana'**
  String get uiLabela4f6a5c0caca;

  /// No description provided for @uiLabelf7ae470b23df.
  ///
  /// In en, this message translates to:
  /// **'Eggs, multigrain toast & fruit'**
  String get uiLabelf7ae470b23df;

  /// No description provided for @uiLabeld2741f1cd353.
  ///
  /// In en, this message translates to:
  /// **'Paneer bhurji & multigrain toast'**
  String get uiLabeld2741f1cd353;

  /// No description provided for @uiLabel254a823ceded.
  ///
  /// In en, this message translates to:
  /// **'Dal, roti, green vegetables & salad'**
  String get uiLabel254a823ceded;

  /// No description provided for @uiLabelaf02fc61f857.
  ///
  /// In en, this message translates to:
  /// **'Lentil dal, tofu, rice & salad'**
  String get uiLabelaf02fc61f857;

  /// No description provided for @uiLabelfc48f66e6c6e.
  ///
  /// In en, this message translates to:
  /// **'Grilled chicken, roti & greens'**
  String get uiLabelfc48f66e6c6e;

  /// No description provided for @uiLabelf6fb0365a02c.
  ///
  /// In en, this message translates to:
  /// **'Chicken curry, rice, curd & salad'**
  String get uiLabelf6fb0365a02c;

  /// No description provided for @uiLabel5d0dd5cb4186.
  ///
  /// In en, this message translates to:
  /// **'Paneer bhurji, dal & rice'**
  String get uiLabel5d0dd5cb4186;

  /// No description provided for @uiLabel054a56c447f9.
  ///
  /// In en, this message translates to:
  /// **'Fish curry, brown rice & salad'**
  String get uiLabel054a56c447f9;

  /// No description provided for @uiLabel55a14cf361ec.
  ///
  /// In en, this message translates to:
  /// **'Rajma, brown rice & cucumber raita'**
  String get uiLabel55a14cf361ec;

  /// No description provided for @uiLabel767a60c9f8c1.
  ///
  /// In en, this message translates to:
  /// **'Tofu, vegetables & lentil soup'**
  String get uiLabel767a60c9f8c1;

  /// No description provided for @uiLabela658f22ce3d6.
  ///
  /// In en, this message translates to:
  /// **'Tofu, rice & vegetables'**
  String get uiLabela658f22ce3d6;

  /// No description provided for @uiLabel0f382f87683f.
  ///
  /// In en, this message translates to:
  /// **'Grilled chicken, vegetables & soup'**
  String get uiLabel0f382f87683f;

  /// No description provided for @uiLabel777a4432ce61.
  ///
  /// In en, this message translates to:
  /// **'Paneer & stir-fried vegetables'**
  String get uiLabel777a4432ce61;

  /// No description provided for @uiLabela9adfc6b3218.
  ///
  /// In en, this message translates to:
  /// **'Chicken, rice & roasted vegetables'**
  String get uiLabela9adfc6b3218;

  /// No description provided for @uiLabel37bd0af3494e.
  ///
  /// In en, this message translates to:
  /// **'Paneer, dal & rice'**
  String get uiLabel37bd0af3494e;

  /// No description provided for @uiLabelb2c35f95ab2c.
  ///
  /// In en, this message translates to:
  /// **'Grilled fish, quinoa & vegetables'**
  String get uiLabelb2c35f95ab2c;

  /// No description provided for @uiLabele36b89daa68a.
  ///
  /// In en, this message translates to:
  /// **'Roasted chickpeas & green tea'**
  String get uiLabele36b89daa68a;

  /// No description provided for @uiLabel568bf59cd9b0.
  ///
  /// In en, this message translates to:
  /// **'Boiled eggs & fruit'**
  String get uiLabel568bf59cd9b0;

  /// No description provided for @uiLabel900d2cf637d8.
  ///
  /// In en, this message translates to:
  /// **'Greek yogurt, nuts & fruit'**
  String get uiLabel900d2cf637d8;

  /// No description provided for @uiLabel6567e3f7f458.
  ///
  /// In en, this message translates to:
  /// **'Roasted makhana & green tea'**
  String get uiLabel6567e3f7f458;

  /// No description provided for @uiLabelddcdda5ac2be.
  ///
  /// In en, this message translates to:
  /// **'Fat'**
  String get uiLabelddcdda5ac2be;

  /// No description provided for @uiLabel7ed0a5e33e7b.
  ///
  /// In en, this message translates to:
  /// **'Fiber'**
  String get uiLabel7ed0a5e33e7b;

  /// No description provided for @dietGoalLoss.
  ///
  /// In en, this message translates to:
  /// **'Weight Loss'**
  String get dietGoalLoss;

  /// No description provided for @dietGoalMaintain.
  ///
  /// In en, this message translates to:
  /// **'Maintain'**
  String get dietGoalMaintain;

  /// No description provided for @dietGoalMuscle.
  ///
  /// In en, this message translates to:
  /// **'Muscle Gain'**
  String get dietGoalMuscle;

  /// No description provided for @dietVegetarian.
  ///
  /// In en, this message translates to:
  /// **'Vegetarian'**
  String get dietVegetarian;

  /// No description provided for @dietNonVegetarian.
  ///
  /// In en, this message translates to:
  /// **'Non-Vegetarian'**
  String get dietNonVegetarian;

  /// No description provided for @dietVegan.
  ///
  /// In en, this message translates to:
  /// **'Vegan'**
  String get dietVegan;

  /// No description provided for @activitySedentary.
  ///
  /// In en, this message translates to:
  /// **'Sedentary (desk job)'**
  String get activitySedentary;

  /// No description provided for @activityLight.
  ///
  /// In en, this message translates to:
  /// **'Light (1-2 days/week)'**
  String get activityLight;

  /// No description provided for @activityModerate.
  ///
  /// In en, this message translates to:
  /// **'Moderate (3-5 days/week)'**
  String get activityModerate;

  /// No description provided for @activityActive.
  ///
  /// In en, this message translates to:
  /// **'Active (6-7 days/week)'**
  String get activityActive;

  /// No description provided for @activityVeryActive.
  ///
  /// In en, this message translates to:
  /// **'Very Active (twice/day)'**
  String get activityVeryActive;

  /// No description provided for @releaseCities.
  ///
  /// In en, this message translates to:
  /// **'Leaderboard location selection now includes cities worldwide.'**
  String get releaseCities;

  /// No description provided for @releaseLanguages.
  ///
  /// In en, this message translates to:
  /// **'Language resources use stable identifiers and release checks cover the updated setup.'**
  String get releaseLanguages;

  /// No description provided for @releaseAvatars.
  ///
  /// In en, this message translates to:
  /// **'Onboarding now uses the illustrated profile avatars, with improved image loading and fallback handling.'**
  String get releaseAvatars;

  /// No description provided for @releaseBorders.
  ///
  /// In en, this message translates to:
  /// **'Cards have more consistent borders across the app.'**
  String get releaseBorders;

  /// No description provided for @releaseRecheck.
  ///
  /// In en, this message translates to:
  /// **'Meal result names stay stable while calories animate. Rechecking a corrected item keeps the result visible.'**
  String get releaseRecheck;

  /// No description provided for @releaseQuantities.
  ///
  /// In en, this message translates to:
  /// **'Multi-item nutrition, serving adjustments and saved meal breakdowns now use consistent quantities.'**
  String get releaseQuantities;

  /// No description provided for @releasePlans.
  ///
  /// In en, this message translates to:
  /// **'Generated AI meal plans stay available when you leave and reopen the Diet Plan page.'**
  String get releasePlans;

  /// No description provided for @releaseHealth.
  ///
  /// In en, this message translates to:
  /// **'Clearer health calorie reporting, more consistent nutrition cards, and improved navigation and notification handling.'**
  String get releaseHealth;

  /// No description provided for @razorpayPaymentDetails.
  ///
  /// In en, this message translates to:
  /// **'Pay using UPI, cards, net banking or wallets'**
  String get razorpayPaymentDetails;

  /// No description provided for @googlePlayPaymentDetails.
  ///
  /// In en, this message translates to:
  /// **'Use your Play balance, UPI or saved cards'**
  String get googlePlayPaymentDetails;

  /// No description provided for @retryPaymentMethods.
  ///
  /// In en, this message translates to:
  /// **'Retry payment methods'**
  String get retryPaymentMethods;

  /// No description provided for @subscribeLabel.
  ///
  /// In en, this message translates to:
  /// **'Subscribe'**
  String get subscribeLabel;

  /// No description provided for @slideToSubscribe.
  ///
  /// In en, this message translates to:
  /// **'Slide to subscribe'**
  String get slideToSubscribe;

  /// No description provided for @githubUpdateAvailable.
  ///
  /// In en, this message translates to:
  /// **'Update available'**
  String get githubUpdateAvailable;

  /// No description provided for @githubUpdateDetail.
  ///
  /// In en, this message translates to:
  /// **'A newer APK is available on GitHub.'**
  String get githubUpdateDetail;

  /// No description provided for @githubViewRelease.
  ///
  /// In en, this message translates to:
  /// **'View release'**
  String get githubViewRelease;

  /// No description provided for @githubUpdateDismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get githubUpdateDismiss;

  /// No description provided for @paymentRenewsMonthly.
  ///
  /// In en, this message translates to:
  /// **'Renews monthly · Cancel anytime'**
  String get paymentRenewsMonthly;

  /// No description provided for @paymentRenewsYearly.
  ///
  /// In en, this message translates to:
  /// **'Renews yearly · Cancel anytime'**
  String get paymentRenewsYearly;

  /// No description provided for @stepsHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Steps history'**
  String get stepsHistoryTitle;

  /// No description provided for @stepsHistoryLastSevenDays.
  ///
  /// In en, this message translates to:
  /// **'Last 7 days'**
  String get stepsHistoryLastSevenDays;

  /// No description provided for @stepsHistoryPreviousWeek.
  ///
  /// In en, this message translates to:
  /// **'Previous week'**
  String get stepsHistoryPreviousWeek;

  /// No description provided for @stepsHistoryNextWeek.
  ///
  /// In en, this message translates to:
  /// **'Next week'**
  String get stepsHistoryNextWeek;

  /// No description provided for @stepsHistoryNoRecordedDays.
  ///
  /// In en, this message translates to:
  /// **'No recorded days'**
  String get stepsHistoryNoRecordedDays;

  /// No description provided for @stepsHistoryNoRecordedSteps.
  ///
  /// In en, this message translates to:
  /// **'No recorded steps'**
  String get stepsHistoryNoRecordedSteps;

  /// No description provided for @stepsHistoryAverage.
  ///
  /// In en, this message translates to:
  /// **'Avg {value} / day'**
  String stepsHistoryAverage(String value);

  /// No description provided for @stepsHistoryToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get stepsHistoryToday;

  /// No description provided for @stepsHistoryYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get stepsHistoryYesterday;

  /// No description provided for @stepsHistoryGoalHit.
  ///
  /// In en, this message translates to:
  /// **'Goal hit'**
  String get stepsHistoryGoalHit;

  /// No description provided for @stepsHistoryCount.
  ///
  /// In en, this message translates to:
  /// **'{value} steps'**
  String stepsHistoryCount(String value);

  /// No description provided for @stepsHistorySummary.
  ///
  /// In en, this message translates to:
  /// **'{percent}% of {goal} goal · ~{kcal} kcal'**
  String stepsHistorySummary(String percent, String goal, String kcal);

  /// No description provided for @privacyChoicesIntro.
  ///
  /// In en, this message translates to:
  /// **'Manage your data choices and privacy rights. You can export or delete your account data in Settings.'**
  String get privacyChoicesIntro;

  /// No description provided for @privacyExportSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Share locally available records as JSON'**
  String get privacyExportSubtitle;

  /// No description provided for @privacyExportError.
  ///
  /// In en, this message translates to:
  /// **'Could not export data. Please retry.'**
  String get privacyExportError;

  /// No description provided for @releaseOpenError.
  ///
  /// In en, this message translates to:
  /// **'Could not open the release page.'**
  String get releaseOpenError;

  /// No description provided for @unexpectedAppError.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. If the app misbehaves, restart it.'**
  String get unexpectedAppError;

  /// No description provided for @aiFeaturesPrivacyTitle.
  ///
  /// In en, this message translates to:
  /// **'AI features and privacy'**
  String get aiFeaturesPrivacyTitle;

  /// No description provided for @allowBothAiFeatures.
  ///
  /// In en, this message translates to:
  /// **'Allow both'**
  String get allowBothAiFeatures;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'ar',
    'de',
    'en',
    'es',
    'fr',
    'hi',
    'pt',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'fr':
      return AppLocalizationsFr();
    case 'hi':
      return AppLocalizationsHi();
    case 'pt':
      return AppLocalizationsPt();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
