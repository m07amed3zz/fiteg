// The two button pairs on the day screen, on the narrow phone and on his: the
// meal card and the exercise library card, where a label used to wrap onto a
// second line and leave one button taller than the other.
//
//   flutter test test/shot_home_cards_test.dart --update-goldens
import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/models/models.dart';
import 'package:fiteg/core/motion_flag.dart';
import 'package:fiteg/core/providers.dart';
import 'package:fiteg/core/theme/app_theme.dart';
import 'package:fiteg/features/common/app_background.dart';
import 'package:fiteg/features/home/today_view.dart';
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

  MotionFlag.freeze = true;

  for (final double width in <double>[360, 390]) {
    testWidgets('home cards, ${width.toInt()} wide', (WidgetTester tester) async {
      late AppDatabase db;
      late AppSettings settings;
      tester.view.physicalSize = Size(width * 2, 1600);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);
      await tester.runAsync(() async {
        db = await AppDatabase.openWith(databaseFactoryFfi);
        settings = await SettingsDao(db).load();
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
            home: const AppBackground(
              scene: true,
              child: Scaffold(backgroundColor: Colors.transparent, body: TodayView()),
            ),
          ),
        ),
      );
      await tester.runAsync(() async {
        await precacheImage(
          const AssetImage('assets/bg/hero.jpg'),
          tester.element(find.byType(MaterialApp)),
        );
      });
      await tester.pump();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 600)));
      for (int i = 0; i < 14; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      }
      await tester.pump(const Duration(milliseconds: 400));

      final Finder scrollable = find.byType(Scrollable).first;

      Future<void> bringUp(String label, double extra) async {
        await tester.scrollUntilVisible(find.text(label), 120, scrollable: scrollable);
        await tester.pump(const Duration(milliseconds: 200));
        await tester.drag(scrollable, Offset(0, -extra));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
        await tester.pump(const Duration(milliseconds: 300));
      }

      void report(String pairLabel, String a, String b) {
        final Size first = tester.getSize(
          find.ancestor(of: find.text(a), matching: find.byWidgetPredicate((Widget w) => w is ButtonStyleButton)).first,
        );
        final Size second = tester.getSize(
          find.ancestor(of: find.text(b), matching: find.byWidgetPredicate((Widget w) => w is ButtonStyleButton)).first,
        );
        // ignore: avoid_print
        print('${width.toInt()} $pairLabel: $a ${first.width}x${first.height}, $b ${second.width}x${second.height}');
      }

      await bringUp('إضافة بالكاميرا', 90);
      report('meal', 'إضافة بالكاميرا', 'إضافة يدوية');
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('shots/meal_card_${width.toInt()}.png'),
      );

      await bringUp('تصفّح المكتبة', 120);
      report('library', 'تصفّح المكتبة', 'خريطة العضلات');
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('shots/library_card_${width.toInt()}.png'),
      );

      await tester.runAsync(db.close);
    }, timeout: const Timeout(Duration(minutes: 3)));
  }
}
