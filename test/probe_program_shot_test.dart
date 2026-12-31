import 'dart:io';

import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/format/ar_num.dart';
import 'package:fiteg/core/db/dao/profile_dao.dart';
import 'package:fiteg/core/db/dao/program_dao.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/models/models.dart';
import 'package:fiteg/core/providers.dart';
import 'package:fiteg/core/theme/app_theme.dart';
import 'package:fiteg/features/common/app_background.dart';
import 'package:fiteg/features/programs/program_detail_screen.dart';
import 'package:fiteg/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _fonts() async {
  numTextArabic = true;
  final arabic = FontLoader('NotoSansArabic');
  for (final n in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    arabic.addFont(Future.value(ByteData.view(File('assets/fonts/NotoSansArabic-$n.ttf').readAsBytesSync().buffer)));
  }
  await arabic.load();
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null) {
    final roboto = FontLoader('Roboto');
    for (final n in ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf']) {
      final f = File('$root/bin/cache/artifacts/material_fonts/$n');
      if (f.existsSync()) roboto.addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
    }
    await roboto.load();
    final icons = File('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (icons.existsSync()) {
      final l = FontLoader('MaterialIcons');
      l.addFont(Future.value(ByteData.view(icons.readAsBytesSync().buffer)));
      await l.load();
    }
    final lucide = File('${Platform.environment['HOME']}/.pub-cache/hosted/pub.dev/lucide_icons_flutter-4.0.5/assets/lucide.ttf');
    if (lucide.existsSync()) {
      final l = FontLoader('packages/lucide_icons_flutter/Lucide');
      l.addFont(Future.value(ByteData.view(lucide.readAsBytesSync().buffer)));
      await l.load();
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  setUpAll(_fonts);

  testWidgets('program screen shot', (tester) async {
    late AppDatabase db;
    late AppSettings settings;
    late Program program;
    await tester.runAsync(() async {
      db = await AppDatabase.openWith(databaseFactoryFfi);
      settings = (await SettingsDao(db).load()).copyWith(themeMode: 'dark');
      await ProfileDao(db).save(Profile(
          gender: 'male', heightCm: 178, weightKg: 82, birthDate: DateTime(1992, 11, 1), activityLevel: 3, goal: 'bulk'));
      await ProgramDao(db).ensureStarter();
      final all = await ProgramDao(db).programs();
      program = all.firstWhere((p) => p.days.isNotEmpty && p.coverAr != null, orElse: () => all.first);
    });
    final container = ProviderContainer(overrides: [
      appDatabaseProvider.overrideWithValue(db),
      initialSettingsProvider.overrideWithValue(settings),
    ]);
    addTearDown(container.dispose);
    await tester.runAsync(() async {
      for (final warm in <Future<Object?> Function()>[
        () => container.read(profileProvider.future),
        () => container.read(programsProvider.future),
        () => container.read(exerciseListProvider.future),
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
        home: AppBackground(child: ProgramDetailScreen(program: program)),
      ),
    ));
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
    }
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/program_detail_dark.png'));
  });
}
