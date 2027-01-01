import '../app_database.dart';

/// One night of sleep, keyed by the morning it ended on.
///
/// Stage minutes come from whatever measured them (a watch, Health Connect, or
/// the user typing them in). When nothing measured them they stay at zero and
/// the screen says so instead of drawing a shape nobody recorded.
class SleepNight {
  const SleepNight({
    required this.dateKey,
    this.bedtime,
    this.wakeTime,
    this.deepMin = 0,
    this.lightMin = 0,
    this.remMin = 0,
    this.awakeMin = 0,
    this.inBedMin = 0,
    this.storedMin = 0,
    this.efficiency,
    this.source = 'manual',
  });

  final String dateKey;
  final DateTime? bedtime;
  final DateTime? wakeTime;
  final int deepMin;
  final int lightMin;
  final int remMin;
  final int awakeMin;
  final int inBedMin;

  /// The total the row already carried, for the nights nothing measured the
  /// stages of. Without it a night with a total but no stage split read as
  /// zero minutes and the card said no night was recorded.
  final int storedMin;
  final int? efficiency;
  final String source;

  bool get hasStages => deepMin + lightMin + remMin > 0;

  /// Total sleep, in the order the sources can be trusted: the measured stages,
  /// then the time in bed minus the minutes awake, then the total the row was
  /// written with, and last the span between bedtime and wake time. A night is
  /// only worth nothing when none of those exist.
  int get sleepMin {
    if (hasStages) return deepMin + lightMin + remMin;
    final inBed = inBedMin > 0
        ? inBedMin
        : (bedtime != null && wakeTime != null ? wakeTime!.difference(bedtime!).inMinutes : 0);
    final fromInBed = (inBed - awakeMin).clamp(0, 24 * 60);
    if (fromInBed > 0) return fromInBed;
    if (storedMin > 0) return storedMin.clamp(0, 24 * 60);
    return 0;
  }

  DateTime get date {
    final p = dateKey.split('-');
    return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
  }

  factory SleepNight.fromRow(Map<String, Object?> r) {
    int? t(Object? v) => (v as num?)?.toInt();
    DateTime? at(Object? v) {
      final ms = (v as num?)?.toInt();
      return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
    }

    return SleepNight(
      dateKey: r['date_key'] as String,
      bedtime: at(r['bedtime']),
      wakeTime: at(r['wake_time']),
      deepMin: t(r['deep_min']) ?? 0,
      lightMin: t(r['light_min']) ?? 0,
      remMin: t(r['rem_min']) ?? 0,
      awakeMin: t(r['awake_min']) ?? 0,
      inBedMin: t(r['in_bed_min']) ?? 0,
      storedMin: t(r['duration_min']) ?? 0,
      efficiency: t(r['efficiency']),
      source: (r['source'] as String?) ?? 'manual',
    );
  }
}

class SleepDao {
  SleepDao(this._db);
  final AppDatabase _db;

  static String keyFor(DateTime day) =>
      '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

  /// The last [nights] nights, oldest first, so a chart can plot left to right.
  Future<List<SleepNight>> recent(int nights) async {
    final rows = await _db.db.query('sleep_logs', orderBy: 'date_key DESC', limit: nights);
    return rows.map(SleepNight.fromRow).toList().reversed.toList();
  }

  /// Writes a night, replacing the row for the same morning.
  Future<void> save(SleepNight night) async {
    final inBed = night.inBedMin > 0
        ? night.inBedMin
        : (night.bedtime != null && night.wakeTime != null
            ? night.wakeTime!.difference(night.bedtime!).inMinutes
            : 0);
    final efficiency = night.efficiency ??
        (inBed > 0 && night.sleepMin > 0 ? ((night.sleepMin / inBed) * 100).round().clamp(0, 100) : null);
    await _db.db.rawInsert(
      '''INSERT INTO sleep_logs (id, date_key, bedtime, wake_time, duration_min, deep_min, light_min, rem_min, awake_min, in_bed_min, efficiency, source)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
         ON CONFLICT(date_key) DO UPDATE SET
           bedtime = excluded.bedtime, wake_time = excluded.wake_time, duration_min = excluded.duration_min,
           deep_min = excluded.deep_min, light_min = excluded.light_min, rem_min = excluded.rem_min,
           awake_min = excluded.awake_min, in_bed_min = excluded.in_bed_min,
           efficiency = excluded.efficiency, source = excluded.source''',
      [
        night.dateKey,
        night.dateKey,
        night.bedtime?.millisecondsSinceEpoch,
        night.wakeTime?.millisecondsSinceEpoch,
        night.sleepMin,
        night.deepMin,
        night.lightMin,
        night.remMin,
        night.awakeMin,
        inBed,
        efficiency,
        night.source,
      ],
    );
  }
}
