import 'dart:io';
import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/profile_dao.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/models/models.dart';
import 'package:fiteg/core/motion_flag.dart';
import 'package:fiteg/core/providers.dart';
import 'package:fiteg/core/theme/app_theme.dart';
import 'package:fiteg/features/account/account_screen.dart';
import 'package:fiteg/features/common/app_background.dart';
import 'package:fiteg/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _f() async {
  final ar = FontLoader('NotoSansArabic');
  for (final n in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    ar.addFont(Future.value(ByteData.view(File('assets/fonts/NotoSansArabic-$n.ttf').readAsBytesSync().buffer)));
  }
  await ar.load();
  final fr = Platform.environment['FLUTTER_ROOT'];
  if (fr == null) return;
  final r = FontLoader('Roboto');
  for (final n in ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf']) {
    final x = File('$fr/bin/cache/artifacts/material_fonts/$n');
    if (x.existsSync()) r.addFont(Future.value(ByteData.view(x.readAsBytesSync().buffer)));
  }
  await r.load();
  final ic = File('$fr/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (ic.existsSync()) {
    final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.view(ic.readAsBytesSync().buffer)));
    await l.load();
  }
  final lu = File('${Platform.environment['HOME']}/.pub-cache/hosted/pub.dev/lucide_icons_flutter-4.0.5/assets/lucide.ttf');
  if (lu.existsSync()) {
    final l = FontLoader('packages/lucide_icons_flutter/Lucide')..addFont(Future.value(ByteData.view(lu.readAsBytesSync().buffer)));
    await l.load();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  setUpAll(_f);
  testWidgets('account', (tester) async {
    // ignore: avoid_print
    print('STEP start');
    MotionFlag.freeze = true;
    final dir = await Directory.systemTemp.createTemp('ac');
    late AppDatabase db;
    late AppSettings st;
    await tester.runAsync(() async {
      db = await AppDatabase.openWith(databaseFactoryFfi, path: '${dir.path}/a.db');
      st = (await SettingsDao(db).load()).copyWith(themeMode: 'dark');
      await ProfileDao(db).save(Profile(gender: 'male', heightCm: 175, weightKg: 65, birthDate: DateTime(1992, 11, 1), activityLevel: 2, goal: 'bulk'));
    });
    // ignore: avoid_print
    print('STEP db-ready');
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(db), initialSettingsProvider.overrideWithValue(st)],
      child: MaterialApp(
        debugShowCheckedModeBanner: false, locale: const Locale('ar'),
        supportedLocales: L.supportedLocales, localizationsDelegates: L.localizationsDelegates,
        theme: AppTheme.dark(), home: const AppBackground(child: AccountScreen())),
    ));
    // ignore: avoid_print
    print('STEP pumped');
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 600)));
    // ignore: avoid_print
    print('STEP delay-done');
    await tester.pump();
    // ignore: avoid_print
    print('STEP pre-cache');
    final ctx = tester.element(find.byType(MaterialApp));
    await tester.runAsync(() async {
      for (final s in ['assets/bg/gym_1.jpg', 'assets/bg/gym_2.jpg', 'assets/bg/gym_3.jpg']) {
        await precacheImage(AssetImage(s), ctx);
      }
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump(const Duration(milliseconds: 300));
    // ignore: avoid_print
    print('PUMPED_OK');
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/account_fixed.png'));
    // ignore: avoid_print
    print('GOLDEN_OK');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 200));
    await dir.delete(recursive: true);
  });
}
