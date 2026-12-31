import '../app_database.dart';

/// One day of walking and running, as the phone measured it.
///
/// Steps, distance and active minutes come from the step counter or Health
/// Connect; the sessions are the walks started inside the app. Nothing here is
/// invented: a day with no measurement is simply absent.
class ActivityDay {
  const ActivityDay({
    required this.dateKey,
    this.steps = 0,
    this.distanceM = 0,
    this.activeMin = 0,
    this.kcal = 0,
    this.source = 'manual',
  });

  final String dateKey;
  final int steps;
  final double distanceM;
  final int activeMin;
  final int kcal;
  final String source;

  DateTime get date {
    final p = dateKey.split('-');
    return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
  }

  factory ActivityDay.fromRow(Map<String, Object?> r) => ActivityDay(
        dateKey: r['date_key'] as String,
        steps: (r['steps'] as num?)?.toInt() ?? 0,
        distanceM: (r['distance_m'] as num?)?.toDouble() ?? 0,
        activeMin: (r['active_min'] as num?)?.toInt() ?? 0,
        kcal: (r['kcal'] as num?)?.toInt() ?? 0,
        source: (r['source'] as String?) ?? 'manual',
      );
}

/// A walk or run started from the app: distance, how long it took, and when.
class WalkSession {
  const WalkSession({
    required this.id,
    required this.startedAt,
    required this.minutes,
    required this.distanceM,
    required this.kind,
  });

  final String id;
  final DateTime startedAt;
  final int minutes;
  final double distanceM;
  final String kind; // walk | run

  double get paceMinPerKm => distanceM <= 0 ? 0 : minutes / (distanceM / 1000);

  factory WalkSession.fromRow(Map<String, Object?> r) => WalkSession(
        id: r['id'] as String,
        startedAt: DateTime.fromMillisecondsSinceEpoch((r['started_at'] as num).toInt()),
        minutes: (r['minutes'] as num?)?.toInt() ?? 0,
        distanceM: (r['distance_m'] as num?)?.toDouble() ?? 0,
        kind: (r['kind'] as String?) ?? 'walk',
      );
}

class ActivityDao {
  ActivityDao(this._db);
  final AppDatabase _db;

  static String keyFor(DateTime day) =>
      '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

  Future<List<ActivityDay>> recent(int days) async {
    final rows = await _db.db.query('activity_days', orderBy: 'date_key DESC', limit: days);
    return rows.map(ActivityDay.fromRow).toList().reversed.toList();
  }

  Future<void> saveDay(ActivityDay day) async {
    await _db.db.rawInsert(
      '''INSERT INTO activity_days (date_key, steps, distance_m, active_min, kcal, source)
         VALUES (?, ?, ?, ?, ?, ?)
         ON CONFLICT(date_key) DO UPDATE SET
           steps = excluded.steps, distance_m = excluded.distance_m,
           active_min = excluded.active_min, kcal = excluded.kcal, source = excluded.source''',
      [day.dateKey, day.steps, day.distanceM, day.activeMin, day.kcal, day.source],
    );
  }

  Future<void> saveSession(WalkSession s) async {
    await _db.db.rawInsert(
      '''INSERT INTO walk_sessions (id, started_at, minutes, distance_m, kind)
         VALUES (?, ?, ?, ?, ?)
         ON CONFLICT(id) DO UPDATE SET minutes = excluded.minutes, distance_m = excluded.distance_m''',
      [s.id, s.startedAt.millisecondsSinceEpoch, s.minutes, s.distanceM, s.kind],
    );
  }

  Future<WalkSession?> lastSession() async {
    final rows = await _db.db.query('walk_sessions', orderBy: 'started_at DESC', limit: 1);
    return rows.isEmpty ? null : WalkSession.fromRow(rows.first);
  }
}
