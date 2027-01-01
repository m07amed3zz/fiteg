// Captures the real shell (bottom nav + AppBackground) in dark mode, which is
// how the app actually looks on his phone. The tab screens are transparent on
// their own, so a standalone capture shows black instead of the gym photo.
//
//   flutter test test/shot_shell_test.dart --update-goldens
import 'dart:convert';
import 'dart:io';

import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/models/models.dart';
import 'package:fiteg/core/motion_flag.dart';
import 'package:fiteg/core/providers.dart';
import 'package:fiteg/core/theme/app_theme.dart';
import 'package:fiteg/features/shell/app_shell.dart';
import 'package:fiteg/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _fonts() async {
  final arabic = FontLoader('NotoSansArabic');
  for (final n in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    arabic.addFont(Future.value(ByteData.view(File('assets/fonts/NotoSansArabic-$n.ttf').readAsBytesSync().buffer)));
  }
  await arabic.load();
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null) {
    final icons = File('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (icons.existsSync()) {
      final l = FontLoader('MaterialIcons');
      l.addFont(Future.value(ByteData.view(icons.readAsBytesSync().buffer)));
      await l.load();
    }
    final roboto = FontLoader('Roboto');
    for (final n in ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf']) {
      final f = File('$root/bin/cache/artifacts/material_fonts/$n');
      if (f.existsSync()) roboto.addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
    }
    await roboto.load();
  }
  // The icons are a font too: without them every icon in the shell renders as
  // an empty box, which reads as a broken app in the screenshot.
  for (final w in <int>[100, 200, 300, 400, 500, 600]) {
    final f = File('${Platform.environment['HOME']}/.pub-cache/hosted/pub.dev/lucide_icons_flutter-4.0.5/assets/build_font/LucideVariable-w$w.ttf');
    if (f.existsSync()) {
      final l = FontLoader('packages/lucide_icons_flutter/Lucide$w');
      l.addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
      await l.load();
    }
  }
  final lucide = File('${Platform.environment['HOME']}/.pub-cache/hosted/pub.dev/lucide_icons_flutter-4.0.5/assets/lucide.ttf');
  if (lucide.existsSync()) {
    final l = FontLoader('packages/lucide_icons_flutter/Lucide');
    l.addFont(Future.value(ByteData.view(lucide.readAsBytesSync().buffer)));
    await l.load();
  }
  final emoji = File('assets/fonts/FitEGEmoji.ttf');
  if (emoji.existsSync()) {
    final l = FontLoader('FitEGEmoji');
    l.addFont(Future.value(ByteData.view(emoji.readAsBytesSync().buffer)));
    await l.load();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  setUpAll(_fonts);

  testWidgets('shell home', (tester) async {
    // The screenshot harness shows the still poster, never a video frame.
    MotionFlag.freeze = true;
    late AppDatabase db;
    late AppSettings settings;
    await tester.runAsync(() async {
      db = await AppDatabase.openWith(databaseFactoryFfi);
      final dao = SettingsDao(db);
      await dao.save('theme_mode', 'dark');
      await dao.save('signed_in', '1');
      await dao.save('onboarding', json.encode({
        'goal': 'bulk',
        'daysPerWeek': 4,
        'experience': 2,
        'equipment': 'gym',
        'injuries': <String>[],
        'sessionMinutes': 60,
        'completed': true,
      }));
      settings = await dao.load();
    });
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        initialSettingsProvider.overrideWithValue(settings.copyWith(themeMode: 'dark')),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        supportedLocales: L.supportedLocales,
        localizationsDelegates: L.localizationsDelegates,
        theme: AppTheme.dark(),
        home: const AppShell(),
      ),
    ));
    for (var i = 0; i < 24; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
      await tester.pump(const Duration(milliseconds: 120));
    }
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/shell_home.png'));
    await tester.runAsync(db.close);
  });
}
