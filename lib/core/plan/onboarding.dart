/// What the questionnaire collects, and the plan it produces.
enum Goal { cut, maintain, bulk }

class OnboardingAnswers {
  const OnboardingAnswers({
    this.goal = Goal.bulk,
    this.daysPerWeek = 4,
    this.experience = 2,
    this.equipment = 'gym',
    this.injuries = const {},
    this.sessionMinutes = 60,
    this.heightCm,
    this.weightKg,
    this.age,
    this.completed = false,
  });

  final Goal goal;
  final int daysPerWeek;
  final int experience; // 1 beginner, 2 intermediate, 3 advanced
  final String equipment; // gym | home | minimal
  /// Any of 'back', 'shoulder', 'knee'. Empty means none.
  final Set<String> injuries;
  final int sessionMinutes;

  /// Body facts the calorie targets are computed from.
  final double? heightCm;
  final double? weightKg;
  final int? age;
  final bool completed;

  OnboardingAnswers copyWith({
    Goal? goal,
    int? daysPerWeek,
    int? experience,
    String? equipment,
    Set<String>? injuries,
    int? sessionMinutes,
    double? heightCm,
    double? weightKg,
    int? age,
    bool? completed,
  }) =>
      OnboardingAnswers(
        goal: goal ?? this.goal,
        daysPerWeek: daysPerWeek ?? this.daysPerWeek,
        experience: experience ?? this.experience,
        equipment: equipment ?? this.equipment,
        injuries: injuries ?? this.injuries,
        sessionMinutes: sessionMinutes ?? this.sessionMinutes,
        heightCm: heightCm ?? this.heightCm,
        weightKg: weightKg ?? this.weightKg,
        age: age ?? this.age,
        completed: completed ?? this.completed,
      );

  Map<String, Object?> toJson() => {
        'goal': goal.name,
        'daysPerWeek': daysPerWeek,
        'experience': experience,
        'equipment': equipment,
        'injuries': injuries.toList()..sort(),
        'sessionMinutes': sessionMinutes,
        'heightCm': heightCm,
        'weightKg': weightKg,
        'age': age,
        'completed': completed,
      };

  static OnboardingAnswers fromJson(Map<String, Object?> json) => OnboardingAnswers(
        goal: Goal.values.firstWhere((g) => g.name == json['goal'], orElse: () => Goal.bulk),
        daysPerWeek: (json['daysPerWeek'] as num?)?.toInt() ?? 4,
        experience: (json['experience'] as num?)?.toInt() ?? 2,
        equipment: json['equipment'] as String? ?? 'gym',
        injuries: () {
          final list = json['injuries'];
          if (list is List) return list.map((e) => e.toString()).where((e) => e.isNotEmpty).toSet();
          // Older records stored a single code under 'injury'.
          final single = json['injury'];
          return single is String && single.isNotEmpty ? {single} : <String>{};
        }(),
        sessionMinutes: (json['sessionMinutes'] as num?)?.toInt() ?? 60,
        heightCm: (json['heightCm'] as num?)?.toDouble(),
        weightKg: (json['weightKg'] as num?)?.toDouble(),
        age: (json['age'] as num?)?.toInt(),
        completed: json['completed'] as bool? ?? false,
      );

  /// The split that fits the number of days he can actually train.
  List<String> get split => switch (daysPerWeek) {
        1 || 2 => ['الجسم كله'],
        3 => ['دفع', 'سحب', 'أرجل'],
        4 => ['دفع', 'سحب', 'أرجل', 'الجزء العلوي'],
        _ => ['دفع', 'سحب', 'أرجل أ', 'الجزء العلوي', 'أرجل ب'],
      };

  /// How long one session runs. Nothing about the calendar changes it now.
  int get minutesPerSession => sessionMinutes;

  /// The sessions in the order they are trained: push, pull, legs A, upper,
  /// legs B. The next one follows whatever he finished last, so a missed week
  /// never shifts the order.
  List<String> get sessionOrder => split;

  /// Name of the session that follows [lastCompleted].
  String nextSessionAfter(String? lastCompleted) {
    final order = sessionOrder;
    if (lastCompleted == null) return order.first;
    final i = order.indexWhere((n) => n == lastCompleted);
    if (i < 0) return order.first;
    return order[(i + 1) % order.length];
  }
}
