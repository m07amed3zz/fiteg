// The three home programs must ship with a real 3D model on every row.
//
// A row that names an exercise is not proof: the model has to be in the bundle
// the app carries, which means the clip was fetched from the dataset and the
// exercise is mapped to it. This test checks both, and in CI it is run with
// FITEG_REQUIRE_CLIPS=1 so a bundle without the clips fails the build instead
// of quietly passing.
import 'dart:convert';
import 'dart:io';

import 'package:fiteg/features/exercises/e3d_map.dart';
import 'package:flutter_test/flutter_test.dart';

const _homePrograms = <String>['prog_home_fb', 'prog_home_ul', 'prog_band'];

void main() {
  final programs = jsonDecode(File('assets/seed/programs.json').readAsStringSync()) as Map<String, dynamic>;
  final all = (programs['programs'] as List).cast<Map<String, dynamic>>();
  final home = all.where((p) => _homePrograms.contains(p['id'])).toList();

  test('the three home programs are in the seed', () {
    expect(home.map((p) => p['id']).toList(), _homePrograms);
    for (final p in home) {
      expect(p['days_count'], (p['days'] as List).length, reason: '${p['id']} day count');
      expect(p['name_ar'], isNotEmpty);
      expect(p['name_en'], isNotEmpty);
    }
  });

  test('every row of every home program is mapped to a 3D clip', () {
    final unmapped = <String>{};
    for (final p in home) {
      for (final day in (p['days'] as List).cast<Map<String, dynamic>>()) {
        for (final row in (day['exercises'] as List).cast<Map<String, dynamic>>()) {
          final slug = row['slug'] as String;
          if (!kE3dExerciseIds.containsKey(slug)) unmapped.add('${p['id']}: $slug');
        }
      }
    }
    expect(unmapped, isEmpty, reason: 'these rows would fall back to a still: $unmapped');
  });

  test('the clip behind every home program row is in the bundle', () {
    final clips = Directory('assets/e3d/clips');
    final required = Platform.environment['FITEG_REQUIRE_CLIPS'] == '1';
    if (!clips.existsSync()) {
      if (required) fail('assets/e3d/clips is missing: the clips were never fetched');
      return;
    }
    final catalog = File('assets/e3d/catalog.json');
    final ids = catalog.existsSync()
        ? (jsonDecode(catalog.readAsStringSync()) as List).map((e) => (e as Map)['id'] as String).toSet()
        : <String>{};
    final slugs = <String>{};
    for (final p in home) {
      for (final day in (p['days'] as List).cast<Map<String, dynamic>>()) {
        for (final row in (day['exercises'] as List).cast<Map<String, dynamic>>()) {
          slugs.add(row['slug'] as String);
        }
      }
    }
    final missing = <String>[];
    for (final slug in slugs) {
      final id = kE3dExerciseIds[slug]!;
      if (ids.isNotEmpty && !ids.contains(id)) missing.add('$slug ($id) is not in the fetched catalog');
      final file = File('${clips.path}/$id-male.bin');
      if (!file.existsSync() || file.lengthSync() < 50000) {
        missing.add('$slug ($id) has no clip file');
      }
    }
    expect(missing, isEmpty, reason: missing.join('; '));
  }, timeout: const Timeout(Duration(minutes: 2)));
}
