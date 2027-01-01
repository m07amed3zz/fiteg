import '../../features/exercises/e3d_map.dart';

class Muscle {
  const Muscle({required this.code, required this.nameAr, required this.nameEn, this.region, this.parentCode, this.exerciseCount = 0});
  final String code;
  final String nameAr;
  final String nameEn;
  final String? region;
  final String? parentCode;
  final int exerciseCount;

  factory Muscle.fromMap(Map<String, Object?> m) => Muscle(
        code: m['code'] as String,
        nameAr: m['name_ar'] as String,
        nameEn: m['name_en'] as String,
        region: m['region'] as String?,
        parentCode: m['parent_code'] as String?,
        exerciseCount: (m['exercise_count'] as int?) ?? 0,
      );

  String label(bool arabic) => arabic ? nameAr : nameEn;
}

class Equipment {
  const Equipment({required this.code, required this.nameAr, required this.nameEn, this.category});
  final String code;
  final String nameAr;
  final String nameEn;
  final String? category;

  factory Equipment.fromMap(Map<String, Object?> m) => Equipment(
        code: m['code'] as String,
        nameAr: m['name_ar'] as String,
        nameEn: m['name_en'] as String,
        category: m['category'] as String?,
      );

  String label(bool arabic) => arabic ? nameAr : nameEn;
}

class Exercise {
  const Exercise({
    required this.id,
    required this.slug,
    required this.nameAr,
    required this.nameEn,
    required this.primaryMuscle,
    required this.equipmentCode,
    required this.mechanic,
    required this.movementPattern,
    required this.difficulty,
    required this.instructionsAr,
    required this.instructionsEn,
    required this.breathingAr,
    required this.breathingEn,
    required this.mistakesAr,
    required this.mistakesEn,
    required this.tipsAr,
    required this.tipsEn,
    required this.secondaryMuscles,
    this.isFavorite = false,
    this.mediaPath,
    this.mediaLicense,
    this.anim3d,
  });

  final String id;
  final String slug;
  final String nameAr;
  final String nameEn;
  final String primaryMuscle;
  final String? equipmentCode;
  final String? mechanic;
  final String? movementPattern;
  final int difficulty;
  final String instructionsAr;
  final String instructionsEn;
  final String breathingAr;
  final String breathingEn;
  final String mistakesAr;
  final String mistakesEn;
  final String tipsAr;
  final String tipsEn;
  final List<String> secondaryMuscles;
  final bool isFavorite;
  final String? mediaPath;
  final String? mediaLicense;

  /// Slug of the CC0 3D animation in assets/anim3d, when one exists.
  final String? anim3d;

  String name(bool arabic) => arabic ? nameAr : nameEn;
  String instructions(bool arabic) => arabic ? instructionsAr : instructionsEn;
  String breathing(bool arabic) => arabic ? breathingAr : breathingEn;
  String mistakes(bool arabic) => arabic ? mistakesAr : mistakesEn;
  String tips(bool arabic) => arabic ? tipsAr : tipsEn;

  factory Exercise.fromMap(Map<String, Object?> m) => Exercise(
        id: m['id'] as String,
        slug: m['slug'] as String,
        nameAr: m['name_ar'] as String,
        nameEn: m['name_en'] as String,
        primaryMuscle: m['primary_muscle_code'] as String,
        equipmentCode: m['equipment_code'] as String?,
        mechanic: m['mechanic'] as String?,
        movementPattern: m['movement_pattern'] as String?,
        difficulty: (m['difficulty'] as int?) ?? 2,
        instructionsAr: (m['instructions_ar'] as String?) ?? '',
        instructionsEn: (m['instructions_en'] as String?) ?? '',
        breathingAr: (m['breathing_ar'] as String?) ?? '',
        breathingEn: (m['breathing_en'] as String?) ?? '',
        mistakesAr: (m['mistakes_ar'] as String?) ?? '',
        mistakesEn: (m['mistakes_en'] as String?) ?? '',
        tipsAr: (m['tips_ar'] as String?) ?? '',
        tipsEn: (m['tips_en'] as String?) ?? '',
        secondaryMuscles: (m['secondary'] as List<Object?>? ?? const []).cast<String>(),
        isFavorite: ((m['is_favorite'] as int?) ?? 0) == 1,
        mediaPath: e3dThumbFor(m['slug'] as String?),
        mediaLicense: m['media_license'] as String?,
        anim3d: m['anim3d'] as String?,
      );
}

class ExerciseFilter {
  const ExerciseFilter({this.query = '', this.muscleCode, this.equipmentCode, this.difficulty, this.onlyFavorites = false});
  final String query;
  final String? muscleCode;
  final String? equipmentCode;
  final int? difficulty;
  final bool onlyFavorites;

  ExerciseFilter copyWith({String? query, String? muscleCode, String? equipmentCode, int? difficulty, bool? onlyFavorites, bool clearMuscle = false, bool clearEquipment = false, bool clearDifficulty = false}) =>
      ExerciseFilter(
        query: query ?? this.query,
        muscleCode: clearMuscle ? null : (muscleCode ?? this.muscleCode),
        equipmentCode: clearEquipment ? null : (equipmentCode ?? this.equipmentCode),
        difficulty: clearDifficulty ? null : (difficulty ?? this.difficulty),
        onlyFavorites: onlyFavorites ?? this.onlyFavorites,
      );
}

class AppSettings {
  const AppSettings({this.locale = 'ar', this.themeMode = 'system', this.units = 'metric', this.displayName = ''});
  final String locale;
  final String themeMode;
  final String units;
  final String displayName;

  AppSettings copyWith({String? locale, String? themeMode, String? units, String? displayName}) => AppSettings(
        locale: locale ?? this.locale,
        themeMode: themeMode ?? this.themeMode,
        units: units ?? this.units,
        displayName: displayName ?? this.displayName,
      );
}
