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

  Future<void> shootFrames(WidgetTester tester, String name, Future<void> Function(AppDatabase) seed, Widget Function() screen) async {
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
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    await tester.pump();
    const steps = [0, 120, 240, 380, 520, 700, 900, 1150, 1450, 1800];
    var elapsed = 0;
    for (var i = 0; i < steps.length; i++) {
      final delta = steps[i] - elapsed;
      if (delta > 0) await tester.pump(Duration(milliseconds: delta));
      elapsed = steps[i];
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('frames/${name}_${i.toString().padLeft(2, '0')}.png'));
    }
    await tester.runAsync(() => db.close());
  }

  testWidgets('frames: home', (tester) async {
    await shootFrames(tester, 'home', (db) async {
      await ProfileDao(db).save(Profile(gender: 'male', heightCm: 178, weightKg: 82, birthDate: DateTime(1992, 11, 1), activityLevel: 3, goal: 'cut'));
      final dao = NutritionDao(db);
      final ful = (await dao.searchFoods('فول')).first;
      await dao.logFood(foodId: ful.id, grams: 250, mealSlot: 'breakfast');
    }, () => const HomeScreen());
  });

  testWidgets('frames: nutrition', (tester) async {
    await shootFrames(tester, 'nutrition', (db) async {
      await ProfileDao(db).save(Profile(gender: 'male', heightCm: 178, weightKg: 82, birthDate: DateTime(1992, 11, 1), activityLevel: 3, goal: 'cut'));
      final dao = NutritionDao(db);
      final ful = (await dao.searchFoods('فول')).first;
      await dao.logFood(foodId: ful.id, grams: 250, mealSlot: 'breakfast');
      final bread = (await dao.searchFoods('عيش بلدي')).first;
      await dao.logFood(foodId: bread.id, grams: 120, mealSlot: 'breakfast');
    }, () => const NutritionScreen());
  });

  testWidgets('frames: session', (tester) async {
    var sessionId = '';
    await shootFrames(tester, 'session', (db) async {
      await ProfileDao(db).save(Profile(gender: 'male', heightCm: 178, weightKg: 82, birthDate: DateTime(1992, 11, 1), activityLevel: 3, goal: 'cut'));
      final exercises = await db.db.query('exercises', limit: 2);
      sessionId = await SessionDao(db).startSession(name: 'Push A');
      for (final e in exercises) {
        await SessionDao(db).addExercise(sessionId, e['id'] as String);
      }
    }, () => SessionScreen(sessionId: sessionId));
  });
}
