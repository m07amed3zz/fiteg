// A short film of the day screen doing the three things he asked to see move:
// a glass of water rising with the surface moving, the counters filling with the
// sparks off the tips when a meal lands, and the two meal buttons being pressed.
//
//   flutter test test/today_film_test.dart --update-goldens
//
// Frames land in test/shots/frames_today/f_NNN.png; the CI step turns them into
// test/shots/today_film.mp4. Motion is on here on purpose: this is the moving
// sample, not a still.
import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/nutrition_dao.dart';
import 'package:fiteg/core/db/dao/profile_dao.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/models/models.dart';
import 'package:fiteg/core/providers.dart';
import 'package:fiteg/core/theme/app_theme.dart';
import 'package:fiteg/features/common/app_background.dart';
import 'package:fiteg/features/home/today_view.dart';
import 'package:fiteg/l10n/app_localizations.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:lucide_icons_flutter/lucide_icons.dart';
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

  var frame = 0;

  Future<void> shoot(WidgetTester tester, int count, {int stepMs = 80}) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(Duration(milliseconds: stepMs));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/frames_today/f_${frame.toString().padLeft(3, '0')}.png'));
      frame++;
    }
  }

  testWidgets('film: water, counters and the meal buttons', (tester) async {
    late AppDatabase db;
    late AppSettings settings;
    late List<Food> foods;
    await tester.runAsync(() async {
      db = await AppDatabase.openWith(databaseFactoryFfi);
      settings = await SettingsDao(db).load();
      await ProfileDao(db).save(
        Profile(birthDate: DateTime(1992, 11, 1), heightCm: 178, weightKg: 82, activityLevel: 3, goal: 'bulk'),
      );
      foods = await NutritionDao(db).searchFoods('', limit: 3);
    });
    tester.view.physicalSize = const Size(585, 1266);
    tester.view.devicePixelRatio = 1.5;
    addTearDown(tester.view.reset);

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
          theme: AppTheme.dark(),
          home: const AppBackground(
            scene: true,
            child: Scaffold(backgroundColor: Colors.transparent, body: TodayView()),
          ),
        ),
      ),
    );
    await tester.runAsync(() async {
      await precacheImage(const AssetImage('assets/bg/hero.jpg'), tester.element(find.byType(MaterialApp)));
    });
    await tester.pump();
    await shoot(tester, 8, stepMs: 120);

    // 1. Water: scroll to the card, then two glasses, each rising with the
    //    surface moving.
    await tester.drag(find.byType(ListView), const Offset(0, -160));
    await shoot(tester, 5, stepMs: 90);
    for (int glass = 0; glass < 2; glass++) {
      await tester.tap(find.byIcon(LucideIcons.plus).first);
      await shoot(tester, 11, stepMs: 80);
    }

    // 2. Back to the counters: a meal lands, they fill, the sparks come off.
    await tester.drag(find.byType(ListView), const Offset(0, 160));
    await shoot(tester, 5, stepMs: 90);
    final container = ProviderScope.containerOf(tester.element(find.byType(TodayView)));
    await tester.runAsync(() async {
      await NutritionDao(db).logFood(foodId: foods.first.id, grams: 220, mealSlot: 'breakfast');
    });
    container.invalidate(todayNutritionProvider);
    await shoot(tester, 18, stepMs: 70);

    // 3. The two meal buttons, pressed.
    await tester.drag(find.byType(ListView), const Offset(0, -120));
    await shoot(tester, 4, stepMs: 90);
    await tester.tap(find.text('إضافة بالكاميرا'));
    await shoot(tester, 8, stepMs: 90);
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await shoot(tester, 6, stepMs: 80);

    await tester.tap(find.text('إضافة يدوية'));
    await shoot(tester, 10, stepMs: 90);
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await shoot(tester, 6, stepMs: 80);

    await tester.runAsync(db.close);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
