// Proves the exercise art really ships and decodes, so an empty thumbnail on a
// screenshot is a capture limit, not a missing asset.
import 'dart:ui' as ui;

import 'package:fiteg/core/db/app_database.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  test('every seeded exercise image is bundled and decodes', () async {
    final db = await AppDatabase.openWith(databaseFactoryFfi);
    final rows = await db.db.rawQuery('SELECT media_path FROM exercises WHERE media_path IS NOT NULL');
    expect(rows.length, greaterThan(300));
    var checked = 0;
    for (final row in rows) {
      final path = row['media_path'] as String;
      final data = await rootBundle.load(path);
      expect(data.lengthInBytes, greaterThan(0), reason: '$path is empty');
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      expect(frame.image.width, greaterThan(0), reason: '$path did not decode');
      frame.image.dispose();
      checked++;
    }
    // ignore: avoid_print
    print('decoded $checked exercise images');
  });
}
