import 'dart:io';

import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/models/models.dart';
import 'package:fiteg/core/providers.dart';
import 'package:fiteg/core/theme/app_theme.dart';
import 'package:fiteg/core/db/dao/profile_dao.dart';
import 'package:fiteg/features/account/account_screen.dart';
import 'package:fiteg/features/common/app_background.dart';
import 'package:fiteg/features/exercises/exercise_detail_screen.dart';
import 'package:fiteg/features/exercises/exercise_list_screen.dart';
import 'package:fiteg/features/exercises/muscle_groups_screen.dart';
import 'package:fiteg/core/db/dao/nutrition_dao.dart';
import 'package:fiteg/core/db/dao/program_dao.dart';
import 'package:fiteg/core/db/dao/session_dao.dart';
import 'package:fiteg/features/home/home_screen.dart';
import 'package:fiteg/features/nutrition/nutrition_screen.dart';
import 'package:fiteg/features/programs/programs_screen.dart';
import 'package:fiteg/features/progress/progress_screen.dart';
import 'package:fiteg/features/sessions/session_screen.dart';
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

    final lucide = File('${Platform.environment['HOME']}/.pub-cache/hosted/pub.dev/lucide_icons_flutter-4.0.5/assets/lucide.ttf');
    if (lucide.existsSync()) {
      final loader = FontLoader('packages/lucide_icons_flutter/Lucide');
      loader.addFont(Future.value(ByteData.view(lucide.readAsBytesSync().buffer)));
      await loader.load();
    }

    final icons = File('$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (icons.existsSync()) {
      final loader = FontLoader('MaterialIcons');
      loader.addFont(Future.value(ByteData.view(icons.readAsBytesSync().buffer)));
      await loader.load();
    }
  }
}


  Future<void> shoot(WidgetTester tester, Widget screen, String file, {required bool dark, required AppDatabase db, required AppSettings settings}) async {
    tester.view.physicalSize = const Size(1080, 2280);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          initialSettingsProvider.overrideWithValue(settings),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: Locale(settings.locale),
          supportedLocales: L.supportedLocales,
          localizationsDelegates: L.localizationsDelegates,
          theme: dark ? AppTheme.dark() : AppTheme.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: AppBackground(child: screen),
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await tester.pump();
    await tester.runAsync(() async {
      for (final element in tester.elementList(find.byType(Image))) {
        final image = (element.widget as Image).image;
        await precacheImage(image, element);
      }
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    // Expand the viewport to the whole scrollable content so the capture is a
    // full-height page, not just the first screen.
    try {
      final states = tester.stateList<ScrollableState>(find.byType(Scrollable)).toList();
      if (states.isNotEmpty) {
        states.sort((a, b) => b.position.maxScrollExtent.compareTo(a.position.maxScrollExtent));
        final position = states.first.position;
        final total = (position.viewportDimension + position.maxScrollExtent + 24).clamp(700.0, 2600.0);
        tester.view.physicalSize = Size(1080, total * 3);
        await tester.pump();
        await tester.runAsync(() async {
          for (final element in tester.elementList(find.byType(Image))) {
            await precacheImage((element.widget as Image).image, element);
          }
        });
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
      }
    } catch (_) {}
    await expectLater(find.byType(MaterialApp), matchesGoldenFile(file));
  }


void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  setUpAll(_loadFonts);

  Future<AppSettings> open(WidgetTester tester) async {
    late AppDatabase db;
    late AppSettings settings;
    await tester.runAsync(() async {
      db = await AppDatabase.openWith(databaseFactoryFfi);
      settings = await SettingsDao(db).load();
    });
    return settings.copyWith(themeMode: 'dark');
  }

  Future<void> shot(WidgetTester tester, String id, String file) async {
    late AppDatabase db;
    late AppSettings settings;
    await tester.runAsync(() async {
      db = await AppDatabase.openWith(databaseFactoryFfi);
      settings = await SettingsDao(db).load();
    });
    await shoot(tester, ExerciseDetailScreen(exerciseId: id), file, dark: true, db: db, settings: settings.copyWith(themeMode: 'dark'));
  }

  testWidgets('chest', (tester) async { await shot(tester, 'ex_barbell_bench_press', 'goldens/mus_chest.png'); });
  testWidgets('glutes', (tester) async { await shot(tester, 'ex_reverse_hyperextension', 'goldens/mus_glutes.png'); });
  testWidgets('mobility', (tester) async { await shot(tester, 'ex_wg_worlds_greatest_stretch', 'goldens/mus_mobility.png'); });
}
