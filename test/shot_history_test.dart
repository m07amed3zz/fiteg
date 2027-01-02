// The history page with a real week on it: water, meals, a session, a weight
// change and a goal change.
//
//   flutter test test/shot_history_test.dart --update-goldens
import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/nutrition_dao.dart';
import 'package:fiteg/core/db/dao/profile_dao.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/models/models.dart';
import 'package:fiteg/core/motion_flag.dart';
import 'package:fiteg/core/providers.dart';
import 'package:fiteg/core/theme/app_theme.dart';
import 'package:fiteg/features/exercises/exercise_detail_screen.dart';
import 'package:fiteg/features/progress/history_screen.dart';
import 'package:fiteg/l10n/app_localizations.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart' show ConflictAlgorithm;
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
  final FontLoader lucideBase = FontLoader('packages/lucide_icons_flutter/Lucide');
  lucideBase.addFont(rootBundle.load('packages/lucide_icons_flutter/assets/lucide.ttf'));
  await lucideBase.load();
  final FontLoader emoji = FontLoader('FitEGEmoji');
  emoji.addFont(rootBundle.load('assets/fonts/FitEGEmoji.ttf'));
  await emoji.load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  setUpAll(_loadFonts);

  MotionFlag.freeze = true;

  testWidgets('the history page, a week in', (WidgetTester tester) async {
    late AppDatabase db;
    late AppSettings settings;
    tester.view.physicalSize = const Size(780, 1900);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.runAsync(() async {
      db = await AppDatabase.openWith(databaseFactoryFfi);
      settings = await SettingsDao(db).load();
      final ProfileDao profiles = ProfileDao(db);
      // Two saves, so the weight and the goal each leave a dated change.
      await profiles.save(Profile(birthDate: DateTime(1992, 11, 1), heightCm: 178, weightKg: 84, activityLevel: 3, goal: 'cut'));
      await profiles.save(Profile(birthDate: DateTime(1992, 11, 1), heightCm: 178, weightKg: 82, activityLevel: 3, goal: 'bulk'));

      final NutritionDao nutrition = NutritionDao(db);
      final foods = await nutrition.searchFoods('', limit: 3);
      for (int back = 0; back < 6; back++) {
        final DateTime day = DateTime.now().subtract(Duration(days: back));
        await nutrition.logFood(foodId: foods[back % foods.length].id, grams: 180 + back * 20, mealSlot: 'breakfast');
        await db.db.insert('water_logs', <String, Object?>{
          'date_key': '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}',
          'amount_ml': 1500.0 + back * 250,
          'updated_at': day.millisecondsSinceEpoch,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
        await db.db.insert('weight_logs', <String, Object?>{
          'id': 'w$back',
          'measured_at': day.millisecondsSinceEpoch,
          'weight_kg': 82.0 + back * 0.4,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await db.db.insert('sessions', <String, Object?>{
        'id': 's1',
        'name': 'Push',
        'started_at': DateTime.now().subtract(const Duration(days: 1)).millisecondsSinceEpoch,
        'ended_at': DateTime.now().subtract(const Duration(days: 1)).millisecondsSinceEpoch,
        'status': 'done',
        'total_volume_kg': 4200.0,
        'total_sets': 16,
        'total_reps': 160,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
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
          theme: AppTheme.dark(),
          home: const HistoryScreen(),
        ),
      ),
    );
    await tester.runAsync(() async {
      await precacheImage(
        const AssetImage('assets/bg/hero.jpg'),
        tester.element(find.byType(MaterialApp)),
      );
    });
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 800)));
    for (int i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    }
    await tester.pump(const Duration(milliseconds: 300));

    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/history.png'));
    await tester.runAsync(db.close);
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('an exercise page with the weights he lifted before', (WidgetTester tester) async {
    late AppDatabase db;
    late AppSettings settings;
    late String exerciseId;
    tester.view.physicalSize = const Size(780, 2000);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.runAsync(() async {
      db = await AppDatabase.openWith(databaseFactoryFfi);
      settings = await SettingsDao(db).load();
      final List<Map<String, Object?>> rows = await db.db.rawQuery(
        "SELECT id FROM exercises WHERE slug LIKE '%bench%' OR name_en LIKE '%Bench%' LIMIT 1",
      );
      exerciseId = (rows.isEmpty ? (await db.db.rawQuery('SELECT id FROM exercises LIMIT 1')).first : rows.first)['id']! as String;
      for (final (int days, List<(double, int)> sets) in <(int, List<(double, int)>)>[
        (12, <(double, int)>[(50, 10), (50, 9), (50, 8)]),
        (6, <(double, int)>[(57.5, 9), (57.5, 8)]),
        (2, <(double, int)>[(60, 8), (60, 8), (60, 7)]),
      ]) {
        final DateTime at = DateTime.now().subtract(Duration(days: days));
        final String sid = 's$days';
        await db.db.insert('sessions', <String, Object?>{
          'id': sid,
          'started_at': at.millisecondsSinceEpoch,
          'status': 'done',
          'total_sets': sets.length,
          'total_volume_kg': sets.fold<double>(0, (double a, (double, int) s) => a + s.$1 * s.$2),
          'total_reps': sets.fold<int>(0, (int a, (double, int) s) => a + s.$2),
          'updated_at': at.millisecondsSinceEpoch,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
        await db.db.insert('session_exercises', <String, Object?>{
          'id': '$sid-ex',
          'session_id': sid,
          'exercise_id': exerciseId,
          'order_index': 0,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
        for (int i = 0; i < sets.length; i++) {
          await db.db.insert('sets', <String, Object?>{
            'id': '$sid-set$i',
            'session_exercise_id': '$sid-ex',
            'set_index': i,
            'weight_kg': sets[i].$1,
            'reps': sets[i].$2,
            'completed_at': at.millisecondsSinceEpoch,
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }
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
          theme: AppTheme.dark(),
          home: ExerciseDetailScreen(exerciseId: exerciseId),
        ),
      ),
    );
    await tester.runAsync(() async {
      await precacheImage(
        const AssetImage('assets/bg/hero.jpg'),
        tester.element(find.byType(MaterialApp)),
      );
    });
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 800)));
    for (int i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    }
    await tester.pump(const Duration(milliseconds: 300));

    // The weights sit under the title; scroll them into view for the capture.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -320));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump(const Duration(milliseconds: 200));

    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/exercise_history.png'));
    await tester.runAsync(db.close);
  }, timeout: const Timeout(Duration(minutes: 4)));
}
