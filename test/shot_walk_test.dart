// Renders the walking screen with a seeded week, so the design review sees it
// with real numbers instead of the empty state.
//
//   flutter test test/shot_walk_test.dart --update-goldens
import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/activity_dao.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/models/models.dart';
import 'package:fiteg/core/providers.dart';
import 'package:fiteg/core/theme/app_theme.dart';
import 'package:fiteg/features/progress/walk_screen.dart';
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
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  setUpAll(_loadFonts);

  // A believable week: today 8,432 steps, the week at 62,332.
  const List<int> steps = <int>[7200, 11400, 6300, 11800, 5400, 9900, 8432];

  for (final bool dark in <bool>[false, true]) {
    testWidgets('the walking screen (${dark ? 'dark' : 'light'})', (WidgetTester tester) async {
      late AppDatabase db;
      late AppSettings settings;
      tester.view.physicalSize = const Size(720, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.runAsync(() async {
        db = await AppDatabase.openWith(databaseFactoryFfi);
        settings = await SettingsDao(db).load();
        final dao = ActivityDao(db);
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        for (int i = 0; i < steps.length; i++) {
          final day = today.subtract(Duration(days: steps.length - 1 - i));
          final s = steps[i];
          await dao.saveDay(ActivityDay(
            dateKey: ActivityDao.keyFor(day),
            steps: s,
            distanceM: s * 0.78,
            activeMin: (s / 145).round(),
            kcal: (s * 0.037).round(),
            source: 'health_connect',
          ));
        }
        await dao.saveSession(WalkSession(
          id: 'demo-session',
          startedAt: DateTime(now.year, now.month, now.day, 18, 40),
          minutes: 32,
          distanceM: 3100,
          kind: 'walk',
        ));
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
            theme: dark ? AppTheme.dark() : AppTheme.light(),
            home: const WalkScreen(),
          ),
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1200)));
      // Reveal fades its children in; without pumping through the animation the
      // capture is the bare background.
      for (int i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 120));
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      }
      await tester.pump(const Duration(milliseconds: 400));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('shots/walk_${dark ? 'dark' : 'light'}.png'),
      );
      await tester.runAsync(db.close);
    });
  }
}
