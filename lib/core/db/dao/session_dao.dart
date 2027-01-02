import 'dart:math' as math;

import 'package:sqflite/sqflite.dart';

import '../app_database.dart';

/// A set as logged during a session.
class LoggedSet {
  LoggedSet({required this.id, required this.setIndex, this.weightKg, this.reps, this.rpe, this.isWarmup = false});
  final String id;
  final int setIndex;
  final double? weightKg;
  final int? reps;
  final double? rpe;
  final bool isWarmup;

  double get volume => (weightKg ?? 0) * (reps ?? 0);
  double get e1rm => (weightKg ?? 0) * (1 + (reps ?? 0) / 30.0);
}

/// One exercise inside an active session, with its sets.
/// One past workout that used an exercise: the date, and what he lifted in it.
class ExerciseWeightEntry {
  const ExerciseWeightEntry({required this.at, required this.sessionId, required this.sets});

  final DateTime at;
  final String sessionId;
  final List<({double? weight, int? reps})> sets;

  /// The heaviest set of that workout.
  double? get best {
    double? top;
    for (final ({double? weight, int? reps}) set in sets) {
      final double? w = set.weight;
      if (w != null && (top == null || w > top)) top = w;
    }
    return top;
  }

  /// "60×8، 60×8، 60×7" - what he did, set by set.
  String get summary => sets.map((({double? weight, int? reps}) s) {
        final double? w = s.weight;
        final String shown = w == null ? '-' : (w == w.roundToDouble() ? w.toStringAsFixed(0) : w.toStringAsFixed(1));
        return '$shown×${s.reps ?? '-'}';
      }).join('، ');
}

class SessionExercise {
  SessionExercise({
    required this.id,
    required this.exerciseId,
    required this.orderIndex,
    required this.nameAr,
    required this.nameEn,
    required this.primaryMuscle,
    required this.sets,
  });
  final String id;
  final String exerciseId;
  final int orderIndex;
  final String nameAr;
  final String nameEn;
  final String primaryMuscle;
  final List<LoggedSet> sets;

  double get volume => sets.fold(0, (a, s) => a + s.volume);
  int get workingSets => sets.where((s) => !s.isWarmup).length;
}

/// A session in progress (or a finished one, for the summary screen).
class SessionView {
  SessionView({
    required this.id,
    required this.name,
    required this.startedAt,
    this.endedAt,
    required this.status,
    required this.exercises,
    this.programId,
    this.programDayId,
  });
  final String id;
  final String name;
  final DateTime startedAt;
  final DateTime? endedAt;
  final String status;
  final List<SessionExercise> exercises;
  final String? programId;
  final String? programDayId;

  bool get isActive => status == 'in_progress';
  double get volume => exercises.fold(0, (a, e) => a + e.volume);
  int get totalSets => exercises.fold(0, (a, e) => a + e.workingSets);
  int get totalReps => exercises.fold(0, (a, e) => e.sets.fold(0, (b, s) => b + (s.reps ?? 0)));
  Duration get duration => (endedAt ?? DateTime.now()).difference(startedAt);
}

/// A record broken in a finished session.
class NewRecord {
  NewRecord({required this.exerciseId, required this.exerciseName, required this.kind, required this.value, this.previous});
  final String exerciseId;
  final String exerciseName;
  final String kind;
  final double value;
  final double? previous;
}

/// Everything the summary screen needs after finishing.
class SessionSummary {
  SessionSummary({
    required this.session,
    required this.previousVolume,
    required this.previousAt,
    required this.records,
  });
  final SessionView session;
  final double? previousVolume;
  final DateTime? previousAt;
  final List<NewRecord> records;

  double? get volumeChange {
    final p = previousVolume;
    if (p == null || p == 0) return null;
    return (session.volume - p) / p;
  }
}

/// Today's training summary for the home screen.
class TodayTraining {
  const TodayTraining({
    required this.sessions,
    required this.volume,
    required this.sets,
    required this.duration,
    this.active,
  });
  final int sessions;
  final double volume;
  final int sets;
  final Duration duration;
  final SessionView? active;

  bool get hasWork => sessions > 0;
}

class SessionDao {
  SessionDao(this._db);
  final AppDatabase _db;

  Database get _d => _db.db;

  String _newId(String prefix) => '${prefix}_${DateTime.now().microsecondsSinceEpoch}';

  /// Starts a session. If an unfinished session already exists it is returned
  /// instead, so closing the app never loses the workout.
  Future<String> startSession({
    required String name,
    List<String> exerciseIds = const [],
    String? programId,
    String? programDayId,
  }) async {
    final existing = await activeSessionId();
    if (existing != null) return existing;
    final id = _newId('ses');
    final now = DateTime.now().millisecondsSinceEpoch;
    await _d.insert('sessions', {
      'id': id,
      'program_id': programId,
      'program_day_id': programDayId,
      'name': name,
      'started_at': now,
      'status': 'in_progress',
      'updated_at': now,
    });
    final ordered = await orderForSession(exerciseIds);
    for (var i = 0; i < ordered.length; i++) {
      await _addExerciseRow(id, ordered[i], i);
    }
    return id;
  }

  /// Big lifts first: exercises that train the session's own primary muscle
  /// come before accessory work, and compounds come before isolation inside
  /// each group. Ties keep the order the program was written in.
  Future<List<String>> orderForSession(List<String> exerciseIds) async {
    if (exerciseIds.length < 2) return exerciseIds;
    final placeholders = List.filled(exerciseIds.length, '?').join(',');
    final rows = await _d.query(
      'exercises',
      columns: ['id', 'primary_muscle_code', 'mechanic'],
      where: 'id IN ($placeholders)',
      whereArgs: exerciseIds,
    );
    final meta = {for (final r in rows) r['id'] as String: r};

    final counts = <String, int>{};
    for (final id in exerciseIds) {
      final muscle = meta[id]?['primary_muscle_code'] as String?;
      if (muscle != null) counts[muscle] = (counts[muscle] ?? 0) + 1;
    }
    final primary = counts.isEmpty
        ? null
        : (counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key;

    final indexed = [for (var i = 0; i < exerciseIds.length; i++) (i, exerciseIds[i])];
    int score(String id) {
      final row = meta[id];
      final isPrimary = row != null && row['primary_muscle_code'] == primary;
      final compound = row != null && row['mechanic'] == 'compound';
      return (isPrimary ? 0 : 2) + (compound ? 0 : 1);
    }

    indexed.sort((a, b) {
      final byScore = score(a.$2).compareTo(score(b.$2));
      return byScore != 0 ? byScore : a.$1.compareTo(b.$1);
    });
    return [for (final e in indexed) e.$2];
  }

  Future<String?> activeSessionId() async {
    final rows = await _d.query('sessions',
        columns: ['id'], where: "status = 'in_progress' AND deleted_at IS NULL", orderBy: 'started_at DESC', limit: 1);
    return rows.isEmpty ? null : rows.first['id'] as String;
  }

  Future<void> _addExerciseRow(String sessionId, String exerciseId, int index) async {
    await _d.insert('session_exercises', {
      'id': _newId('se'),
      'session_id': sessionId,
      'exercise_id': exerciseId,
      'order_index': index,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    await _touch(sessionId);
  }

  Future<void> addExercise(String sessionId, String exerciseId) async {
    final rows = await _d.rawQuery(
        'SELECT COALESCE(MAX(order_index), -1) AS m FROM session_exercises WHERE session_id = ?', [sessionId]);
    final next = ((rows.first['m'] as int?) ?? -1) + 1;
    await _addExerciseRow(sessionId, exerciseId, next);
  }

  Future<void> removeExercise(String sessionExerciseId, String sessionId) async {
    await _d.delete('session_exercises', where: 'id = ?', whereArgs: [sessionExerciseId]);
    await _touch(sessionId);
  }

  Future<void> moveExercise(String sessionId, List<String> orderedIds) async {
    for (var i = 0; i < orderedIds.length; i++) {
      await _d.update('session_exercises', {'order_index': i}, where: 'id = ?', whereArgs: [orderedIds[i]]);
    }
    await _touch(sessionId);
  }

  /// Stamps the session and recomputes its totals from the sets themselves.
  /// The totals used to be written only when the workout was finished, so a
  /// session still open showed nothing on the progress page even after real
  /// sets were logged. Deriving them here keeps every screen on one number.
  Future<void> _touch(String sessionId) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final rows = await _d.rawQuery('''
      SELECT COUNT(s.id) AS n,
             COALESCE(SUM(COALESCE(s.weight_kg, 0) * COALESCE(s.reps, 0)), 0) AS v
      FROM sets s JOIN session_exercises se ON se.id = s.session_exercise_id
      WHERE se.session_id = ?
    ''', [sessionId]);
    await _d.update(
      'sessions',
      {
        'updated_at': now,
        'total_sets': (rows.first['n'] as int?) ?? 0,
        'total_volume_kg': ((rows.first['v'] as num?) ?? 0).toDouble(),
      },
      where: 'id = ?',
      whereArgs: [sessionId],
    );
  }

  /// Every past workout that used this exercise, newest first: the weights he
  /// actually lifted, with their dates.
  Future<List<ExerciseWeightEntry>> weightHistory(String exerciseId, {int limit = 20}) async {
    final List<Map<String, Object?>> rows = await _d.rawQuery('''
      SELECT s.id AS session_id, s.started_at, st.set_index, st.weight_kg, st.reps
      FROM sets st
      JOIN session_exercises se ON se.id = st.session_exercise_id
      JOIN sessions s ON s.id = se.session_id
      WHERE se.exercise_id = ? AND s.deleted_at IS NULL
      ORDER BY s.started_at DESC, st.set_index ASC
    ''', <Object?>[exerciseId]);

    final Map<String, ExerciseWeightEntry> bySession = <String, ExerciseWeightEntry>{};
    final List<String> order = <String>[];
    for (final Map<String, Object?> row in rows) {
      final String id = row['session_id'] as String;
      final DateTime at = DateTime.fromMillisecondsSinceEpoch((row['started_at'] as num?)?.toInt() ?? 0);
      if (!bySession.containsKey(id)) {
        if (order.length >= limit) continue;
        order.add(id);
        bySession[id] = ExerciseWeightEntry(at: at, sessionId: id, sets: <({double? weight, int? reps})>[]);
      }
      bySession[id]!.sets.add((
        weight: (row['weight_kg'] as num?)?.toDouble(),
        reps: (row['reps'] as num?)?.toInt(),
      ));
    }
    return order.map((String id) => bySession[id]!).toList();
  }

  /// Writes a set. Called on every change, so the workout survives a crash.
  Future<void> logSet({
    required String sessionExerciseId,
    required String sessionId,
    double? weightKg,
    int? reps,
    double? rpe,
    bool isWarmup = false,
  }) async {
    final rows = await _d.rawQuery(
        'SELECT COALESCE(MAX(set_index), -1) AS m FROM sets WHERE session_exercise_id = ?', [sessionExerciseId]);
    final next = ((rows.first['m'] as int?) ?? -1) + 1;
    await _d.insert('sets', {
      'id': _newId('set'),
      'session_exercise_id': sessionExerciseId,
      'set_index': next,
      'weight_kg': weightKg,
      'reps': reps,
      'rpe': rpe,
      'is_warmup': isWarmup ? 1 : 0,
      'completed_at': DateTime.now().millisecondsSinceEpoch,
    });
    await _touch(sessionId);
  }

  Future<void> updateSet(String setId, String sessionId, {double? weightKg, int? reps, bool clearWeight = false, bool clearReps = false}) async {
    final values = <String, Object?>{};
    if (clearWeight) {
      values['weight_kg'] = null;
    } else if (weightKg != null) {
      values['weight_kg'] = weightKg;
    }
    if (clearReps) {
      values['reps'] = null;
    } else if (reps != null) {
      values['reps'] = reps;
    }
    if (values.isEmpty) return;
    await _d.update('sets', values, where: 'id = ?', whereArgs: [setId]);
    await _touch(sessionId);
  }

  Future<void> deleteSet(String setId, String sessionId) async {
    await _d.delete('sets', where: 'id = ?', whereArgs: [setId]);
    await _touch(sessionId);
  }

  Future<SessionView?> session(String sessionId) async {
    final head = await _d.query('sessions', where: 'id = ?', whereArgs: [sessionId], limit: 1);
    if (head.isEmpty) return null;
    final s = head.first;
    final exRows = await _d.rawQuery('''
      SELECT se.id, se.exercise_id, se.order_index, e.name_ar, e.name_en, e.primary_muscle_code
      FROM session_exercises se JOIN exercises e ON e.id = se.exercise_id
      WHERE se.session_id = ? ORDER BY se.order_index
    ''', [sessionId]);
    final exercises = <SessionExercise>[];
    for (final r in exRows) {
      final setRows = await _d.query('sets', where: 'session_exercise_id = ?', whereArgs: [r['id']], orderBy: 'set_index');
      exercises.add(SessionExercise(
        id: r['id'] as String,
        exerciseId: r['exercise_id'] as String,
        orderIndex: (r['order_index'] as int?) ?? 0,
        nameAr: (r['name_ar'] as String?) ?? '',
        nameEn: (r['name_en'] as String?) ?? '',
        primaryMuscle: (r['primary_muscle_code'] as String?) ?? '',
        sets: setRows
            .map((x) => LoggedSet(
                  id: x['id'] as String,
                  setIndex: (x['set_index'] as int?) ?? 0,
                  weightKg: (x['weight_kg'] as num?)?.toDouble(),
                  reps: x['reps'] as int?,
                  rpe: (x['rpe'] as num?)?.toDouble(),
                  isWarmup: ((x['is_warmup'] as int?) ?? 0) == 1,
                ))
            .toList(),
      ));
    }
    return SessionView(
      id: s['id'] as String,
      name: (s['name'] as String?) ?? '',
      startedAt: DateTime.fromMillisecondsSinceEpoch((s['started_at'] as int?) ?? 0),
      endedAt: s['ended_at'] == null ? null : DateTime.fromMillisecondsSinceEpoch(s['ended_at'] as int),
      status: (s['status'] as String?) ?? 'in_progress',
      exercises: exercises,
      programId: s['program_id'] as String?,
      programDayId: s['program_day_id'] as String?,
    );
  }

  Future<SessionView?> activeSession() async {
    final id = await activeSessionId();
    return id == null ? null : session(id);
  }

  /// Last finished session that shares the same name, used for the comparison.
  Future<SessionView?> previousSession(String sessionId, String name) async {
    final rows = await _d.query('sessions',
        columns: ['id'],
        where: "status = 'completed' AND deleted_at IS NULL AND id != ? AND name = ?",
        whereArgs: [sessionId, name],
        orderBy: 'ended_at DESC',
        limit: 1);
    if (rows.isEmpty) return null;
    return session(rows.first['id'] as String);
  }

  /// Finishes the session, stores totals and records any new PRs.
  Future<SessionSummary> finish(String sessionId) async {
    final view = await session(sessionId);
    if (view == null) throw StateError('session not found');
    final now = DateTime.now().millisecondsSinceEpoch;
    await _d.update(
      'sessions',
      {
        'status': 'completed',
        'ended_at': now,
        'total_volume_kg': view.volume,
        'total_sets': view.totalSets,
        'total_reps': view.totalReps,
        'updated_at': now,
      },
      where: 'id = ?',
      whereArgs: [sessionId],
    );

    final records = <NewRecord>[];
    for (final ex in view.exercises) {
      final best = ex.sets.where((s) => !s.isWarmup && (s.reps ?? 0) > 0).fold<double>(0, (a, s) => math.max(a, s.e1rm));
      if (best <= 0) continue;
      final prior = await _d.rawQuery(
        "SELECT MAX(value) AS v FROM personal_records WHERE exercise_id = ? AND kind = 'e1rm'",
        [ex.exerciseId],
      );
      final previous = (prior.first['v'] as num?)?.toDouble();
      if (previous == null || best > previous + 0.01) {
        await _d.insert('personal_records', {
          'id': _newId('pr'),
          'exercise_id': ex.exerciseId,
          'kind': 'e1rm',
          'value': best,
          'session_id': sessionId,
          'achieved_at': now,
        });
        records.add(NewRecord(
          exerciseId: ex.exerciseId,
          exerciseName: ex.nameEn.isEmpty ? ex.nameAr : ex.nameEn,
          kind: 'e1rm',
          value: best,
          previous: previous,
        ));
      }
    }

    final previous = await previousSession(sessionId, view.name);
    return SessionSummary(
      session: (await session(sessionId))!,
      previousVolume: previous?.volume,
      previousAt: previous?.startedAt,
      records: records,
    );
  }

  /// Best estimated 1RM recorded for an exercise, if any.
  Future<double?> bestE1rm(String exerciseId) async {
    final rows = await _d.rawQuery(
        "SELECT MAX(value) AS v FROM personal_records WHERE exercise_id = ? AND kind = 'e1rm'", [exerciseId]);
    return (rows.first['v'] as num?)?.toDouble();
  }

  Future<List<SessionView>> recent(int limit) async {
    // A workout that is still open still counts: the sets are logged and the
    // user expects to see them, not an empty page.
    final rows = await _d.query('sessions',
        columns: ['id'],
        where: "(status = 'completed' OR status = 'in_progress') AND deleted_at IS NULL",
        orderBy: 'COALESCE(ended_at, started_at) DESC',
        limit: limit);
    final out = <SessionView>[];
    for (final r in rows) {
      final v = await session(r['id'] as String);
      if (v != null) out.add(v);
    }
    return out;
  }

  /// Everything the home screen shows about today's training.
  Future<TodayTraining> todayTraining() async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day).millisecondsSinceEpoch;
    final rows = await _d.rawQuery('''
      SELECT COUNT(*) AS n, COALESCE(SUM(total_volume_kg), 0) AS v, COALESCE(SUM(total_sets), 0) AS s,
             COALESCE(SUM(ended_at - started_at), 0) AS ms
      FROM sessions
      WHERE status = 'completed' AND deleted_at IS NULL AND started_at >= ?
    ''', [start]);
    final r = rows.first;
    final active = await activeSession();
    return TodayTraining(
      sessions: (r['n'] as int?) ?? 0,
      volume: ((r['v'] as num?) ?? 0).toDouble(),
      sets: (r['s'] as int?) ?? 0,
      duration: Duration(milliseconds: ((r['ms'] as num?) ?? 0).toInt()),
      active: active,
    );
  }

  /// One day's training, counted over the sessions that day whether or not
  /// they were finished: a logged set is real training.
  Future<({int sessions, int sets, double volume, int minutes})> daySummary(DateTime day) async {
    final start = DateTime(day.year, day.month, day.day).millisecondsSinceEpoch;
    final end = start + const Duration(days: 1).inMilliseconds;
    final rows = await _d.rawQuery('''
      SELECT COUNT(*) AS n, COALESCE(SUM(total_sets), 0) AS s, COALESCE(SUM(total_volume_kg), 0) AS v,
             COALESCE(SUM(COALESCE(ended_at, updated_at) - started_at), 0) AS ms
      FROM sessions
      WHERE (status = 'completed' OR status = 'in_progress') AND deleted_at IS NULL
        AND started_at >= ? AND started_at < ?
    ''', [start, end]);
    final r = rows.first;
    final ms = ((r['ms'] as num?) ?? 0).toInt();
    return (
      sessions: (r['n'] as int?) ?? 0,
      sets: ((r['s'] as num?) ?? 0).toInt(),
      volume: ((r['v'] as num?) ?? 0).toDouble(),
      minutes: ms <= 0 ? 0 : (ms / 60000).round(),
    );
  }

  /// Volume trained per day for the last [days] days (progress charts).
  Future<Map<DateTime, double>> volumeByDay(int days) async {
    final since = DateTime.now().subtract(Duration(days: days)).millisecondsSinceEpoch;
    final rows = await _d.rawQuery('''
      SELECT started_at, total_volume_kg FROM sessions
      WHERE (status = 'completed' OR status = 'in_progress') AND deleted_at IS NULL AND started_at >= ?
      ORDER BY started_at
    ''', [since]);
    final out = <DateTime, double>{};
    for (final r in rows) {
      final d = DateTime.fromMillisecondsSinceEpoch((r['started_at'] as int?) ?? 0);
      final day = DateTime(d.year, d.month, d.day);
      out[day] = (out[day] ?? 0) + ((r['total_volume_kg'] as num?)?.toDouble() ?? 0);
    }
    return out;
  }
}
