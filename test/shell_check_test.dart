import 'dart:io';
import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/profile_dao.dart';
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
  final ar = FontLoader('NotoSansArabic');
  for (final n in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    ar.addFont(Future.value(ByteData.view(File('assets/fonts/NotoSansArabic-$n.ttf').readAsBytesSync().buffer)));
  }
  await ar.load();
  final fr = Platform.environment['FLUTTER_ROOT'];
  if (fr == null) return;
  final roboto = FontLoader('Roboto');
  for (final n in ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf']) {
    final f = File('$fr/bin/cache/artifacts/material_fonts/$n');
    if (f.existsSync()) roboto.addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  }
  await roboto.load();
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
  setUpAll(_fonts);
  testWidgets('shell account', (tester) async {
    MotionFlag.freeze = true;
    final dir = await Directory.systemTemp.createTemp('sc');
    final db = await AppDatabase.openWith(databaseFactoryFfi, path: '${dir.path}/s.db');
    late AppSettings st;
    await tester.runAsync(() async {
      st = (await SettingsDao(db).load()).copyWith(themeMode: 'dark');
      await ProfileDao(db).save(Profile(gender: 'male', heightCm: 175, weightKg: 65, birthDate: DateTime(1992, 11, 1), activityLevel: 2, goal: 'bulk'));
    });
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(db), initialSettingsProvider.overrideWithValue(st)],
      child: RepaintBoundary(key: key, child: MaterialApp(
        debugShowCheckedModeBanner: false, locale: const Locale('ar'),
        supportedLocales: L.supportedLocales, localizationsDelegates: L.localizationsDelegates,
        theme: AppTheme.dark(), home: const AppShell())),
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await tester.pump();
    await tester.tap(find.text('حسابي').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    await expectLater(find.byKey(key), matchesGoldenFile('shots/shell_mid.png'));
    await tester.pump(const Duration(milliseconds: 600));
    await expectLater(find.byKey(key), matchesGoldenFile('shots/shell_done.png'));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 200));
  });
}
