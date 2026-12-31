import 'package:sqflite/sqflite.dart';

import '../app_database.dart';
import '../../format/ar_num.dart';
import '../../../features/exercises/e3d_map.dart';

/// One exercise inside a program day, with the prescription the library
/// ships: how many sets and the rep window.
class ProgramExercise {
  ProgramExercise({
    required this.exerciseId,
    required this.nameAr,
    required this.nameEn,
    this.sets,
    this.repsMin,
    this.repsMax,
    this.mediaPath,
    this.muscleCode = '',
    this.muscleAr = '',
    this.muscleEn = '',
    this.equipmentAr = '',
    this.equipmentEn = '',
  });

  final String exerciseId;
  final String nameAr;
  final String nameEn;
  /// The art file for the exercise, when the pack has one.
  final String? mediaPath;
  final String muscleCode;
  final String muscleAr;
  final String muscleEn;
  final String equipmentAr;
  final String equipmentEn;

  String muscle(bool arabic) => (!arabic && muscleEn.isNotEmpty) ? muscleEn : muscleAr;

  String equipment(bool arabic) => (!arabic && equipmentEn.isNotEmpty) ? equipmentEn : equipmentAr;

  /// The four filter groups the list offers, from the catalog's muscle codes.
  String? get group {
    final c = muscleCode;
    if (c == 'chest') return 'chest';
    if (c == 'lats' || c == 'upper_back' || c == 'lower_back' || c == 'traps' || c == 'back') return 'back';
    if (c.startsWith('shoulders')) return 'shoulders';
    if (c == 'quads' || c == 'hamstrings' || c == 'glutes' || c == 'calves' || c == 'adductors' || c == 'abductors') {
      return 'legs';
    }
    return null;
  }
  final int? sets;
  final int? repsMin;
  final int? repsMax;

  String name(bool arabic) => (!arabic && nameEn.isNotEmpty) ? nameEn : nameAr;

  /// The prescription in words: reps first, then sets — «١٠ إلى ١٥ تكرار × ٥
  /// مجموعات». A range is written with a word, not a dash: in an Arabic line a
  /// dash lets the two numbers swap places, so "10-15" could read "15-10".
  String? doseLabel(bool arabic) {
    final s = sets;
    if (s == null || s <= 0) return null;
    final lo = repsMin;
    if (lo == null || lo <= 0) return arabic ? '${numText(s)} مجموعات' : '$s sets';
    final hi = repsMax;
    final reps = (hi == null || hi <= lo) ? numText(lo) : '${numText(lo)} إلى ${numText(hi)}';
    return arabic ? '$reps تكرار × ${numText(s)} مجموعات' : '$reps reps × $s sets';
  }

  /// "4 × 8-12" — the prescription in the app's one digit system.
  String? get dose {
    final s = sets;
    if (s == null || s <= 0) return null;
    final lo = repsMin;
    if (lo == null || lo <= 0) return '$s';
    final hi = repsMax;
    final reps = (hi == null || hi <= lo) ? '$lo' : '$lo-$hi';
    return '$s × $reps';
  }
}

class ProgramDay {
  ProgramDay({
    required this.id,
    required this.name,
    required this.nameEn,
    required this.index,
    required this.exercises,
    this.isRest = false,
  });

  final String id;
  final String name;
  final String nameEn;
  final int index;
  final List<ProgramExercise> exercises;
  final bool isRest;

  String label(bool arabic) => (!arabic && nameEn.isNotEmpty) ? nameEn : name;

  List<String> get exerciseIds => [for (final e in exercises) e.exerciseId];
  List<String> get exerciseNames => [for (final e in exercises) e.nameAr];
}

/// A ready-made program: the twelve training systems in the library, plus the
/// built-in rotation the app ships. Covers are 4:5 cards, one per language.
class Program {
  Program({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.taglineAr,
    required this.taglineEn,
    required this.coverAr,
    required this.coverEn,
    required this.daysCount,
    required this.splitType,
    required this.isTemplate,
    required this.days,
  });

  final String id;
  final String nameAr;
  final String nameEn;
  final String taglineAr;
  final String taglineEn;
  final String? coverAr;
  final String? coverEn;
  final int daysCount;
  final String? splitType;
  final bool isTemplate;
  final List<ProgramDay> days;

  String name(bool arabic) => (!arabic && nameEn.isNotEmpty) ? nameEn : nameAr;

  String tagline(bool arabic) => (!arabic && taglineEn.isNotEmpty) ? taglineEn : taglineAr;

  String? cover(bool arabic) {
    final c = arabic ? coverAr : coverEn;
    return (c == null || c.isEmpty) ? null : c;
  }
}

class ProgramDao {
  ProgramDao(this._db);
  final AppDatabase _db;

  Database get _d => _db.db;

  /// Creates a starter Push/Pull/Legs template the first time the app runs,
  /// so "start a session" never lands on an empty screen.
  Future<void> ensureStarter() async {
    final count = (await _d.rawQuery('SELECT COUNT(*) AS c FROM programs')).first['c'] as int? ?? 0;
    if (count > 0) return;

    final exerciseRows = await _d.rawQuery('SELECT id, slug FROM exercises WHERE deleted_at IS NULL');
    final bySlug = {for (final r in exerciseRows) r['slug'] as String: r['id'] as String};
    final now = DateTime.now().millisecondsSinceEpoch;
    final programId = 'prg_ppl';

    await _d.insert('programs', {
      'id': programId,
      'name': 'Push / Pull / Legs',
      'split_type': 'ppl',
      'level': 2,
      'is_template': 1,
      'created_at': now,
      'updated_at': now,
    });

    final days = <String, List<String>>{
      'يوم الدفع': ['barbell_bench_press', 'incline_dumbbell_press', 'dumbbell_shoulder_press', 'triceps_pushdown', 'lateral_raise'],
      'يوم السحب': ['deadlift', 'barbell_row', 'lat_pulldown', 'barbell_curl', 'face_pull'],
      'يوم الأرجل': ['back_squat', 'romanian_deadlift', 'leg_press', 'leg_curl_lying', 'standing_calf_raise'],
    };

    var dayIndex = 0;
    for (final entry in days.entries) {
      final dayId = 'pd_$dayIndex';
      await _d.insert('program_days', {
        'id': dayId,
        'program_id': programId,
        'day_index': dayIndex,
        'name': entry.key,
        'is_rest': 0,
      });
      var order = 0;
      for (final slug in entry.value) {
        final exerciseId = bySlug[slug];
        if (exerciseId == null) continue;
        await _d.insert('program_exercises', {
          'id': 'pe_${dayIndex}_$order',
          'program_day_id': dayId,
          'exercise_id': exerciseId,
          'order_index': order,
          'target_sets': 3,
          'reps_min': 8,
          'reps_max': 12,
          'rest_seconds': 90,
        });
        order++;
      }
      dayIndex++;
    }
  }

  Future<List<Program>> programs() async {
    final rows = await _d.query('programs', where: 'deleted_at IS NULL', orderBy: 'sort_order, created_at');
    final out = <Program>[];
    for (final p in rows) {
      final dayRows = await _d.query('program_days', where: 'program_id = ?', whereArgs: [p['id']], orderBy: 'day_index');
      final days = <ProgramDay>[];
      for (final d in dayRows) {
        final exRows = await _d.rawQuery('''
          SELECT pe.exercise_id, pe.target_sets, pe.reps_min, pe.reps_max,
                 e.name_ar, e.name_en, e.media_path, e.primary_muscle_code,
                 m.name_ar AS muscle_ar, m.name_en AS muscle_en,
                 q.name_ar AS equip_ar, q.name_en AS equip_en
          FROM program_exercises pe
          JOIN exercises e ON e.id = pe.exercise_id
          LEFT JOIN muscles m ON m.code = e.primary_muscle_code
          LEFT JOIN equipment q ON q.code = e.equipment_code
          WHERE pe.program_day_id = ? ORDER BY pe.order_index
        ''', [d['id']]);
        days.add(ProgramDay(
          id: d['id'] as String,
          name: (d['name'] as String?) ?? 'يوم ${(d['day_index'] as int?)! + 1}',
          nameEn: (d['name_en'] as String?) ?? '',
          index: (d['day_index'] as int?) ?? 0,
          isRest: ((d['is_rest'] as int?) ?? 0) == 1,
          exercises: [
            for (final r in exRows)
              ProgramExercise(
                exerciseId: r['exercise_id'] as String,
                nameAr: (r['name_ar'] as String?) ?? '',
                nameEn: (r['name_en'] as String?) ?? '',
                sets: r['target_sets'] as int?,
                repsMin: r['reps_min'] as int?,
                repsMax: r['reps_max'] as int?,
                mediaPath: e3dThumbFor((r['exercise_id'] as String).replaceFirst('ex_', '')),
                muscleCode: (r['primary_muscle_code'] as String?) ?? '',
                muscleAr: (r['muscle_ar'] as String?) ?? '',
                muscleEn: (r['muscle_en'] as String?) ?? '',
                equipmentAr: (r['equip_ar'] as String?) ?? '',
                equipmentEn: (r['equip_en'] as String?) ?? '',
              ),
          ],
        ));
      }
      out.add(Program(
        id: p['id'] as String,
        nameAr: (p['name_ar'] as String?) ?? (p['name'] as String?) ?? '',
        nameEn: (p['name_en'] as String?) ?? '',
        taglineAr: (p['tagline_ar'] as String?) ?? '',
        taglineEn: (p['tagline_en'] as String?) ?? '',
        coverAr: p['cover_ar'] as String?,
        coverEn: p['cover_en'] as String?,
        // A stored zero is a seeding slip, not a program with no days: the
        // days that exist are the truth.
        daysCount: ((p['days_count'] as int?) ?? 0) > 0 ? (p['days_count'] as int) : days.length,
        splitType: p['split_type'] as String?,
        isTemplate: ((p['is_template'] as int?) ?? 0) == 1,
        days: days,
      ));
    }
    return out;
  }
}
