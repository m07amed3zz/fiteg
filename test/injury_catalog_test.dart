// The injury question, the warning on an exercise and the injury screen all
// read the same catalog. The Dart copy is generated from the seed file, and
// this test is what catches the day the two drift apart.
import 'dart:convert';
import 'dart:io';

import 'package:fiteg/core/plan/injury_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final seed = json.decode(File('assets/seed/injuries.json').readAsStringSync()) as Map<String, dynamic>;
  final list = (seed['injuries'] as List).cast<Map<String, dynamic>>();
  final exercises = json.decode(File('assets/seed/exercises.json').readAsStringSync()) as Map<String, dynamic>;
  final slugs = {for (final e in (exercises['exercises'] as List)) (e as Map)['slug'] as String};

  test('the generated catalog is the seed file, injury for injury', () {
    expect(kInjuryAvoid.length, list.length);
    for (final injury in list) {
      final slug = injury['slug'] as String;
      final avoid = (injury['avoid'] as List).cast<String>().toSet();
      expect(kInjuryAvoid[slug], isNotNull, reason: '$slug is missing from the generated catalog');
      expect(kInjuryAvoid[slug], avoid, reason: '$slug avoid list drifted');
      expect(kInjuryLabelAr[slug], injury['ar']);
      expect(kInjuryLabelEn[slug], injury['en']);
    }
  });

  test('the question offers fourteen real injuries', () {
    expect(kInjuryQuestion.length, 14);
    for (final (code, labelAr, hint) in kInjuryQuestion) {
      expect(kInjuryAvoid.containsKey(code), isTrue, reason: '$code has no avoid list');
      expect(kInjuryLabelAr[code], isNotNull, reason: '$code has no Arabic name');
      expect(labelAr.isNotEmpty && hint.isNotEmpty, isTrue);
    }
    // No duplicates: one injury, one row in the list.
    expect({for (final (code, _, _) in kInjuryQuestion) code}.length, kInjuryQuestion.length);
  });

  test('every slug a warning can fire on is a real exercise', () {
    for (final entry in kInjuryAvoid.entries) {
      for (final slug in entry.value) {
        expect(slugs.contains(slug), isTrue, reason: '${entry.key} points at missing exercise $slug');
      }
    }
  });

  test('the three old answers map forward to a real injury', () {
    expect(kLegacyInjuryCodes['back'], 'low_back_strain');
    expect(kLegacyInjuryCodes['shoulder'], 'rotator_cuff');
    expect(kLegacyInjuryCodes['knee'], 'knee_oa');
    for (final code in kLegacyInjuryCodes.values) {
      expect(kInjuryAvoid.containsKey(code), isTrue);
    }
  });
}
