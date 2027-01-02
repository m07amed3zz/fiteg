// The library slider as it lands on a phone: one card at rest, the move
// between two cards, and the card it lands on.
//
// He asked to see the shape of the slider with his own cards in it, so these
// captures are the real ProgramsScreen on a real database, at a phone's size,
// with the arrow pressed between shots.
//
//   flutter test test/shot_program_slider_test.dart --update-goldens
import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/models/models.dart';
import 'package:fiteg/core/motion_flag.dart';
import 'package:fiteg/core/providers.dart';
import 'package:fiteg/core/theme/app_theme.dart';
import 'package:fiteg/features/common/app_background.dart';
import 'package:fiteg/features/programs/programs_screen.dart';
import 'package:fiteg/l10n/app_localizations.dart';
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

  // The screenshot harness shows the still poster, never a video frame.
  MotionFlag.freeze = true;

  testWidgets('the library slider on a phone, mid-move', (WidgetTester tester) async {
    late AppDatabase db;
    late AppSettings settings;
    // A 390x844 phone at 2x, so the capture is the shape he holds.
    tester.view.physicalSize = const Size(780, 1688);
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
          home: const AppBackground(scene: true, child: ProgramsScreen()),
        ),
      ),
    );
    await tester.runAsync(() async {
      await precacheImage(
        const AssetImage('assets/bg/hero.jpg'),
        tester.element(find.byType(MaterialApp)),
      );
      // The card photos are the point of the capture: decode them before it.
      for (final String path in <String>[
        'assets/covers/photos/ppl_ar.jpg',
        'assets/covers/photos/ul_ar.jpg',
        'assets/covers/photos/arnold_ar.jpg',
      ]) {
        await precacheImage(AssetImage(path), tester.element(find.byType(MaterialApp)));
      }
    });
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1500)));
    for (int i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 120));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    }
    await tester.pump(const Duration(milliseconds: 400));

    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/slider_1.png'));

    // The app is in Arabic, so the arrow that moves forward sits on the left.
    await tester.tap(find.byIcon(LucideIcons.chevronLeft).last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.byType(Image), findsAtLeastNWidgets(2), reason: 'the move shows both cards');
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/slider_2.png'));

    await tester.pump(const Duration(milliseconds: 600));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/slider_3.png'));

    await tester.runAsync(db.close);
  });
}
