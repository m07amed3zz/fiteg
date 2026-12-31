import 'package:sqflite/sqflite.dart';

import '../app_database.dart';

class Food {
  Food({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.kcal,
    required this.protein,
    required this.carbs,
    required this.fat,
    this.source,
    this.category,
    this.isEstimated = false,
    this.servingLabel,
    this.servingGrams,
    this.fiber,
  });
  final String id;
  final String nameAr;
  final String nameEn;
  final double kcal;
  final double protein;
  final double carbs;
  final double fat;
  final String? source;
  final String? category;
  final bool isEstimated;
  final String? servingLabel;
  final double? servingGrams;
  final double? fiber;

  /// Never empty: the Arabic build falls back to the English name while a row
  /// is still untranslated, and the English build to the Arabic one.
  String name(bool arabic) {
    final ar = nameAr.trim();
    final en = nameEn.trim();
    if (arabic) return ar.isNotEmpty ? ar : en;
    return en.isNotEmpty ? en : ar;
  }
}

class FoodServing {
  const FoodServing({required this.label, required this.grams});
  final String label;
  final double grams;
}

class DiaryEntry {
  DiaryEntry({required this.id, required this.mealSlot, required this.nameAr, required this.grams, required this.kcal, required this.protein, required this.carbs, required this.fat});
  final String id;
  final String mealSlot;
  final String nameAr;
  final double grams;
  final double kcal;
  final double protein;
  final double carbs;
  final double fat;
}

class DayTotals {
  const DayTotals({this.kcal = 0, this.protein = 0, this.carbs = 0, this.fat = 0, this.entries = const []});
  final double kcal;
  final double protein;
  final double carbs;
  final double fat;
  final List<DiaryEntry> entries;

  bool get isEmpty => entries.isEmpty;
}

class NutritionDao {
  NutritionDao(this._db);
  final AppDatabase _db;
  Database get _d => _db.db;

  static String dateKey(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<int> foodCount() async {
    final rows = await _d.rawQuery('SELECT COUNT(*) AS c FROM foods WHERE deleted_at IS NULL');
    return (rows.first['c'] as int?) ?? 0;
  }

  /// Egyptian spelling drifts: فراخ/دجاج, عيش/خبز, بامية/باميا. A search for
  /// one has to find the other, or the library looks empty.
  static const _synonyms = <String, List<String>>{
    'فراخ': ['دجاج'],
    'دجاج': ['فراخ'],
    'لحمه': ['لحم'],
    'لحم': ['لحمه'],
    'باميه': ['باميا'],
    'باميا': ['باميه'],
    'بطاطا': ['بطاطس'],
    'بطاطس': ['بطاطا'],
    'جبن': ['جبنه'],
    'جبنه': ['جبن'],
    'عيش': ['خبز'],
    'خبز': ['عيش'],
    'مكرونه': ['معكرونه'],
    'معكرونه': ['مكرونه'],
    'سمك': ['اسماك'],
    'جمبري': ['روبيان'],
  };

  Future<List<Food>> searchFoods(String query, {int limit = 40}) async {
    final normalized = AppDatabase.normalizeForSearch(query);
    final where = <String>['deleted_at IS NULL'];
    final args = <Object?>[];
    for (final token in normalized.split(' ').where((t) => t.isNotEmpty)) {
      final alternatives = [token, ...?_synonyms[token]];
      where.add('(${List.filled(alternatives.length, r"search_text LIKE ? ESCAPE '\'").join(' OR ')})');
      for (final a in alternatives) {
        args.add('%${_like(a)}%');
      }
    }
    final rows = await _d.query(
      'foods',
      where: where.join(' AND '),
      whereArgs: args,
      // A name that starts with what he typed beats one that merely contains it.
      // Exact, then names that start with the query, then the everyday staples
      // before the long tail.
      // Exact name first, then names whose first word is the query (لبن بقري
      // beats لبنة), then anything else that starts with it, then the rest.
      orderBy: "CASE "
          "WHEN name_ar = '${_esc(normalized)}' OR lower(name_en) = '${_esc(normalized)}' THEN 0 "
          "WHEN name_ar LIKE '${_like(normalized)} %' ESCAPE '\\' OR lower(name_en) LIKE '${_like(normalized)} %' ESCAPE '\\' THEN 1 "
          "WHEN name_ar LIKE '${_like(normalized)}%' ESCAPE '\\' OR lower(name_en) LIKE '${_like(normalized)}%' ESCAPE '\\' THEN 2 "
          "WHEN search_text LIKE '%${_like(normalized)}%' ESCAPE '\\' THEN 3 ELSE 4 END, "
          "rank_weight, length(name_ar), name_ar",
      limit: limit,
    );
    return rows.map(_food).toList();
  }

  Food _food(Map<String, Object?> r) => Food(
        id: r['id'] as String,
        nameAr: (r['name_ar'] as String?) ?? '',
        nameEn: (r['name_en'] as String?) ?? '',
        kcal: ((r['kcal_100g'] as num?) ?? 0).toDouble(),
        protein: ((r['protein_100g'] as num?) ?? 0).toDouble(),
        carbs: ((r['carbs_100g'] as num?) ?? 0).toDouble(),
        fat: ((r['fat_100g'] as num?) ?? 0).toDouble(),
        source: r['source'] as String?,
        category: r['category_id'] as String?,
        isEstimated: (r['is_estimated'] as int? ?? 0) == 1,
        servingLabel: r['serving_label'] as String?,
        servingGrams: (r['serving_grams'] as num?)?.toDouble(),
        fiber: (r['fiber_100g'] as num?)?.toDouble(),
      );

  /// Serving sizes with grams, so a plate or a loaf can be logged without a scale.
  Future<List<FoodServing>> servings(String foodId) async {
    final rows = await _d.query('food_servings', where: 'food_id = ?', whereArgs: [foodId], orderBy: 'sort');
    return [for (final r in rows) FoodServing(label: r['label'] as String, grams: (r['grams'] as num).toDouble())];
  }

  /// Quotes the value for SQL. Used for equality, so wildcards stay literal.
  static String _esc(String s) => s.replaceAll("'", "''");

  /// Quotes for SQL and neutralises LIKE's own wildcards, so a search for «%»
  /// or «_» matches the character instead of everything.
  static String _like(String s) => _esc(s).replaceAll(r'\', r'\\').replaceAll('%', r'\%').replaceAll('_', r'\_');

  Future<Food?> food(String id) async {
    final rows = await _d.query('foods', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : _food(rows.first);
  }

  /// Logs a food. Macros are snapshotted so later edits to the catalogue never
  /// rewrite history.
  Future<void> logFood({
    required String foodId,
    required double grams,
    required String mealSlot,
    DateTime? at,
  }) async {
    final f = await food(foodId);
    if (f == null) return;
    final factor = grams / 100.0;
    await _d.insert('diary_entries', {
      'id': 'de_${DateTime.now().microsecondsSinceEpoch}',
      'date_key': dateKey(at ?? DateTime.now()),
      'meal_slot': mealSlot,
      'food_id': foodId,
      'qty_grams': grams,
      'snapshot_kcal': f.kcal * factor,
      'snapshot_protein': f.protein * factor,
      'snapshot_carbs': f.carbs * factor,
      'snapshot_fat': f.fat * factor,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<void> deleteEntry(String id) async {
    await _d.update('diary_entries', {'deleted_at': DateTime.now().millisecondsSinceEpoch}, where: 'id = ?', whereArgs: [id]);
  }

  Future<DayTotals> day(DateTime date) async {
    final rows = await _d.rawQuery('''
      SELECT de.id, de.meal_slot, de.qty_grams, de.snapshot_kcal, de.snapshot_protein, de.snapshot_carbs, de.snapshot_fat, f.name_ar
      FROM diary_entries de JOIN foods f ON f.id = de.food_id
      WHERE de.date_key = ? AND de.deleted_at IS NULL
      ORDER BY de.created_at
    ''', [dateKey(date)]);
    var kcal = 0.0, p = 0.0, c = 0.0, f = 0.0;
    final entries = <DiaryEntry>[];
    for (final r in rows) {
      kcal += ((r['snapshot_kcal'] as num?) ?? 0).toDouble();
      p += ((r['snapshot_protein'] as num?) ?? 0).toDouble();
      c += ((r['snapshot_carbs'] as num?) ?? 0).toDouble();
      f += ((r['snapshot_fat'] as num?) ?? 0).toDouble();
      entries.add(DiaryEntry(
        id: r['id'] as String,
        mealSlot: (r['meal_slot'] as String?) ?? 'other',
        nameAr: (r['name_ar'] as String?) ?? '',
        grams: ((r['qty_grams'] as num?) ?? 0).toDouble(),
        kcal: ((r['snapshot_kcal'] as num?) ?? 0).toDouble(),
        protein: ((r['snapshot_protein'] as num?) ?? 0).toDouble(),
        carbs: ((r['snapshot_carbs'] as num?) ?? 0).toDouble(),
        fat: ((r['snapshot_fat'] as num?) ?? 0).toDouble(),
      ));
    }
    return DayTotals(kcal: kcal, protein: p, carbs: c, fat: f, entries: entries);
  }
}
