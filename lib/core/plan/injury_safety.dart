import '../models/models.dart';
import 'injury_catalog.dart';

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

InjuryRule? ruleForInjury(String? code) => code == null ? null : (injuryRules[code] ?? _catalogOnly(code));

/// The catalog's injuries that have no movement rule of their own still need a
/// name to show, so the label comes from the catalog and the rule list is empty.
InjuryRule? _catalogOnly(String code) {
  final resolved = injuryCodeFor(code);
  final labelAr = kInjuryLabelAr[resolved];
  final labelEn = kInjuryLabelEn[resolved];
  if (labelAr == null && labelEn == null) return null;
  return InjuryRule(
    code: resolved,
    labelAr: labelAr ?? labelEn!,
    labelEn: labelEn ?? labelAr!,
    adviceAr: '',
    adviceEn: '',
  );
}

/// Every rule the answers picked, in a stable order.
List<InjuryRule> rulesForInjuries(Iterable<String> codes) =>
    [for (final code in injuryRules.keys) if (codes.contains(code)) injuryRules[code]!];

/// The catalog slug for a stored answer: the three codes the questions used
/// before the list widened map forward, and a slug answers as itself.
String injuryCodeFor(String code) => kLegacyInjuryCodes[code] ?? code;

/// The picked injuries whose curated avoid list holds this exercise.
List<String> injuriesAvoiding(String slug, Iterable<String> injuries) {
  final lower = slug.toLowerCase();
  final hits = <String>[];
  for (final raw in injuries) {
    final code = injuryCodeFor(raw);
    if ((kInjuryAvoid[code] ?? const <String>{}).contains(lower)) hits.add(code);
  }
  return hits;
}

/// The name of one injury, from the catalog, in the language asked for.
String? injuryLabel(String code, bool arabic) {
  final resolved = injuryCodeFor(code);
  return arabic ? kInjuryLabelAr[resolved] : kInjuryLabelEn[resolved];
}

/// The line an exercise that conflicts with his injuries carries, or null.
/// A warning only: nothing is hidden, removed or reordered because of it.
String? injuryWarningAr(String slug, Iterable<String> injuries) {
  final hits = injuriesAvoiding(slug, injuries);
  if (hits.isEmpty) return null;
  return '⚠️ خطر على إصابتك: ${hits.map((c) => kInjuryLabelAr[c] ?? c).join('، ')}';
}

String? injuryWarningEn(String slug, Iterable<String> injuries) {
  final hits = injuriesAvoiding(slug, injuries);
  if (hits.isEmpty) return null;
  return '⚠️ Risky for your injury: ${hits.map((c) => kInjuryLabelEn[c] ?? c).join(', ')}';
}

/// True when this exercise is on the avoid list for any picked injury: the
/// curated catalog first, then the movement rules for the three older codes.
bool blockedByInjuries(Exercise e, Iterable<String> injuries) {
  if (injuriesAvoiding(e.slug, injuries).isNotEmpty) return true;
  for (final rule in rulesForInjuries(injuries)) {
    if (rule.blocks(e)) return true;
  }
  return false;
}

/// The injury that rules this exercise out, for the message shown to the user.
InjuryRule? blockingRule(Exercise e, Iterable<String> injuries) {
  final catalog = injuriesAvoiding(e.slug, injuries);
  if (catalog.isNotEmpty) return ruleForInjury(catalog.first);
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
  final catalog = injuriesAvoiding(lower, injuries);
  if (catalog.isNotEmpty) return ruleForInjury(catalog.first);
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
  final codes = [for (final c in injuries) injuryCodeFor(c)];
  if (codes.isEmpty) return null;
  final labels = codes.map((c) => kInjuryLabelAr[c] ?? c).join('، ');
  final advice = [
    for (final rule in rulesForInjuries(injuries)) rule.adviceAr,
  ].join(' ');
  final base = 'إصاباتك: $labels. ${advice.isEmpty ? 'بنبعد عن التمارين اللي بتزودها، والعلامة ⚠️ بتظهر على كل تمرين بيتعارض معاها.' : advice}';
  if (blockedCount <= 0) return base;
  return '$base $blockedCount تمرينًا عليها العلامة.';
}

String? injuryNoteEn(Iterable<String> injuries, {int blockedCount = 0}) {
  final codes = [for (final c in injuries) injuryCodeFor(c)];
  if (codes.isEmpty) return null;
  final labels = codes.map((c) => (kInjuryLabelEn[c] ?? c).toLowerCase()).join(', ');
  final advice = [
    for (final rule in rulesForInjuries(injuries)) rule.adviceEn,
  ].join(' ');
  final base = 'Injuries: $labels. ${advice.isEmpty ? 'We keep the movements that load them out, and every exercise that conflicts carries a ⚠️ line.' : advice}';
  if (blockedCount <= 0) return base;
  return '$base $blockedCount exercises are flagged.';
}
