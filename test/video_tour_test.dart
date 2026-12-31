// A scripted tour captured frame by frame so CI can stitch one demo video:
// the exercise sections, a section's list scrolling, then an exercise screen
// with the live 3D player, the muscle map and the phases.
//
//   flutter test test/video_tour_test.dart --update-goldens
//
// Frames land in test/shots/frames/f_NNN.png; the CI step turns them into
// test/shots/fiteg_demo.mp4.
import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/models/models.dart';
import 'package:fiteg/core/providers.dart';
import 'package:fiteg/core/theme/app_theme.dart';
import 'package:fiteg/features/exercises/exercise_list_screen.dart';
import 'package:fiteg/features/common/app_background.dart';
import 'package:fiteg/features/shell/app_shell.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:fiteg/features/home/home_screen.dart';
import 'package:fiteg/features/nutrition/nutrition_screen.dart';
import 'package:fiteg/features/progress/progress_screen.dart';
import 'package:fiteg/features/exercises/muscle_groups_screen.dart';
import 'package:fiteg/l10n/app_localizations.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqflite/sqflite.dart' show ConflictAlgorithm;

/// Widget tests default to a font with no Arabic glyphs, which would turn the
/// whole tour into boxes; load the fonts the app itself ships.
Future<void> _loadFonts() async {
  final FontLoader arabic = FontLoader('NotoSansArabic');
  for (final String weight in <String>['Regular', 'Medium', 'SemiBold', 'Bold']) {
    arabic.addFont(rootBundle.load('assets/fonts/NotoSansArabic-$weight.ttf'));
  }
  await arabic.load();
  // The Latin fallback is the device's Roboto, which the test host does not
  // have, and Noto Sans Arabic carries no Latin glyphs. Inter ships with the
  // app (through forui), so register it under the fallback name.
  final FontLoader latin = FontLoader('Roboto');
  latin.addFont(rootBundle.load('packages/forui/assets/fonts/inter/Inter.ttf'));
  await latin.load();
  // Icons are fonts too: without these the tour shows empty squares where the
  // app draws its Lucide and Material icons.
  final FontLoader material = FontLoader('MaterialIcons');
  material.addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await material.load();
  for (final int w in <int>[100, 200, 300, 400, 500, 600]) {
    final FontLoader lucide = FontLoader('packages/lucide_icons_flutter/Lucide$w');
    lucide.addFont(rootBundle.load('packages/lucide_icons_flutter/assets/build_font/LucideVariable-w$w.ttf'));
    await lucide.load();
  }
  final FontLoader lucideBase = FontLoader('packages/lucide_icons_flutter/Lucide');
  lucideBase.addFont(rootBundle.load('packages/lucide_icons_flutter/assets/lucide.ttf'));
  await lucideBase.load();
  final FontLoader emoji = FontLoader('FitEGEmoji');
  emoji.addFont(rootBundle.load('assets/fonts/FitEGEmoji.ttf'));
  await emoji.load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  setUpAll(_loadFonts);

  testWidgets('a tour of the app', (WidgetTester tester) async {
    late AppDatabase db;
    late AppSettings settings;
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      db = await AppDatabase.openWith(databaseFactoryFfi);
      settings = await SettingsDao(db).load();
    });

    Widget app(Widget home) => ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            initialSettingsProvider.overrideWithValue(settings),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: const Locale('ar'),
            supportedLocales: L.supportedLocales,
            localizationsDelegates: L.localizationsDelegates,
            theme: AppTheme.light(),
            // The tab screens draw a transparent scaffold and lean on the shell's
            // backdrop, so the tour has to supply the same backdrop or they come
            // out on black.
            home: AppBackground(scene: true, child: home),
          ),
        );

    // A day with something in it: the tour is meant to show the app working,
    // and an empty home screen shows the opposite.
    await tester.runAsync(() async {
      final int now = DateTime.now().millisecondsSinceEpoch;
      // A diary row without a food id is dropped by the day totals, which join
      // the food table; give the demo meals a real one.
      final String foodId = (await db.db.query('foods', columns: <String>['id'], limit: 1)).first['id'] as String;
      // The shell shows the questionnaire until this is set; the tour wants the tabs.
      await db.db.insert('app_settings', <String, Object?>{
        'key': 'onboarding',
        'value': '{"completed":true}',
        'updated_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      // And past the sign-in gate, which the tour cannot tap through without a
      // real Google account.
      await db.db.insert('app_settings', <String, Object?>{
        'key': 'signed_in',
        'value': '1',
        'updated_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      final String today = DateTime.now().toIso8601String().substring(0, 10);
      final List<List<Object>> meals = <List<Object>>[
        <Object>['breakfast', 520.0, 30.0, 55.0, 14.0],
        <Object>['lunch', 780.0, 45.0, 80.0, 26.0],
        <Object>['dinner', 610.0, 35.0, 60.0, 20.0],
      ];
      for (int i = 0; i < meals.length; i++) {
        await db.db.insert('diary_entries', <String, Object?>{
          'id': 'demo-meal-$i',
          'date_key': today,
          'meal_slot': meals[i][0],
          'food_id': foodId,
          'qty_grams': 300,
          'snapshot_kcal': meals[i][1],
          'snapshot_protein': meals[i][2],
          'snapshot_carbs': meals[i][3],
          'snapshot_fat': meals[i][4],
          'created_at': now,
        });
      }
      await db.db.insert('water_logs', <String, Object?>{'date_key': today, 'amount_ml': 1500.0, 'updated_at': now});
      await db.db.insert('sessions', <String, Object?>{
        'id': 'demo-session',
        'name': 'دفع - صدر وتراي',
        'started_at': now - 3600000,
        'ended_at': now - 600000,
        'status': 'completed',
        'total_volume_kg': 4200.0,
        'total_sets': 18,
        'total_reps': 180,
        'updated_at': now - 600000,
      });
    });

    int n = 0;
    Future<void> settle([int ms = 700]) async {
      await tester.runAsync(() => Future<void>.delayed(Duration(milliseconds: ms)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
    }

    Future<void> frames(int count, {Duration step = const Duration(milliseconds: 150)}) async {
      for (int i = 0; i < count; i++) {
        await tester.pump(step);
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
        n++;
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('shots/frames/f_${n.toString().padLeft(3, '0')}.png'),
        );
      }
    }

    // 0) The real shell: bottom navigation and the backdrop, exactly as the
    // app opens. Every frame from here shows the five tabs.
    await tester.pumpWidget(app(const AppShell()));
    await settle(1600);
    await frames(30);

    // 1) The exercise library, reached by tapping the tab.
    await tester.tap(find.byIcon(LucideIcons.dumbbell).last);
    await tester.pump(const Duration(milliseconds: 400));
    await settle(1400);
    await settle(1200);
    await frames(12);

    // 2) Scroll the list.
    final Finder list = find.byType(ListView).last;
    for (int i = 0; i < 4; i++) {
      await tester.drag(list, const Offset(0, -150), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 120));
      await frames(5, step: const Duration(milliseconds: 90));
    }

    // 3) Open an exercise: the 3D player runs on its screen.
    final Finder card = find
        .descendant(of: find.byType(ListView).last, matching: find.byType(InkWell))
        .first;
    await tester.tap(card, warnIfMissed: false);
    await settle(3500);
    await frames(26, step: const Duration(milliseconds: 120));

    // 4) Down the exercise screen: muscle map, phases, how to perform it.
    for (int i = 0; i < 5; i++) {
      await tester.drag(find.byType(Scrollable).last, const Offset(0, -160), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 120));
      await frames(4, step: const Duration(milliseconds: 100));
    }

    // 5) Nutrition and progress, through the tabs.
    await tester.tap(find.byIcon(LucideIcons.utensils).last);
    await tester.pump(const Duration(milliseconds: 400));
    await settle(1400);
    await frames(24);

    await tester.tap(find.byIcon(LucideIcons.lineChart).last);
    await tester.pump(const Duration(milliseconds: 400));
    await settle(1400);
    await frames(14);

    // ignore: avoid_print
    print('tour frames: $n');
    await tester.runAsync(db.close);
  });

  testWidgets('the muscle map after narrowing', (WidgetTester tester) async {
    late AppDatabase db;
    late AppSettings settings;
    tester.view.physicalSize = const Size(720, 1280);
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
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: const Locale('ar'),
          supportedLocales: L.supportedLocales,
          localizationsDelegates: L.localizationsDelegates,
          theme: AppTheme.light(),
          home: const MuscleGroupsScreen(),
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1500)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/sections_map.png'));
    await tester.runAsync(db.close);
  });
}
