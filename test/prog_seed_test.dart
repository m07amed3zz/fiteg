import 'dart:io';
import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/session_dao.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  test('program seeds and orders', () async {
    final dir = await Directory.systemTemp.createTemp('pg');
    final db = await AppDatabase.openWith(databaseFactoryFfi, path: '${dir.path}/p.db');
    final days = await db.db.rawQuery('SELECT id, name, day_index FROM program_days ORDER BY day_index');
    for (final d in days) {
      final rows = await db.db.rawQuery('''
        SELECT e.name_ar, e.primary_muscle_code, e.mechanic, pe.target_sets, pe.reps_min, pe.reps_max
        FROM program_exercises pe JOIN exercises e ON e.id = pe.exercise_id
        WHERE pe.program_day_id = ? ORDER BY pe.order_index''', [d['id']]);
      print('== ${d['name']} (${rows.length})');
      for (final r in rows) {
        print('   ${r['name_ar']} | ${r['primary_muscle_code']} | ${r['mechanic']} | ${r['target_sets']}x${r['reps_min']}-${r['reps_max']}');
      }
    }
    // What a started session looks like after the ordering rule.
    final dao = SessionDao(db);
    final first = await db.db.rawQuery("SELECT id FROM program_days ORDER BY day_index LIMIT 1");
    final ids = await db.db.rawQuery('SELECT exercise_id FROM program_exercises WHERE program_day_id = ? ORDER BY order_index', [first.first['id']]);
    final ordered = await dao.orderForSession([for (final r in ids) r['exercise_id'] as String]);
    final names = <String>[];
    for (final id in ordered) {
      final n = await db.db.query('exercises', columns: ['name_ar'], where: 'id = ?', whereArgs: [id]);
      names.add(n.first['name_ar'] as String);
    }
    print('SESSION ORDER: $names');
    await dir.delete(recursive: true);
  });
}
