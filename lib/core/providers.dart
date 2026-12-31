import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'db/app_database.dart';
import 'db/dao/exercise_dao.dart';
import 'db/dao/nutrition_dao.dart';
import 'db/dao/profile_dao.dart';
import 'db/dao/program_dao.dart';
import 'db/dao/session_dao.dart';
import 'db/dao/activity_dao.dart';
import 'health/health_service.dart';
import 'db/dao/sleep_dao.dart';
import 'db/dao/settings_dao.dart';
import '../features/exercises/library_scope.dart';
import 'models/models.dart';
import 'settings/settings_controller.dart';
import 'db/dao/water_dao.dart';
import 'plan/onboarding.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) => throw UnimplementedError('appDatabaseProvider must be overridden'));

final initialSettingsProvider = Provider<AppSettings>((ref) => const AppSettings());

final exerciseDaoProvider = Provider<ExerciseDao>((ref) => ExerciseDao(ref.watch(appDatabaseProvider)));

final settingsDaoProvider = Provider<SettingsDao>((ref) => SettingsDao(ref.watch(appDatabaseProvider)));

final programDaoProvider = Provider<ProgramDao>((ref) => ProgramDao(ref.watch(appDatabaseProvider)));

final programsProvider = FutureProvider<List<Program>>((ref) => ref.watch(programDaoProvider).programs());

final nutritionDaoProvider = Provider<NutritionDao>((ref) => NutritionDao(ref.watch(appDatabaseProvider)));

/// Questionnaire answers, read once and reused by the plan.
final onboardingProvider = FutureProvider<OnboardingAnswers>((ref) async {
  final db = ref.watch(appDatabaseProvider);
  final rows = await db.db.query('app_settings', where: 'key = ?', whereArgs: ['onboarding'], limit: 1);
  if (rows.isEmpty) return const OnboardingAnswers();
  try {
    return OnboardingAnswers.fromJson(json.decode(rows.first['value'] as String) as Map<String, Object?>);
  } catch (_) {
    return const OnboardingAnswers();
  }
});

/// The session he should train next: the one after whatever he finished last.
final nextSessionProvider = FutureProvider<({String name, String? last})>((ref) async {
  final answers = await ref.watch(onboardingProvider.future);
  String? last;
  try {
    final recent = await ref.watch(recentSessionsProvider.future);
    last = recent.isEmpty ? null : recent.first.name;
  } catch (_) {
    // A broken history should never hide the next session.
    last = null;
  }
  return (name: answers.nextSessionAfter(last), last: last);
});

final waterDaoProvider = Provider<WaterDao>((ref) => WaterDao(ref.watch(appDatabaseProvider)));

/// Glasses logged today; 250 ml a glass.
final waterProvider = AsyncNotifierProvider<WaterNotifier, int>(WaterNotifier.new);

class WaterNotifier extends AsyncNotifier<int> {
  @override
  Future<int> build() async {
    final ml = await ref.watch(waterDaoProvider).today();
    return (ml / 250).round();
  }

  Future<void> addGlass() async {
    await ref.read(waterDaoProvider).add(250);
    ref.invalidateSelf();
  }

  /// Takes one glass back. The log never goes below zero, so the count on the
  /// card can always be undone without leaving a negative day.
  Future<void> removeGlass() async {
    final current = state.value ?? (await ref.read(waterDaoProvider).today() / 250).round();
    if (current <= 0) return;
    await ref.read(waterDaoProvider).add(-250);
    ref.invalidateSelf();
  }
}

/// Daily water goal: 35 ml per kg of body weight, the usual maintenance figure.
/// A 82 kg lifter lands on 2.87 L, rounded to whole glasses of 250 ml.
final waterTargetProvider = FutureProvider<int>((ref) async {
  final profile = await ref.watch(profileProvider.future);
  final kg = profile.weightKg ?? 80;
  final ml = kg * 35;
  return (ml / 250).round().clamp(4, 24);
});

/// One optional end-of-day nudge about water. Off until the user turns it on;
/// stored with the rest of the settings so it survives a restart.
final waterReminderProvider = AsyncNotifierProvider<WaterReminderNotifier, bool>(WaterReminderNotifier.new);

class WaterReminderNotifier extends AsyncNotifier<bool> {
  static const String key = 'water_reminder';

  @override
  Future<bool> build() async {
    final raw = await ref.watch(settingsDaoProvider).get(key);
    return raw == '1';
  }

  Future<void> setEnabled(bool on) async {
    await ref.read(settingsDaoProvider).save(key, on ? '1' : '0');
    state = AsyncData(on);
  }
}

final todayNutritionProvider = FutureProvider<DayTotals>((ref) => ref.watch(nutritionDaoProvider).day(DateTime.now()));

/// Totals for one calendar day, so the nutrition screen can show a past day.
final nutritionDayProvider = FutureProvider.family<DayTotals, DateTime>(
    (ref, day) => ref.watch(nutritionDaoProvider).day(day));

final foodSearchProvider = FutureProvider.family<List<Food>, String>((ref, q) => ref.watch(nutritionDaoProvider).searchFoods(q));

final sessionDaoProvider = Provider<SessionDao>((ref) => SessionDao(ref.watch(appDatabaseProvider)));

final activityDaoProvider = Provider<ActivityDao>((ref) => ActivityDao(ref.watch(appDatabaseProvider)));

final healthServiceProvider = Provider<HealthService>((ref) => HealthService(
      activity: ref.watch(activityDaoProvider),
      sleep: ref.watch(sleepDaoProvider),
      settings: ref.watch(settingsDaoProvider),
    ));

/// The last seven days of walking, oldest first.
final activityDaysProvider = FutureProvider<List<ActivityDay>>((ref) => ref.watch(activityDaoProvider).recent(7));

/// The most recent walk or run started from the app, if any.
final lastWalkProvider = FutureProvider<WalkSession?>((ref) => ref.watch(activityDaoProvider).lastSession());

final sleepDaoProvider = Provider<SleepDao>((ref) => SleepDao(ref.watch(appDatabaseProvider)));

/// The last seven nights, oldest first. Empty until something measures a night.
final sleepNightsProvider = FutureProvider<List<SleepNight>>((ref) => ref.watch(sleepDaoProvider).recent(7));

/// The workout in progress, if any. Re-read after every write so the UI and
/// the database never drift apart.
final activeSessionProvider = FutureProvider<SessionView?>((ref) => ref.watch(sessionDaoProvider).activeSession());

final sessionProvider = FutureProvider.family<SessionView?, String>((ref, id) => ref.watch(sessionDaoProvider).session(id));

final todayTrainingProvider = FutureProvider<TodayTraining>((ref) => ref.watch(sessionDaoProvider).todayTraining());

final recentSessionsProvider = FutureProvider<List<SessionView>>((ref) => ref.watch(sessionDaoProvider).recent(10));

/// Whether a Google account has been connected on this phone. The sign-in
/// screen sits in front of the tabs until this is true, and once it is, the app
/// opens straight onto the tabs.
final signedInProvider = FutureProvider<bool>((ref) async {
  final raw = await ref.watch(settingsDaoProvider).get('signed_in');
  return raw == '1';
});

final settingsProvider = NotifierProvider<SettingsController, AppSettings>(SettingsController.new);

final exerciseFilterProvider = NotifierProvider<ExerciseFilterController, ExerciseFilter>(ExerciseFilterController.new);

final exerciseListProvider = FutureProvider<List<Exercise>>((ref) async {
  final filter = ref.watch(exerciseFilterProvider);
  final rows = await ref.watch(exerciseDaoProvider).search(filter);
  return rows.where((Exercise e) => inLibrary(e.slug)).toList();
});

final exerciseByIdProvider = FutureProvider.family<Exercise?, String>((ref, id) {
  return ref.watch(exerciseDaoProvider).byId(id);
});

/// Muscle sections, counted over the exercises the app actually shows, so a
/// section that lost every exercise disappears instead of opening empty.
final musclesProvider = FutureProvider<List<Muscle>>((ref) async {
  final rows = await ref.watch(exerciseDaoProvider).search(const ExerciseFilter());
  final counts = <String, int>{};
  for (final Exercise e in rows) {
    if (!inLibrary(e.slug)) continue;
    counts[e.primaryMuscle] = (counts[e.primaryMuscle] ?? 0) + 1;
  }
  final muscles = await ref.watch(exerciseDaoProvider).muscles();
  return <Muscle>[
    for (final Muscle m in muscles)
      if ((counts[m.code] ?? 0) > 0)
        Muscle(
          code: m.code,
          nameAr: m.nameAr,
          nameEn: m.nameEn,
          region: m.region,
          parentCode: m.parentCode,
          exerciseCount: counts[m.code] ?? 0,
        ),
  ];
});

final muscleExercisesProvider = FutureProvider.family<List<Exercise>, String>(
  (ref, code) async {
    final rows = await ref.watch(exerciseDaoProvider).search(ExerciseFilter(muscleCode: code));
    return rows.where((Exercise e) => inLibrary(e.slug)).toList();
  },
);

final equipmentProvider = FutureProvider<List<Equipment>>((ref) => ref.watch(exerciseDaoProvider).equipmentList());

final exerciseCountProvider = FutureProvider<int>((ref) async {
  final rows = await ref.watch(exerciseDaoProvider).search(const ExerciseFilter());
  return rows.where((Exercise e) => inLibrary(e.slug)).length;
});

class ExerciseFilterController extends Notifier<ExerciseFilter> {
  @override
  ExerciseFilter build() => const ExerciseFilter();

  void setQuery(String query) => state = state.copyWith(query: query);

  void setMuscle(String? code) => state = code == null ? state.copyWith(clearMuscle: true) : state.copyWith(muscleCode: code);

  void setEquipment(String? code) => state = code == null ? state.copyWith(clearEquipment: true) : state.copyWith(equipmentCode: code);

  void setDifficulty(int? value) => state = value == null ? state.copyWith(clearDifficulty: true) : state.copyWith(difficulty: value);

  void toggleFavoritesOnly() => state = state.copyWith(onlyFavorites: !state.onlyFavorites);

  void clearAll() => state = const ExerciseFilter();
}

final profileDaoProvider = Provider<ProfileDao>((ref) => ProfileDao(ref.watch(appDatabaseProvider)));

/// The user's profile, reloaded after every edit.
final profileProvider = FutureProvider<Profile>((ref) => ref.watch(profileDaoProvider).load());

/// Daily calorie and macro targets computed from that profile.
final targetsProvider = FutureProvider<Targets>((ref) async {
  final profile = await ref.watch(profileProvider.future);
  return computeTargets(profile);
});

/// Saves the profile and refreshes both the profile and the targets.
class ProfileController {
  ProfileController(this._ref);
  final Ref _ref;

  Future<void> save(Profile profile) async {
    await _ref.read(profileDaoProvider).save(profile);
    _ref.invalidate(profileProvider);
  }
}

final profileControllerProvider = Provider<ProfileController>((ref) => ProfileController(ref));

/// Other exercises that train the same primary muscle, used by the detail
/// screen for the alternatives row.
final exerciseAlternativesProvider = FutureProvider.family<List<Exercise>, String>((ref, id) async {
  final db = ref.watch(appDatabaseProvider);
  final rows = await db.db.rawQuery('''
    SELECT e.* FROM exercises e
    WHERE e.primary_muscle_code = (SELECT primary_muscle_code FROM exercises WHERE id = ?)
      AND e.id != ? AND e.deleted_at IS NULL
    ORDER BY e.difficulty, e.name_ar
    LIMIT 6
  ''', [id, id]);
  return rows.map(Exercise.fromMap).toList();
});
