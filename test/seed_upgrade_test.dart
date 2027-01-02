// A seed bump has to land on a phone that already has his data.
//
// This is the case that failed in the field: the seed replaced seeded rows with
// INSERT OR REPLACE, which is a delete, and his program rows, sessions and
// diary entries point at those rows with ON DELETE RESTRICT. One refused delete
// rolled the whole seed back, so an installed app kept the programs it was born
// with and every later bump was a no-op.
import 'dart:io';

import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/session_dao.dart';
import 'package:fiteg/features/exercises/e3d_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  test('a seed bump replaces the program rows on a device that has his data',
      timeout: const Timeout(Duration(seconds: 180)), () async {
    final dir = await Directory.systemTemp.createTemp('fiteg_upgrade');
    addTearDown(() => dir.delete(recursive: true));
    final path = '${dir.path}/up.db';

    var db = await AppDatabase.openWith(databaseFactoryFfi, path: path);

    // His data, of the kind that points at a seeded row.
    final exercises = await db.db.query('exercises', limit: 1);
    final sessionId = await SessionDao(db).startSession(
      name: 'جلسة',
      exerciseIds: <String>[exercises.first['id'] as String],
    );
    expect(sessionId, isNotEmpty);
    final foods = await db.db.query('foods', where: 'is_custom = 0', limit: 1);
    await db.db.insert('diary_entries', {
      'id': 'de_1',
      'date_key': '2027-01-01',
      'meal_slot': 'lunch',
      'food_id': foods.first['id'],
      'qty_grams': 100,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });

    // Put the stored version back, the way an older install has it.
    await db.db.update('sync_state', {'value': '1'}, where: 'key = ?', whereArgs: ['seed_version']);
    await db.close();

    // The upgrade: open again, which is what installing a new version does.
    db = await AppDatabase.openWith(databaseFactoryFfi, path: path);

    final rows = await db.db.rawQuery(
      'SELECT e.slug AS slug FROM program_exercises pe '
      'JOIN exercises e ON e.id = pe.exercise_id '
      "WHERE pe.program_day_id = 'prog_ul_d0' ORDER BY pe.order_index",
    );
    expect(
      rows.map((r) => r['slug']).toList(),
      <String>[
        'barbell_bench_press',
        'lat_pulldown',
        'dumbbell_shoulder_press',
        'barbell_row',
        'lateral_raise',
        'triceps_pushdown',
        'cable_curl',
      ],
      reason: 'the day still carries the exercises it was seeded with',
    );

    // No program slot is left without a model of its own.
    final unmodelled = <String>[
      for (final row in rows)
        if (!kE3dExerciseIds.containsKey(row['slug'])) row['slug'] as String,
    ];
    expect(unmodelled, isEmpty, reason: 'a program row has no model: $unmodelled');

    // His own program is rebuilt on the bump too, so a swapped row reaches a
    // phone that already held the old one: same days, same row count, and no
    // row left without a model.
    final ownDays = await db.db.query('program_days',
        where: 'program_id = ?', whereArgs: ['prog_mohamed_hypertrophy']);
    expect(ownDays.length, 5, reason: 'his program lost or gained a day');
    final ownRows = await db.db.rawQuery(
      'SELECT e.slug AS slug FROM program_exercises pe '
      'JOIN program_days d ON d.id = pe.program_day_id '
      'JOIN exercises e ON e.id = pe.exercise_id '
      "WHERE d.program_id = 'prog_mohamed_hypertrophy'",
    );
    expect(ownRows.length, 35, reason: 'his program lost or gained a row');
    final ownUnmodelled = <String>[
      for (final row in ownRows)
        if (!kE3dExerciseIds.containsKey(row['slug'])) row['slug'] as String,
    ];
    expect(ownUnmodelled, isEmpty,
        reason: 'his program still has rows without a model: $ownUnmodelled');

    // The bump was recorded, so the next launch does not repeat it.
    final version = await db.db.query('sync_state', where: 'key = ?', whereArgs: ['seed_version']);
    expect(int.parse(version.first['value'] as String), greaterThan(1),
        reason: 'the bump was not recorded, so every launch repeats it');

    // And his own data survived it.
    final keptSession = await db.db.query('session_exercises', where: 'session_id = ?', whereArgs: [sessionId]);
    expect(keptSession, isNotEmpty);
    final keptEntry = await db.db.query('diary_entries', where: 'id = ?', whereArgs: ['de_1']);
    expect(keptEntry, isNotEmpty);
    await db.close();
  });
}
