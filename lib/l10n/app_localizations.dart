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

  /// No description provided for @emailLogin.
  ///
  /// In en, this message translates to:
  /// **'Continue with email'**
  String get emailLogin;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signIn;

  /// No description provided for @createAccount.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get createAccount;

  /// No description provided for @resetPassword.
  ///
  /// In en, this message translates to:
  /// **'Reset password'**
  String get resetPassword;

  /// No description provided for @restorePurchases.
  ///
  /// In en, this message translates to:
  /// **'Restore purchases'**
  String get restorePurchases;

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

  /// No description provided for @uiSignInWithEmail.
  ///
  /// In en, this message translates to:
  /// **'Sign in with email'**
  String get uiSignInWithEmail;

  /// No description provided for @uiLinkEmailSignIn.
  ///
  /// In en, this message translates to:
  /// **'Link email sign-in'**
  String get uiLinkEmailSignIn;

  /// No description provided for @uiVerifyYourEmailUsingTheLinkWeSentThenSignIn.
  ///
  /// In en, this message translates to:
  /// **'Verify your email using the link we sent, then sign in.'**
  String get uiVerifyYourEmailUsingTheLinkWeSentThenSignIn;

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
  /// **'Your logged scans will appear here'**
  String get uiYourLoggedScansWillAppearHere678b5e;

  /// No description provided for @uiReLogc33535.
  ///
  /// In en, this message translates to:
  /// **'Re-log'**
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

  /// No description provided for @uiGoogleSignInLinked96cd28.
  ///
  /// In en, this message translates to:
  /// **'Google sign-in linked.'**
  String get uiGoogleSignInLinked96cd28;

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

  /// No description provided for @uiGooglePlayCancellationCouldNotBeConfirmed55fbf9.
  ///
  /// In en, this message translates to:
  /// **'Google Play cancellation could not be confirmed. No account data was deleted. Check your Play subscriptions and retry.'**
  String get uiGooglePlayCancellationCouldNotBeConfirmed55fbf9;

  /// No description provided for @uiPhrase9bd3036c459d.
  ///
  /// In en, this message translates to:
  /// **'{value0} recorded Razorpay payments across all installs'**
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
  /// **'Scan meals and barcodes with up to {value0} Pro scans each day.'**
  String uiPhrase8142d5e91a58(String value0);

  /// No description provided for @uiPhrase2e46d8960f35.
  ///
  /// In en, this message translates to:
  /// **'Get up to {value0} AI meal and barcode scans each day, Guru nutrition coaching, and health tracking. Cancel anytime.'**
  String uiPhrase2e46d8960f35(String value0);

  /// No description provided for @uiPhrase7aeb0b235730.
  ///
  /// In en, this message translates to:
  /// **'Serving: {value0} g'**
  String uiPhrase7aeb0b235730(String value0);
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
