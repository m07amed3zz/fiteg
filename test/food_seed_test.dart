// The food table must not offer the same dish twice with different numbers:
// six rows for "لحمة مفرومة نية" ranging 121-254 kcal is what made him stop
// trusting the numbers.
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

String _norm(String s) {
  var out = s
      .replaceAll(RegExp(r'[\u064B-\u0652\u0670\u0640]'), '')
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll('آ', 'ا')
      .replaceAll('ٱ', 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي');
  out = out.replaceAll(RegExp(r'[^\w\s]'), ' ');
  return out.replaceAll(RegExp(r'\s+'), ' ').trim().toLowerCase();
}

void main() {
  test('the food seed carries no duplicate dish names', () {
    final dynamic decoded = json.decode(File('assets/seed/foods.json').readAsStringSync());
    final List<dynamic> foods = decoded is Map ? decoded['foods'] as List<dynamic> : decoded as List<dynamic>;
    final Map<String, List<String>> byName = <String, List<String>>{};
    for (final dynamic raw in foods) {
      final Map<String, dynamic> f = raw as Map<String, dynamic>;
      // Same Arabic name is fine when the English food differs (80/20 vs 95/5
      // minced beef are two real foods); the duplicate is the same dish twice.
      final String key = '${_norm((f['ar'] as String?) ?? '')}|${_norm((f['en'] as String?) ?? '')}';
      byName.putIfAbsent(key, () => <String>[]).add('${f['ar']} — ${f['kcal']} kcal');
    }
    final Map<String, List<String>> dupes = <String, List<String>>{
      for (final MapEntry<String, List<String>> e in byName.entries)
        if (e.value.length > 1) e.key: e.value,
    };
    // ignore: avoid_print
    print('foods=${foods.length} duplicateNames=${dupes.length}');
    expect(dupes, isEmpty, reason: 'duplicate dish names: ${dupes.entries.take(5).toList()}');
  });
}
