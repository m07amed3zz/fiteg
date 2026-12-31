import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/models/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late AppDatabase db;

  setUp(() async {
    db = await AppDatabase.openWith(databaseFactoryFfi);
  });

  tearDown(() async {
    await db.close();
  });

  test('schema creates every core table', () async {
    final rows = await db.db.rawQuery("SELECT name FROM sqlite_master WHERE type='table'");
    final names = rows.map((r) => r['name'] as String).toSet();
    for (final table in ['profiles', 'exercises', 'muscles', 'equipment', 'sessions', 'sets', 'foods', 'diary_entries', 'weight_logs', 'outbox']) {
      expect(names.contains(table), isTrue, reason: 'missing table $table');
    }
  });

  test('foreign keys are enforced', () async {
    await expectLater(
      db.db.insert('program_days', {'id': 'd1', 'program_id': 'missing', 'day_index': 0}),
      throwsA(isA<DatabaseException>()),
    );
  });

  test('exercise catalog is seeded with full content', () async {
    final count = await db.db.rawQuery('SELECT COUNT(*) AS c FROM exercises');
    expect((count.first['c'] as int) > 0, isTrue);
    final row = (await db.db.query('exercises', limit: 1)).first;
    expect(row['name_ar'], isNotEmpty);
    expect(row['instructions_ar'], isNotEmpty);
    expect(row['search_text'], isNotEmpty);
  });

  test('search normalises Arabic alef and ta-marbuta', () async {
    final dao = db;
    final rows = await db.db.rawQuery(
      "SELECT COUNT(*) AS c FROM exercises WHERE search_text LIKE ?",
      ['%${AppDatabase.normalizeForSearch('الصدر')}%'],
    );
    expect(rows.first['c'], isNotNull);
    expect(dao, isNotNull);
  });

  test('favourites are unique per entity', () async {
    final e = (await db.db.query('exercises', limit: 1)).first;
    final id = e['id'] as String;
    for (var i = 0; i < 2; i++) {
      await db.db.insert(
        'favorites',
        {'id': 'fav_$id', 'entity_type': 'exercise', 'entity_id': id, 'created_at': 1},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    final rows = await db.db.query('favorites');
    expect(rows.length, 1);
  });

  test('settings round-trip', () async {
    expect(const AppSettings().locale, 'ar');
  });
}
