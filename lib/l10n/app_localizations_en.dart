// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class LEn extends L {
  LEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'FitEG';

  @override
  String get tabHome => 'Home';

  @override
  String get tabExercises => 'Exercises';

  @override
  String get tabNutrition => 'Nutrition';

  @override
  String get tabProgress => 'Progress';

  @override
  String get tabAccount => 'Account';

  @override
  String get homeTitle => 'Today';

  @override
  String get homeGreeting => 'Welcome';

  @override
  String get homeSummaryEmpty =>
      'Start by setting your profile so targets can be calculated.';

  @override
  String get exerciseLibrary => 'Exercise library';

  @override
  String get searchExercises => 'Search by Arabic or English name';

  @override
  String get filterMuscles => 'Muscle';

  @override
  String get filterEquipment => 'Equipment';

  @override
  String get filterDifficulty => 'Level';

  @override
  String get all => 'All';

  @override
  String get difficulty1 => 'Beginner';

  @override
  String get difficulty2 => 'Intermediate';

  @override
  String get difficulty3 => 'Advanced';

  @override
  String get noResults => 'No exercises match these filters.';

  @override
  String get exerciseInstructions => 'How to perform';

  @override
  String get exerciseBreathing => 'Breathing';

  @override
  String get exerciseMistakes => 'Common mistakes';

  @override
  String get exerciseTips => 'Tips and safety';

  @override
  String get primaryMuscle => 'Primary muscle';

  @override
  String get secondaryMuscles => 'Secondary muscles';

  @override
  String get equipment => 'Equipment';

  @override
  String get difficulty => 'Level';

  @override
  String get movementPattern => 'Movement';

  @override
  String get favorites => 'Favorites';

  @override
  String get addFavorite => 'Add to favorites';

  @override
  String get removeFavorite => 'Remove from favorites';

  @override
  String get muscleMap => 'Muscle map';

  @override
  String get muscleMapSubtitle => 'Tap a muscle to see its exercises';

  @override
  String exercisesCount(int count) {
    return '$count exercises';
  }

  @override
  String get settings => 'Settings';

  @override
  String get language => 'Language';

  @override
  String get arabic => 'Arabic';

  @override
  String get english => 'English';

  @override
  String get theme => 'Appearance';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get units => 'Units';

  @override
  String get unitsMetric => 'kg / cm';

  @override
  String get unitsImperial => 'lb / ft';

  @override
  String get about => 'About';

  @override
  String get privacy => 'Privacy';

  @override
  String get help => 'Help';

  @override
  String get phaseInProgress => 'Under construction';

  @override
  String get phaseInProgressBody =>
      'This section is being built in the next phase. Nothing here is fake or filled with sample data.';

  @override
  String get loading => 'Loading…';

  @override
  String get errorTitle => 'Something went wrong';

  @override
  String get retry => 'Retry';

  @override
  String get exerciseCount => 'Exercise';

  @override
  String libraryStats(int exercises, int muscles) {
    return '$exercises exercises, $muscles muscles';
  }

  @override
  String get profile => 'Profile';

  @override
  String get name => 'Name';

  @override
  String get save => 'Save';

  @override
  String get saved => 'Saved';

  @override
  String get search => 'Search';

  @override
  String get cancel => 'Cancel';

  @override
  String get close => 'Close';

  @override
  String get todayCalories => 'Today\'s calories';

  @override
  String get noMealsYet => 'No meals logged yet';

  @override
  String get kcal => 'kcal';

  @override
  String get macros => 'Macros';

  @override
  String get protein => 'Protein';

  @override
  String get carbs => 'Carbs';

  @override
  String get fat => 'Fat';

  @override
  String get water => 'Water';

  @override
  String get waterEmpty => 'No water logged yet';

  @override
  String get glasses => 'glasses';

  @override
  String get quickActions => 'Quick actions';

  @override
  String get todayWorkout => 'Today\'s workout';

  @override
  String get noSessionYet => 'No session logged yet';

  @override
  String get browseLibrary => 'Browse the library';

  @override
  String get muscleMapCard => 'Muscle map';

  @override
  String get grams => 'g';

  @override
  String get ofTarget => 'of';

  @override
  String get progress => 'Progress';

  @override
  String get welcomeBack => 'Welcome back';

  @override
  String get searchHint => 'Search exercises';

  @override
  String get allMuscles => 'All muscles';

  @override
  String get libraryShort => 'Library';

  @override
  String get designPreview => 'Design preview';

  @override
  String get accountSubtitle => 'Appearance, language and units';

  @override
  String get pattern_horizontal_push => 'Horizontal push';

  @override
  String get pattern_vertical_push => 'Vertical push';

  @override
  String get pattern_horizontal_pull => 'Horizontal pull';

  @override
  String get pattern_vertical_pull => 'Vertical pull';

  @override
  String get pattern_squat => 'Squat';

  @override
  String get pattern_hinge => 'Hip hinge';

  @override
  String get pattern_lunge => 'Lunge';

  @override
  String get pattern_isolation => 'Isolation';

  @override
  String get pattern_carry => 'Carry';

  @override
  String get pattern_rotation => 'Rotation';

  @override
  String get pattern_core => 'Core';
}
