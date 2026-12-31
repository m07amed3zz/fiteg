import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/nutrition_dao.dart';
import 'package:fiteg/core/db/dao/profile_dao.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/models/models.dart';
import 'package:fiteg/core/providers.dart';
import 'package:fiteg/core/theme/app_theme.dart';
import 'package:fiteg/features/shell/app_shell.dart';
import 'package:fiteg/l10n/app_localizations.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _loadFonts() async {
  final arabic = FontLoader('NotoSansArabic');
  for (final name in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    arabic.addFont(Future.value(ByteData.view(File('assets/fonts/NotoSansArabic-$name.ttf').readAsBytesSync().buffer)));
  }
  await arabic.load();
  final flutterRoot = Platform.environment['FLUTTER_ROOT'];
  if (flutterRoot == null) return;
  final roboto = FontLoader('Roboto');
  for (final name in ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf']) {
    final f = File('$flutterRoot/bin/cache/artifacts/material_fonts/$name');
    if (f.existsSync()) roboto.addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  }
  await roboto.load();
  final icons = FontLoader('MaterialIcons');
  final iconFile = File('$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (iconFile.existsSync()) {
    icons.addFont(Future.value(ByteData.view(iconFile.readAsBytesSync().buffer)));
    await icons.load();
  }
  final lucide = File('${Platform.environment['HOME']}/.pub-cache/hosted/pub.dev/lucide_icons_flutter-4.0.5/assets/lucide.ttf');
  if (lucide.existsSync()) {
    final loader = FontLoader('packages/lucide_icons_flutter/Lucide');
    loader.addFont(Future.value(ByteData.view(lucide.readAsBytesSync().buffer)));
    await loader.load();
  }
}

Future<Uint8List> _rgba(WidgetTester tester, GlobalKey key) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
  final image = await boundary.toImage(pixelRatio: 1.0);
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  return data!.buffer.asUint8List();
}

/// Percentage of pixels whose colour moved by more than 6/255 on any channel.
double _changed(Uint8List a, Uint8List b) {
  var changed = 0;
  final total = a.length ~/ 4;
  for (var i = 0; i < a.length; i += 4) {
    if ((a[i] - b[i]).abs() > 6 || (a[i + 1] - b[i + 1]).abs() > 6 || (a[i + 2] - b[i + 2]).abs() > 6) changed++;
  }
  return changed * 100 / total;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  setUpAll(_loadFonts);

  testWidgets('background actually moves and tabs animate', (tester) async {
    final dir = await Directory.systemTemp.createTemp('fiteg_motion');
    addTearDown(() => dir.delete(recursive: true));
    late AppDatabase db;
    late AppSettings settings;
    await tester.runAsync(() async {
      db = await AppDatabase.openWith(databaseFactoryFfi, path: '${dir.path}/m.db');
      settings = (await SettingsDao(db).load()).copyWith(themeMode: 'dark');
      await ProfileDao(db).save(Profile(gender: 'male', heightCm: 178, weightKg: 82, birthDate: DateTime(1992, 11, 1), activityLevel: 3, goal: 'bulk'));
      final dao = NutritionDao(db);
      final ful = (await dao.searchFoods('فول')).first;
      await dao.logFood(foodId: ful.id, grams: 250, mealSlot: 'breakfast');
    });

    tester.view.physicalSize = const Size(1080, 2280);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final key = GlobalKey();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        initialSettingsProvider.overrideWithValue(settings),
      ],
      child: RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: const Locale('ar'),
          supportedLocales: L.supportedLocales,
          localizationsDelegates: L.localizationsDelegates,
          theme: AppTheme.dark(),
          home: const AppShell(),
        ),
      ),
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 600)));
    await tester.pump();
    final context = tester.element(find.byType(MaterialApp));
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() async {
        for (final shot in ['assets/bg/gym_1.jpg', 'assets/bg/gym_2.jpg', 'assets/bg/gym_3.jpg']) {
          await precacheImage(AssetImage(shot), context);
        }
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pump(const Duration(milliseconds: 150));
    }

    final first = await _rgba(tester, key);
    // Two seconds of real time, in 100ms steps so the ticker advances.
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final later = await _rgba(tester, key);
    final moved = _changed(first, later);
    // ignore: avoid_print
    print('BACKGROUND_PIXELS_CHANGED_2S: ${moved.toStringAsFixed(2)}%');
    expect(moved, greaterThan(2.0), reason: 'the backdrop must visibly drift');

    // Tap the nutrition tab and capture the transition mid-flight.
    await tester.tap(find.text('التغذية').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    await expectLater(find.byKey(key), matchesGoldenFile('shots/motion_nav_mid.png'));
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byKey(key), matchesGoldenFile('shots/motion_nav_done.png'));

    // And a frame pair three seconds apart for the record.
    await tester.pump(const Duration(milliseconds: 3000));
    await expectLater(find.byKey(key), matchesGoldenFile('shots/motion_bg_t3.png'));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 200));
  });
}
