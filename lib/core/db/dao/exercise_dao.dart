import 'package:sqflite/sqflite.dart';

import '../../models/models.dart';
import '../app_database.dart';

class ExerciseDao {
  ExerciseDao(this._db);
  final AppDatabase _db;

  Future<int> exerciseCount() async {
    final v = await _db.db.rawQuery('SELECT COUNT(*) AS c FROM exercises WHERE deleted_at IS NULL');
    return (v.first['c'] as int?) ?? 0;
  }

  Future<List<Exercise>> search(ExerciseFilter filter) async {
    final where = <String>['e.deleted_at IS NULL'];
    final args = <Object?>[];
    if (filter.muscleCode != null) {
      where.add('(e.primary_muscle_code = ? OR EXISTS (SELECT 1 FROM exercise_muscles em WHERE em.exercise_id = e.id AND em.muscle_code = ?))');
      args.add(filter.muscleCode);
      args.add(filter.muscleCode);
    }
    if (filter.equipmentCode != null) {
      where.add('e.equipment_code = ?');
      args.add(filter.equipmentCode);
    }
    if (filter.difficulty != null) {
      where.add('e.difficulty = ?');
      args.add(filter.difficulty);
    }
    if (filter.onlyFavorites) {
      where.add("f.id IS NOT NULL");
    }
    final normalized = AppDatabase.normalizeForSearch(filter.query);
    if (normalized.isNotEmpty) {
      for (final token in normalized.split(' ').where((t) => t.isNotEmpty)) {
        // Escape LIKE's wildcards: a query of «%» should search for a percent
        // sign, not return the whole catalogue.
        final escaped = token.replaceAll(r'\', r'\\').replaceAll('%', r'\%').replaceAll('_', r'\_');
        where.add(r"e.search_text LIKE ? ESCAPE '\'");
        args.add('%$escaped%');
      }
    }
    final rows = await _db.db.rawQuery('''
      SELECT e.*, CASE WHEN f.id IS NULL THEN 0 ELSE 1 END AS is_favorite
      FROM exercises e
      LEFT JOIN favorites f ON f.entity_type = 'exercise' AND f.entity_id = e.id
      WHERE ${where.join(' AND ')}
      -- Inside a muscle group the exercises that train it as their PRIMARY
      -- muscle come first (the basics lead the list), then compound movements,
      -- then name so the order stays stable between runs.
      ORDER BY
        CASE WHEN ? IS NOT NULL AND e.primary_muscle_code = ? THEN 0 ELSE 1 END,
        CASE WHEN e.mechanic = 'compound' THEN 0 ELSE 1 END,
        e.name_en
    ''', [...args, filter.muscleCode, filter.muscleCode]);
    final ids = rows.map((r) => r['id'] as String).toList();
    final secondary = await _secondaryFor(ids);
    return rows
        .map((r) => Exercise.fromMap({
              ...r,
              'secondary': secondary[r['id']] ?? const <String>[],
            }))
        .toList();
  }

  Future<Map<String, List<String>>> _secondaryFor(List<String> ids) async {
    if (ids.isEmpty) return {};
    final placeholders = List.filled(ids.length, '?').join(',');
    final rows = await _db.db.rawQuery(
      'SELECT exercise_id, muscle_code FROM exercise_muscles WHERE role = ? AND exercise_id IN ($placeholders)',
      ['secondary', ...ids],
    );
    final map = <String, List<String>>{};
    for (final r in rows) {
      map.putIfAbsent(r['exercise_id'] as String, () => []).add(r['muscle_code'] as String);
    }
    return map;
  }

  Future<Exercise?> byId(String id) async {
    final rows = await _db.db.rawQuery('''
      SELECT e.*, CASE WHEN f.id IS NULL THEN 0 ELSE 1 END AS is_favorite
      FROM exercises e
      LEFT JOIN favorites f ON f.entity_type = 'exercise' AND f.entity_id = e.id
      WHERE e.id = ? LIMIT 1
    ''', [id]);
    if (rows.isEmpty) return null;
    final secondary = await _secondaryFor([id]);
    return Exercise.fromMap({...rows.first, 'secondary': secondary[id] ?? const <String>[]});
  }

  Future<List<Muscle>> muscles() async {
    final rows = await _db.db.rawQuery('''
      SELECT m.*, (
        SELECT COUNT(*) FROM exercises e WHERE e.deleted_at IS NULL AND (
          e.primary_muscle_code = m.code OR EXISTS (
            SELECT 1 FROM exercise_muscles em WHERE em.exercise_id = e.id AND em.muscle_code = m.code
          )
        )
      ) AS exercise_count
      FROM muscles m ORDER BY m.sort
    ''');
    return rows.map(Muscle.fromMap).toList();
  }

  Future<List<Equipment>> equipmentList() async {
    final rows = await _db.db.query('equipment', orderBy: 'name_en');
    return rows.map(Equipment.fromMap).toList();
  }

  Future<void> setFavorite(String exerciseId, bool favorite) async {
    if (favorite) {
      await _db.db.insert(
        'favorites',
        {
          'id': 'fav_$exerciseId',
          'entity_type': 'exercise',
          'entity_id': exerciseId,
          'created_at': DateTime.now().millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } else {
      await _db.db.delete('favorites', where: 'entity_type = ? AND entity_id = ?', whereArgs: ['exercise', exerciseId]);
    }
  }
}
