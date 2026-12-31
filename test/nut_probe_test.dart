import 'dart:io';

import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/nutrition_dao.dart';
import 'package:fiteg/core/db/dao/profile_dao.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/models/models.dart';
import 'package:fiteg/core/providers.dart';
import 'package:fiteg/core/theme/app_theme.dart';
import 'package:fiteg/features/common/app_background.dart';
import 'package:fiteg/features/nutrition/nutrition_screen.dart';
import 'package:fiteg/features/common/ui.dart';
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

  testWidgets('nutrition dark', (tester) async {
    late AppDatabase db;
    late AppSettings settings;
    await tester.runAsync(() async {
      db = await AppDatabase.openWith(databaseFactoryFfi);
      settings = (await SettingsDao(db).load()).copyWith(themeMode: 'dark');
      await ProfileDao(db).save(Profile(gender: 'male', heightCm: 178, weightKg: 82, birthDate: DateTime(1992, 11, 1), activityLevel: 3, goal: 'bulk'));
      final nd = NutritionDao(db);
      final f = (await nd.searchFoods('فول مدمس', limit: 1)).first;
      await nd.logFood(foodId: f.id, grams: 250, mealSlot: 'breakfast');
    });

    // Resolve the async providers before the first frame: inside the widget
    // binding the futures never complete, so the screen would paint skeletons.
    final container = ProviderContainer(overrides: [
      appDatabaseProvider.overrideWithValue(db),
      initialSettingsProvider.overrideWithValue(settings),
    ]);
    addTearDown(container.dispose);
    await tester.runAsync(() async {
    for (final warm in <Future<Object?> Function()>[
      () => container.read(profileProvider.future),
      () => container.read(targetsProvider.future),
      () => container.read(todayNutritionProvider.future),
      () => container.read(todayTrainingProvider.future),
      () => container.read(recentSessionsProvider.future),
      () => container.read(exerciseListProvider.future),
      () => container.read(musclesProvider.future),
      () => container.read(exerciseCountProvider.future),
      () => container.read(programsProvider.future),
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
        home: const AppBackground(child: NutritionScreen()),
      ),
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await tester.pump();

    Future<void> shot(String name) async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/$name.png'));
      frame++;
    }

    final mq = MediaQuery.of(tester.element(find.byType(MaterialApp)));
    final buf = StringBuffer('padding.top=${mq.padding.top} size=${mq.size} disableAnim=${mq.disableAnimations}\n');
    for (final e in find.byType(ProgressRing).evaluate()) { buf.writeln('ring size=${(e.renderObject as RenderBox).size} opacity-chain=${e.debugGetDiagnosticChain().length}'); }
    for (final e in find.byType(Scrollable).evaluate()) {
      final st = (e as StatefulElement).state as ScrollableState;
      buf.writeln('pixels=${st.position.pixels} max=${st.position.maxScrollExtent} viewport=${st.position.viewportDimension}');
    }
    File('/tmp/nut_probe.txt').writeAsStringSync(buf.toString());
    await shot('nut_probe2');

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 200));
  });
}
