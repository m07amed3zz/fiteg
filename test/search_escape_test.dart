import 'dart:io';

import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/exercise_dao.dart';
import 'package:fiteg/core/db/dao/nutrition_dao.dart';
import 'package:fiteg/core/models/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  test('LIKE wildcards in a query match the character, not everything', () async {
    final dir = await Directory.systemTemp.createTemp('esc');
    final db = await AppDatabase.openWith(databaseFactoryFfi, path: '${dir.path}/e.db');
    final food = NutritionDao(db);
    final exercises = ExerciseDao(db);

    final all = await food.searchFoods('', limit: 2000);
    expect(all.length, greaterThan(100));

    // A literal % only matches names that really contain one, and _ matches
    // nothing here — before the escape both returned the whole catalogue.
    // USDA names carry a real percent sign ("2% milkfat"), so the count is
    // not small any more; what must hold is that every hit really contains one.
    final percent = await food.searchFoods('%', limit: 500);
    expect(percent, isNotEmpty);
    expect(percent.every((f) => f.nameAr.contains('%') || f.nameEn.contains('%')), isTrue);
    expect(await food.searchFoods('_', limit: 500), isEmpty);
    expect(await food.searchFoods('%فول%', limit: 50), isEmpty);

    final allEx = await exercises.search(const ExerciseFilter());
    expect(allEx.length, greaterThan(100));
    expect((await exercises.search(const ExerciseFilter(query: '%'))).length, lessThan(5));
    expect(await exercises.search(const ExerciseFilter(query: '_')), isEmpty);

    // Ordinary searches still work.
    expect((await food.searchFoods('فول', limit: 5)), isNotEmpty);
    expect((await exercises.search(const ExerciseFilter(query: 'بنش'))), isNotEmpty);

    await dir.delete(recursive: true);
  });
}
