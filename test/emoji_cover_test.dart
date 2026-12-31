import 'dart:convert';
import 'dart:io';

import 'package:fiteg/features/nutrition/food_emoji.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('emoji coverage over the translated table', () {
    final data = json.decode(File('assets/seed/foods.json').readAsStringSync()) as Map<String, dynamic>;
    final foods = (data['foods'] as List).cast<Map<String, dynamic>>();
    var specific = 0;
    final missing = <String>[];
    for (final f in foods) {
      final cat = (f['category'] ?? 'dish') as String;
      final e = foodEmoji(nameAr: (f['ar'] ?? '') as String, nameEn: (f['en'] ?? '') as String, category: cat);
      if (e != categoryEmoji(cat)) {
        specific++;
      } else {
        missing.add((f['en'] ?? '') as String);
      }
    }
    // ignore: avoid_print
    print('EMOJI specific=$specific total=${foods.length} category-only=${missing.length}');
    // ignore: avoid_print
    print('EMOJI sample missing: ${missing.take(15).join(' | ')}');
    expect(foods.length, greaterThan(6000));
  });
}
