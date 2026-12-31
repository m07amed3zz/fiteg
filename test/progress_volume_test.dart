// Proves the progress chart counts what was actually logged, without pressing
// "finish workout", and that a second day shows up as its own column.
//
//   flutter test test/progress_volume_test.dart
import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/session_dao.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  test('open sessions count in the volume chart', () async {
    final AppDatabase db = await AppDatabase.openWith(databaseFactoryFfi);
    final SessionDao dao = SessionDao(db);

    final String exerciseId = (await db.db.query('exercises', columns: ['id'], limit: 1)).first['id'] as String;

    // Session A: today, three sets, never finished.
    final String a = await dao.startSession(name: 'Push A', exerciseIds: <String>[exerciseId]);
    final String seA = (await db.db.query('session_exercises',
            columns: ['id'], where: 'session_id = ?', whereArgs: <Object?>[a]))
        .first['id'] as String;
    await dao.logSet(sessionExerciseId: seA, sessionId: a, weightKg: 60, reps: 10);
    await dao.logSet(sessionExerciseId: seA, sessionId: a, weightKg: 60, reps: 10);
    await dao.logSet(sessionExerciseId: seA, sessionId: a, weightKg: 80, reps: 5);

    final today = DateTime.now();
    final summary = await dao.daySummary(today);
    // ignore: avoid_print
    print('A: sessions=${summary.sessions} sets=${summary.sets} volume=${summary.volume} minutes=${summary.minutes}');

    // Session B: yesterday, one set only, also open.
    final DateTime yesterday = DateTime(today.year, today.month, today.day - 1, 19, 0);
    await db.db.insert('sessions', <String, Object?>{
      'id': 'session-b',
      'name': 'Pull B',
      'started_at': yesterday.millisecondsSinceEpoch,
      'status': 'in_progress',
      'updated_at': yesterday.millisecondsSinceEpoch,
    });
    await dao.addExercise('session-b', exerciseId);
    final String seB = (await db.db.query('session_exercises',
            columns: ['id'], where: 'session_id = ?', whereArgs: <Object?>['session-b']))
        .first['id'] as String;
    await dao.logSet(sessionExerciseId: seB, sessionId: 'session-b', weightKg: 100, reps: 5);

    final Map<DateTime, double> chart = await dao.volumeByDay(7);
    // ignore: avoid_print
    print('chart=${chart.map((k, v) => MapEntry('${k.year}-${k.month}-${k.day}', v))}');

    final double todayVolume = chart[DateTime(today.year, today.month, today.day)] ?? -1;
    final double yesterdayVolume = chart[DateTime(today.year, today.month, today.day - 1)] ?? -1;

    expect(summary.sessions, 1, reason: 'one session today');
    expect(summary.sets, 3, reason: 'three sets logged');
    expect(summary.volume, 1600, reason: '60*10 + 60*10 + 80*5');
    expect(todayVolume, 1600, reason: 'today column on the chart');
    expect(yesterdayVolume, 500, reason: 'yesterday column, one open set of 100*5');
    expect(chart.length, 2, reason: 'exactly two days carry training');

    await db.close();
  });
}
