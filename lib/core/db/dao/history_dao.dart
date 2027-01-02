import '../app_database.dart';
import '../../sync/sync_dao.dart';
import 'nutrition_dao.dart';

/// One day as the history shows it: the counters he filled that day, and the
/// weight if he stepped on a scale.
class HistoryDay {
  const HistoryDay({
    required this.date,
    required this.kcal,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.meals,
    required this.waterMl,
    required this.workouts,
    required this.sets,
    required this.volumeKg,
    this.weightKg,
  });

  final DateTime date;
  final int kcal;
  final int protein;
  final int carbs;
  final int fat;
  final int meals;
  final int waterMl;
  final int workouts;
  final int sets;
  final int volumeKg;
  final double? weightKg;

  bool get hasAnything => kcal > 0 || waterMl > 0 || workouts > 0 || weightKg != null;
}

/// One change to a fixed fact, with the date it happened.
class HistoryChange {
  const HistoryChange({required this.field, this.oldValue, this.newValue, required this.at});
  final String field;
  final String? oldValue;
  final String? newValue;
  final DateTime at;
}

/// The log behind the counters: every day that had something on it, and every
/// change to the facts that do not reset.
///
/// The day counters reset at midnight; this does not. It reads the live tables
/// for the days this phone holds and fills the rest from the day documents
/// that came back from his account, so a new phone shows the whole story.
class HistoryDao {
  HistoryDao(this._db);
  final AppDatabase _db;

  Future<List<HistoryDay>> days({int count = 60}) async {
    final NutritionDao nutrition = NutritionDao(_db);
    final Map<String, Map<String, Object?>> stored = <String, Map<String, Object?>>{};
    for (final Map<String, Object?> day in await SyncDao(_db).storedDays()) {
      final Object? key = day['date'];
      if (key is String) stored[key] = day;
    }

    final DateTime today = DateTime.now();
    final List<HistoryDay> out = <HistoryDay>[];
    for (int back = 0; back < count; back++) {
      final DateTime day = DateTime(today.year, today.month, today.day).subtract(Duration(days: back));
      final String key = SyncDao.dateKey(day);
      final totals = await nutrition.day(day);
      final List<Map<String, Object?>> water =
          await _db.db.rawQuery('SELECT amount_ml FROM water_logs WHERE date_key = ? LIMIT 1', <Object?>[key]);
      final List<Map<String, Object?>> trained = await _db.db.rawQuery(
        'SELECT COUNT(*) AS n, COALESCE(SUM(total_sets), 0) AS sets, COALESCE(SUM(total_volume_kg), 0) AS volume '
        'FROM sessions WHERE deleted_at IS NULL AND started_at >= ? AND started_at < ?',
        <Object?>[
          day.millisecondsSinceEpoch,
          day.add(const Duration(days: 1)).millisecondsSinceEpoch,
        ],
      );
      final List<Map<String, Object?>> weight = await _db.db.rawQuery(
        'SELECT weight_kg FROM weight_logs WHERE measured_at >= ? AND measured_at < ? ORDER BY measured_at DESC LIMIT 1',
        <Object?>[
          day.millisecondsSinceEpoch,
          day.add(const Duration(days: 1)).millisecondsSinceEpoch,
        ],
      );
      final Map<String, Object?> snap = stored[key] ?? const <String, Object?>{};
      final Map<String, Object?> session = trained.isEmpty ? const <String, Object?>{} : trained.first;

      final int localKcal = totals.kcal.round();
      final int snapKcal = (snap['kcal'] as num?)?.toInt() ?? 0;
      final int localWater = water.isEmpty ? 0 : ((water.first['amount_ml'] as num?) ?? 0).round();
      final int snapWater = (snap['water_ml'] as num?)?.toInt() ?? 0;
      final int localSets = (session['sets'] as num?)?.toInt() ?? 0;
      final int snapSets = (snap['sets'] as num?)?.toInt() ?? 0;
      final double? localWeight = weight.isEmpty ? null : (weight.first['weight_kg'] as num?)?.toDouble();
      final double? snapWeight = (snap['weight_kg'] as num?)?.toDouble();

      out.add(HistoryDay(
        date: day,
        kcal: localKcal > snapKcal ? localKcal : snapKcal,
        protein: totals.protein.round(),
        carbs: totals.carbs.round(),
        fat: totals.fat.round(),
        meals: totals.entries.length > 0 ? totals.entries.length : ((snap['meals'] as num?)?.toInt() ?? 0),
        waterMl: localWater > snapWater ? localWater : snapWater,
        workouts: ((session['n'] as num?)?.toInt() ?? 0) > ((snap['workouts'] as num?)?.toInt() ?? 0)
            ? ((session['n'] as num?)?.toInt() ?? 0)
            : ((snap['workouts'] as num?)?.toInt() ?? 0),
        sets: localSets > snapSets ? localSets : snapSets,
        volumeKg: (session['volume'] as num?)?.toInt() ?? ((snap['volume_kg'] as num?)?.toInt() ?? 0),
        weightKg: localWeight ?? snapWeight,
      ));
    }
    return out;
  }

  /// Every change to a fixed fact, newest first.
  Future<List<HistoryChange>> changes({int limit = 80}) async {
    final List<Map<String, Object?>> rows = await _db.db.query('profile_changes', orderBy: 'changed_at DESC', limit: limit);
    return rows
        .map((Map<String, Object?> r) => HistoryChange(
              field: (r['field'] as String?) ?? '',
              oldValue: r['old_value'] as String?,
              newValue: r['new_value'] as String?,
              at: DateTime.fromMillisecondsSinceEpoch((r['changed_at'] as num?)?.toInt() ?? 0),
            ))
        .toList();
  }
}
