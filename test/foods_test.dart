import 'dart:io';
import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/nutrition_dao.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  test('food library and ranking', () async {
    final dir = await Directory.systemTemp.createTemp('fd');
    final db = await AppDatabase.openWith(databaseFactoryFfi, path: '${dir.path}/f.db');
    final counts = await db.db.rawQuery('''
      SELECT (SELECT COUNT(*) FROM foods) f, (SELECT COUNT(*) FROM food_categories) c,
             (SELECT COUNT(*) FROM foods WHERE is_estimated=1) e, (SELECT COUNT(*) FROM food_servings) s''');
    print('COUNTS $counts');
    final dao = NutritionDao(db);
    for (final q in ['فول', 'طعمية', 'كشري', 'فراخ', 'عيش', 'جبن', 'بيض', 'لبن', 'رز', 'سمك']) {
      final r = await dao.searchFoods(q, limit: 5);
      print('SEARCH $q -> ${r.map((f) => f.nameAr).toList()}');
    }
    await dir.delete(recursive: true);
  });
}
