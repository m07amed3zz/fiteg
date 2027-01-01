// The clear line an exercise carries when it conflicts with an injury he
// picked. A warning only: the exercise stays in the library and in the plan.
import 'dart:io';

import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/profile_dao.dart';
import 'package:fiteg/core/db/dao/program_dao.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/models/models.dart';
import 'package:fiteg/core/providers.dart';
import 'package:fiteg/core/theme/app_theme.dart';
import 'package:fiteg/features/common/app_background.dart';
import 'package:fiteg/features/exercises/exercise_detail_screen.dart';
import 'package:fiteg/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _loadFonts() async {
  final arabic = FontLoader('NotoSansArabic');
  for (final weight in <String>['Regular', 'Medium', 'SemiBold', 'Bold']) {
    arabic.addFont(Future.value(ByteData.view(File('assets/fonts/NotoSansArabic-$weight.ttf').readAsBytesSync().buffer)));
  }
  await arabic.load();
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) return;
  final roboto = FontLoader('Roboto');
  for (final name in ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf']) {
    final f = File('$root/bin/cache/artifacts/material_fonts/$name');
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  setUpAll(_loadFonts);

  for (final (String name, List<String> injuries) in <(String, List<String>)>[
    ('exercise_warned', <String>['rotator_cuff']),
  ]) {
    testWidgets('screen $name', timeout: const Timeout(Duration(seconds: 240)), (tester) async {
      late AppDatabase db;
      late AppSettings settings;
      tester.view.physicalSize = const Size(720, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.runAsync(() async {
        db = await AppDatabase.openWith(databaseFactoryFfi);
        settings = await SettingsDao(db).load();
        await ProfileDao(db).save(Profile(
            gender: 'male', heightCm: 178, weightKg: 82, birthDate: DateTime(1992, 11, 1), activityLevel: 3, goal: 'bulk'));
        if (injuries.isNotEmpty) {
          await db.db.insert(
            'app_settings',
            {
              'key': 'onboarding',
              'value': '{"completed":true,"injuries":${injuries.map((i) => '"$i"').toList()}}',
              'updated_at': DateTime.now().millisecondsSinceEpoch,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
        await ProgramDao(db).ensureStarter();
      });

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
          home: AppBackground(scene: true, child: const ExerciseDetailScreen(exerciseId: 'ex_dumbbell_shoulder_press')),
        ),
      ));
      await tester.runAsync(() async {
        await precacheImage(const AssetImage(AppBackground.heroAsset), tester.element(find.byType(MaterialApp)));
      });
      await tester.pump();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1500)));
      for (int i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 120));
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      }
      await tester.pump(const Duration(milliseconds: 400));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/$name.png'));
      await tester.runAsync(db.close);
    });
  }
}
