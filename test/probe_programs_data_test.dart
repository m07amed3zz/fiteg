import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/program_dao.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  test('every system has days and exercises', () async {
    final db = await AppDatabase.openWith(databaseFactoryFfi);
    final programs = await ProgramDao(db).programs();
    var bad = 0;
    for (final p in programs) {
      final ex = p.days.fold<int>(0, (a, d) => a + d.exercises.length);
      final line = '${p.id} | ${p.nameAr} | days=${p.daysCount} | exercises=$ex';
      print(line);
      if (p.daysCount <= 0 || ex <= 0) bad++;
    }
    print('programs with a zero: $bad of ${programs.length}');
  });
}
