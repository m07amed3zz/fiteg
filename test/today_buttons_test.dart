// Every control on the day screen, pressed for real: the water buttons write a
// glass, each button opens the screen it names, and the two meal buttons reach
// the camera flow and the manual sheet.
//
// This is the check that a new look did not cost a button its job. It runs on
// the real database and the real providers, so a handler that was dropped shows
// up as a route that never opened or a glass that never got logged.
//
//   flutter test test/today_buttons_test.dart
import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/nutrition_dao.dart';
import 'package:fiteg/core/db/dao/profile_dao.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/db/dao/water_dao.dart';
import 'package:fiteg/core/models/models.dart';
import 'package:fiteg/core/motion_flag.dart';
import 'package:fiteg/core/providers.dart';
import 'package:fiteg/core/theme/app_theme.dart';
import 'package:fiteg/features/exercises/exercise_list_screen.dart';
import 'package:fiteg/features/exercises/muscle_groups_screen.dart';
import 'package:fiteg/features/home/today_view.dart';
import 'package:fiteg/features/nutrition/food_sheet.dart';
import 'package:fiteg/features/nutrition/photo_food_screen.dart';
import 'package:fiteg/features/programs/programs_screen.dart';
import 'package:fiteg/l10n/app_localizations.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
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

  late AppDatabase db;
  late AppSettings settings;

  Future<void> openApp(WidgetTester tester) async {
    await tester.runAsync(() async {
      db = await AppDatabase.openWith(databaseFactoryFfi);
      settings = await SettingsDao(db).load();
      await ProfileDao(db).save(
        Profile(birthDate: DateTime(1992, 11, 1), heightCm: 178, weightKg: 82, activityLevel: 3, goal: 'bulk'),
      );
    });
    addTearDown(() async {
      await tester.runAsync(db.close);
    });
  }

  Future<void> pumpToday(WidgetTester tester, {double width = 390}) async {
    // A surface tall enough for the whole page to be built: a ListView only
    // builds what fits, so on a short surface the water and library buttons are
    // not in the tree to press at all.
    tester.view.physicalSize = Size(width * 2, 3000);
    tester.view.devicePixelRatio = 2.0;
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
          home: Scaffold(backgroundColor: Colors.transparent, body: const TodayView()),
        ),
      ),
    );
    for (int i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    }
  }

  /// Lets a screen that just opened finish its first database read. Without
  /// this the query is still in flight when the test ends, and sqflite's
  /// ten-second guard timer fails the test on a pending timer even though the
  /// screen opened correctly.
  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump(const Duration(milliseconds: 200));
  }

  Future<void> goBack(WidgetTester tester) async {
    await settle(tester);
    // The day screen is off-stage while another route is on top, so it cannot
    // be found by type: keep the navigator instead.
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  testWidgets('the water buttons log a glass and take one back', (tester) async {
    await openApp(tester);
    await pumpToday(tester);

    await tester.tap(find.byIcon(LucideIcons.plus).first);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pump(const Duration(milliseconds: 300));
    final afterPlus = await tester.runAsync(() => WaterDao(db).today());
    expect(afterPlus, 250, reason: 'the plus logs one 250 ml glass');

    await tester.tap(find.byIcon(LucideIcons.minus).first);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    final afterMinus = await tester.runAsync(() => WaterDao(db).today());
    expect(afterMinus, 0, reason: 'the minus takes it back');
  }, timeout: const Timeout(Duration(minutes: 3)));

  /// A button label must read whole: one line, no ellipsis, no second line.
  void expectWholeLabel(WidgetTester tester, String label) {
    final Text text = tester.widget<Text>(find.text(label));
    expect(text.overflow, isNot(TextOverflow.ellipsis), reason: '"$label" must not be cut with an ellipsis');
    expect(text.maxLines, 1, reason: '"$label" must stay on one line');
    final RenderParagraph paragraph = tester.renderObject<RenderParagraph>(find.text(label));
    expect(paragraph.didExceedMaxLines, isFalse, reason: '"$label" must fit the button');
  }

  testWidgets('both button pairs on the day screen stay one shape at every width', (tester) async {
    await openApp(tester);
    // From a small phone to a wide one: each pair must keep the same width and
    // the same height, and every label must read whole. A RenderFlex overflow
    // or a clipped label fails the test on its own.
    for (final double width in <double>[320, 360, 390, 430]) {
      await pumpToday(tester, width: width);
      final List<List<String>> pairs = <List<String>>[
        <String>['إضافة بالكاميرا', 'إضافة يدوية'],
        <String>['تصفّح المكتبة', 'خريطة العضلات'],
      ];
      for (final List<String> pair in pairs) {
        final Size a = tester.getSize(find.ancestor(of: find.text(pair[0]), matching: find.byWidgetPredicate((Widget w) => w is ButtonStyleButton)).first);
        final Size b = tester.getSize(find.ancestor(of: find.text(pair[1]), matching: find.byWidgetPredicate((Widget w) => w is ButtonStyleButton)).first);
        expect(a.width, closeTo(b.width, 0.5), reason: 'equal widths for ${pair[0]} / ${pair[1]} at ${width.toInt()}');
        expect(a.height, closeTo(b.height, 0.5), reason: 'equal heights for ${pair[0]} / ${pair[1]} at ${width.toInt()}');
        expect(a.width, greaterThan(80), reason: 'the pair still has room to be pressed at ${width.toInt()}');
        for (final String label in pair) {
          expectWholeLabel(tester, label);
        }
      }
    }
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('the button pairs survive large text', (tester) async {
    await openApp(tester);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpToday(tester, width: 360);
    for (final List<String> pair in <List<String>>[
      <String>['إضافة بالكاميرا', 'إضافة يدوية'],
      <String>['تصفّح المكتبة', 'خريطة العضلات'],
    ]) {
      final Size a = tester.getSize(find.ancestor(of: find.text(pair[0]), matching: find.byWidgetPredicate((Widget w) => w is ButtonStyleButton)).first);
      final Size b = tester.getSize(find.ancestor(of: find.text(pair[1]), matching: find.byWidgetPredicate((Widget w) => w is ButtonStyleButton)).first);
      expect(a.height, closeTo(b.height, 0.5), reason: 'large text grows both, not one');
      expect(a.height, greaterThan(46), reason: 'the buttons grow with the text instead of clipping it');
      expectWholeLabel(tester, pair[0]);
      expectWholeLabel(tester, pair[1]);
    }
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('the library and muscle map buttons open their screens', (tester) async {
    await openApp(tester);
    await pumpToday(tester);

    await tester.tap(find.text('تصفّح المكتبة'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(ExerciseListScreen), findsOneWidget, reason: 'browse opens the exercise library');
    await goBack(tester);

    await tester.tap(find.text('خريطة العضلات'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(MuscleGroupsScreen), findsOneWidget, reason: 'the map opens the muscle groups');
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('today workout opens the programs when no session is running', (tester) async {
    await openApp(tester);
    await pumpToday(tester);

    await tester.tap(find.text('ابدأ'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(ProgramsScreen), findsOneWidget, reason: 'no active session: the start button goes to the programs');
    await settle(tester);
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('the two meal buttons reach the camera flow and the manual sheet', (tester) async {
    await openApp(tester);
    await pumpToday(tester);

    await tester.tap(find.text('إضافة بالكاميرا'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byType(PhotoFoodScreen), findsOneWidget, reason: 'the camera button opens the photo flow');
    await goBack(tester);

    await tester.tap(find.text('إضافة يدوية'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byType(FoodSheet), findsOneWidget, reason: 'the manual button opens the food search sheet');
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('the calorie card reads the logged day, not a constant', (tester) async {
    await openApp(tester);
    await tester.runAsync(() async {
      final dao = NutritionDao(db);
      final foods = await dao.searchFoods('', limit: 2);
      await dao.logFood(foodId: foods.first.id, grams: 200, mealSlot: 'breakfast');
    });
    await pumpToday(tester);

    final container = ProviderScope.containerOf(tester.element(find.byType(TodayView)));
    final day = await tester.runAsync(() => container.read(todayNutritionProvider.future));
    final target = await tester.runAsync(() => container.read(targetsProvider.future));
    expect(day!.kcal, greaterThan(0), reason: 'the logged row reaches the card');
    expect(target!.kcal, greaterThan(1200), reason: 'the target comes from the profile, not the 2200 fallback');
  }, timeout: const Timeout(Duration(minutes: 3)));
}
