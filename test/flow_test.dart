import 'dart:io';

import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/nutrition_dao.dart';
import 'package:fiteg/core/db/dao/profile_dao.dart';
import 'package:fiteg/core/db/dao/session_dao.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/models/models.dart';
import 'package:fiteg/core/plan/onboarding.dart';
import 'package:fiteg/core/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  test('a finished session moves the plan on, and food reaches the totals', () async {
    final dir = await Directory.systemTemp.createTemp('flow');
    final db = await AppDatabase.openWith(databaseFactoryFfi, path: '${dir.path}/f.db');
    await SettingsDao(db).load();
    await ProfileDao(db).save(Profile(
      gender: 'male',
      heightCm: 178,
      weightKg: 82,
      birthDate: DateTime(1992, 11, 1),
      activityLevel: 3,
      goal: 'bulk',
    ));
    final answers = const OnboardingAnswers(completed: true, daysPerWeek: 5);
    await db.db.insert('app_settings', {
      'key': 'onboarding',
      'value': '{"goal":"bulk","daysPerWeek":5,"experience":2,"equipment":"gym","injuries":[],"sessionMinutes":60,"completed":true}',
      'updated_at': DateTime.now().millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);

    final container = ProviderContainer(overrides: [appDatabaseProvider.overrideWithValue(db)]);
    addTearDown(container.dispose);

    // The first session of the order.
    expect((await container.read(nextSessionProvider.future)).name, answers.sessionOrder.first);
    expect((await container.read(nextSessionProvider.future)).last, isNull);

    // Train it: two exercises, two sets each, then finish.
    final dao = SessionDao(db);
    final rows = await db.db.query('exercises', where: "slug IN ('barbell_bench_press','machine_shoulder_press')", limit: 2);
    final id = await dao.startSession(name: answers.sessionOrder.first, exerciseIds: rows.map((r) => r['id'] as String).toList());
    final view = await dao.session(id);
    for (final ex in view!.exercises) {
      await dao.logSet(sessionExerciseId: ex.id, sessionId: id, weightKg: 60, reps: 10);
      await dao.logSet(sessionExerciseId: ex.id, sessionId: id, weightKg: 65, reps: 8);
    }
    final summary = await dao.finish(id);
    expect(summary.session.totalSets, 4);
    expect(summary.session.volume, greaterThan(0));

    container.invalidate(recentSessionsProvider);
    container.invalidate(nextSessionProvider);
    final next = await container.read(nextSessionProvider.future);
    expect(next.last, answers.sessionOrder.first);
    expect(next.name, answers.sessionOrder[1], reason: 'the plan moves to the next session in order');

    // Food lands in today's totals.
    final nutrition = NutritionDao(db);
    final before = await container.read(todayNutritionProvider.future);
    final food = (await nutrition.searchFoods('فول مدمس', limit: 1)).first;
    await nutrition.logFood(foodId: food.id, grams: 250, mealSlot: 'breakfast');
    container.invalidate(todayNutritionProvider);
    final after = await container.read(todayNutritionProvider.future);
    expect(after.kcal, greaterThan(before.kcal));

    // And the progress chart has the session in it.
    final volume = await dao.volumeByDay(7);
    expect(volume.values.fold<double>(0, (a, b) => a + b), greaterThan(0));

    await dir.delete(recursive: true);
  });
}
