import 'dart:io';
import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/profile_dao.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/models/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  testWidgets('daos', (tester) async {
    print('S1');
    late AppDatabase db;
    await tester.runAsync(() async {
      final dir = await Directory.systemTemp.createTemp('t3');
      print('S2');
      db = await AppDatabase.openWith(databaseFactoryFfi, path: '${dir.path}/t.db');
      print('S3');
      final st = await SettingsDao(db).load();
      print('S4 ${st.locale}');
      await ProfileDao(db).save(Profile(gender: 'male', heightCm: 175, weightKg: 65, birthDate: DateTime(1992, 11, 1), activityLevel: 2, goal: 'bulk'));
      print('S5');
    });
    print('S6');
  });
}
