import 'dart:convert';
import 'dart:io';

import 'package:fiteg/core/models/models.dart';
import 'package:fiteg/core/plan/injury_safety.dart';
import 'package:flutter_test/flutter_test.dart';

List<Exercise> _all() {
  final raw = json.decode(File('assets/seed/exercises.json').readAsStringSync()) as Map<String, Object?>;
  return (raw['exercises'] as List).map((e) {
    final m = e as Map<String, Object?>;
    return Exercise(
      id: m['slug'] as String,
      slug: m['slug'] as String,
      nameAr: m['ar'] as String,
      nameEn: m['en'] as String,
      primaryMuscle: m['primary'] as String,
      equipmentCode: m['equipment'] as String?,
      mechanic: m['mechanic'] as String?,
      movementPattern: m['pattern'] as String?,
      difficulty: (m['difficulty'] as int?) ?? 2,
      instructionsAr: '',
      instructionsEn: '',
      breathingAr: '',
      breathingEn: '',
      mistakesAr: '',
      mistakesEn: '',
      tipsAr: '',
      tipsEn: '',
      secondaryMuscles: ((m['secondary'] as List?) ?? const []).cast<String>(),
    );
  }).toList();
}

void main() {
  final all = _all();

  test('no injury blocks nothing', () {
    for (final e in all) {
      expect(blockedByInjuries(e, const <String>{}), isFalse);
    }
  });

  test('a back injury blocks loaded spinal flexion', () {
    final slugs = all.where((e) => blockedByInjuries(e, const {'back'})).map((e) => e.slug).toList();
    expect(slugs, contains('barbell_row'));
    expect(slugs.any((s) => s.contains('deadlift')), isTrue);
    expect(slugs.any((s) => s.contains('good_morning')), isTrue);
    expect(slugs, isNot(contains('barbell_bench_press')));
  });

  test('a shoulder injury blocks overhead pressing and dips', () {
    final slugs = all.where((e) => blockedByInjuries(e, const {'shoulder'})).map((e) => e.slug).toList();
    expect(slugs, contains('behind_neck_press'));
    expect(slugs, contains('upright_row'));
    expect(slugs.any((s) => s.contains('dip')), isTrue);
    expect(slugs, isNot(contains('leg_press')));
  });

  test('a knee injury blocks jumps, lunges and knee extension', () {
    final slugs = all.where((e) => blockedByInjuries(e, const {'knee'})).map((e) => e.slug).toList();
    expect(slugs, contains('jump_squat'));
    expect(slugs.any((s) => s.contains('lunge')), isTrue);
    expect(slugs, contains('leg_extension'));
    expect(slugs, isNot(contains('barbell_bench_press')));
  });

  test('two injuries apply together', () {
    final both = all.where((e) => blockedByInjuries(e, const {'back', 'shoulder'})).map((e) => e.slug).toSet();
    final back = all.where((e) => blockedByInjuries(e, const {'back'})).map((e) => e.slug).toSet();
    final shoulder = all.where((e) => blockedByInjuries(e, const {'shoulder'})).map((e) => e.slug).toSet();
    expect(both, containsAll(back));
    expect(both, containsAll(shoulder));
    expect(both.length, greaterThanOrEqualTo(back.length));
    expect(both.length, greaterThanOrEqualTo(shoulder.length));
    expect(both.length, lessThanOrEqualTo(back.length + shoulder.length));
    // The answers keep their old codes; the rule that answers names the
    // catalog's own injury, which is the one the warning shows.
    expect(blockingRule(all.firstWhere((e) => e.slug == 'barbell_row'), const {'back', 'shoulder'})?.code, 'low_back_strain');
    expect(blockingRule(all.firstWhere((e) => e.slug == 'behind_neck_press'), const {'back', 'shoulder'})?.code, 'rotator_cuff');
  });

  test('the note names the injury and the count', () {
    expect(injuryNoteAr(const <String>{}), isNull);
    expect(injuryNoteAr(const {'knee'}, blockedCount: 12), contains('ركبة'));
    expect(injuryNoteAr(const {'knee'}, blockedCount: 12), contains('12'));
    final both = injuryNoteAr(const {'back', 'shoulder'})!;
    expect(both, contains('الظهر'));
    expect(both, contains('الكتف'));
  });
}
