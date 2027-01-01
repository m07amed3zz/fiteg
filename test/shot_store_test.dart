// The store listing: the key screens in both themes, on an account that has
// been used for a few days, so the numbers are real ones instead of zeros.
//
//   flutter test test/shot_store_test.dart --update-goldens
import 'dart:convert';

import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/activity_dao.dart';
import 'package:fiteg/core/db/dao/nutrition_dao.dart';
import 'package:fiteg/core/db/dao/profile_dao.dart';
import 'package:fiteg/core/db/dao/session_dao.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/db/dao/sleep_dao.dart';
import 'package:fiteg/core/db/dao/water_dao.dart';
import 'package:fiteg/core/models/models.dart';
import 'package:fiteg/core/motion_flag.dart';
import 'package:fiteg/core/plan/onboarding.dart';
import 'package:fiteg/core/providers.dart';
import 'package:fiteg/core/theme/app_theme.dart';
import 'package:fiteg/features/account/account_screen.dart';
import 'package:fiteg/features/common/app_background.dart';
import 'package:fiteg/features/exercises/exercise_detail_screen.dart';
import 'package:fiteg/features/exercises/exercise_list_screen.dart';
import 'package:fiteg/features/home/home_screen.dart';
import 'package:fiteg/features/onboarding/onboarding_screen.dart' show kOnboardingKey;
import 'package:fiteg/features/programs/programs_screen.dart';
import 'package:fiteg/features/progress/progress_screen.dart';
import 'package:fiteg/features/sessions/session_screen.dart';
import 'package:fiteg/features/settings/notifications_screen.dart';
import 'package:fiteg/l10n/app_localizations.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _loadFonts() async {
  final FontLoader arabic = FontLoader('NotoSansArabic');
  for (final String weight in <String>['Regular', 'Medium', 'SemiBold', 'Bold']) {
    arabic.addFont(rootBundle.load('assets/fonts/NotoSansArabic-$weight.ttf'));
  }
  await arabic.load();
  final FontLoader latin = FontLoader('Roboto');
  latin.addFont(rootBundle.load('packages/forui/assets/fonts/inter/Inter.ttf'));
  await latin.load();
  final FontLoader material = FontLoader('MaterialIcons');
  material.addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await material.load();
  for (final int w in <int>[100, 200, 300, 400, 500, 600]) {
    final FontLoader lucide = FontLoader('packages/lucide_icons_flutter/Lucide$w');
    lucide.addFont(rootBundle.load('packages/lucide_icons_flutter/assets/build_font/LucideVariable-w$w.ttf'));
    await lucide.load();
  }
  final FontLoader lucideBase = FontLoader('packages/lucide_icons_flutter/Lucide');
  lucideBase.addFont(rootBundle.load('packages/lucide_icons_flutter/assets/lucide.ttf'));
  await lucideBase.load();
  final FontLoader emoji = FontLoader('FitEGEmoji');
  emoji.addFont(rootBundle.load('assets/fonts/FitEGEmoji.ttf'));
  await emoji.load();
}

String _key(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// A phone that has been used for a few days: a profile, a logged day of food
/// and water, three finished sessions, three nights of sleep, three days of
/// walking, and one session still open so the session screen has something to
/// show. Returns the open session's id.
Future<String> _seed(AppDatabase db) async {
  final now = DateTime.now();
  await SettingsDao(db).save('signed_in', '1');
  await SettingsDao(db).save(
    kOnboardingKey,
    json.encode(const OnboardingAnswers(
      goal: Goal.cut,
      daysPerWeek: 4,
      experience: 2,
      equipment: 'gym',
      sessionMinutes: 60,
      heightCm: 178,
      weightKg: 82,
      age: 34,
      completed: true,
    ).toJson()),
  );
  await ProfileDao(db).save(Profile(
    gender: 'male',
    heightCm: 178,
    weightKg: 82,
    birthDate: DateTime(now.year - 34, now.month, now.day),
    activityLevel: 3,
    goal: 'cut',
  ));

  // Food: four entries across the day, from the real catalogue.
  final nutrition = NutritionDao(db);
  final foods = await nutrition.searchFoods('', limit: 8);
  final slots = <String>['breakfast', 'breakfast', 'lunch', 'dinner'];
  final grams = <double>[120, 250, 180, 150];
  for (var i = 0; i < slots.length && i < foods.length; i++) {
    await nutrition.logFood(foodId: foods[i].id, grams: grams[i], mealSlot: slots[i], at: now);
  }
  await WaterDao(db).add(1750.0);

  // Three finished sessions, so the week has volume behind it.
  final exercises = await db.db.query('exercises', columns: <String>['id'], orderBy: 'id', limit: 3);
  final ids = <String>[for (final row in exercises) row['id'] as String];
  final sessions = SessionDao(db);
  final names = <String>['يوم الدفع', 'يوم السحب', 'يوم الأرجل'];
  final weights = <double>[60, 70, 80];
  for (var d = 0; d < 3; d++) {
    final id = await sessions.startSession(name: names[d], exerciseIds: ids);
    final view = await sessions.session(id);
    for (final exercise in view!.exercises) {
      for (var s = 0; s < 3; s++) {
        await sessions.logSet(
          sessionExerciseId: exercise.id,
          sessionId: id,
          weightKg: weights[d] + s * 5,
          reps: 12 - s,
        );
      }
    }
    await sessions.finish(id);
  }

  // Three nights of sleep with stages, and three days of walking.
  final sleep = SleepDao(db);
  for (var d = 1; d <= 3; d++) {
    final morning = DateTime(now.year, now.month, now.day).subtract(Duration(days: d));
    await sleep.save(SleepNight(
      dateKey: _key(morning),
      bedtime: DateTime(morning.year, morning.month, morning.day - 1, 23, 20),
      wakeTime: DateTime(morning.year, morning.month, morning.day, 7, 5),
      deepMin: 92 - d * 6,
      lightMin: 236 + d * 4,
      remMin: 78 - d * 3,
      awakeMin: 14,
      inBedMin: 468,
      efficiency: 88,
      source: 'health',
    ));
  }
  final activity = ActivityDao(db);
  for (var d = 0; d <= 2; d++) {
    final day = DateTime(now.year, now.month, now.day).subtract(Duration(days: d));
    await activity.saveDay(ActivityDay(
      dateKey: _key(day),
      steps: 8420 - d * 640,
      distanceM: 6300 - d * 480,
      activeMin: 47 - d * 5,
      kcal: 320 - d * 24,
      source: 'health',
    ));
  }

  // The session that stays open: what the session screen is captured on.
  final live = await sessions.startSession(name: 'جلسة الظهر', exerciseIds: ids);
  final liveView = await sessions.session(live);
  final first = liveView!.exercises.first;
  for (var s = 0; s < 2; s++) {
    await sessions.logSet(sessionExerciseId: first.id, sessionId: live, weightKg: 62.5, reps: 10);
  }
  return live;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  setUpAll(_loadFonts);

  // The screenshot harness shows the still poster, never a video frame.
  MotionFlag.freeze = true;

  final Map<String, Widget Function(String sessionId)> screens = <String, Widget Function(String)>{
    'home': (_) => const HomeScreen(),
    'exercise_list': (_) => const ExerciseListScreen(),
    'exercise_detail': (_) => const ExerciseDetailScreen(exerciseId: 'ex_lat_pulldown'),
    'programs': (_) => const ProgramsScreen(),
    'progress': (_) => const ProgressScreen(),
    'notifications': (_) => const NotificationsScreen(),
    'profile': (_) => const AccountScreen(),
    'session': (id) => SessionScreen(sessionId: id),
  };

  for (final String themeName in <String>['dark', 'light']) {
    for (final MapEntry<String, Widget Function(String)> entry in screens.entries) {
      testWidgets('store ${entry.key} $themeName', timeout: const Timeout(Duration(seconds: 120)), (WidgetTester tester) async {
        late AppDatabase db;
        late AppSettings settings;
        late String sessionId;
        tester.view.physicalSize = const Size(720, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        await tester.runAsync(() async {
          db = await AppDatabase.openWith(databaseFactoryFfi);
          sessionId = await _seed(db);
          settings = await SettingsDao(db).load();
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              initialSettingsProvider.overrideWithValue(settings),
            ],
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              locale: const Locale('ar'),
              supportedLocales: L.supportedLocales,
              localizationsDelegates: L.localizationsDelegates,
              theme: themeName == 'dark' ? AppTheme.dark() : AppTheme.light(),
              // Every tab screen is transparent and sits on the shell's
              // backdrop; captured on its own the cards paint on black and the
              // light theme looks broken.
              home: AppBackground(scene: true, child: entry.value(sessionId)),
            ),
          ),
        );
        // Decode the backdrop before the capture: an asset that has not finished
        // decoding paints nothing and reads as an empty gradient.
        await tester.runAsync(() async {
          await precacheImage(
            const AssetImage(AppBackground.heroAsset),
            tester.element(find.byType(MaterialApp)),
          );
        });
        await tester.pump();
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1500)));
        for (int i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 120));
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
        }
        await tester.pump(const Duration(milliseconds: 400));
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('shots/store_${entry.key}_$themeName.png'),
        );
        await tester.runAsync(db.close);
      });
    }
  }
}
