// Captures the screens the other shot tests do not cover.
//
//   flutter test test/shot_all_screens_test.dart --update-goldens
import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/program_dao.dart';
import 'package:fiteg/core/db/dao/session_dao.dart';
import 'package:fiteg/features/account/account_screen.dart';
import 'package:fiteg/features/account/credits_screen.dart';
import 'package:fiteg/features/exercises/core_screen.dart';
import 'package:fiteg/features/exercises/exercise_detail_screen.dart';
import 'package:fiteg/features/exercises/injury_screen.dart';
import 'package:fiteg/features/exercises/muscle_groups_screen.dart';
import 'package:fiteg/features/nutrition/nutrition_screen.dart';
import 'package:fiteg/features/nutrition/photo_food_screen.dart';
import 'package:fiteg/features/programs/program_detail_screen.dart';
import 'package:fiteg/features/programs/programs_favorites_screen.dart';
import 'package:fiteg/features/sessions/exercise_picker_screen.dart';
import 'package:fiteg/features/sessions/session_screen.dart';
import 'package:fiteg/features/sessions/session_summary_screen.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/models/models.dart';
import 'package:fiteg/core/providers.dart';
import 'package:fiteg/core/sync/sync_dao.dart';
import 'package:fiteg/core/sync/sync_service.dart';
import 'package:fiteg/core/theme/app_theme.dart';
import 'package:fiteg/features/common/app_background.dart';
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

  final Map<String, Future<Widget> Function(AppDatabase)> screens = <String, Future<Widget> Function(AppDatabase)>{
    'account': (_) async => const AccountScreen(),
    // What the profile looks like after the account's answers were restored on
    // a fresh install: the document goes in the same way a pulled one does.
    'profile_restored': (db) async {
      final doc = SyncDoc(
        entity: 'profile',
        id: 'me',
        data: <String, dynamic>{
          'height_cm': 178,
          'weight_kg': 82,
          'gender': 'male',
          'goal': 'cut',
          'activity_level': 3,
          'birth_date': DateTime(DateTime.now().year - 34, DateTime.now().month, DateTime.now().day).toIso8601String().split('T').first,
          'onboarding': <String, dynamic>{'completed': true, 'heightCm': 178, 'weightKg': 82, 'age': 34, 'goal': 'cut'},
        },
        updatedAt: DateTime.now(),
      );
      await SyncDao(db).applyProfileDocs([doc]);
      return const AccountScreen();
    },
    'credits': (_) async => const CreditsScreen(),
    'muscle_groups': (_) async => const MuscleGroupsScreen(),
    'core': (_) async => const CoreScreen(),
    'injury': (_) async => const InjuryScreen(slug: 'cervical_disc'),
    'exercise_detail': (_) async => const ExerciseDetailScreen(exerciseId: 'ex_lat_pulldown'),
    'program_detail': (db) async => ProgramDetailScreen(program: (await ProgramDao(db).programs()).first),
    // A library program, not the starter one: this day used to show three
    // rows with no model (machine shoulder press, chest-supported row, cable
    // lateral raise) and every row now carries its own clip.
    'program_day_filled': (db) async => ProgramDetailScreen(
          program: (await ProgramDao(db).programs()).firstWhere((p) => p.id == 'prog_ul'),
        ),
    // His own program, after the swap: every row of its first day carries a
    // clip of its own, so no row falls back to a stick figure.
    'program_mine_day': (db) async => ProgramDetailScreen(
          program: (await ProgramDao(db).programs()).firstWhere((p) => p.id == 'prog_mohamed_hypertrophy'),
        ),
    'program_favorites': (_) async => const ProgramsFavoritesScreen(),
    'nutrition': (_) async => const NutritionScreen(),
    'photo_food': (_) async => PhotoFoodScreen(onPickManually: () {}, mealSlot: 'lunch', mealLabel: 'الغداء'),
    'exercise_picker': (_) async => const ExercisePickerScreen(),
    'session': (db) async => SessionScreen(
          sessionId: await SessionDao(db).startSession(name: 'جلسة حرة', exerciseIds: ['ex_lat_pulldown']),
        ),
    'session_summary': (db) async {
      final dao = SessionDao(db);
      final id = await dao.startSession(name: 'جلسة حرة', exerciseIds: ['ex_lat_pulldown']);
      return SessionSummaryScreen(summary: await dao.finish(id));
    },
  };

  for (final MapEntry<String, Future<Widget> Function(AppDatabase)> entry in screens.entries) {
    testWidgets('screen ${entry.key}', (WidgetTester tester) async {
      late AppDatabase db;
      late AppSettings settings;
      late Widget screen;
      tester.view.physicalSize = const Size(720, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.runAsync(() async {
        db = await AppDatabase.openWith(databaseFactoryFfi);
        settings = await SettingsDao(db).load();
        screen = await entry.value(db);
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
            theme: AppTheme.dark(),
            // Every tab screen is transparent and sits on the shell's
            // backdrop; capturing it on its own paints the cards on black and
            // makes the light theme look broken. Wrap it in the real backdrop.
            home: AppBackground(scene: true, child: screen),
          ),
        ),
      );
      // Decode the backdrop before the capture: an Image.asset that has not
      // finished decoding paints nothing, which makes a real photo look like
      // an empty gradient in the screenshot.
      await tester.runAsync(() async {
        await precacheImage(
          const AssetImage(AppBackground.heroAsset),
          tester.element(find.byType(MaterialApp)),
        );
      });
      await tester.pump();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1500)));
      for (int i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 120));
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      }
      await tester.pump(const Duration(milliseconds: 400));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('shots/screen_${entry.key}.png'),
      );
      await tester.runAsync(db.close);
    });
  }
}
