// The library is one slider of twelve cards, in the app's language. This walks
// the slider card by card and checks that each tap opens the program that card
// belongs to, so a card can never point at the wrong program.
import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/profile_dao.dart';
import 'package:fiteg/core/db/dao/program_dao.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/models/models.dart';
import 'package:fiteg/core/providers.dart';
import 'package:fiteg/core/theme/app_theme.dart';
import 'package:fiteg/features/common/app_background.dart';
import 'package:fiteg/features/programs/program_detail_screen.dart';
import 'package:fiteg/features/programs/program_favorites.dart';
import 'package:fiteg/features/programs/program_photos.dart';
import 'package:fiteg/features/programs/programs_screen.dart';
import 'package:fiteg/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  testWidgets('each of the twelve cards opens its own program',
      timeout: const Timeout(Duration(minutes: 4)), (tester) async {
    late AppDatabase db;
    late AppSettings settings;
    await tester.runAsync(() async {
      db = await AppDatabase.openWith(databaseFactoryFfi);
      settings = (await SettingsDao(db).load()).copyWith(themeMode: 'dark', locale: 'ar');
      await ProfileDao(db).save(Profile(
          gender: 'male', heightCm: 178, weightKg: 82, birthDate: DateTime(1992, 11, 1), activityLevel: 3, goal: 'bulk'));
      await ProgramDao(db).ensureStarter();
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
        () => container.read(onboardingProvider.future),
        () => container.read(programFavoritesProvider.future),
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
        home: const AppBackground(child: ProgramsScreen()),
      ),
    ));
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
    }

    final pageView = tester.widget<PageView>(find.byType(PageView));
    final controller = pageView.controller!;
    expect(kLibraryProgramIds.length, 12);

    for (var i = 0; i < kLibraryProgramIds.length; i++) {
      controller.jumpToPage(i);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(find.byType(PageView));
      for (var p = 0; p < 3; p++) {
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
      }
      expect(find.byType(ProgramDetailScreen), findsOneWidget, reason: 'card ${i + 1} did not open anything');
      final opened = tester.widget<ProgramDetailScreen>(find.byType(ProgramDetailScreen));
      expect(opened.program.id, kLibraryProgramIds[i],
          reason: 'card ${i + 1} opened ${opened.program.id} instead of ${kLibraryProgramIds[i]}');
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      for (var p = 0; p < 3; p++) {
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
      }
    }
  });
}
