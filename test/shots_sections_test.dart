// Live shots of the exercise sections after the library was narrowed to the
// exercises that have a 3D clip: the tab, one section opened, and the map.
//
//   flutter test test/shots_sections_test.dart --update-goldens
import 'package:fiteg/app.dart';
import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/models/models.dart';
import 'package:fiteg/core/providers.dart';
import 'package:fiteg/features/exercises/muscle_groups_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late AppDatabase db;
  late AppSettings settings;

  Future<void> boot(WidgetTester tester) async {
    tester.view.physicalSize = const Size(900, 1700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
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
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 900)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('the exercise sections', (WidgetTester tester) async {
    await boot(tester);
    await tester.tap(find.text('التمارين').last);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 900)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(FitEgApp), matchesGoldenFile('shots/sections_tab.png'));

    // Open one section: the first muscle chip above the list.
    final Finder chips = find.byType(ChoiceChip);
    if (chips.evaluate().isNotEmpty) {
      await tester.tap(chips.at(1));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 700)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await expectLater(find.byType(FitEgApp), matchesGoldenFile('shots/sections_one.png'));
    }
    await tester.runAsync(db.close);
  });

  testWidgets('the muscle map after narrowing', (WidgetTester tester) async {
    await boot(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          initialSettingsProvider.overrideWithValue(settings),
        ],
        child: const MaterialApp(home: MuscleGroupsScreen()),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1200)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/sections_map.png'));
  });
}
