// The rows inside a program day must stay light the same way the library's do:
// one still frame of the exercise, and no player built in the list. The
// animation belongs to the exercise screen, which the row opens.
import 'package:exercise_player_3d/exercise_player_3d.dart' hide Exercise;
import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/profile_dao.dart';
import 'package:fiteg/core/db/dao/program_dao.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/models/models.dart';
import 'package:fiteg/core/providers.dart';
import 'package:fiteg/core/theme/app_theme.dart';
import 'package:fiteg/features/common/app_background.dart';
import 'package:fiteg/features/exercises/demo_db.dart';
import 'package:fiteg/features/programs/program_detail_screen.dart';
import 'package:fiteg/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  testWidgets('a program day row is a still and the list builds no player',
      timeout: const Timeout(Duration(seconds: 120)), (tester) async {
    late AppDatabase db;
    late AppSettings settings;
    late Program program;
    await tester.runAsync(() async {
      db = await AppDatabase.openWith(databaseFactoryFfi);
      settings = (await SettingsDao(db).load()).copyWith(themeMode: 'dark');
      await ProfileDao(db).save(Profile(
          gender: 'male', heightCm: 178, weightKg: 82, birthDate: DateTime(1992, 11, 1), activityLevel: 3, goal: 'bulk'));
      await ProgramDao(db).ensureStarter();
      final all = await ProgramDao(db).programs();
      program = all.firstWhere((p) => p.days.isNotEmpty, orElse: () => all.first);
    });
    final container = ProviderContainer(overrides: [
      appDatabaseProvider.overrideWithValue(db),
      initialSettingsProvider.overrideWithValue(settings),
    ]);
    addTearDown(container.dispose);
    await tester.runAsync(() async {
      for (final warm in <Future<Object?> Function()>[
        () => container.read(profileProvider.future),
        () => container.read(programsProvider.future),
        () => container.read(exerciseListProvider.future),
      ]) {
        try {
          await warm();
        } catch (_) {}
      }
    });
    tester.view.physicalSize = const Size(1080, 2280);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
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
        home: AppBackground(child: ProgramDetailScreen(program: program)),
      ),
    ));
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
    }

    // Rows are on screen, and every one of them is a still.
    expect(find.byType(ExerciseStill), findsWidgets);
    expect(find.byType(ExercisePlayer3D), findsNothing);

    // The same holds for the rows further down, once they are scrolled in.
    await tester.drag(find.byType(ListView).first, const Offset(0, -900));
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.byType(ExercisePlayer3D), findsNothing);
  });
}
