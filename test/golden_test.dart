import 'dart:io';

import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/models/models.dart';
import 'package:fiteg/core/providers.dart';
import 'package:fiteg/core/theme/app_theme.dart';
import 'package:fiteg/core/db/dao/profile_dao.dart';
import 'package:fiteg/features/account/account_screen.dart';
import 'package:fiteg/features/common/app_background.dart';
import 'package:fiteg/features/exercises/exercise_detail_screen.dart';
import 'package:fiteg/features/exercises/exercise_list_screen.dart';
import 'package:fiteg/features/exercises/muscle_groups_screen.dart';
import 'package:fiteg/core/db/dao/nutrition_dao.dart';
import 'package:fiteg/core/db/dao/program_dao.dart';
import 'package:fiteg/core/db/dao/session_dao.dart';
import 'package:fiteg/features/home/home_screen.dart';
import 'package:fiteg/features/nutrition/nutrition_screen.dart';
import 'package:fiteg/features/programs/programs_screen.dart';
import 'package:fiteg/features/progress/progress_screen.dart';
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

    final lucide = File('${Platform.environment['HOME']}/.pub-cache/hosted/pub.dev/lucide_icons_flutter-4.0.5/assets/lucide.ttf');
    if (lucide.existsSync()) {
      final loader = FontLoader('packages/lucide_icons_flutter/Lucide');
      loader.addFont(Future.value(ByteData.view(lucide.readAsBytesSync().buffer)));
      await loader.load();
    }

    final icons = File('$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (icons.existsSync()) {
      final loader = FontLoader('MaterialIcons');
      loader.addFont(Future.value(ByteData.view(icons.readAsBytesSync().buffer)));
      await loader.load();
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  setUpAll(_loadFonts);

  Future<void> shoot(WidgetTester tester, Widget screen, String file, {required bool dark, required AppDatabase db, required AppSettings settings}) async {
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
          theme: dark ? AppTheme.dark() : AppTheme.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: AppBackground(child: screen),
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await tester.pump();
    await tester.runAsync(() async {
      for (final element in tester.elementList(find.byType(Image))) {
        final image = (element.widget as Image).image;
        await precacheImage(image, element);
      }
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    // Expand the viewport to the whole scrollable content so the capture is a
    // full-height page, not just the first screen.
    try {
      final states = tester.stateList<ScrollableState>(find.byType(Scrollable)).toList();
      if (states.isNotEmpty) {
        states.sort((a, b) => b.position.maxScrollExtent.compareTo(a.position.maxScrollExtent));
        final position = states.first.position;
        final total = (position.viewportDimension + position.maxScrollExtent + 24).clamp(700.0, 2600.0);
        tester.view.physicalSize = Size(1080, total * 3);
        await tester.pump();
        await tester.runAsync(() async {
          for (final element in tester.elementList(find.byType(Image))) {
            await precacheImage((element.widget as Image).image, element);
          }
        });
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
      }
    } catch (_) {}
    await expectLater(find.byType(MaterialApp), matchesGoldenFile(file));
  }

  testWidgets('design preview: home dark', (tester) async {
    late AppDatabase db;
    late AppSettings settings;
    await tester.runAsync(() async {
      db = await AppDatabase.openWith(databaseFactoryFfi);
      settings = await SettingsDao(db).load();
      await ProfileDao(db).save(Profile(
        displayName: 'مستخدم',
        gender: 'male',
        heightCm: 178,
        weightKg: 82,
        birthDate: DateTime(1992, 11, 1),
        activityLevel: 3,
        goal: 'cut',
      ));
    });
    await shoot(tester, const HomeScreen(), 'goldens/home_dark.png', dark: true, db: db, settings: settings.copyWith(themeMode: 'dark'));
  });

  testWidgets('design preview: home light', (tester) async {
    late AppDatabase db;
    late AppSettings settings;
    await tester.runAsync(() async {
      db = await AppDatabase.openWith(databaseFactoryFfi);
      settings = await SettingsDao(db).load();
    });
    await shoot(tester, const HomeScreen(), 'goldens/home_light.png', dark: false, db: db, settings: settings);
  });

  testWidgets('design preview: exercise detail dark', (tester) async {
    late AppDatabase db;
    late AppSettings settings;
    await tester.runAsync(() async {
      db = await AppDatabase.openWith(databaseFactoryFfi);
      settings = await SettingsDao(db).load();
    });
    await shoot(tester, const ExerciseDetailScreen(exerciseId: 'ex_back_squat'), 'goldens/detail_dark.png', dark: true, db: db, settings: settings.copyWith(themeMode: 'dark'));
  });

  testWidgets('design preview: library dark', (tester) async {
    late AppDatabase db;
    late AppSettings settings;
    await tester.runAsync(() async {
      db = await AppDatabase.openWith(databaseFactoryFfi);
      settings = await SettingsDao(db).load();
    });
    await shoot(tester, const ExerciseListScreen(), 'goldens/library_dark.png', dark: true, db: db, settings: settings.copyWith(themeMode: 'dark'));
  });

  testWidgets('design preview: muscle map dark', (tester) async {
    late AppDatabase db;
    late AppSettings settings;
    await tester.runAsync(() async {
      db = await AppDatabase.openWith(databaseFactoryFfi);
      settings = await SettingsDao(db).load();
    });
    await shoot(tester, const MuscleGroupsScreen(), 'goldens/muscles_dark.png', dark: true, db: db, settings: settings.copyWith(themeMode: 'dark'));
  });

  testWidgets('design preview: account dark', (tester) async {
    late AppDatabase db;
    late AppSettings settings;
    await tester.runAsync(() async {
      db = await AppDatabase.openWith(databaseFactoryFfi);
      settings = (await SettingsDao(db).load()).copyWith(themeMode: 'dark');
    });
    await shoot(tester, const AccountScreen(), 'goldens/account_dark.png', dark: true, db: db, settings: settings);
  });

  testWidgets('design preview: live session dark', (tester) async {
    late AppDatabase db;
    late AppSettings settings;
    late String sessionId;
    await tester.runAsync(() async {
      db = await AppDatabase.openWith(databaseFactoryFfi);
      settings = (await SettingsDao(db).load()).copyWith(themeMode: 'dark');
      final dao = SessionDao(db);
      sessionId = await dao.startSession(name: 'يوم الدفع', exerciseIds: ['ex_back_squat', 'ex_barbell_bench_press']);
      final s = await dao.session(sessionId);
      final first = s!.exercises.first;
      await dao.logSet(sessionExerciseId: first.id, sessionId: sessionId, weightKg: 80, reps: 8);
      await dao.logSet(sessionExerciseId: first.id, sessionId: sessionId, weightKg: 85, reps: 6);
      final second = s.exercises[1];
      await dao.logSet(sessionExerciseId: second.id, sessionId: sessionId, weightKg: 60, reps: 10);
    });
    await shoot(tester, SessionScreen(sessionId: sessionId), 'goldens/session_dark.png', dark: true, db: db, settings: settings);
  });


  testWidgets('design preview: programs dark', (tester) async {
    late AppDatabase db;
    late AppSettings settings;
    await tester.runAsync(() async {
      db = await AppDatabase.openWith(databaseFactoryFfi);
      settings = (await SettingsDao(db).load()).copyWith(themeMode: 'dark');
      await ProgramDao(db).ensureStarter();
    });
    await shoot(tester, const ProgramsScreen(), 'goldens/programs_dark.png', dark: true, db: db, settings: settings);
  });


  testWidgets('design preview: nutrition dark', (tester) async {
    late AppDatabase db;
    late AppSettings settings;
    await tester.runAsync(() async {
      db = await AppDatabase.openWith(databaseFactoryFfi);
      settings = (await SettingsDao(db).load()).copyWith(themeMode: 'dark');
      final dao = NutritionDao(db);
      final ful = (await dao.searchFoods('فول')).first;
      await dao.logFood(foodId: ful.id, grams: 250, mealSlot: 'breakfast');
      final bread = (await dao.searchFoods('عيش بلدي')).first;
      await dao.logFood(foodId: bread.id, grams: 120, mealSlot: 'breakfast');
      final chicken = (await dao.searchFoods('grilled chicken')).first;
      await dao.logFood(foodId: chicken.id, grams: 200, mealSlot: 'lunch');
    });
    await shoot(tester, const NutritionScreen(), 'goldens/nutrition_dark.png', dark: true, db: db, settings: settings);
  });


  testWidgets('design preview: progress dark', (tester) async {
    late AppDatabase db;
    late AppSettings settings;
    await tester.runAsync(() async {
      db = await AppDatabase.openWith(databaseFactoryFfi);
      settings = (await SettingsDao(db).load()).copyWith(themeMode: 'dark');
      final now = DateTime.now();
      final plan = <String, (int, int, int)>{
        'Push A': (1, 12, 5820),
        'Pull A': (2, 11, 6410),
        'Legs': (3, 9, 7350),
        'Push B': (4, 13, 6120),
        'Pull B': (5, 10, 6890),
      };
      final loads = <String, double>{'Push A': 60, 'Pull A': 55, 'Legs': 90, 'Push B': 62.5, 'Pull B': 57.5};
      final exRows = await db.db.query('exercises', columns: ['id', 'name_ar', 'name_en'], limit: 1);
      final exId = exRows.first['id'] as String;
      for (final e in plan.entries) {
        final start = now.subtract(Duration(days: e.value.$1));
        await db.db.insert('sessions', {
          'id': 'g-${e.key.replaceAll(' ', '')}',
          'name': e.key,
          'started_at': start.millisecondsSinceEpoch,
          'ended_at': start.add(const Duration(minutes: 62)).millisecondsSinceEpoch,
          'status': 'completed',
          'total_volume_kg': e.value.$3.toDouble(),
          'total_sets': e.value.$2,
          'total_reps': e.value.$2 * 9,
          'updated_at': start.millisecondsSinceEpoch,
        });
        final seId = 'g-se-${e.value.$1}';
        await db.db.insert('session_exercises', {
          'id': seId,
          'session_id': 'g-${e.key.replaceAll(' ', '')}',
          'exercise_id': exId,
          'order_index': 0,
        });
        for (var i = 0; i < 3; i++) {
          await db.db.insert('sets', {
            'id': 'g-set-${e.value.$1}-$i',
            'session_exercise_id': seId,
            'set_index': i,
            'weight_kg': (loads[e.key] ?? 60) + i * 10,
            'reps': 10 - i,
            'is_warmup': 0,
          });
        }
      }
    });
    await shoot(tester, const ProgressScreen(), 'goldens/progress_dark.png', dark: true, db: db, settings: settings);
  });


  testWidgets('design preview: profile sheet dark', (tester) async {
    late AppDatabase db;
    late AppSettings settings;
    await tester.runAsync(() async {
      db = await AppDatabase.openWith(databaseFactoryFfi);
      settings = (await SettingsDao(db).load()).copyWith(themeMode: 'dark');
      await ProfileDao(db).save(Profile(
        displayName: 'مستخدم',
        gender: 'male',
        heightCm: 178,
        weightKg: 82,
        birthDate: DateTime(1992, 11, 1),
        activityLevel: 3,
        goal: 'cut',
      ));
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
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: const AppBackground(child: AccountScreen()),
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.person_rounded).first, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/profile_sheet_dark.png'));
    await tester.runAsync(() => db.close());
  });


  testWidgets('design preview: exercise detail without art', (tester) async {
    late AppDatabase db;
    late AppSettings settings;
    await tester.runAsync(() async {
      db = await AppDatabase.openWith(databaseFactoryFfi);
      settings = await SettingsDao(db).load();
    });
    await shoot(tester, const ExerciseDetailScreen(exerciseId: 'ex_box_jump'), 'goldens/detail_noart.png', dark: true, db: db, settings: settings.copyWith(themeMode: 'dark'));
  });

}
