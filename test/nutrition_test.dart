import 'dart:io';

import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/nutrition_dao.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  var counter = 0;
  Future<AppDatabase> open() async {
    final dir = await Directory.systemTemp.createTemp('fiteg_nut');
    addTearDown(() => dir.delete(recursive: true));
    return AppDatabase.openWith(databaseFactoryFfi, path: '${dir.path}/n${counter++}.db');
  }

  test('the food catalogue is seeded', () async {
    final db = await open();
    final dao = NutritionDao(db);
    // The Egyptian library replaced the USDA table: 537 curated items.
    expect(await dao.foodCount(), greaterThan(500));
    final koshari = await dao.searchFoods('كشري', limit: 3);
    expect(koshari, isNotEmpty);
    expect(koshari.first.nameAr, contains('كشري'));
  });

  test('Arabic search finds the Egyptian dishes', () async {
    final db = await open();
    final dao = NutritionDao(db);
    final ful = await dao.searchFoods('فول');
    expect(ful, isNotEmpty);
    expect(ful.first.nameAr, contains('فول'));
  });

  test('logging a food snapshots scaled macros and totals the day', () async {
    final db = await open();
    final dao = NutritionDao(db);
    final food = (await dao.searchFoods('baladi')).first;
    await dao.logFood(foodId: food.id, grams: 150, mealSlot: 'breakfast');
    final day = await dao.day(DateTime.now());
    expect(day.entries, hasLength(1));
    expect(day.kcal, closeTo(food.kcal * 1.5, 0.01));
    expect(day.protein, closeTo(food.protein * 1.5, 0.01));

    await dao.deleteEntry(day.entries.first.id);
    final cleared = await dao.day(DateTime.now());
    expect(cleared.entries, isEmpty);
  });
}
