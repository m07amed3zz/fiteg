import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final exercises = json.decode(File('assets/seed/exercises.json').readAsStringSync()) as Map<String, dynamic>;
  final slugs = {for (final e in (exercises['exercises'] as List)) (e as Map)['slug'] as String};
  final injuries = json.decode(File('assets/seed/injuries.json').readAsStringSync()) as Map<String, dynamic>;
  final core = json.decode(File('assets/seed/core.json').readAsStringSync()) as Map<String, dynamic>;

  test('every injury has both lists, real slugs, no overlap', () {
    final list = (injuries['injuries'] as List).cast<Map<String, dynamic>>();
    expect(list.length, 14);
    for (final i in list) {
      final suitable = (i['suitable'] as List).cast<String>();
      final avoid = (i['avoid'] as List).cast<String>();
      expect(suitable, isNotEmpty, reason: '${i['slug']} has no suitable movements');
      expect(avoid, isNotEmpty, reason: '${i['slug']} has no avoid list');
      expect(suitable.toSet().intersection(avoid.toSet()), isEmpty, reason: '${i['slug']} overlaps');
      for (final s in [...suitable, ...avoid]) {
        expect(slugs.contains(s), isTrue, reason: '${i['slug']} points at missing exercise $s');
      }
    }
  });

  test('core keeps loaded flexion and heavy axial work out', () {
    final all = [...(core['stability'] as List).cast<String>(), ...(core['movement'] as List).cast<String>()];
    expect(all, isNotEmpty);
    for (final s in all) {
      expect(slugs.contains(s), isTrue, reason: 'core points at missing exercise $s');
    }
    final names = {
      for (final e in (exercises['exercises'] as List)) (e as Map)['slug'] as String: (e['en'] as String).toLowerCase(),
    };
    for (final banned in ['deadlift', 'good morning', 'ab wheel', 'weighted crunch', 'cable crunch', 'dragon flag']) {
      expect(all.where((s) => names[s]!.contains(banned)), isEmpty, reason: 'core still has $banned');
    }
  });

  test('every exercise with a demo clip has its three phase frames', () {
    final index = json.decode(File('assets/seed/demo_index.json').readAsStringSync()) as Map<String, dynamic>;
    final clips = (index['exercises'] as Map).cast<String, dynamic>();
    for (final path in clips.values) {
      expect(File(path as String).existsSync(), isTrue, reason: 'missing clip $path');
      final id = path.split('/').last.replaceAll('.gif', '');
      for (final i in [1, 2, 3]) {
        final frame = 'assets/media/edb_frames/${id}_$i.webp';
        expect(File(frame).existsSync(), isTrue, reason: 'missing frame $frame');
      }
    }
  });
}
