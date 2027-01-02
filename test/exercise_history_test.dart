// The weights behind an exercise: every past workout that used it, newest
// first, with the best set called out.
//
//   flutter test test/exercise_history_test.dart
import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/session_dao.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart' show ConflictAlgorithm;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late AppDatabase db;

  setUp(() async => db = await AppDatabase.openWith(databaseFactoryFfi));
  tearDown(() async => db.close());

  Future<void> seedSession({
    required String id,
    required String exerciseId,
    required DateTime at,
    required List<(double, int)> sets,
  }) async {
    await db.db.insert('sessions', <String, Object?>{
      'id': id,
      'started_at': at.millisecondsSinceEpoch,
      'status': 'done',
      'total_sets': sets.length,
      'total_volume_kg': sets.fold<double>(0, (double a, (double, int) s) => a + s.$1 * s.$2),
      'total_reps': sets.fold<int>(0, (int a, (double, int) s) => a + s.$2),
      'updated_at': at.millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    await db.db.insert('session_exercises', <String, Object?>{
      'id': '$id-ex',
      'session_id': id,
      'exercise_id': exerciseId,
      'order_index': 0,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    for (int i = 0; i < sets.length; i++) {
      await db.db.insert('sets', <String, Object?>{
        'id': '$id-set$i',
        'session_exercise_id': '$id-ex',
        'set_index': i,
        'weight_kg': sets[i].$1,
        'reps': sets[i].$2,
        'completed_at': at.millisecondsSinceEpoch,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  test('the past weights come back newest first, with the best one', () async {
    final List<Map<String, Object?>> exercises = await db.db.rawQuery('SELECT id FROM exercises LIMIT 1');
    final String exerciseId = exercises.first['id']! as String;

    await seedSession(
      id: 'old',
      exerciseId: exerciseId,
      at: DateTime.now().subtract(const Duration(days: 9)),
      sets: <(double, int)>[(50, 10), (50, 9)],
    );
    await seedSession(
      id: 'recent',
      exerciseId: exerciseId,
      at: DateTime.now().subtract(const Duration(days: 2)),
      sets: <(double, int)>[(60, 8), (60, 8), (60, 7)],
    );

    final List<ExerciseWeightEntry> history = await SessionDao(db).weightHistory(exerciseId);
    expect(history.length, 2, reason: 'one entry per workout, not per set');
    expect(history.first.sessionId, 'recent', reason: 'newest first');
    expect(history.first.best, 60);
    expect(history.first.summary, '60×8، 60×8، 60×7');
    expect(history.last.best, 50);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('an exercise he never logged comes back empty', () async {
    final List<Map<String, Object?>> exercises = await db.db.rawQuery('SELECT id FROM exercises LIMIT 1');
    final String exerciseId = exercises.first['id']! as String;
    expect(await SessionDao(db).weightHistory(exerciseId), isEmpty);
  }, timeout: const Timeout(Duration(minutes: 2)));
}
