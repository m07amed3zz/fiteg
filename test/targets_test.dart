import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/profile_dao.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  test('Mifflin-St Jeor with a cut goal', () {
    final t = computeTargets(Profile(
      gender: 'male',
      heightCm: 180,
      weightKg: 80,
      birthDate: DateTime(DateTime.now().year - 30, 1, 1),
      activityLevel: 3,
      goal: 'cut',
    ));
    expect(t.bmr, closeTo(1780, 1));
    expect(t.tdee, closeTo(2759, 2));
    expect(t.kcal, closeTo(2259, 2));
    expect(t.proteinG, closeTo(160, 1));
    expect(t.fatG, closeTo(62.75, 1));
    expect(t.carbsG, closeTo(263.6, 1));
  });

  test('bulk adds 300 and maintains keeps TDEE', () {
    final base = Profile(
      heightCm: 175,
      weightKg: 70,
      birthDate: DateTime(DateTime.now().year - 25, 6, 1),
      activityLevel: 2,
      goal: 'maintain',
    );
    final maintain = computeTargets(base);
    final bulk = computeTargets(base.copyWith(goal: 'bulk'));
    expect(bulk.kcal, closeTo(maintain.kcal + 300, 1));
    expect(maintain.kcal, closeTo(maintain.tdee, 1));
  });

  test('a new profile starts on the bulk goal', () {
    expect(const Profile().goal, 'bulk');
    final t = computeTargets(const Profile());
    expect(t.kcal, Targets.fallback.kcal);
  });

  test('incomplete profile falls back to the default target', () {
    final t = computeTargets(const Profile());
    expect(t.kcal, Targets.fallback.kcal);
  });

  test('profile round-trips through the database and writes a target row', () async {
    final db = await AppDatabase.openWith(databaseFactoryFfi);
    final dao = ProfileDao(db);
    await dao.save(Profile(
      displayName: 'مستخدم',
      gender: 'male',
      heightCm: 178,
      weightKg: 82,
      birthDate: DateTime(1992, 11, 1),
      activityLevel: 3,
      goal: 'cut',
    ));
    final loaded = await dao.load();
    expect(loaded.weightKg, 82);
    expect(loaded.heightCm, 178);
    expect(loaded.goal, 'cut');
    expect(loaded.age, greaterThan(30));
    final rows = await db.db.query('nutrition_targets');
    expect(rows, isNotEmpty);
    expect((rows.first['kcal'] as num).toDouble(), closeTo(computeTargets(loaded).kcal, 1));
    await db.close();
  });
}
