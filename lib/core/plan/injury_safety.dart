import '../models/models.dart';

/// One injury and the movements the plan keeps away from.
class InjuryRule {
  const InjuryRule({
    required this.code,
    required this.labelAr,
    required this.labelEn,
    required this.adviceAr,
    required this.adviceEn,
    this.slugParts = const [],
    this.patterns = const [],
  });

  final String code;
  final String labelAr;
  final String labelEn;
  final String adviceAr;
  final String adviceEn;
  final List<String> slugParts;
  final List<String> patterns;

  bool blocks(Exercise e) {
    final slug = e.slug.toLowerCase();
    for (final part in slugParts) {
      if (slug.contains(part)) return true;
    }
    final pattern = e.movementPattern;
    return pattern != null && patterns.contains(pattern);
  }
}

/// The three answers the questionnaire offers. Anything else means no limit.
const Map<String, InjuryRule> injuryRules = {
  'back': InjuryRule(
    code: 'back',
    labelAr: 'أسفل الظهر',
    labelEn: 'Lower back',
    adviceAr: 'نتجنب الانحناء المحوري والحمل على العمود الفقري حتى يخف الألم.',
    adviceEn: 'We keep spinal loading and loaded bending out until the pain settles.',
    slugParts: [
      'deadlift',
      'good_morning',
      'barbell_row',
      'bent_over',
      'hyperextension',
      'zercher',
      'sit_up',
      'crunch',
      't_bar_row',
      'pendlay',
    ],
  ),
  'shoulder': InjuryRule(
    code: 'shoulder',
    labelAr: 'الكتف',
    labelEn: 'Shoulder',
    adviceAr: 'نتجنب الضغط بالدمبل (خصوصًا المائل) والضغط فوق الرأس والسحب لأعلى والغطس حتى يستقر الكتف.',
    adviceEn: 'We keep dumbbell pressing (incline especially), overhead pressing, upright rows and dips out until the shoulder settles.',
    slugParts: ['behind_neck', 'upright_row', 'dip', 'incline_dumbbell_press', 'dumbbell_bench_press', 'dumbbell_shoulder_press', 'arnold_press'],
    patterns: ['vertical_push'],
  ),
  'knee': InjuryRule(
    code: 'knee',
    labelAr: 'الركبة',
    labelEn: 'Knee',
    adviceAr: 'نتجنب القفز والطعنات والمد الكامل للركبة تحت حمل.',
    adviceEn: 'We keep jumps, lunges and loaded knee extension out until the knee settles.',
    slugParts: ['jump', 'lunge', 'pistol', 'leg_extension', 'sissy', 'hack_squat', 'step_up'],
    patterns: ['lunge'],
  ),
};

InjuryRule? ruleForInjury(String? code) => code == null ? null : injuryRules[code];

/// Every rule the answers picked, in a stable order.
List<InjuryRule> rulesForInjuries(Iterable<String> codes) =>
    [for (final code in injuryRules.keys) if (codes.contains(code)) injuryRules[code]!];

/// True when this exercise is on the avoid list for any picked injury.
bool blockedByInjuries(Exercise e, Iterable<String> injuries) {
  for (final rule in rulesForInjuries(injuries)) {
    if (rule.blocks(e)) return true;
  }
  return false;
}

/// The injury that rules this exercise out, for the message shown to the user.
InjuryRule? blockingRule(Exercise e, Iterable<String> injuries) {
  for (final rule in rulesForInjuries(injuries)) {
    if (rule.blocks(e)) return rule;
  }
  return null;
}

/// The injury that rules this slug out, for the places that hold only a slug:
/// a program day's row and the exercise screen. The same rules as
/// [blockingRule], matched on the slug instead of a loaded Exercise.
InjuryRule? blockingRuleForSlug(String slug, Iterable<String> injuries, {String? pattern}) {
  final lower = slug.toLowerCase();
  for (final rule in rulesForInjuries(injuries)) {
    for (final part in rule.slugParts) {
      if (lower.contains(part)) return rule;
    }
    if (pattern != null && rule.patterns.contains(pattern)) return rule;
  }
  return null;
}

/// One line for the plan card, or null when there is nothing to say.
String? injuryNoteAr(Iterable<String> injuries, {int blockedCount = 0}) {
  final rules = rulesForInjuries(injuries);
  if (rules.isEmpty) return null;
  final labels = rules.map((r) => r.labelAr).join('، ');
  final base = 'إصاباتك: $labels. ${rules.map((r) => r.adviceAr).join(' ')}';
  if (blockedCount <= 0) return base;
  return '$base استُثني $blockedCount تمرينًا.';
}

String? injuryNoteEn(Iterable<String> injuries, {int blockedCount = 0}) {
  final rules = rulesForInjuries(injuries);
  if (rules.isEmpty) return null;
  final labels = rules.map((r) => r.labelEn.toLowerCase()).join(', ');
  final base = 'Injuries: $labels. ${rules.map((r) => r.adviceEn).join(' ')}';
  if (blockedCount <= 0) return base;
  return '$base $blockedCount exercises removed.';
}
