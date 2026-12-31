import 'dart:io';

import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/session_dao.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  var counter = 0;

  /// Each test gets its own database file: in-memory stores are shared by the
  /// sqflite ffi factory, which would leak an open session between tests.
  Future<AppDatabase> open() async {
    final dir = await Directory.systemTemp.createTemp('fiteg_ses');
    addTearDown(() => dir.delete(recursive: true));
    return AppDatabase.openWith(databaseFactoryFfi, path: '${dir.path}/t${counter++}.db');
  }

  test('a started session survives a restart and keeps its sets', () async {
    final db = await open();
    final dao = SessionDao(db);
    final id = await dao.startSession(name: 'Push', exerciseIds: ['ex_barbell_bench_press']);
    final s = await dao.session(id);
    await dao.logSet(sessionExerciseId: s!.exercises.first.id, sessionId: id, weightKg: 60, reps: 10);

    // A new DAO instance stands in for the app being killed and reopened.
    final reopened = await SessionDao(db).activeSession();
    expect(reopened, isNotNull);
    expect(reopened!.exercises.single.sets.single.reps, 10);
    expect(reopened.volume, 600);
  });

  test('starting again returns the open session instead of a second one', () async {
    final db = await open();
    final dao = SessionDao(db);
    final a = await dao.startSession(name: 'Push');
    final b = await dao.startSession(name: 'Pull');
    expect(b, a);
  });

  test('finishing stores totals, records a PR and compares with the previous run', () async {
    final db = await open();
    final dao = SessionDao(db);

    final first = await dao.startSession(name: 'Push day', exerciseIds: ['ex_barbell_bench_press']);
    var s = await dao.session(first);
    await dao.logSet(sessionExerciseId: s!.exercises.first.id, sessionId: first, weightKg: 60, reps: 10);
    final summary = await dao.finish(first);
    expect(summary.session.status, 'completed');
    expect(summary.session.totalSets, 1);
    expect(summary.session.volume, 600);
    expect(summary.records, hasLength(1));
    expect(summary.previousVolume, isNull);

    final second = await dao.startSession(name: 'Push day', exerciseIds: ['ex_barbell_bench_press']);
    s = await dao.session(second);
    await dao.logSet(sessionExerciseId: s!.exercises.first.id, sessionId: second, weightKg: 70, reps: 8);
    final summary2 = await dao.finish(second);
    expect(summary2.previousVolume, 600);
    expect(summary2.session.volume, 560);
    expect(summary2.volumeChange, closeTo((560 - 600) / 600, 0.0001));
    // 70x8 beats 60x10 on estimated 1RM, so a second record is stored.
    expect(summary2.records, hasLength(1));
    final best = await dao.bestE1rm('ex_barbell_bench_press');
    expect(best, closeTo(70 * (1 + 8 / 30), 0.01));
  });

  test('sets can be edited and deleted', () async {
    final db = await open();
    final dao = SessionDao(db);
    final id = await dao.startSession(name: 'Arms', exerciseIds: ['ex_barbell_bench_press']);
    final s = await dao.session(id);
    final se = s!.exercises.first.id;
    await dao.logSet(sessionExerciseId: se, sessionId: id, weightKg: 20, reps: 12);
    final first = await dao.session(id);
    final setId = first!.exercises.first.sets.single.id;
    await dao.updateSet(setId, id, weightKg: 25, reps: 10);
    final edited = await dao.session(id);
    expect(edited!.exercises.first.sets.single.weightKg, 25);
    expect(edited.volume, 250);
    await dao.deleteSet(setId, id);
    final cleared = await dao.session(id);
    expect(cleared!.exercises.first.sets, isEmpty);
  });
}
