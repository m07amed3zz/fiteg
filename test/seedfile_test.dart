import 'dart:io';
import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/nutrition_dao.dart';
import 'package:fiteg/core/db/dao/profile_dao.dart';
import 'package:fiteg/core/db/dao/session_dao.dart';
import 'package:fiteg/core/models/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  test('build seed db', () async {
    final f = File('/tmp/shots_seed.db');
    if (f.existsSync()) f.deleteSync();
    final db = await AppDatabase.openWith(databaseFactoryFfi, path: f.path);
    await ProfileDao(db).save(Profile(gender: 'male', heightCm: 178, weightKg: 82, birthDate: DateTime(1992, 11, 1), activityLevel: 3, goal: 'bulk'));
    final nd = NutritionDao(db);
    for (final q in ['فول مدمس', 'عيش بلدي', 'أرز أبيض مسلوق', 'دجاج مشوي']) {
      final x = (await nd.searchFoods(q, limit: 1)).first;
      await nd.logFood(foodId: x.id, grams: 150, mealSlot: q == 'فول مدمس' || q == 'عيش بلدي' ? 'breakfast' : 'lunch');
    }
    final sd = SessionDao(db);
    final id = await sd.startSession(name: 'يوم الدفع', exerciseIds: ['ex_machine_chest_press', 'ex_pec_deck_fly', 'ex_machine_shoulder_press']);
    final s = await sd.session(id);
    await sd.logSet(sessionExerciseId: s!.exercises[0].id, sessionId: id, weightKg: 60, reps: 10);
    await sd.logSet(sessionExerciseId: s.exercises[0].id, sessionId: id, weightKg: 65, reps: 8);
    print('SEEDED ${f.lengthSync()}');
    await db.close();
  });
}
