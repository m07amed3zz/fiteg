// Renders the sleep screen with a week of seeded nights, so the release
// artifact and the design review both show it with real numbers instead of the
// empty state.
//
//   flutter test test/shot_sleep_test.dart --update-goldens
import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/db/dao/sleep_dao.dart';
import 'package:fiteg/core/models/models.dart';
import 'package:fiteg/core/providers.dart';
import 'package:fiteg/core/theme/app_theme.dart';
import 'package:fiteg/features/progress/sleep_screen.dart';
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

  // Seven nights, the last one matching the design: 23:40 to 07:42, with
  // stage minutes that add up to the time in bed.
  const List<List<int>> week = <List<int>>[
    <int>[95, 210, 78, 40], // deep, light, rem, awake
    <int>[88, 232, 86, 52],
    <int>[101, 226, 90, 38],
    <int>[76, 198, 70, 61],
    <int>[112, 240, 96, 30],
    <int>[84, 205, 74, 55],
    <int>[108, 235, 92, 47],
  ];
  const List<List<int>> clocks = <List<int>>[
    <int>[23, 55, 6, 55],
    <int>[0, 20, 7, 40],
    <int>[23, 10, 7, 5],
    <int>[1, 5, 7, 0],
    <int>[22, 50, 7, 30],
    <int>[0, 40, 7, 20],
    <int>[23, 40, 7, 42],
  ];

  for (final bool dark in <bool>[false, true]) {
    testWidgets('the sleep screen (${dark ? 'dark' : 'light'})', (WidgetTester tester) async {
      late AppDatabase db;
      late AppSettings settings;
      tester.view.physicalSize = const Size(720, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.runAsync(() async {
        db = await AppDatabase.openWith(databaseFactoryFfi);
        settings = await SettingsDao(db).load();
        final dao = SleepDao(db);
        final today = DateTime.now();
        for (int i = 0; i < week.length; i++) {
          final day = DateTime(today.year, today.month, today.day).subtract(Duration(days: week.length - 1 - i));
          final bed = clocks[i];
          final bedtime = DateTime(day.year, day.month, day.day - 1, bed[0], bed[1]);
          final wake = DateTime(day.year, day.month, day.day, bed[2], bed[3]);
          await dao.save(SleepNight(
            dateKey: SleepDao.keyFor(day),
            bedtime: bedtime,
            wakeTime: wake,
            deepMin: week[i][0],
            lightMin: week[i][1],
            remMin: week[i][2],
            awakeMin: week[i][3],
            source: 'health_connect',
          ));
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
            theme: dark ? AppTheme.dark() : AppTheme.light(),
            home: const SleepScreen(),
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
        matchesGoldenFile('shots/sleep_${dark ? 'dark' : 'light'}.png'),
      );
      await tester.runAsync(db.close);
    });
  }
}
