import 'package:fiteg/app.dart';
import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/models/models.dart';
import 'package:fiteg/core/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  testWidgets('app boots and renders the home screen', (tester) async {
    late AppDatabase db;
    late AppSettings settings;
    await tester.runAsync(() async {
      db = await AppDatabase.openWith(databaseFactoryFfi);
      settings = await SettingsDao(db).load();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          initialSettingsProvider.overrideWithValue(settings),
        ],
        child: const FitEgApp(),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('اليوم'), findsWidgets);

    await tester.runAsync(() async {
      final count = await db.db.rawQuery('SELECT COUNT(*) AS c FROM exercises');
      expect(count.first['c'], greaterThan(0));
      await db.close();
    });
  });
}
