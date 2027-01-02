// Samples of the new home screen, before it replaces the current one: the same
// layout in the dark theme and the light one, at a phone's size, with a real
// day logged so the arc, the bars and the sparks are at real values.
//
//   flutter test test/shot_today_samples_test.dart --update-goldens
import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/nutrition_dao.dart';
import 'package:fiteg/core/db/dao/profile_dao.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/db/dao/water_dao.dart';
import 'package:fiteg/core/models/models.dart';
import 'package:fiteg/core/motion_flag.dart';
import 'package:fiteg/core/providers.dart';
import 'package:fiteg/core/theme/app_theme.dart';
import 'package:fiteg/features/common/app_background.dart';
import 'package:fiteg/features/common/ui.dart';
import 'package:fiteg/features/home/today_view.dart';
import 'package:fiteg/l10n/app_localizations.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _loadFonts() async {
  final FontLoader arabic = FontLoader('NotoSansArabic');
  for (final String weight in <String>['Regular', 'Medium', 'SemiBold', 'Bold']) {
    arabic.addFont(rootBundle.load('assets/fonts/NotoSansArabic-$weight.ttf'));
  }
  await arabic.load();
  final FontLoader latin = FontLoader('Roboto');
  latin.addFont(rootBundle.load('packages/forui/assets/fonts/inter/Inter.ttf'));
  await latin.load();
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

  MotionFlag.freeze = true;

  for (final Brightness brightness in <Brightness>[Brightness.dark, Brightness.light]) {
    final String name = brightness == Brightness.dark ? 'dark' : 'light';
    testWidgets('today, $name', (WidgetTester tester) async {
      late AppDatabase db;
      late AppSettings settings;
      tester.view.physicalSize = const Size(780, 1688);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);
      await tester.runAsync(() async {
        db = await AppDatabase.openWith(databaseFactoryFfi);
        settings = await SettingsDao(db).load();
        // A profile, so every target on the page is computed from it rather
        // than falling back: 82 kg, 178 cm, born 1992, moderately active, bulk.
        await ProfileDao(db).save(
          Profile(
            birthDate: DateTime(1992, 11, 1),
            heightCm: 178,
            weightKg: 82,
            activityLevel: 3,
            goal: 'bulk',
          ),
        );
        // A real day: rows logged through the same DAO the app uses, so the
        // arc, the three bars and the "left" chip all come off food data.
        final dao = NutritionDao(db);
        final foods = await dao.searchFoods('', limit: 3);
        for (int i = 0; i < foods.length; i++) {
          await dao.logFood(foodId: foods[i].id, grams: 150 + i * 50, mealSlot: i == 0 ? 'breakfast' : 'lunch');
        }
        // A half-full day of water, so the level and the moving surface are
        // visible in the capture instead of an empty card.
        for (int i = 0; i < 5; i++) {
          await WaterDao(db).add(250);
        }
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
            theme: brightness == Brightness.dark ? AppTheme.dark() : AppTheme.light(),
            home: AppBackground(
              scene: true,
              child: Scaffold(backgroundColor: Colors.transparent, body: const TodayView()),
            ),
          ),
        ),
      );
      await tester.runAsync(() async {
        await precacheImage(
          const AssetImage('assets/bg/hero.jpg'),
          tester.element(find.byType(MaterialApp)),
        );
      });
      await tester.pump();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1200)));
      for (int i = 0; i < 24; i++) {
        await tester.pump(const Duration(milliseconds: 120));
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      }
      await tester.pump(const Duration(milliseconds: 600));

      await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/today_$name.png'));
      // The calorie card on its own, at the size it renders, so the arc, the
      // tip and the sparks can be judged without the rest of the page.
      await expectLater(find.byType(AppCard).first, matchesGoldenFile('shots/today_${name}_card.png'));

      // The page scrolls: the second capture is the part below the fold.
      await tester.drag(find.byType(ListView), const Offset(0, -560));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/today_${name}_2.png'));

      await tester.runAsync(db.close);
    });
  }
}
