import 'dart:io';

import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/nutrition_dao.dart';
import 'package:fiteg/core/db/dao/profile_dao.dart';
import 'package:fiteg/core/db/dao/session_dao.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/models/models.dart';
import 'package:fiteg/core/providers.dart';
import 'package:fiteg/core/theme/app_theme.dart';
import 'package:fiteg/features/common/app_background.dart';
import 'package:fiteg/features/home/home_screen.dart';
import 'package:fiteg/features/nutrition/nutrition_screen.dart';
import 'package:fiteg/features/sessions/session_screen.dart';
import 'package:fiteg/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _loadFonts() async {
  final arabic = FontLoader('NotoSansArabic');
  for (final name in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    arabic.addFont(Future.value(ByteData.view(File('assets/fonts/NotoSansArabic-$name.ttf').readAsBytesSync().buffer)));
  }
  await arabic.load();
  final flutterRoot = Platform.environment['FLUTTER_ROOT'];
  if (flutterRoot != null) {
    final roboto = FontLoader('Roboto');
    for (final name in ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf']) {
      final f = File('$flutterRoot/bin/cache/artifacts/material_fonts/$name');
      if (f.existsSync()) roboto.addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
    }
    await roboto.load();
    final icons = FontLoader('MaterialIcons');
    final iconFile = File('$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (iconFile.existsSync()) {
      icons.addFont(Future.value(ByteData.view(iconFile.readAsBytesSync().buffer)));
      await icons.load();
    }
    final lucide = File('${Platform.environment['HOME']}/.pub-cache/hosted/pub.dev/lucide_icons_flutter-4.0.5/assets/lucide.ttf');
    if (lucide.existsSync()) {
      final loader = FontLoader('packages/lucide_icons_flutter/Lucide');
      loader.addFont(Future.value(ByteData.view(lucide.readAsBytesSync().buffer)));
      await loader.load();
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  setUpAll(_loadFonts);

  var frame = 0;

  Future<void> boot(WidgetTester tester, Widget Function() screen, Future<void> Function(AppDatabase) seed) async {
    late AppDatabase db;
    late AppSettings settings;
    await tester.runAsync(() async {
      db = await AppDatabase.openWith(databaseFactoryFfi);
      settings = (await SettingsDao(db).load()).copyWith(themeMode: 'dark');
      await seed(db);
    });
    tester.view.physicalSize = const Size(1080, 2280);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          initialSettingsProvider.overrideWithValue(settings),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: Locale(settings.locale),
          supportedLocales: L.supportedLocales,
          localizationsDelegates: L.localizationsDelegates,
          theme: AppTheme.dark(),
          home: AppBackground(child: screen()),
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 350)));
    await tester.pump();
    // Decode the backdrop photos and let the image widget pick them up before
    // the first captured frame.
    final bgContext = tester.element(find.byType(MaterialApp));
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() async {
        for (final shot in ['assets/bg/gym_1.jpg', 'assets/bg/gym_2.jpg', 'assets/bg/gym_3.jpg']) {
          await precacheImage(AssetImage(shot), bgContext);
        }
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pump(const Duration(milliseconds: 120));
    }
  }

  Future<void> frames(WidgetTester tester, int count, {int stepMs = 90}) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(Duration(milliseconds: stepMs));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('film/${frame.toString().padLeft(3, '0')}.png'));
      frame++;
    }
  }

  testWidgets('film: home reveal, button press, navigation', (tester) async {
    await boot(tester, () => const HomeScreen(), (db) async {
      await ProfileDao(db).save(Profile(gender: 'male', heightCm: 178, weightKg: 82, birthDate: DateTime(1992, 11, 1), activityLevel: 3, goal: 'cut'));
      final dao = NutritionDao(db);
      final ful = (await dao.searchFoods('فول')).first;
      await dao.logFood(foodId: ful.id, grams: 250, mealSlot: 'breakfast');
      final bread = (await dao.searchFoods('عيش بلدي')).first;
      await dao.logFood(foodId: bread.id, grams: 120, mealSlot: 'breakfast');
    });
    await frames(tester, 16);
    final button = find.text('خريطة العضلات');
    final gesture = await tester.startGesture(tester.getCenter(button));
    await frames(tester, 4, stepMs: 60);
    await gesture.up();
    await frames(tester, 14, stepMs: 60);
  });

  testWidgets('film: nutrition ring fills', (tester) async {
    await boot(tester, () => const NutritionScreen(), (db) async {
      await ProfileDao(db).save(Profile(gender: 'male', heightCm: 178, weightKg: 82, birthDate: DateTime(1992, 11, 1), activityLevel: 3, goal: 'cut'));
      final dao = NutritionDao(db);
      final ful = (await dao.searchFoods('فول')).first;
      await dao.logFood(foodId: ful.id, grams: 250, mealSlot: 'breakfast');
    });
    await frames(tester, 14);
  });

  testWidgets('film: session press', (tester) async {
    var sessionId = '';
    await boot(tester, () => SessionScreen(sessionId: sessionId), (db) async {
      await ProfileDao(db).save(Profile(gender: 'male', heightCm: 178, weightKg: 82, birthDate: DateTime(1992, 11, 1), activityLevel: 3, goal: 'cut'));
      final exercises = await db.db.query('exercises', limit: 2);
      sessionId = await SessionDao(db).startSession(name: 'Push A');
      for (final e in exercises) {
        await SessionDao(db).addExercise(sessionId, e['id'] as String);
      }
    });
    await frames(tester, 10);
    final plus = find.byIcon(Icons.add);
    if (plus.evaluate().isNotEmpty) {
      final gesture = await tester.startGesture(tester.getCenter(plus.first));
      await frames(tester, 3, stepMs: 60);
      await gesture.up();
    }
    await frames(tester, 8, stepMs: 80);
  });
}
