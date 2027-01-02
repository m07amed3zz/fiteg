import 'dart:convert';
import 'dart:math' as math;

import 'package:sqflite/sqflite.dart' show ConflictAlgorithm;

import '../db/app_database.dart';
import '../db/dao/nutrition_dao.dart';
import '../db/dao/profile_dao.dart';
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
      // The day is stamped with its own last write, not with "now": a day he
      // has not touched for a week must not look newer than the account's copy
      // just because the app was opened today.
      final DateTime stamp = await _lastWrite(day, key);
      // The copy already on this phone may hold more than the live tables do -
      // a day pulled back from the account, or one restored on a new phone -
      // and that copy must not be overwritten by today's smaller numbers.
      final Map<String, Object?>? stored = await _storedDay(key);
      final DateTime? storedStamp = stored == null ? null : DateTime.tryParse((stored['synced_at'] as String?) ?? '');
      final Map<String, Object?> merged = _mergeDay(local: data, localStamp: stamp, other: stored, otherStamp: storedStamp);
      final DateTime finalStamp = storedStamp != null && storedStamp.isAfter(stamp) ? storedStamp : stamp;
      await _set('day:$key', jsonEncode(<String, Object?>{...merged, 'synced_at': finalStamp.toUtc().toIso8601String()}));
      out.add(SyncDoc(
        entity: 'day',
        id: key,
        data: merged,
        updatedAt: finalStamp,
      ));
    }
    return out;
  }

  /// When this day was last written on this phone: water, a meal, a finished
  /// session or a weigh-in, whichever came last.
  Future<DateTime> _lastWrite(DateTime day, String key) async {
    final int start = _startOf(day);
    final int end = _startOf(day.add(const Duration(days: 1)));
    int last = start;
    void take(Object? value) {
      final int? ms = (value as num?)?.toInt();
      if (ms != null && ms > last) last = ms;
    }

    final water = await _db.db.rawQuery('SELECT updated_at FROM water_logs WHERE date_key = ? LIMIT 1', [key]);
    if (water.isNotEmpty) take(water.first['updated_at']);
    final meals = await _db.db.rawQuery(
      'SELECT MAX(created_at) AS at FROM diary_entries WHERE date_key = ? AND deleted_at IS NULL',
      [key],
    );
    if (meals.isNotEmpty) take(meals.first['at']);
    final sessions = await _db.db.rawQuery(
      'SELECT MAX(COALESCE(ended_at, updated_at)) AS at FROM sessions WHERE deleted_at IS NULL AND started_at >= ? AND started_at < ?',
      [start, end],
    );
    if (sessions.isNotEmpty) take(sessions.first['at']);
    final weight = await _db.db.rawQuery(
      'SELECT MAX(measured_at) AS at FROM weight_logs WHERE measured_at >= ? AND measured_at < ?',
      [start, end],
    );
    if (weight.isNotEmpty) take(weight.first['at']);
    return DateTime.fromMillisecondsSinceEpoch(last);
  }

  static int _startOf(DateTime day) =>
      DateTime(day.year, day.month, day.day).millisecondsSinceEpoch;

  /// The numbers a day is counted by. Two copies of the same day never add up
  /// to double and never delete each other: the larger value wins, so a phone
  /// that spent the day offline and the account's copy end up as one day with
  /// everything on it.
  static const List<String> _counted = <String>[
    'kcal',
    'protein',
    'carbs',
    'fat',
    'meals',
    'water_ml',
    'workouts',
    'sets',
    'reps',
    'volume_kg',
  ];

  /// Merges pulled days into this phone, by date.
  ///
  /// [merge] off is the old "newest wins" behaviour, kept for the one case it
  /// is right: a straight restore that must not invent numbers.
  Future<int> applyDayDocs(List<SyncDoc> docs, {bool merge = true}) async {
    int kept = 0;
    for (final doc in docs) {
      if (doc.entity != 'day') continue;
      final key = 'day:${doc.id}';
      final Map<String, Object?>? local = await _storedDay(key);
      final DateTime? localStamp = local == null ? null : DateTime.tryParse((local['synced_at'] as String?) ?? '');
      if (local != null && !merge) {
        if (localStamp != null && localStamp.isAfter(doc.updatedAt)) continue;
      }
      final Map<String, Object?> out;
      DateTime stamp;
      if (local == null) {
        out = <String, Object?>{...doc.data};
        stamp = doc.updatedAt;
      } else {
        out = _mergeDay(local: local, localStamp: localStamp ?? doc.updatedAt, other: doc.data, otherStamp: doc.updatedAt);
        stamp = localStamp != null && localStamp.isAfter(doc.updatedAt) ? localStamp : doc.updatedAt;
      }
      out['synced_at'] = stamp.toUtc().toIso8601String();
      await _set(key, jsonEncode(out));
      kept++;
    }
    return kept;
  }

  /// The day document already on this phone, or null.
  Future<Map<String, Object?>?> _storedDay(String key) async {
    final rows = await _db.db.query('sync_state', where: 'key = ?', whereArgs: [key], limit: 1);
    if (rows.isEmpty) return null;
    try {
      final String? raw = rows.first['value'] as String?;
      if (raw == null || raw.isEmpty) return null;
      return Map<String, Object?>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return null;
    }
  }

  /// One day from two copies: every count takes the larger of the two, the
  /// weight takes the newer one, and nothing is ever removed.
  Map<String, Object?> _mergeDay({
    required Map<String, Object?> local,
    required DateTime localStamp,
    Map<String, Object?>? other,
    DateTime? otherStamp,
  }) {
    if (other == null) return <String, Object?>{...local};
    final Map<String, Object?> out = <String, Object?>{...local};
    for (final String field in _counted) {
      final num a = (local[field] as num?) ?? 0;
      final num b = (other[field] as num?) ?? 0;
      out[field] = math.max(a, b);
    }
    final num? localWeight = local['weight_kg'] as num?;
    final num? otherWeight = other['weight_kg'] as num?;
    final bool otherNewer = otherStamp != null && otherStamp.isAfter(localStamp);
    out['weight_kg'] = otherNewer ? (otherWeight ?? localWeight) : (localWeight ?? otherWeight);
    out['date'] = local['date'] ?? other['date'];
    return out;
  }

  /// The profile document: the questionnaire's answers together with the body
  /// facts they produced. One row under `profile:me`, so a fresh install that
  /// signs in gets the answers back from the account instead of asking for
  /// them again.
  Future<SyncDoc?> profileDoc() async {
    final rows = await _db.db.query('profiles', where: 'id = ?', whereArgs: ['me'], limit: 1);
    final stored = await _db.db.query('app_settings', where: 'key = ?', whereArgs: ['onboarding'], limit: 1);
    if (rows.isEmpty && stored.isEmpty) return null;
    final r = rows.isEmpty ? const <String, Object?>{} : rows.first;
    Map<String, Object?> answers = const <String, Object?>{};
    if (stored.isNotEmpty) {
      try {
        final raw = stored.first['value'] as String?;
        if (raw != null && raw.isNotEmpty) {
          answers = Map<String, Object?>.from(jsonDecode(raw) as Map);
        }
      } catch (_) {
        // An unreadable local answer sheet is not worth failing the backup for.
      }
    }
    final data = <String, dynamic>{
      'display_name': r['display_name'],
      'birth_date': r['birth_date'],
      'gender': r['gender'],
      'height_cm': r['height_cm'],
      'weight_kg': r['weight_kg'],
      'target_weight_kg': r['target_weight_kg'],
      'activity_level': r['activity_level'],
      'goal': r['goal'],
      'onboarding': answers,
    };
    final stamp = (r['updated_at'] as int?) ?? DateTime.now().millisecondsSinceEpoch;
    return SyncDoc(
      entity: 'profile',
      id: 'me',
      data: data,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(stamp),
    );
  }

  /// Writes a pulled profile document into this device. The questionnaire
  /// answers go in first: the shell reads them to decide whether to ask the
  /// questions at all, so a restored account never sees them again.
  ///
  /// [cloudWins] is the first sign-in rule: what the account holds is the truth
  /// for the fixed facts, so a phone that typed something into the questions
  /// before signing in does not push its own guess over it.
  Future<int> applyProfileDocs(List<SyncDoc> docs, {bool cloudWins = false}) async {
    int kept = 0;
    for (final doc in docs) {
      if (doc.entity != 'profile') continue;
      final rows = await _db.db.query('profiles', where: 'id = ?', whereArgs: ['me'], limit: 1);
      final local = rows.isEmpty ? null : (rows.first['updated_at'] as int?);
      if (!cloudWins && local != null && DateTime.fromMillisecondsSinceEpoch(local).isAfter(doc.updatedAt)) continue;
      final d = doc.data;
      final answers = d['onboarding'];
      if (answers is Map && answers.isNotEmpty) {
        await _db.db.insert(
          'app_settings',
          {'key': 'onboarding', 'value': jsonEncode(answers), 'updated_at': DateTime.now().millisecondsSinceEpoch},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      final stamp = doc.updatedAt.millisecondsSinceEpoch;
      final values = <String, Object?>{
        'id': 'me',
        'display_name': d['display_name'],
        'birth_date': d['birth_date'],
        'gender': d['gender'] ?? 'male',
        'height_cm': d['height_cm'],
        'weight_kg': d['weight_kg'],
        'target_weight_kg': d['target_weight_kg'],
        'activity_level': d['activity_level'] ?? 2,
        'goal': d['goal'] ?? 'bulk',
        'updated_at': stamp,
        'dirty': 0,
      };
      if (rows.isEmpty) {
        await _db.db.insert('profiles', {...values, 'created_at': stamp});
      } else {
        await _db.db.update('profiles', values, where: 'id = ?', whereArgs: ['me']);
      }
      kept++;
    }
    return kept;
  }

  static const String _pendingKey = 'pending_profile';

  /// A profile document the account sent that this phone has not accepted yet.
  /// The first-run screen decides what happens to it: restore it, edit it, or
  /// skip it. Stored on disk so a restart before the choice does not lose it.
  Future<void> savePendingProfile(SyncDoc doc) => _set(
        _pendingKey,
        jsonEncode({
          'data': doc.data,
          'updated_at': doc.updatedAt.toUtc().toIso8601String(),
        }),
      );

  Future<SyncDoc?> pendingProfile() async {
    final rows = await _db.db.query('sync_state', where: 'key = ?', whereArgs: [_pendingKey], limit: 1);
    if (rows.isEmpty) return null;
    try {
      final raw = rows.first['value'] as String?;
      if (raw == null || raw.isEmpty) return null;
      final map = jsonDecode(raw) as Map<String, Object?>;
      final data = Map<String, dynamic>.from(map['data'] as Map);
      return SyncDoc(
        entity: 'profile',
        id: 'me',
        data: data,
        updatedAt: DateTime.parse(map['updated_at'] as String),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> clearPendingProfile() async {
    await _db.db.delete('sync_state', where: 'key = ?', whereArgs: [_pendingKey]);
  }

  // ---- the rows themselves, not just the day's totals

  /// Every meal, session, water day, weigh-in and measurement he made, so a
  /// new phone gets the log back rather than a set of totals with nothing
  /// behind them. [since] narrows it to what changed since the last sync.
  Future<List<SyncDoc>> rowDocs({int days = 60, DateTime? since}) async {
    final DateTime from = since ?? DateTime.now().subtract(Duration(days: days));
    final int fromMs = from.millisecondsSinceEpoch;
    final String fromKey = dateKey(from);
    final List<SyncDoc> out = <SyncDoc>[];

    final List<Map<String, Object?>> meals = await _db.db.rawQuery(
      'SELECT * FROM diary_entries WHERE deleted_at IS NULL AND created_at >= ?',
      <Object?>[fromMs],
    );
    for (final Map<String, Object?> m in meals) {
      final int at = (m['created_at'] as num?)?.toInt() ?? fromMs;
      out.add(SyncDoc(
        entity: 'meal',
        id: m['id'] as String,
        data: Map<String, dynamic>.from(m),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(at),
      ));
    }

    final List<Map<String, Object?>> water = await _db.db.rawQuery(
      'SELECT * FROM water_logs WHERE date_key >= ?',
      <Object?>[fromKey],
    );
    for (final Map<String, Object?> w in water) {
      final int at = (w['updated_at'] as num?)?.toInt() ?? fromMs;
      out.add(SyncDoc(
        entity: 'water',
        id: w['date_key'] as String,
        data: Map<String, dynamic>.from(w),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(at),
      ));
    }

    final List<Map<String, Object?>> weights = await _db.db.rawQuery(
      'SELECT * FROM weight_logs WHERE measured_at >= ?',
      <Object?>[fromMs],
    );
    for (final Map<String, Object?> w in weights) {
      final int at = (w['measured_at'] as num?)?.toInt() ?? fromMs;
      out.add(SyncDoc(
        entity: 'weight',
        id: w['id'] as String,
        data: Map<String, dynamic>.from(w),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(at),
      ));
    }

    final List<Map<String, Object?>> measures = await _db.db.rawQuery(
      'SELECT * FROM measurements WHERE measured_at >= ?',
      <Object?>[fromMs],
    );
    for (final Map<String, Object?> m in measures) {
      final int at = (m['measured_at'] as num?)?.toInt() ?? fromMs;
      out.add(SyncDoc(
        entity: 'measure',
        id: m['id'] as String,
        data: Map<String, dynamic>.from(m),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(at),
      ));
    }

    final List<Map<String, Object?>> changes = await _db.db.rawQuery(
      'SELECT * FROM profile_changes WHERE changed_at >= ?',
      <Object?>[fromMs],
    );
    for (final Map<String, Object?> c in changes) {
      final int at = (c['changed_at'] as num?)?.toInt() ?? fromMs;
      out.add(SyncDoc(
        entity: 'change',
        id: c['id'] as String,
        data: Map<String, dynamic>.from(c),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(at),
      ));
    }

    // A session travels whole: the exercises it held and every set in them.
    final List<Map<String, Object?>> sessions = await _db.db.rawQuery(
      'SELECT * FROM sessions WHERE deleted_at IS NULL AND started_at >= ?',
      <Object?>[fromMs],
    );
    for (final Map<String, Object?> s in sessions) {
      final String id = s['id'] as String;
      final List<Map<String, Object?>> exercises = await _db.db.query('session_exercises', where: 'session_id = ?', whereArgs: <Object?>[id]);
      final List<Map<String, Object?>> withSets = <Map<String, Object?>>[];
      for (final Map<String, Object?> e in exercises) {
        final List<Map<String, Object?>> sets =
            await _db.db.query('sets', where: 'session_exercise_id = ?', whereArgs: <Object?>[e['id']]);
        withSets.add(<String, Object?>{...e, 'sets': sets});
      }
      final int at = (s['updated_at'] as num?)?.toInt() ?? fromMs;
      out.add(SyncDoc(
        entity: 'session',
        id: id,
        data: <String, dynamic>{...s, 'exercises': withSets},
        updatedAt: DateTime.fromMillisecondsSinceEpoch(at),
      ));
    }

    return out;
  }

  /// Writes pulled rows into this phone. Nothing is deleted, and a row already
  /// here keeps the larger water figure and the newer session copy.
  Future<int> applyRowDocs(List<SyncDoc> docs) async {
    int kept = 0;
    for (final SyncDoc doc in docs) {
      if (doc.entity == 'meal') {
        if (await _put('diary_entries', doc.data, relax: <String>['food_id'])) kept++;
      } else if (doc.entity == 'water') {
        final String key = doc.id;
        final List<Map<String, Object?>> existing =
            await _db.db.query('water_logs', where: 'date_key = ?', whereArgs: <Object?>[key], limit: 1);
        final num local = existing.isEmpty ? 0 : ((existing.first['amount_ml'] as num?) ?? 0);
        final num cloud = (doc.data['amount_ml'] as num?) ?? 0;
        final int localAt = existing.isEmpty ? 0 : ((existing.first['updated_at'] as num?)?.toInt() ?? 0);
        final int cloudAt = (doc.data['updated_at'] as num?)?.toInt() ?? 0;
        if (await _put('water_logs', <String, Object?>{
          'date_key': key,
          'amount_ml': math.max(local, cloud),
          'updated_at': math.max(localAt, cloudAt),
        })) {
          kept++;
        }
      } else if (doc.entity == 'change') {
        if (await _put('profile_changes', doc.data)) kept++;
      } else if (doc.entity == 'weight') {
        if (await _put('weight_logs', doc.data)) kept++;
      } else if (doc.entity == 'measure') {
        if (await _put('measurements', doc.data)) kept++;
      } else if (doc.entity == 'session') {
        final Map<String, Object?> session = Map<String, Object?>.from(doc.data)..remove('exercises');
        // A program that is not on this phone yet must not cost him the
        // session: it is written without the link and keeps its numbers.
        final bool ok = await _put('sessions', session, relax: <String>['program_id', 'program_day_id']);
        if (!ok) continue;
        kept++;
        final Object? raw = doc.data['exercises'];
        if (raw is List) {
          for (final Object? entry in raw) {
            if (entry is! Map) continue;
            final Map<String, Object?> exercise = Map<String, Object?>.from(entry);
            final Object? sets = exercise.remove('sets');
            if (!await _put('session_exercises', exercise)) continue;
            if (sets is List) {
              for (final Object? row in sets) {
                if (row is Map) await _put('sets', Map<String, Object?>.from(row));
              }
            }
          }
        }
      }
    }
    return kept;
  }

  /// Inserts a row, replacing the copy with the same id. When a foreign key
  /// points at something this phone does not have, [relax] names the columns to
  /// drop to null so the row still lands with its numbers.
  Future<bool> _put(String table, Map<String, Object?> values, {List<String> relax = const <String>[]}) async {
    final Map<String, Object?> row = <String, Object?>{};
    for (final MapEntry<String, Object?> e in values.entries) {
      row[e.key] = e.value;
    }
    try {
      await _db.db.insert(table, row, conflictAlgorithm: ConflictAlgorithm.replace);
      return true;
    } catch (_) {
      if (relax.isEmpty) return false;
      final Map<String, Object?> loose = Map<String, Object?>.from(row);
      for (final String field in relax) {
        loose[field] = null;
      }
      try {
        await _db.db.insert(table, loose, conflictAlgorithm: ConflictAlgorithm.replace);
        return true;
      } catch (_) {
        return false;
      }
    }
  }

  // ---- his settings: the switches, the reminder times, the sleep window

  /// Keys that belong to this phone only: the session tokens and whether it
  /// has signed in. Everything else he set is his, and travels with him.
  /// The picture travels as its own row, not inside the settings document:
  /// it is tens of kilobytes, and pushing it on every sync would be waste.
  static const String _photoKey = 'profile_photo_b64';

  static const Set<String> _deviceOnly = <String>{
    'sync_access_token',
    'sync_refresh_token',
    'sync_expires_at',
    'sync_user_id',
    'sync_email',
    'signed_in',
  };

  /// Every setting he changed, as one document. A phone that signs in on a new
  /// device gets its switches and reminder times back instead of the defaults.
  Future<SyncDoc?> settingsDoc() async {
    final List<Map<String, Object?>> rows = await _db.db.query('app_settings');
    final Map<String, dynamic> data = <String, dynamic>{};
    int stamp = 0;
    for (final Map<String, Object?> r in rows) {
      final String? key = r['key'] as String?;
      if (key == null || _deviceOnly.contains(key) || key == _photoKey) continue;
      final String? value = r['value'] as String?;
      if (value == null || value.isEmpty) continue;
      data[key] = value;
      final int at = (r['updated_at'] as num?)?.toInt() ?? 0;
      if (at > stamp) stamp = at;
    }
    if (data.isEmpty) return null;
    return SyncDoc(
      entity: 'settings',
      id: 'me',
      data: data,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(stamp == 0 ? DateTime.now().millisecondsSinceEpoch : stamp),
    );
  }

  /// Writes the account's settings onto this phone. [cloudWins] is the first
  /// sign-in rule again: the account's switches are the ones that count, so a
  /// fresh install comes back exactly as he left it.
  Future<int> applySettingsDocs(List<SyncDoc> docs, {bool cloudWins = false}) async {
    int kept = 0;
    for (final SyncDoc doc in docs) {
      if (doc.entity != 'settings') continue;
      for (final MapEntry<String, dynamic> entry in doc.data.entries) {
        if (_deviceOnly.contains(entry.key) || entry.key == _photoKey) continue;
        final List<Map<String, Object?>> existing =
            await _db.db.query('app_settings', where: 'key = ?', whereArgs: <Object?>[entry.key], limit: 1);
        final int? localAt = existing.isEmpty ? null : (existing.first['updated_at'] as num?)?.toInt();
        if (!cloudWins && localAt != null && localAt > doc.updatedAt.millisecondsSinceEpoch) continue;
        await _db.db.insert(
          'app_settings',
          <String, Object?>{
            'key': entry.key,
            'value': entry.value?.toString(),
            'updated_at': doc.updatedAt.millisecondsSinceEpoch,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        kept++;
      }
    }
    return kept;
  }

  /// His profile picture, as its own document. Removing it travels too: an
  /// empty value is a tombstone, so the picture he took off does not come back
  /// from the account on the next phone.
  Future<SyncDoc?> photoDoc() async {
    final List<Map<String, Object?>> rows =
        await _db.db.query('app_settings', where: 'key = ?', whereArgs: <Object?>[_photoKey], limit: 1);
    if (rows.isEmpty) return null;
    final String value = (rows.first['value'] as String?) ?? '';
    final int at = (rows.first['updated_at'] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch;
    return SyncDoc(
      entity: 'photo',
      id: 'me',
      data: <String, dynamic>{'b64': value},
      updatedAt: DateTime.fromMillisecondsSinceEpoch(at),
      deleted: value.isEmpty,
    );
  }

  /// Writes the account's picture onto this phone.
  Future<int> applyPhotoDocs(List<SyncDoc> docs, {bool cloudWins = false}) async {
    int kept = 0;
    for (final SyncDoc doc in docs) {
      if (doc.entity != 'photo') continue;
      final String b64 = (doc.data['b64'] as String?) ?? '';
      final List<Map<String, Object?>> existing =
          await _db.db.query('app_settings', where: 'key = ?', whereArgs: <Object?>[_photoKey], limit: 1);
      final int? localAt = existing.isEmpty ? null : (existing.first['updated_at'] as num?)?.toInt();
      if (!cloudWins && localAt != null && localAt > doc.updatedAt.millisecondsSinceEpoch) continue;
      await _db.db.insert(
        'app_settings',
        <String, Object?>{'key': _photoKey, 'value': b64, 'updated_at': doc.updatedAt.millisecondsSinceEpoch},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      kept++;
    }
    return kept;
  }

  // ---- the fixed facts: the account's copy, and his choice when they differ

  /// The fixed facts as they travel in the profile document.
  static Map<String, Object?> fixedFromDoc(SyncDoc doc) => <String, Object?>{
        'display_name': doc.data['display_name'],
        'birth_date': doc.data['birth_date'],
        'gender': doc.data['gender'],
        'height_cm': doc.data['height_cm'],
        'weight_kg': doc.data['weight_kg'],
        'target_weight_kg': doc.data['target_weight_kg'],
        'activity_level': doc.data['activity_level'],
        'goal': doc.data['goal'],
      };

  /// The same shape, read off this phone.
  static Map<String, Object?> fixedFromProfile(Profile p) => <String, Object?>{
        'display_name': p.displayName.isEmpty ? null : p.displayName,
        'birth_date': p.birthDate?.toIso8601String().split('T').first,
        'gender': p.gender,
        'height_cm': p.heightCm,
        'weight_kg': p.weightKg,
        'target_weight_kg': p.targetWeightKg,
        'activity_level': p.activityLevel,
        'goal': p.goal,
      };

  /// True when the account and this phone both hold a value and the values
  /// disagree. A field only one side has is not a disagreement: there is
  /// nothing to choose between.
  static bool profileDiffers(SyncDoc doc, Profile p) {
    final Map<String, Object?> cloud = fixedFromDoc(doc);
    final Map<String, Object?> local = fixedFromProfile(p);
    bool numDiffers(String key, double tolerance) {
      final num? a = cloud[key] as num?;
      final num? b = local[key] as num?;
      if (a == null || b == null) return false;
      return (a.toDouble() - b.toDouble()).abs() > tolerance;
    }

    if (numDiffers('height_cm', 0.05)) return true;
    if (numDiffers('weight_kg', 0.05)) return true;
    if (numDiffers('target_weight_kg', 0.05)) return true;
    final String? cloudBirth = (cloud['birth_date'] as String?)?.trim();
    final String? localBirth = (local['birth_date'] as String?)?.trim();
    if (cloudBirth != null && cloudBirth.isNotEmpty && localBirth != null && localBirth.isNotEmpty && cloudBirth != localBirth) {
      return true;
    }
    final num? cloudActivity = cloud['activity_level'] as num?;
    final num? localActivity = local['activity_level'] as num?;
    if (cloudActivity != null && localActivity != null && cloudActivity.toInt() != localActivity.toInt()) return true;
    final String? cloudGoal = cloud['goal'] as String?;
    final String? localGoal = local['goal'] as String?;
    if (cloudGoal != null && cloudGoal.isNotEmpty && localGoal != null && localGoal.isNotEmpty && cloudGoal != localGoal) {
      return true;
    }
    return false;
  }

  static const String _choiceKey = 'profile_choice';

  /// Both sides, kept on disk until he answers, so a restart does not decide
  /// for him and the card is still there with the same numbers.
  Future<void> saveProfileChoice({required Map<String, Object?> cloud, required Map<String, Object?> local}) => _set(
        _choiceKey,
        jsonEncode(<String, Object?>{
          'cloud': cloud,
          'local': local,
          'at': DateTime.now().toUtc().toIso8601String(),
        }),
      );

  Future<Map<String, Object?>?> loadProfileChoice() async {
    final rows = await _db.db.query('sync_state', where: 'key = ?', whereArgs: [_choiceKey], limit: 1);
    if (rows.isEmpty) return null;
    try {
      final String? raw = rows.first['value'] as String?;
      if (raw == null || raw.isEmpty) return null;
      final Map<String, Object?> map = Map<String, Object?>.from(jsonDecode(raw) as Map);
      if (map['cloud'] is! Map || map['local'] is! Map) return null;
      return map;
    } catch (_) {
      return null;
    }
  }

  Future<void> clearProfileChoice() async {
    await _db.db.delete('sync_state', where: 'key = ?', whereArgs: [_choiceKey]);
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
