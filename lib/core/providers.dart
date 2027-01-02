import 'dart:async';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import 'db/app_database.dart';
import 'db/dao/exercise_dao.dart';
import 'db/dao/nutrition_dao.dart';
import 'db/dao/profile_dao.dart';
import 'db/dao/program_dao.dart';
import 'db/dao/session_dao.dart';
import 'db/dao/activity_dao.dart';
import 'health/health_service.dart';
import 'notifications.dart';
import 'db/dao/sleep_dao.dart';
import 'db/dao/settings_dao.dart';
import '../features/exercises/library_scope.dart';
import 'models/models.dart';
import 'settings/settings_controller.dart';
import 'db/dao/water_dao.dart';
import 'plan/onboarding.dart';
import 'sync/sync_dao.dart';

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

/// Writes any part of the questionnaire answers he changes after the first
/// run, so the plan and the warnings follow it without asking again.
final onboardingPatchWriterProvider = Provider<Future<void> Function(Map<String, Object?>)>((ref) {
  return (patch) async {
    final db = ref.watch(appDatabaseProvider);
    final rows = await db.db.query('app_settings', where: 'key = ?', whereArgs: ['onboarding'], limit: 1);
    Map<String, Object?> answers = <String, Object?>{};
    if (rows.isNotEmpty) {
      try {
        final raw = rows.first['value'] as String?;
        if (raw != null && raw.isNotEmpty) {
          answers = Map<String, Object?>.from(jsonDecode(raw) as Map);
        }
      } catch (_) {
        // An unreadable sheet is replaced rather than failing the save.
      }
    }
    answers.addAll(patch);
    await db.db.insert(
      'app_settings',
      {'key': 'onboarding', 'value': jsonEncode(answers), 'updated_at': DateTime.now().millisecondsSinceEpoch},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    ref.invalidate(onboardingProvider);
  };
});

/// Writes the injuries he keeps in the questionnaire answers, so the plan and
/// the warnings follow it without asking the first-run questions again.
final onboardingInjuriesWriterProvider = Provider<Future<void> Function(Set<String>)>((ref) {
  return (codes) async {
    final db = ref.watch(appDatabaseProvider);
    final rows = await db.db.query('app_settings', where: 'key = ?', whereArgs: ['onboarding'], limit: 1);
    Map<String, Object?> answers = <String, Object?>{};
    if (rows.isNotEmpty) {
      try {
        final raw = rows.first['value'] as String?;
        if (raw != null && raw.isNotEmpty) {
          answers = Map<String, Object?>.from(jsonDecode(raw) as Map);
        }
      } catch (_) {
        // An unreadable sheet is replaced rather than failing the save.
      }
    }
    answers['injuries'] = codes.toList();
    await db.db.insert(
      'app_settings',
      {'key': 'onboarding', 'value': jsonEncode(answers), 'updated_at': DateTime.now().millisecondsSinceEpoch},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    ref.invalidate(onboardingProvider);
  };
});

/// A profile the account sent that this phone has not accepted yet. The
/// first-run screen offers to restore it, edit it, or skip it, so nothing is
/// re-typed and nothing is applied behind his back.
final pendingProfileProvider = FutureProvider<Map<String, Object?>?>((ref) async {
  final doc = await SyncDao(ref.watch(appDatabaseProvider)).pendingProfile();
  if (doc == null) return null;
  return <String, Object?>{'data': doc.data, 'updated_at': doc.updatedAt};
});

/// True when the questions were skipped on purpose, so the shell stops asking.
final onboardingSkippedProvider = FutureProvider<bool>((ref) async {
  final raw = await ref.watch(settingsDaoProvider).get('onboarding_skipped');
  return raw == '1';
});

/// Which first-run step the shell is on. `auto` follows what is stored; `edit`
/// means he chose «تعديل البيانات» on the restore screen, so the questions open
/// with his saved answers in the fields.
enum FirstRunStep { auto, editProfile }

class FirstRunStepController extends Notifier<FirstRunStep> {
  @override
  FirstRunStep build() => FirstRunStep.auto;

  void edit() => state = FirstRunStep.editProfile;

  void done() => state = FirstRunStep.auto;
}

final firstRunStepProvider = NotifierProvider<FirstRunStepController, FirstRunStep>(FirstRunStepController.new);

/// The answers the questions open with when he chose «تعديل البيانات»: the
/// restored profile, handed over directly so the fields are filled on the
/// first frame instead of after a reload.
class OnboardingEditSeed extends Notifier<OnboardingAnswers?> {
  @override
  OnboardingAnswers? build() => null;

  void seed(OnboardingAnswers? answers) => state = answers;
}

final onboardingEditSeedProvider = NotifierProvider<OnboardingEditSeed, OnboardingAnswers?>(OnboardingEditSeed.new);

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

  /// Adds a glass and sets the new count straight away. Reloading it from the
  /// database instead would blank the count for a frame, and the card would
  /// flash 0.00 L and a disabled minus between two taps.
  Future<void> addGlass() async {
    final current = state.value ?? (await ref.read(waterDaoProvider).today() / 250).round();
    await ref.read(waterDaoProvider).add(250);
    state = AsyncData(current + 1);
  }

  /// Takes one glass back. The log never goes below zero, so the count on the
  /// card can always be undone without leaving a negative day.
  Future<void> removeGlass() async {
    final current = state.value ?? (await ref.read(waterDaoProvider).today() / 250).round();
    if (current <= 0) return;
    await ref.read(waterDaoProvider).add(-250);
    state = AsyncData(current - 1);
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

/// Notification preferences: which alerts are allowed and the sleep window in
/// which the app stays silent. One row of settings, loaded once.
class NotifPrefs {
  const NotifPrefs({
    this.rest = true,
    this.water = false,
    this.quiet = true,
    this.quietFrom = 23 * 60,
    this.quietTo = 7 * 60,
    this.waterTimes = const <int>[22 * 60],
  });

  final bool rest;
  final bool water;
  final bool quiet;
  final int quietFrom; // minutes since midnight
  final int quietTo;

  /// The hours the water nudges go out on, in minutes since midnight. He can
  /// pick several in a day, so this is a list and not one time.
  final List<int> waterTimes;

  /// The first hour he picked, for the places with room for only one time.
  int get waterTime => waterTimes.isEmpty ? 22 * 60 : waterTimes.first;

  NotifPrefs copyWith({bool? rest, bool? water, bool? quiet, int? quietFrom, int? quietTo, List<int>? waterTimes}) => NotifPrefs(
        rest: rest ?? this.rest,
        water: water ?? this.water,
        quiet: quiet ?? this.quiet,
        quietFrom: quietFrom ?? this.quietFrom,
        quietTo: quietTo ?? this.quietTo,
        waterTimes: waterTimes ?? this.waterTimes,
      );

  /// True when [minutes] (since midnight) falls inside the sleep window. The
  /// window wraps midnight, so 23:00 → 07:00 covers the late night and the
  /// early morning.
  bool quietAt(int minutes) {
    if (!quiet) return false;
    if (quietFrom == quietTo) return false;
    if (quietFrom < quietTo) return minutes >= quietFrom && minutes < quietTo;
    return minutes >= quietFrom || minutes < quietTo;
  }
}

final notifPrefsProvider = AsyncNotifierProvider<NotifPrefsNotifier, NotifPrefs>(NotifPrefsNotifier.new);

/// What the phone itself says about this app's reminders: the permission, the
/// exact-alarm grant, the channel and how many reminders the system is really
/// holding. Read from the system, not inferred from the switches.
final notificationHealthProvider = FutureProvider<NotificationHealth>((ref) => NotificationService.instance.health());

class NotifPrefsNotifier extends AsyncNotifier<NotifPrefs> {
  static const String kRest = 'notif_rest';
  static const String kWater = 'water_reminder';
  static const String kQuiet = 'notif_quiet';
  static const String kFrom = 'notif_quiet_from';
  static const String kTo = 'notif_quiet_to';
  static const String kWaterTime = 'notif_water_time';
  static const String kWaterTimes = 'notif_water_times';

  @override
  Future<NotifPrefs> build() async {
    final dao = ref.watch(settingsDaoProvider);
    final rest = await dao.get(kRest);
    final water = await dao.get(kWater);
    final quiet = await dao.get(kQuiet);
    final from = await dao.get(kFrom);
    final to = await dao.get(kTo);
    final waterTimes = await dao.get(kWaterTimes);
    final waterTime = await dao.get(kWaterTime);
    // A phone that saved one time before this change keeps it as the first of
    // several, so nothing he already set is thrown away.
    final picked = <int>[];
    if (waterTimes != null) {
      for (final part in waterTimes.split(',')) {
        final m = int.tryParse(part.trim());
        if (m != null) picked.add(m);
      }
    }
    if (picked.isEmpty) {
      final single = int.tryParse(waterTime ?? '');
      if (single != null) picked.add(single);
    }
    final prefs = NotifPrefs(
      rest: rest != '0',
      water: water == '1',
      quiet: quiet != '0',
      quietFrom: int.tryParse(from ?? '') ?? 23 * 60,
      quietTo: int.tryParse(to ?? '') ?? 7 * 60,
      waterTimes: picked.isEmpty ? const <int>[22 * 60] : (picked..sort()),
    );
    // Every launch puts the reminders back on the system's books. A reboot, a
    // system cleanup or an update can empty the schedule while these settings
    // still read "on" - which is exactly how a phone ends up with nine times
    // ticked and no notification at all.
    if (prefs.water) {
      unawaited(_applyWater(prefs));
    }
    return prefs;
  }

  Future<void> _write(NotifPrefs next) async {
    final dao = ref.read(settingsDaoProvider);
    await dao.save(kRest, next.rest ? '1' : '0');
    await dao.save(kWater, next.water ? '1' : '0');
    await dao.save(kQuiet, next.quiet ? '1' : '0');
    await dao.save(kFrom, '${next.quietFrom}');
    await dao.save(kTo, '${next.quietTo}');
    await dao.save(kWaterTimes, next.waterTimes.join(','));
    await dao.save(kWaterTime, '${next.waterTime}');
    state = AsyncData(next);
    await _applyWater(next);
  }

  /// The water nudge is a real system notification: turning it on schedules it
  /// for the chosen time, turning it off cancels it, and moving either the time
  /// or the sleep window reschedules it so the window is honoured.
  Future<void> _applyWater(NotifPrefs prefs) async {
    final service = NotificationService.instance;
    try {
    await service.cancelWater();
    if (!prefs.water) return;
    for (final minutes in prefs.waterTimes) {
      await service.scheduleWaterDaily(
        minutes,
        id: 1002 + ((minutes ~/ 60) % 24),
        title: 'المية ناقصة النهاردة',
        body: 'لسه فاضل شرب مية قبل ما اليوم يخلص.',
        quietFrom: prefs.quiet ? prefs.quietFrom : null,
        quietTo: prefs.quiet ? prefs.quietTo : null,
      );
    }
    } catch (_) {
      // A phone that refuses notifications must not break the settings write.
    }
  }

  /// Puts the reminders back on the system's books without changing a single
  /// setting: what the status card's button runs.
  Future<void> reschedule() => _applyWater(_now);

  NotifPrefs get _now => state.asData?.value ?? const NotifPrefs();

  Future<void> setRest(bool on) => _write(_now.copyWith(rest: on));
  Future<void> setWater(bool on) => _write(_now.copyWith(water: on));
  /// Ticking an hour adds it to the day's nudges; unticking takes it out. The
  /// last one stays, so the switch on never means nothing is scheduled.
  Future<void> toggleWaterHour(int minutes) {
    final now = _now.waterTimes;
    final next = <int>[...now];
    if (next.contains(minutes)) {
      if (next.length == 1) return Future<void>.value();
      next.remove(minutes);
    } else {
      next.add(minutes);
    }
    next.sort();
    return _write(_now.copyWith(waterTimes: next));
  }
  Future<void> setQuiet(bool on) => _write(_now.copyWith(quiet: on));
  Future<void> setQuietFrom(int minutes) => _write(_now.copyWith(quietFrom: minutes));
  Future<void> setQuietTo(int minutes) => _write(_now.copyWith(quietTo: minutes));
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

/// What he lifted the last times he did this exercise, newest first.
final exerciseWeightHistoryProvider = FutureProvider.family<List<ExerciseWeightEntry>, String>(
  (ref, String exerciseId) => SessionDao(ref.watch(appDatabaseProvider)).weightHistory(exerciseId),
);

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
