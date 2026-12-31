import 'dart:io';

import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/profile_dao.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/models/models.dart';
import 'package:fiteg/core/providers.dart';
import 'package:fiteg/core/theme/app_theme.dart';
import 'package:fiteg/features/common/app_background.dart';
import 'package:fiteg/features/exercises/body_paths.dart';
import 'package:fiteg/features/exercises/muscle_groups_screen.dart';
import 'package:fiteg/features/exercises/muscle_map.dart';
import 'package:fiteg/l10n/app_localizations.dart';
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
  if (flutterRoot != null) {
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
}

double _maxY(Map<String, List<List<Offset>>> paths) {
  var m = 0.0;
  for (final polygons in paths.values) {
    for (final points in polygons) {
      for (final p in points) {
        if (p.dy > m) m = p.dy;
      }
    }
  }
  return m;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  setUpAll(_loadFonts);

  var frame = 0;

  testWidgets('muscle map: tap selects, chip selects', (tester) async {
    late AppDatabase db;
    late AppSettings settings;
    await tester.runAsync(() async {
      db = await AppDatabase.openWith(databaseFactoryFfi);
      settings = (await SettingsDao(db).load()).copyWith(themeMode: 'dark');
      await ProfileDao(db).save(Profile(gender: 'male', heightCm: 178, weightKg: 82, birthDate: DateTime(1992, 11, 1), activityLevel: 3, goal: 'bulk'));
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
        home: const AppBackground(child: MuscleGroupsScreen()),
      ),
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await tester.pump();

    Future<void> shot(String name) async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('mapshots/$name.png'));
      frame++;
    }

    await shot('01_empty');

    // Tap the chest: centroid of its first polygon, mapped into the figure.
    final sharedHeight = [_maxY(kAnteriorMuscles), _maxY(kPosteriorMuscles)].reduce((a, b) => a > b ? a : b);
    final figure = find.byType(InteractiveMuscleMap);
    final mapRect = tester.getRect(figure);
    final rowWidth = mapRect.width;
    final cellW = (rowWidth - 10) / 2;
    final cellH = mapRect.height - 18;

    Offset localFor(Offset viewPoint, Size size) {
      final scale = (size.width / 100.0) < (size.height / sharedHeight) ? size.width / 100.0 : size.height / sharedHeight;
      final dx = (size.width - 100.0 * scale) / 2;
      final dy = (size.height - sharedHeight * scale) / 2;
      return Offset(dx + viewPoint.dx * scale, dy + viewPoint.dy * scale);
    }

    final chestPoints = kAnteriorMuscles['chest']!.first;
    final cx = chestPoints.map((p) => p.dx).reduce((a, b) => a + b) / chestPoints.length;
    final cy = chestPoints.map((p) => p.dy).reduce((a, b) => a + b) / chestPoints.length;
    // The anterior figure is the first child; in RTL it sits on the right.
    final anteriorOrigin = Offset(mapRect.left + cellW + 10, mapRect.top);
    final tapAt = anteriorOrigin + localFor(Offset(cx, cy), Size(cellW, cellH));
    await tester.tapAt(tapAt);
    await shot('02_chest');

    // Second tap on the same muscle clears the selection.
    await tester.tapAt(tapAt);
    await shot('03_cleared');

    // A chip for a muscle with no polygon still selects.
    final chip = find.text('اللاتس');
    if (chip.evaluate().isNotEmpty) {
      await tester.ensureVisible(chip.first);
      await tester.tap(chip.first);
      await shot('04_chip');
    }

    // And the back figure answers too: triceps.
    // Scan the figure for a point the hit test maps to triceps, so the frame
    // proves the back figure answers taps too.
    Offset? findPoint(String muscle, Map<String, List<List<Offset>>> paths, Size size) {
      for (var gy = 0; gy < size.height; gy += 3) {
        for (var gx = 0; gx < size.width; gx += 3) {
          final p = Offset(gx.toDouble(), gy.toDouble());
          if (muscleAt(paths, p, size) == muscle) return p;
        }
      }
      return null;
    }

    // The chip tap above scrolled the list, so come back to the top and
    // measure the figures again before tapping the back.
    await tester.drag(find.byType(ListView), const Offset(0, 1200));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final mapRect2 = tester.getRect(find.byType(InteractiveMuscleMap));
    final posteriorOrigin = Offset(mapRect2.left, mapRect2.top);
    final triPoint = findPoint('triceps', kPosteriorMuscles, Size((mapRect2.width - 10) / 2, mapRect2.height - 18));
    expect(triPoint, isNotNull, reason: 'no tappable point for triceps');
    await tester.tapAt(posteriorOrigin + triPoint!);
    await shot('05_triceps');

    // Scroll to the exercise list under the map.
    await tester.drag(find.byType(ListView), const Offset(0, -1000));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('mapshots/06_list.png'));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 400));
    // ignore: avoid_print
    print('frames written: $frame');
  });
}
