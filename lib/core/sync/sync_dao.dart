import 'dart:convert';

import 'package:sqflite/sqflite.dart' show ConflictAlgorithm;

import '../db/app_database.dart';
import '../db/dao/nutrition_dao.dart';
import 'sync_service.dart';

/// Reads and writes the one thing cloud sync moves: a per-day snapshot.
///
/// Every day gets a small document — what was eaten, how much water, what was
/// trained, the weight — so a day can be shown again later without replaying
/// every row, and so the day survives a new phone. Local rows stay the source
/// of truth; the snapshot is derived from them and stored under
/// `day:<yyyy-mm-dd>` in `sync_state`.
class SyncDao {
  SyncDao(this._db);

  final AppDatabase _db;

  static String dateKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static DateTime _dayOf(String key) => DateTime.parse('${key}T00:00:00');

  Future<DateTime?> lastSync() async {
    final rows = await _db.db.query('sync_state', where: 'key = ?', whereArgs: ['last_sync'], limit: 1);
    if (rows.isEmpty) return null;
    final raw = rows.first['value'] as String?;
    if (raw == null) return null;
    return DateTime.tryParse(raw);
  }

  Future<void> setLastSync(DateTime at) => _set('last_sync', at.toUtc().toIso8601String());

  Future<void> _set(String key, String value) async {
    await _db.db.insert('sync_state', {'key': key, 'value': value}, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// One document per day, built from the local rows.
  Future<List<SyncDoc>> dayDocs({int days = 30, DateTime? until}) async {
    final end = until ?? DateTime.now();
    final nutrition = NutritionDao(_db);
    final out = <SyncDoc>[];
    for (int back = 0; back < days; back++) {
      final day = DateTime(end.year, end.month, end.day).subtract(Duration(days: back));
      final key = dateKey(day);
      final totals = await nutrition.day(day);
      final water = await _db.db.rawQuery('SELECT amount_ml FROM water_logs WHERE date_key = ? LIMIT 1', [key]);
      final trained = await _db.db.rawQuery(
        'SELECT COUNT(*) AS n, COALESCE(SUM(total_sets), 0) AS sets, '
        'COALESCE(SUM(total_reps), 0) AS reps, COALESCE(SUM(total_volume_kg), 0) AS volume '
        'FROM sessions WHERE deleted_at IS NULL AND status != ? AND started_at >= ? AND started_at < ?',
        ['in_progress', _startOf(day), _startOf(day.add(const Duration(days: 1)))],
      );
      final weight = await _db.db.rawQuery(
        'SELECT weight_kg FROM weight_logs WHERE measured_at >= ? AND measured_at < ? ORDER BY measured_at DESC LIMIT 1',
        [_startOf(day), _startOf(day.add(const Duration(days: 1)))],
      );
      final row = trained.isEmpty ? const <String, Object?>{} : trained.first;
      final data = <String, dynamic>{
        'date': key,
        'kcal': totals.kcal.round(),
        'protein': totals.protein.round(),
        'carbs': totals.carbs.round(),
        'fat': totals.fat.round(),
        'meals': totals.entries.length,
        'water_ml': (water.isEmpty ? 0 : (water.first['amount_ml'] as num?) ?? 0).toDouble().round(),
        'workouts': (row['n'] as num?)?.toInt() ?? 0,
        'sets': (row['sets'] as num?)?.toInt() ?? 0,
        'reps': (row['reps'] as num?)?.toInt() ?? 0,
        'volume_kg': ((row['volume'] as num?) ?? 0).toDouble().round(),
        'weight_kg': weight.isEmpty ? null : (weight.first['weight_kg'] as num?)?.toDouble(),
      };
      final empty = data['kcal'] == 0 &&
          data['water_ml'] == 0 &&
          data['workouts'] == 0 &&
          data['weight_kg'] == null;
      if (empty && back > 0) continue;
      await _set('day:$key', jsonEncode(data));
      out.add(SyncDoc(
        entity: 'day',
        id: key,
        data: data,
        updatedAt: DateTime.now(),
      ));
    }
    return out;
  }

  static int _startOf(DateTime day) =>
      DateTime(day.year, day.month, day.day).millisecondsSinceEpoch;

  /// Keeps a pulled day only when it is newer than the local copy, so a device
  /// that has been offline longer never overwrites fresher numbers.
  Future<int> applyDayDocs(List<SyncDoc> docs) async {
    int kept = 0;
    for (final doc in docs) {
      if (doc.entity != 'day') continue;
      final key = 'day:${doc.id}';
      final existing = await _db.db.query('sync_state', where: 'key = ?', whereArgs: [key], limit: 1);
      if (existing.isNotEmpty) {
        final local = jsonDecode(existing.first['value'] as String) as Map<String, Object?>;
        final localStamp = local['synced_at'] as String?;
        if (localStamp != null && DateTime.parse(localStamp).isAfter(doc.updatedAt)) continue;
      }
      final merged = <String, Object?>{
        ...doc.data,
        'synced_at': doc.updatedAt.toUtc().toIso8601String(),
      };
      await _set(key, jsonEncode(merged));
      kept++;
    }
    return kept;
  }

  /// The days already stored, newest first — what the day switcher lists.
  Future<List<Map<String, Object?>>> storedDays() async {
    final rows = await _db.db.query('sync_state', where: 'key LIKE ?', whereArgs: ['day:%']);
    final out = <Map<String, Object?>>[];
    for (final r in rows) {
      try {
        out.add(Map<String, Object?>.from(jsonDecode(r['value'] as String) as Map));
      } catch (_) {
        // A row we cannot read is not worth failing the whole list for.
      }
    }
    out.sort((a, b) => (b['date'] as String).compareTo(a['date'] as String));
    return out;
  }

  /// True when the stored snapshot says that day had anything on it.
  static bool hasActivity(Map<String, Object?> day) =>
      ((day['kcal'] as num?) ?? 0) > 0 ||
      ((day['water_ml'] as num?) ?? 0) > 0 ||
      ((day['workouts'] as num?) ?? 0) > 0;

  static DateTime dayOf(String key) => _dayOf(key);
}
