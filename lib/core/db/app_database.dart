import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Local-first SQLite store. sqflite with hand-written, versioned migrations.
class AppDatabase {
  AppDatabase._(this.db);
  final Database db;

  static const int schemaVersion = 8;
  static const String _seedAsset = 'assets/seed/exercises.json';
  static const String _foodsAsset = 'assets/seed/foods.json';
  static const String _programsAsset = 'assets/seed/programs.json';

  static Future<AppDatabase> open({String? path}) async {
    final dbPath = path ?? p.join(await getDatabasesPath(), 'fiteg.db');
    final database = await openDatabase(
      dbPath,
      version: schemaVersion,
      onConfigure: (d) async {
        await d.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (d, version) async {
        await _createSchema(d);
      },
      onUpgrade: _upgrade,
    );
    final instance = AppDatabase._(database);
    await instance._seedIfEmpty();
    return instance;
  }

  /// Used by tests with an in-memory factory.
  static Future<AppDatabase> openWith(DatabaseFactory factory, {String path = ':memory:'}) async {
    final database = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        onConfigure: (d) async => d.execute('PRAGMA foreign_keys = ON'),
        onCreate: (d, version) async => _createSchema(d),
        onUpgrade: _upgrade,
      ),
    );
    final instance = AppDatabase._(database);
    await instance._seedIfEmpty();
    return instance;
  }

  Future<void> close() => db.close();

  static Future<void> _upgrade(Database d, int from, int to) async {
    // Migrations are additive and numbered; v1 is the initial schema. Every
    // step is tolerant: a database that already carries a column (an older
    // build, or a half-applied upgrade) must not stop the app from opening.
    Future<void> step(String sql) async {
      try {
        await d.execute(sql);
      } catch (e) {
        final message = e.toString().toLowerCase();
        // Only a column/table that is already there is safe to skip: that is a
        // database which already carries the change. Anything else is a real
        // migration failure and must surface instead of being swallowed.
        final alreadyApplied = message.contains('duplicate column') ||
            message.contains('already exists') ||
            message.contains('duplicate column name');
        if (!alreadyApplied) rethrow;
        // ignore: avoid_print
        print('FitEG migration already applied: $sql -> $e');
      }
    }

    if (from < 2) {
      await step('ALTER TABLE exercises ADD COLUMN anim3d TEXT');
    }
    if (from < 3) {
      await step('ALTER TABLE foods ADD COLUMN is_estimated INTEGER NOT NULL DEFAULT 0');
      await step('ALTER TABLE foods ADD COLUMN serving_note TEXT');
      await step('ALTER TABLE foods ADD COLUMN rank_weight INTEGER NOT NULL DEFAULT 100');
      await step('CREATE TABLE IF NOT EXISTS food_servings ('
          'id TEXT PRIMARY KEY, food_id TEXT NOT NULL REFERENCES foods(id) ON DELETE CASCADE, '
          'label TEXT NOT NULL, grams REAL NOT NULL, sort INTEGER NOT NULL DEFAULT 0)');
    }
    if (from < 8) {
      // What he changed and when: the fixed facts are not counters, so their
      // story is kept as dated rows instead of a single current value.
      await step('CREATE TABLE IF NOT EXISTS profile_changes ('
          'id TEXT PRIMARY KEY, field TEXT NOT NULL, old_value TEXT, new_value TEXT, '
          'changed_at INTEGER NOT NULL)');
    }
    if (from < 7) {
      // Walking and running: one row per day, plus the sessions started here.
      await step('CREATE TABLE IF NOT EXISTS activity_days ('
          'date_key TEXT PRIMARY KEY, steps INTEGER NOT NULL DEFAULT 0, '
          'distance_m REAL NOT NULL DEFAULT 0, active_min INTEGER NOT NULL DEFAULT 0, '
          "kcal INTEGER NOT NULL DEFAULT 0, source TEXT NOT NULL DEFAULT 'manual')");
      await step('CREATE TABLE IF NOT EXISTS walk_sessions ('
          'id TEXT PRIMARY KEY, started_at INTEGER NOT NULL, minutes INTEGER NOT NULL DEFAULT 0, '
          "distance_m REAL NOT NULL DEFAULT 0, kind TEXT NOT NULL DEFAULT 'walk')");
    }
    if (from < 6) {
      // Sleep stages and the source that measured them: a night is only worth
      // charting when we know where its numbers came from.
      await step('ALTER TABLE sleep_logs ADD COLUMN deep_min INTEGER NOT NULL DEFAULT 0');
      await step('ALTER TABLE sleep_logs ADD COLUMN light_min INTEGER NOT NULL DEFAULT 0');
      await step('ALTER TABLE sleep_logs ADD COLUMN rem_min INTEGER NOT NULL DEFAULT 0');
      await step('ALTER TABLE sleep_logs ADD COLUMN awake_min INTEGER NOT NULL DEFAULT 0');
      await step('ALTER TABLE sleep_logs ADD COLUMN in_bed_min INTEGER NOT NULL DEFAULT 0');
      await step('ALTER TABLE sleep_logs ADD COLUMN efficiency INTEGER');
      await step("ALTER TABLE sleep_logs ADD COLUMN source TEXT NOT NULL DEFAULT 'manual'");
    }
    if (from < 5) {
      // The ready-made program library: both names, both covers, and the
      // order the twelve systems appear in.
      await step('ALTER TABLE programs ADD COLUMN name_ar TEXT');
      await step('ALTER TABLE programs ADD COLUMN name_en TEXT');
      await step('ALTER TABLE programs ADD COLUMN tagline_ar TEXT');
      await step('ALTER TABLE programs ADD COLUMN tagline_en TEXT');
      await step('ALTER TABLE programs ADD COLUMN cover_ar TEXT');
      await step('ALTER TABLE programs ADD COLUMN cover_en TEXT');
      await step('ALTER TABLE programs ADD COLUMN days_count INTEGER');
      await step('ALTER TABLE programs ADD COLUMN sort_order INTEGER NOT NULL DEFAULT 0');
      await step('ALTER TABLE program_days ADD COLUMN name_en TEXT');
    }
  }

  static Future<void> _createSchema(Database d) async {
    for (final statement in _schema) {
      await d.execute(statement);
    }
    for (final statement in _indexes) {
      await d.execute(statement);
    }
  }

  /// Seeds the exercise catalog from the bundled asset the first time the
  /// database is created, and re-seeds when the asset version increases.
  Future<void> _seedIfEmpty() async {
    try {
      await _seedIfNeeded();
    } catch (e, st) {
      // A seed that fails must leave the app usable with whatever is there.
      // ignore: avoid_print
      print('FitEG seed failed: $e\n$st');
    }
  }

  /// Writes a seeded row without ever deleting the one already there.
  ///
  /// `INSERT OR REPLACE` is a delete followed by an insert, and the delete is
  /// refused by any row of his that points at the seed (a program day's
  /// exercise, a session's exercise, a diary entry's food) because those
  /// foreign keys are ON DELETE RESTRICT. One refused delete rolled the whole
  /// seed back, so an installed app never took a new program or a new food.
  Future<void> _upsertSeed(Transaction txn, String table, Map<String, Object?> values) async {
    final columns = values.keys.toList();
    final placeholders = List<String>.filled(columns.length, '?').join(', ');
    final updates = columns.where((c) => c != 'id').map((c) => '$c = excluded.$c').join(', ');
    await txn.rawInsert(
      'INSERT INTO $table (${columns.join(', ')}) VALUES ($placeholders) '
      'ON CONFLICT(id) DO UPDATE SET $updates',
      values.values.toList(),
    );
  }

  Future<void> _seedIfNeeded() async {
    final existing = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM exercises')) ?? 0;
    final currentVersion = int.tryParse(await _getSyncValue('seed_version') ?? '0') ?? 0;
    if (existing > 0 && currentVersion >= _seedVersion) return;
    final raw = await rootBundle.loadString(_seedAsset);
    final data = json.decode(raw) as Map<String, Object?>;
    final muscles = (data['muscles'] as List<Object?>).cast<Map<String, Object?>>();
    final equipment = (data['equipment'] as List<Object?>).cast<Map<String, Object?>>();
    final exercises = (data['exercises'] as List<Object?>).cast<Map<String, Object?>>();
    await db.transaction((txn) async {
      for (final m in muscles) {
        await txn.insert('muscles', {
          'code': m['code'],
          'name_ar': m['ar'],
          'name_en': m['en'],
          'region': m['region'],
          'parent_code': m['parent'],
          'sort': m['sort'] ?? 0,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final e in equipment) {
        await txn.insert('equipment', {
          'code': e['code'],
          'name_ar': e['ar'],
          'name_en': e['en'],
          'category': e['category'],
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final x in exercises) {
        final slug = x['slug'] as String;
        await _upsertSeed(txn, 'exercises', {
          'id': 'ex_$slug',
          'slug': slug,
          'name_ar': x['ar'],
          'name_en': x['en'],
          'primary_muscle_code': x['primary'],
          'equipment_code': x['equipment'],
          'movement_pattern': x['pattern'],
          'mechanic': x['mechanic'],
          'difficulty': x['difficulty'] ?? 2,
          'instructions_ar': x['steps_ar'],
          'instructions_en': x['steps_en'],
          'breathing_ar': x['breath_ar'],
          'breathing_en': x['breath_en'],
          'mistakes_ar': x['mistakes_ar'],
          'mistakes_en': x['mistakes_en'],
          'tips_ar': x['tips_ar'],
          'tips_en': x['tips_en'],
          'search_text': _normalize('${x['ar']} ${x['en']}'),
          'media_kind': x['media'] == null ? null : 'image',
          'media_path': x['media'],
          'media_license': x['media_license'],
          'media_attribution': x['media_credit'],
          'anim3d': x['anim3d'],
          'updated_at': DateTime.now().millisecondsSinceEpoch,
        });
        for (final s in (x['secondary'] as List<Object?>? ?? const [])) {
          await txn.insert('exercise_muscles', {
            'exercise_id': 'ex_$slug',
            'muscle_code': s as String,
            'role': 'secondary',
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }
      // Foods: USDA SR Legacy + Egyptian dishes marked as estimates.
      // Foods are re-seeded whenever the asset version moves: the library is
      // curated data, so a new version replaces the old rows. Anything he
      // added himself (is_custom = 1) survives.
      final foodsRaw = json.decode(await rootBundle.loadString(_foodsAsset)) as Map<String, Object?>;
      // A seeded food his diary or a saved meal points at is updated in place,
      // never removed: the foreign key on those rows is RESTRICT, and a refused
      // delete would take the whole seed with it. Only a seeded food nothing
      // points at is dropped.
      await txn.rawDelete(
        'DELETE FROM foods WHERE is_custom = 0 AND id NOT IN ('
        'SELECT food_id FROM diary_entries WHERE food_id IS NOT NULL '
        'UNION SELECT food_id FROM saved_meal_items)',
      );
      await txn.delete('food_categories');
      final categories = (foodsRaw['categories'] as List<Object?>?)?.cast<Map<String, Object?>>() ?? const [];
      for (final c in categories) {
        await _upsertSeed(txn, 'food_categories', {
          'id': c['id'],
          'name_ar': c['ar'],
          'name_en': c['en'],
          'sort': c['sort'] ?? 0,
        });
      }
      for (final f in (foodsRaw['foods'] as List<Object?>).cast<Map<String, Object?>>()) {
        // A duplicate of a row we already seed keeps its entry in the data file
        // but is not inserted twice: one food, one row in the list.
        if ((f['merged_into'] as String?)?.isNotEmpty ?? false) continue;
        final id = 'fd_${f['slug']}';
        final servings = (f['servings'] as List<Object?>?)?.cast<Map<String, Object?>>() ?? const [];
        final first = servings.isEmpty ? null : servings.first;
        final alt = (f['alt'] as List<Object?>?)?.cast<String>() ?? const <String>[];
        await _upsertSeed(txn, 'foods', {
          'id': id,
          'slug': f['slug'],
          'name_ar': f['ar'],
          'name_en': f['en'],
          'category_id': f['category'],
          'kcal_100g': f['kcal'],
          'protein_100g': f['protein'] ?? 0,
          'carbs_100g': f['carbs'] ?? 0,
          'fat_100g': f['fat'] ?? 0,
          'fiber_100g': f['fiber'],
          'sodium_mg': f['sodium'],
          'serving_label': first?['label'] ?? '100 جم',
          'serving_grams': first?['grams'] ?? 100,
          'is_estimated': (f['estimated'] == true) ? 1 : 0,
          'rank_weight': _rankWeight(_normalize(f['ar'] as String)),
          'source': f['source'],
          'source_ref': f['ref'],
          'search_text': _normalize('${f['ar']} ${f['en']} ${alt.join(' ')}'),
        });
        for (var i = 0; i < servings.length; i++) {
          await txn.insert('food_servings', {
            'id': '${id}_s$i',
            'food_id': id,
            'label': servings[i]['label'],
            'grams': servings[i]['grams'],
            'sort': i,
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }
      await _seedPrograms(txn, data);
      await _seedLibraryPrograms(txn);
      await txn.insert('sync_state', {'key': 'seed_version', 'value': '$_seedVersion'}, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  /// The built-in 12-week, five-day program, in rotation order. Stored
  /// once; a session started from a day is ordered by the primary-muscle-first
  /// rule in SessionDao, so the stored order is the one the program prescribes.
  Future<void> _seedPrograms(Transaction txn, Map<String, Object?> data) async {
    final programs = (data['programs'] as List<Object?>?)?.cast<Map<String, Object?>>() ?? const [];
    if (programs.isEmpty) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final p in programs) {
      final programId = p['id'] as String;
      await txn.insert('programs', {
        'id': programId,
        'name': p['name'],
        'split_type': p['split'],
        'level': p['level'],
        'is_template': 0,
        'notes': p['notes'],
        'created_at': now,
        'updated_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      final days = (p['days'] as List<Object?>).cast<Map<String, Object?>>();
      // The days are rebuilt from the seed, so a changed row lands on a phone
      // that already holds the program. A session that points at a day loses
      // the link and keeps its own copy of what was trained.
      await txn.delete('program_days', where: 'program_id = ?', whereArgs: [programId]);
      for (var d = 0; d < days.length; d++) {
        final day = days[d];
        final dayId = '${programId}_d$d';
        await txn.insert('program_days', {
          'id': dayId,
          'program_id': programId,
          'day_index': d,
          'name': day['name'],
          'is_rest': 0,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
        final items = (day['exercises'] as List<Object?>).cast<Map<String, Object?>>();
        for (var i = 0; i < items.length; i++) {
          final item = items[i];
          await txn.insert('program_exercises', {
            'id': '${dayId}_e$i',
            'program_day_id': dayId,
            'exercise_id': 'ex_${item['slug']}',
            'order_index': i,
            'target_sets': item['sets'],
            'reps_min': item['repsMin'],
            'reps_max': item['repsMax'],
            'notes': item['repsText'],
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }
    }
  }

  static const int _seedVersion = 35;

  /// The ready-made library: twelve systems, each with an Arabic and an
  /// English cover. Rows are updated in place by id so a session already
  /// started from a day keeps pointing at the same program and day.
  Future<void> _seedLibraryPrograms(Transaction txn) async {
    final raw = await rootBundle.loadString(_programsAsset);
    final data = json.decode(raw) as Map<String, Object?>;
    final programs = (data['programs'] as List<Object?>).cast<Map<String, Object?>>();
    final now = DateTime.now().millisecondsSinceEpoch;
    for (var order = 0; order < programs.length; order++) {
      final p = programs[order];
      final id = p['id'] as String;
      final row = <String, Object?>{
        'name': p['name_ar'],
        'name_ar': p['name_ar'],
        'name_en': p['name_en'],
        'tagline_ar': p['tagline_ar'],
        'tagline_en': p['tagline_en'],
        'cover_ar': p['cover_ar'],
        'cover_en': p['cover_en'],
        'days_count': p['days_count'],
        'sort_order': order,
        'split_type': p['split'],
        'level': 2,
        'is_template': 1,
        'updated_at': now,
      };
      final exists = (await txn.query('programs', columns: ['id'], where: 'id = ?', whereArgs: [id], limit: 1)).isNotEmpty;
      if (exists) {
        await txn.update('programs', row, where: 'id = ?', whereArgs: [id]);
      } else {
        await txn.insert('programs', {...row, 'id': id, 'created_at': now});
      }
      final days = (p['days'] as List<Object?>).cast<Map<String, Object?>>();
      for (var d = 0; d < days.length; d++) {
        final day = days[d];
        final dayId = '${id}_d$d';
        final dayRow = <String, Object?>{
          'program_id': id,
          'day_index': d,
          'name': day['name_ar'],
          'name_en': day['name_en'],
          'is_rest': 0,
        };
        final dayExists =
            (await txn.query('program_days', columns: ['id'], where: 'id = ?', whereArgs: [dayId], limit: 1)).isNotEmpty;
        if (dayExists) {
          await txn.update('program_days', dayRow, where: 'id = ?', whereArgs: [dayId]);
        } else {
          await txn.insert('program_days', {...dayRow, 'id': dayId});
        }
        await txn.delete('program_exercises', where: 'program_day_id = ?', whereArgs: [dayId]);
        final items = (day['exercises'] as List<Object?>).cast<Map<String, Object?>>();
        for (var i = 0; i < items.length; i++) {
          final item = items[i];
          await txn.insert('program_exercises', {
            'id': '${dayId}_e$i',
            'program_day_id': dayId,
            'exercise_id': 'ex_${item['slug']}',
            'order_index': i,
            'target_sets': item['sets'],
            'reps_min': item['repsMin'],
            'reps_max': item['repsMax'],
            'rest_seconds': 90,
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }
    }
  }

  Future<String?> _getSyncValue(String key) async {
    final rows = await db.query('sync_state', where: 'key = ?', whereArgs: [key], limit: 1);
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  /// Arabic-aware normalisation used for search: strips diacritics, unifies
  /// alef/hamza and ya/ta-marbuta forms, lowercases Latin.
  static String _normalize(String input) {
    var s = input.toLowerCase().trim();
    const diacritics = ['\u064B', '\u064C', '\u064D', '\u064E', '\u064F', '\u0650', '\u0651', '\u0652', '\u0670', '\u0640'];
    for (final d in diacritics) {
      s = s.replaceAll(d, '');
    }
    s = s
        .replaceAll(RegExp('[أإآٱ]'), 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي');
    return s.replaceAll(RegExp(r'\s+'), ' ');
  }

  static String normalizeForSearch(String input) => _normalize(input);

  /// How everyday a food is, for search ranking. Lower comes first: the ten
  /// things he actually eats most sit at the top of their own search.
  static const _staples = <String, int>{
    'فول مدمس': 1, 'طعميه': 2, 'كشري': 3, 'عيش بلدي': 4, 'ارز ابيض مسلوق': 5,
    'دجاج مشوي': 6, 'جبنه بيضاء': 7, 'بيض مسلوق': 8, 'لبن': 9, 'مكرونه': 10,
    'لحم': 11, 'سمك': 12, 'بطاطس': 13, 'ملوخيه': 14, 'باميه': 15,
    'سلطه': 16, 'زبادي': 17, 'شاي': 18, 'قهوه': 19, 'عسل': 20,
  };

  static int _rankWeight(String normalizedName) {
    for (final entry in _staples.entries) {
      if (normalizedName == entry.key) return entry.value;
    }
    for (final entry in _staples.entries) {
      if (normalizedName.startsWith(entry.key)) return entry.value + 30;
    }
    return 100;
  }

  static const List<String> _schema = [
    '''CREATE TABLE profiles (
      id TEXT PRIMARY KEY,
      display_name TEXT,
      birth_date TEXT,
      gender TEXT,
      height_cm REAL,
      weight_kg REAL,
      target_weight_kg REAL,
      activity_level INTEGER,
      goal TEXT,
      unit_system TEXT,
      locale TEXT,
      theme_mode TEXT,
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL,
      deleted_at INTEGER,
      dirty INTEGER NOT NULL DEFAULT 1
    )''',
    '''CREATE TABLE app_settings (
      key TEXT PRIMARY KEY,
      value TEXT,
      updated_at INTEGER NOT NULL
    )''',
    '''CREATE TABLE muscles (
      id TEXT PRIMARY KEY,
      code TEXT NOT NULL UNIQUE,
      name_ar TEXT NOT NULL,
      name_en TEXT NOT NULL,
      parent_code TEXT,
      region TEXT,
      view TEXT,
      sort INTEGER NOT NULL DEFAULT 0
    )''',
    '''CREATE TABLE equipment (
      id TEXT PRIMARY KEY,
      code TEXT NOT NULL UNIQUE,
      name_ar TEXT NOT NULL,
      name_en TEXT NOT NULL,
      category TEXT
    )''',
    '''CREATE TABLE exercises (
      id TEXT PRIMARY KEY,
      slug TEXT NOT NULL UNIQUE,
      name_ar TEXT NOT NULL,
      name_en TEXT NOT NULL,
      primary_muscle_code TEXT NOT NULL,
      equipment_code TEXT,
      movement_pattern TEXT,
      mechanic TEXT,
      difficulty INTEGER NOT NULL DEFAULT 2,
      instructions_ar TEXT,
      instructions_en TEXT,
      breathing_ar TEXT,
      breathing_en TEXT,
      mistakes_ar TEXT,
      mistakes_en TEXT,
      tips_ar TEXT,
      tips_en TEXT,
      search_text TEXT,
      media_kind TEXT,
      media_path TEXT,
      media_license TEXT,
      media_attribution TEXT,
      anim3d TEXT,
      is_custom INTEGER NOT NULL DEFAULT 0,
      created_at INTEGER,
      updated_at INTEGER,
      deleted_at INTEGER,
      dirty INTEGER NOT NULL DEFAULT 0
    )''',
    '''CREATE TABLE exercise_muscles (
      exercise_id TEXT NOT NULL REFERENCES exercises(id) ON DELETE CASCADE,
      muscle_code TEXT NOT NULL,
      role TEXT NOT NULL,
      PRIMARY KEY (exercise_id, muscle_code)
    )''',
    '''CREATE TABLE exercise_alternatives (
      exercise_id TEXT NOT NULL REFERENCES exercises(id) ON DELETE CASCADE,
      alternative_id TEXT NOT NULL REFERENCES exercises(id) ON DELETE CASCADE,
      reason TEXT,
      PRIMARY KEY (exercise_id, alternative_id)
    )''',
    '''CREATE TABLE favorites (
      id TEXT PRIMARY KEY,
      entity_type TEXT NOT NULL,
      entity_id TEXT NOT NULL,
      created_at INTEGER NOT NULL,
      UNIQUE (entity_type, entity_id)
    )''',
    '''CREATE TABLE programs (
      id TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      name_ar TEXT,
      name_en TEXT,
      tagline_ar TEXT,
      tagline_en TEXT,
      cover_ar TEXT,
      cover_en TEXT,
      days_count INTEGER,
      sort_order INTEGER NOT NULL DEFAULT 0,
      split_type TEXT,
      level INTEGER,
      is_template INTEGER NOT NULL DEFAULT 0,
      notes TEXT,
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL,
      deleted_at INTEGER
    )''',
    '''CREATE TABLE program_days (
      id TEXT PRIMARY KEY,
      program_id TEXT NOT NULL REFERENCES programs(id) ON DELETE CASCADE,
      day_index INTEGER NOT NULL,
      name TEXT,
      name_en TEXT,
      is_rest INTEGER NOT NULL DEFAULT 0,
      weekday_hint INTEGER
    )''',
    '''CREATE TABLE program_exercises (
      id TEXT PRIMARY KEY,
      program_day_id TEXT NOT NULL REFERENCES program_days(id) ON DELETE CASCADE,
      exercise_id TEXT NOT NULL REFERENCES exercises(id) ON DELETE RESTRICT,
      order_index INTEGER NOT NULL,
      target_sets INTEGER,
      reps_min INTEGER,
      reps_max INTEGER,
      target_weight_kg REAL,
      rest_seconds INTEGER,
      rpe_target REAL,
      rir_target INTEGER,
      notes TEXT
    )''',
    '''CREATE TABLE sessions (
      id TEXT PRIMARY KEY,
      program_id TEXT REFERENCES programs(id) ON DELETE SET NULL,
      program_day_id TEXT REFERENCES program_days(id) ON DELETE SET NULL,
      name TEXT,
      started_at INTEGER NOT NULL,
      ended_at INTEGER,
      status TEXT NOT NULL DEFAULT 'in_progress',
      notes TEXT,
      total_volume_kg REAL NOT NULL DEFAULT 0,
      total_sets INTEGER NOT NULL DEFAULT 0,
      total_reps INTEGER NOT NULL DEFAULT 0,
      updated_at INTEGER NOT NULL,
      deleted_at INTEGER
    )''',
    '''CREATE TABLE session_exercises (
      id TEXT PRIMARY KEY,
      session_id TEXT NOT NULL REFERENCES sessions(id) ON DELETE CASCADE,
      exercise_id TEXT NOT NULL REFERENCES exercises(id) ON DELETE RESTRICT,
      order_index INTEGER NOT NULL,
      notes TEXT
    )''',
    '''CREATE TABLE sets (
      id TEXT PRIMARY KEY,
      session_exercise_id TEXT NOT NULL REFERENCES session_exercises(id) ON DELETE CASCADE,
      set_index INTEGER NOT NULL,
      weight_kg REAL,
      reps INTEGER,
      rpe REAL,
      is_warmup INTEGER NOT NULL DEFAULT 0,
      is_drop_set INTEGER NOT NULL DEFAULT 0,
      rest_seconds INTEGER,
      completed_at INTEGER
    )''',
    '''CREATE TABLE personal_records (
      id TEXT PRIMARY KEY,
      exercise_id TEXT NOT NULL REFERENCES exercises(id) ON DELETE CASCADE,
      kind TEXT NOT NULL,
      value REAL NOT NULL,
      session_id TEXT,
      set_id TEXT,
      achieved_at INTEGER NOT NULL
    )''',
    '''CREATE TABLE food_categories (
      id TEXT PRIMARY KEY,
      name_ar TEXT NOT NULL,
      name_en TEXT NOT NULL,
      sort INTEGER NOT NULL DEFAULT 0
    )''',
    '''CREATE TABLE foods (
      id TEXT PRIMARY KEY,
      slug TEXT NOT NULL UNIQUE,
      name_ar TEXT NOT NULL,
      name_en TEXT NOT NULL,
      category_id TEXT,
      state TEXT,
      kcal_100g REAL NOT NULL,
      protein_100g REAL,
      carbs_100g REAL,
      fat_100g REAL,
      fiber_100g REAL,
      sodium_mg REAL,
      serving_label TEXT,
      serving_grams REAL,
      source TEXT,
      source_ref TEXT,
      verified_at TEXT,
      search_text TEXT,
      is_estimated INTEGER NOT NULL DEFAULT 0,
      rank_weight INTEGER NOT NULL DEFAULT 100,
      serving_note TEXT,
      is_custom INTEGER NOT NULL DEFAULT 0,
      deleted_at INTEGER
    )''',
    '''CREATE TABLE food_servings (
      id TEXT PRIMARY KEY,
      food_id TEXT NOT NULL REFERENCES foods(id) ON DELETE CASCADE,
      label TEXT NOT NULL,
      grams REAL NOT NULL,
      sort INTEGER NOT NULL DEFAULT 0
    )''',
    '''CREATE TABLE diary_entries (
      id TEXT PRIMARY KEY,
      date_key TEXT NOT NULL,
      meal_slot TEXT NOT NULL,
      food_id TEXT REFERENCES foods(id) ON DELETE RESTRICT,
      qty_grams REAL,
      qty_servings REAL,
      snapshot_kcal REAL,
      snapshot_protein REAL,
      snapshot_carbs REAL,
      snapshot_fat REAL,
      created_at INTEGER NOT NULL,
      deleted_at INTEGER
    )''',
    '''CREATE TABLE saved_meals (
      id TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      notes TEXT,
      created_at INTEGER NOT NULL
    )''',
    '''CREATE TABLE saved_meal_items (
      id TEXT PRIMARY KEY,
      saved_meal_id TEXT NOT NULL REFERENCES saved_meals(id) ON DELETE CASCADE,
      food_id TEXT NOT NULL REFERENCES foods(id) ON DELETE RESTRICT,
      qty_grams REAL NOT NULL
    )''',
    '''CREATE TABLE nutrition_targets (
      id TEXT PRIMARY KEY,
      effective_from TEXT NOT NULL,
      kcal REAL,
      protein_g REAL,
      carbs_g REAL,
      fat_g REAL,
      water_ml REAL,
      method TEXT,
      activity_factor REAL
    )''',
    '''CREATE TABLE water_logs (
      date_key TEXT PRIMARY KEY,
      amount_ml REAL NOT NULL DEFAULT 0,
      updated_at INTEGER NOT NULL
    )''',
    '''CREATE TABLE weight_logs (
      id TEXT PRIMARY KEY,
      measured_at INTEGER NOT NULL,
      weight_kg REAL NOT NULL,
      note TEXT
    )''',
    '''CREATE TABLE measurements (
      id TEXT PRIMARY KEY,
      measured_at INTEGER NOT NULL,
      chest REAL,
      waist REAL,
      hips REAL,
      arm_l REAL,
      arm_r REAL,
      thigh_l REAL,
      thigh_r REAL,
      calf_l REAL,
      calf_r REAL,
      neck REAL,
      note TEXT
    )''',
    '''CREATE TABLE progress_photos (
      id TEXT PRIMARY KEY,
      taken_at INTEGER NOT NULL,
      file_path TEXT NOT NULL,
      note TEXT
    )''',
    '''CREATE TABLE activity_days (
      date_key TEXT PRIMARY KEY,
      steps INTEGER NOT NULL DEFAULT 0,
      distance_m REAL NOT NULL DEFAULT 0,
      active_min INTEGER NOT NULL DEFAULT 0,
      kcal INTEGER NOT NULL DEFAULT 0,
      source TEXT NOT NULL DEFAULT 'manual'
    )''',
    '''CREATE TABLE walk_sessions (
      id TEXT PRIMARY KEY,
      started_at INTEGER NOT NULL,
      minutes INTEGER NOT NULL DEFAULT 0,
      distance_m REAL NOT NULL DEFAULT 0,
      kind TEXT NOT NULL DEFAULT 'walk'
    )''',
    '''CREATE TABLE sleep_logs (
      id TEXT PRIMARY KEY,
      date_key TEXT NOT NULL UNIQUE,
      bedtime INTEGER,
      wake_time INTEGER,
      duration_min INTEGER,
      deep_min INTEGER NOT NULL DEFAULT 0,
      light_min INTEGER NOT NULL DEFAULT 0,
      rem_min INTEGER NOT NULL DEFAULT 0,
      awake_min INTEGER NOT NULL DEFAULT 0,
      in_bed_min INTEGER NOT NULL DEFAULT 0,
      efficiency INTEGER,
      source TEXT NOT NULL DEFAULT 'manual',
      quality INTEGER,
      note TEXT
    )''',
    '''CREATE TABLE recovery_logs (
      id TEXT PRIMARY KEY,
      date_key TEXT NOT NULL UNIQUE,
      energy INTEGER,
      fatigue INTEGER,
      soreness INTEGER,
      stress INTEGER,
      pain_note TEXT
    )''',
    '''CREATE TABLE profile_changes (
      id TEXT PRIMARY KEY,
      field TEXT NOT NULL,
      old_value TEXT,
      new_value TEXT,
      changed_at INTEGER NOT NULL
    )''',
    '''CREATE TABLE outbox (
      id TEXT PRIMARY KEY,
      entity_type TEXT NOT NULL,
      entity_id TEXT NOT NULL,
      op TEXT NOT NULL,
      payload_json TEXT,
      attempts INTEGER NOT NULL DEFAULT 0,
      next_retry_at INTEGER,
      created_at INTEGER NOT NULL
    )''',
    '''CREATE TABLE sync_state (
      key TEXT PRIMARY KEY,
      value TEXT
    )''',
    '''CREATE TABLE conflict_log (
      id TEXT PRIMARY KEY,
      entity_type TEXT NOT NULL,
      entity_id TEXT NOT NULL,
      local_json TEXT,
      remote_json TEXT,
      resolution TEXT,
      resolved_at INTEGER
    )''',
  ];

  static const List<String> _indexes = [
    'CREATE INDEX idx_exercises_muscle ON exercises(primary_muscle_code)',
    'CREATE INDEX idx_exercises_equipment ON exercises(equipment_code)',
    'CREATE INDEX idx_exercises_difficulty ON exercises(difficulty)',
    'CREATE INDEX idx_exercise_muscles_muscle ON exercise_muscles(muscle_code)',
    'CREATE INDEX idx_favorites_entity ON favorites(entity_type, entity_id)',
    'CREATE INDEX idx_program_days_program ON program_days(program_id)',
    'CREATE INDEX idx_program_exercises_day ON program_exercises(program_day_id, order_index)',
    'CREATE INDEX idx_sessions_started ON sessions(started_at)',
    'CREATE INDEX idx_session_exercises_session ON session_exercises(session_id, order_index)',
    'CREATE INDEX idx_sets_session_exercise ON sets(session_exercise_id)',
    'CREATE INDEX idx_pr_exercise ON personal_records(exercise_id, kind)',
    'CREATE INDEX idx_diary_date ON diary_entries(date_key)',
    'CREATE INDEX idx_foods_category ON foods(category_id)',
    'CREATE INDEX idx_weight_logs_measured ON weight_logs(measured_at)',
    'CREATE INDEX idx_outbox_next ON outbox(next_retry_at)',
  ];
}
