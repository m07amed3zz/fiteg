import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of L
/// returned by `L.of(context)`.
///
/// Applications need to include `L.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: L.localizationsDelegates,
///   supportedLocales: L.supportedLocales,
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
/// be consistent with the languages listed in the L.supportedLocales
/// property.
abstract class L {
  L(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static L of(BuildContext context) {
    return Localizations.of<L>(context, L)!;
  }

  static const LocalizationsDelegate<L> delegate = _LDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
  ];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'FitEG'**
  String get appName;

  /// No description provided for @tabHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get tabHome;

  /// No description provided for @tabExercises.
  ///
  /// In en, this message translates to:
  /// **'Exercises'**
  String get tabExercises;

  /// No description provided for @tabNutrition.
  ///
  /// In en, this message translates to:
  /// **'Nutrition'**
  String get tabNutrition;

  /// No description provided for @tabProgress.
  ///
  /// In en, this message translates to:
  /// **'Progress'**
  String get tabProgress;

  /// No description provided for @tabAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get tabAccount;

  /// No description provided for @homeTitle.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get homeTitle;

  /// No description provided for @homeGreeting.
  ///
  /// In en, this message translates to:
  /// **'Welcome'**
  String get homeGreeting;

  /// No description provided for @homeSummaryEmpty.
  ///
  /// In en, this message translates to:
  /// **'Start by setting your profile so targets can be calculated.'**
  String get homeSummaryEmpty;

  /// No description provided for @exerciseLibrary.
  ///
  /// In en, this message translates to:
  /// **'Exercise library'**
  String get exerciseLibrary;

  /// No description provided for @searchExercises.
  ///
  /// In en, this message translates to:
  /// **'Search by Arabic or English name'**
  String get searchExercises;

  /// No description provided for @filterMuscles.
  ///
  /// In en, this message translates to:
  /// **'Muscle'**
  String get filterMuscles;

  /// No description provided for @filterEquipment.
  ///
  /// In en, this message translates to:
  /// **'Equipment'**
  String get filterEquipment;

  /// No description provided for @filterDifficulty.
  ///
  /// In en, this message translates to:
  /// **'Level'**
  String get filterDifficulty;

  /// No description provided for @all.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get all;

  /// No description provided for @difficulty1.
  ///
  /// In en, this message translates to:
  /// **'Beginner'**
  String get difficulty1;

  /// No description provided for @difficulty2.
  ///
  /// In en, this message translates to:
  /// **'Intermediate'**
  String get difficulty2;

  /// No description provided for @difficulty3.
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get difficulty3;

  /// No description provided for @noResults.
  ///
  /// In en, this message translates to:
  /// **'No exercises match these filters.'**
  String get noResults;

  /// No description provided for @exerciseInstructions.
  ///
  /// In en, this message translates to:
  /// **'How to perform'**
  String get exerciseInstructions;

  /// No description provided for @exerciseBreathing.
  ///
  /// In en, this message translates to:
  /// **'Breathing'**
  String get exerciseBreathing;

  /// No description provided for @exerciseMistakes.
  ///
  /// In en, this message translates to:
  /// **'Common mistakes'**
  String get exerciseMistakes;

  /// No description provided for @exerciseTips.
  ///
  /// In en, this message translates to:
  /// **'Tips and safety'**
  String get exerciseTips;

  /// No description provided for @primaryMuscle.
  ///
  /// In en, this message translates to:
  /// **'Primary muscle'**
  String get primaryMuscle;

  /// No description provided for @secondaryMuscles.
  ///
  /// In en, this message translates to:
  /// **'Secondary muscles'**
  String get secondaryMuscles;

  /// No description provided for @equipment.
  ///
  /// In en, this message translates to:
  /// **'Equipment'**
  String get equipment;

  /// No description provided for @difficulty.
  ///
  /// In en, this message translates to:
  /// **'Level'**
  String get difficulty;

  /// No description provided for @movementPattern.
  ///
  /// In en, this message translates to:
  /// **'Movement'**
  String get movementPattern;

  /// No description provided for @favorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get favorites;

  /// No description provided for @addFavorite.
  ///
  /// In en, this message translates to:
  /// **'Add to favorites'**
  String get addFavorite;

  /// No description provided for @removeFavorite.
  ///
  /// In en, this message translates to:
  /// **'Remove from favorites'**
  String get removeFavorite;

  /// No description provided for @muscleMap.
  ///
  /// In en, this message translates to:
  /// **'Muscle map'**
  String get muscleMap;

  /// No description provided for @muscleMapSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Tap a muscle to see its exercises'**
  String get muscleMapSubtitle;

  /// No description provided for @exercisesCount.
  ///
  /// In en, this message translates to:
  /// **'{count} exercises'**
  String exercisesCount(int count);

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @arabic.
  ///
  /// In en, this message translates to:
  /// **'Arabic'**
  String get arabic;

  /// No description provided for @english.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get english;

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get theme;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @units.
  ///
  /// In en, this message translates to:
  /// **'Units'**
  String get units;

  /// No description provided for @unitsMetric.
  ///
  /// In en, this message translates to:
  /// **'kg / cm'**
  String get unitsMetric;

  /// No description provided for @unitsImperial.
  ///
  /// In en, this message translates to:
  /// **'lb / ft'**
  String get unitsImperial;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @privacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get privacy;

  /// No description provided for @help.
  ///
  /// In en, this message translates to:
  /// **'Help'**
  String get help;

  /// No description provided for @phaseInProgress.
  ///
  /// In en, this message translates to:
  /// **'Under construction'**
  String get phaseInProgress;

  /// No description provided for @phaseInProgressBody.
  ///
  /// In en, this message translates to:
  /// **'This section is being built in the next phase. Nothing here is fake or filled with sample data.'**
  String get phaseInProgressBody;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get loading;

  /// No description provided for @errorTitle.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get errorTitle;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @exerciseCount.
  ///
  /// In en, this message translates to:
  /// **'Exercise'**
  String get exerciseCount;

  /// No description provided for @libraryStats.
  ///
  /// In en, this message translates to:
  /// **'{exercises} exercises, {muscles} muscles'**
  String libraryStats(int exercises, int muscles);

  /// No description provided for @profile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profile;

  /// No description provided for @name.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get name;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @saved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get saved;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @todayCalories.
  ///
  /// In en, this message translates to:
  /// **'Today\'s calories'**
  String get todayCalories;

  /// No description provided for @noMealsYet.
  ///
  /// In en, this message translates to:
  /// **'No meals logged yet'**
  String get noMealsYet;

  /// No description provided for @kcal.
  ///
  /// In en, this message translates to:
  /// **'kcal'**
  String get kcal;

  /// No description provided for @macros.
  ///
  /// In en, this message translates to:
  /// **'Macros'**
  String get macros;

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

  /// No description provided for @fat.
  ///
  /// In en, this message translates to:
  /// **'Fat'**
  String get fat;

  /// No description provided for @water.
  ///
  /// In en, this message translates to:
  /// **'Water'**
  String get water;

  /// No description provided for @waterEmpty.
  ///
  /// In en, this message translates to:
  /// **'No water logged yet'**
  String get waterEmpty;

  /// No description provided for @glasses.
  ///
  /// In en, this message translates to:
  /// **'glasses'**
  String get glasses;

  /// No description provided for @quickActions.
  ///
  /// In en, this message translates to:
  /// **'Quick actions'**
  String get quickActions;

  /// No description provided for @todayWorkout.
  ///
  /// In en, this message translates to:
  /// **'Today\'s workout'**
  String get todayWorkout;

  /// No description provided for @noSessionYet.
  ///
  /// In en, this message translates to:
  /// **'No session logged yet'**
  String get noSessionYet;

  /// No description provided for @browseLibrary.
  ///
  /// In en, this message translates to:
  /// **'Browse the library'**
  String get browseLibrary;

  /// No description provided for @muscleMapCard.
  ///
  /// In en, this message translates to:
  /// **'Muscle map'**
  String get muscleMapCard;

  /// No description provided for @grams.
  ///
  /// In en, this message translates to:
  /// **'g'**
  String get grams;

  /// No description provided for @ofTarget.
  ///
  /// In en, this message translates to:
  /// **'of'**
  String get ofTarget;

  /// No description provided for @progress.
  ///
  /// In en, this message translates to:
  /// **'Progress'**
  String get progress;

  /// No description provided for @welcomeBack.
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get welcomeBack;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search exercises'**
  String get searchHint;

  /// No description provided for @allMuscles.
  ///
  /// In en, this message translates to:
  /// **'All muscles'**
  String get allMuscles;

  /// No description provided for @libraryShort.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get libraryShort;

  /// No description provided for @designPreview.
  ///
  /// In en, this message translates to:
  /// **'Design preview'**
  String get designPreview;

  /// No description provided for @accountSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Appearance, language and units'**
  String get accountSubtitle;

  /// No description provided for @pattern_horizontal_push.
  ///
  /// In en, this message translates to:
  /// **'Horizontal push'**
  String get pattern_horizontal_push;

  /// No description provided for @pattern_vertical_push.
  ///
  /// In en, this message translates to:
  /// **'Vertical push'**
  String get pattern_vertical_push;

  /// No description provided for @pattern_horizontal_pull.
  ///
  /// In en, this message translates to:
  /// **'Horizontal pull'**
  String get pattern_horizontal_pull;

  /// No description provided for @pattern_vertical_pull.
  ///
  /// In en, this message translates to:
  /// **'Vertical pull'**
  String get pattern_vertical_pull;

  /// No description provided for @pattern_squat.
  ///
  /// In en, this message translates to:
  /// **'Squat'**
  String get pattern_squat;

  /// No description provided for @pattern_hinge.
  ///
  /// In en, this message translates to:
  /// **'Hip hinge'**
  String get pattern_hinge;

  /// No description provided for @pattern_lunge.
  ///
  /// In en, this message translates to:
  /// **'Lunge'**
  String get pattern_lunge;

  /// No description provided for @pattern_isolation.
  ///
  /// In en, this message translates to:
  /// **'Isolation'**
  String get pattern_isolation;

  /// No description provided for @pattern_carry.
  ///
  /// In en, this message translates to:
  /// **'Carry'**
  String get pattern_carry;

  /// No description provided for @pattern_rotation.
  ///
  /// In en, this message translates to:
  /// **'Rotation'**
  String get pattern_rotation;

  /// No description provided for @pattern_core.
  ///
  /// In en, this message translates to:
  /// **'Core'**
  String get pattern_core;
}

class _LDelegate extends LocalizationsDelegate<L> {
  const _LDelegate();

  @override
  Future<L> load(Locale locale) {
    return SynchronousFuture<L>(lookupL(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_LDelegate old) => false;
}

L lookupL(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return LAr();
    case 'en':
      return LEn();
  }

  throw FlutterError(
    'L.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
