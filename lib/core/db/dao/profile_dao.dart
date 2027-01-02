import '../app_database.dart';

/// The user's own profile: the facts the calorie targets are computed from.
class Profile {
  const Profile({
    this.displayName = '',
    this.birthDate,
    this.gender = 'male',
    this.heightCm,
    this.weightKg,
    this.targetWeightKg,
    this.activityLevel = 2,
    this.goal = 'bulk',
  });

  final String displayName;
  final DateTime? birthDate;
  final String gender; // male | female
  final double? heightCm;
  final double? weightKg;
  final double? targetWeightKg;

  /// 1 sedentary, 2 light, 3 moderate, 4 active, 5 very active.
  final int activityLevel;
  final String goal; // cut | maintain | bulk

  int? get age {
    final b = birthDate;
    if (b == null) return null;
    final now = DateTime.now();
    var years = now.year - b.year;
    if (now.month < b.month || (now.month == b.month && now.day < b.day)) years--;
    return years;
  }

  bool get isComplete => heightCm != null && weightKg != null && age != null;

  Profile copyWith({
    String? displayName,
    DateTime? birthDate,
    String? gender,
    double? heightCm,
    double? weightKg,
    double? targetWeightKg,
    int? activityLevel,
    String? goal,
  }) =>
      Profile(
        displayName: displayName ?? this.displayName,
        birthDate: birthDate ?? this.birthDate,
        gender: gender ?? this.gender,
        heightCm: heightCm ?? this.heightCm,
        weightKg: weightKg ?? this.weightKg,
        targetWeightKg: targetWeightKg ?? this.targetWeightKg,
        activityLevel: activityLevel ?? this.activityLevel,
        goal: goal ?? this.goal,
      );
}

/// Daily calorie and macro targets derived from the profile.
class Targets {
  const Targets({required this.kcal, required this.proteinG, required this.carbsG, required this.fatG, required this.bmr, required this.tdee});
  final double kcal;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final double bmr;
  final double tdee;

  static const fallback = Targets(kcal: 2200, proteinG: 150, carbsG: 220, fatG: 70, bmr: 0, tdee: 0);
}

/// Mifflin-St Jeor for resting energy, an activity factor for daily burn and
/// the goal adjustment on top. Protein follows body weight (higher on a cut),
/// fat takes a quarter of the calories and carbohydrate fills the rest.
Targets computeTargets(Profile p) {
  final w = p.weightKg;
  final h = p.heightCm;
  final a = p.age;
  if (w == null || h == null || a == null) return Targets.fallback;

  final bmr = 10 * w + 6.25 * h - 5 * a + (p.gender == 'female' ? -161 : 5);
  const factors = {1: 1.2, 2: 1.375, 3: 1.55, 4: 1.725, 5: 1.9};
  final tdee = bmr * (factors[p.activityLevel] ?? 1.375);

  final double kcal = switch (p.goal) {
    'cut' => tdee - 500,
    'bulk' => tdee + 300,
    _ => tdee,
  };
  final safeKcal = kcal < 1200 ? 1200.0 : kcal;

  final proteinPerKg = p.goal == 'cut' ? 2.0 : (p.goal == 'bulk' ? 1.8 : 1.6);
  final protein = w * proteinPerKg;
  final fat = safeKcal * 0.25 / 9;
  final carbs = ((safeKcal - protein * 4 - fat * 9) / 4).clamp(0, 1000).toDouble();

  return Targets(kcal: safeKcal, proteinG: protein, carbsG: carbs, fatG: fat, bmr: bmr, tdee: tdee);
}

/// True when he has given the three facts the plan needs: height, weight and a
/// birth date. A profile missing any of them is not his data yet, so it is not
/// uploaded to his account and the account row says it is unset instead of
/// printing half a profile. Values he did enter are never second-guessed.
bool profileWasSet(Profile p) => p.isComplete;

class ProfileDao {
  ProfileDao(this._db);
  final AppDatabase _db;
  static const _id = 'me';

  Future<Profile> load() async {
    final rows = await _db.db.query('profiles', where: 'id = ?', whereArgs: [_id], limit: 1);
    if (rows.isEmpty) return const Profile();
    final r = rows.first;
    final birth = r['birth_date'] as String?;
    return Profile(
      displayName: (r['display_name'] as String?) ?? '',
      birthDate: birth == null ? null : DateTime.tryParse(birth),
      gender: (r['gender'] as String?) ?? 'male',
      heightCm: (r['height_cm'] as num?)?.toDouble(),
      weightKg: (r['weight_kg'] as num?)?.toDouble(),
      targetWeightKg: (r['target_weight_kg'] as num?)?.toDouble(),
      activityLevel: (r['activity_level'] as int?) ?? 2,
      goal: (r['goal'] as String?) ?? 'bulk',
    );
  }

  /// The fixed facts do not reset with the day and are not counters: every
  /// change is kept with its date, so the history can say "weight 84 → 82 on
  /// the 12th" instead of only showing today's number.
  static const Map<String, String> _tracked = <String, String>{
    'height_cm': 'الطول',
    'weight_kg': 'الوزن',
    'birth_date': 'تاريخ الميلاد',
    'target_weight_kg': 'الوزن المستهدف',
    'activity_level': 'مستوى النشاط',
    'goal': 'الهدف',
  };

  Future<void> _logChanges(Map<String, Object?> before, Map<String, Object?> after, int at) async {
    for (final MapEntry<String, String> entry in _tracked.entries) {
      final String field = entry.key;
      final String oldValue = before[field]?.toString() ?? '';
      final String newValue = after[field]?.toString() ?? '';
      if (oldValue == newValue || (oldValue.isEmpty && newValue.isEmpty)) continue;
      await _db.db.insert('profile_changes', {
        'id': 'pc-$at-$field',
        'field': field,
        'old_value': oldValue.isEmpty ? null : oldValue,
        'new_value': newValue.isEmpty ? null : newValue,
        'changed_at': at,
      });
    }
  }

  Future<void> save(Profile p) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final values = {
      'id': _id,
      'display_name': p.displayName,
      'birth_date': p.birthDate?.toIso8601String().split('T').first,
      'gender': p.gender,
      'height_cm': p.heightCm,
      'weight_kg': p.weightKg,
      'target_weight_kg': p.targetWeightKg,
      'activity_level': p.activityLevel,
      'goal': p.goal,
      'updated_at': now,
      'dirty': 1,
    };
    final existing = await _db.db.query('profiles', where: 'id = ?', whereArgs: [_id], limit: 1);
    if (existing.isEmpty) {
      await _db.db.insert('profiles', {...values, 'created_at': now});
    } else {
      await _db.db.update('profiles', values, where: 'id = ?', whereArgs: [_id]);
      await _logChanges(existing.first, values, now);
    }

    // Keep a dated row in nutrition_targets so history survives a profile edit.
    final t = computeTargets(p);
    final today = DateTime.now().toIso8601String().split('T').first;
    final existingTargets = await _db.db.query('nutrition_targets', where: 'effective_from = ?', whereArgs: [today], limit: 1);
    final targetRow = {
      'effective_from': today,
      'kcal': t.kcal,
      'protein_g': t.proteinG,
      'carbs_g': t.carbsG,
      'fat_g': t.fatG,
      'water_ml': (p.weightKg ?? 75) * 35,
      'method': 'mifflin_st_jeor',
      'activity_factor': {1: 1.2, 2: 1.375, 3: 1.55, 4: 1.725, 5: 1.9}[p.activityLevel] ?? 1.375,
    };
    if (existingTargets.isEmpty) {
      await _db.db.insert('nutrition_targets', {'id': 't-$today', ...targetRow});
    } else {
      await _db.db.update('nutrition_targets', targetRow, where: 'effective_from = ?', whereArgs: [today]);
    }
  }
}
