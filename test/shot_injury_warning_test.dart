// The barbell programs back on their real lifts, and the warning an exercise
// carries when it conflicts with an injury he picked. A warning only: the row
// stays, the day stays, nothing is hidden or reordered.
import 'dart:io';

import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/profile_dao.dart';
import 'package:fiteg/core/db/dao/program_dao.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/models/models.dart';
import 'package:fiteg/core/providers.dart';
import 'package:fiteg/core/theme/app_theme.dart';
import 'package:fiteg/features/account/profile_sheet.dart';
import 'package:fiteg/features/common/app_background.dart';
import 'package:fiteg/features/exercises/exercise_detail_screen.dart';
import 'package:fiteg/features/programs/program_detail_screen.dart';
import 'package:fiteg/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _fonts() async {
  final arabic = FontLoader('NotoSansArabic');
  for (final name in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    arabic.addFont(Future.value(ByteData.view(File('assets/fonts/NotoSansArabic-$name.ttf').readAsBytesSync().buffer)));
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

/// One screenshot of [screen], on a database of its own with [injuries]
/// already answered.
Future<void> _shot(
  WidgetTester tester,
  String name, {
  required Future<Widget> Function(AppDatabase db) screen,
  List<String> injuries = const <String>[],
  Future<void> Function()? beforeCapture,
}) async {
  final dir = await Directory.systemTemp.createTemp('fiteg_shot');
  addTearDown(() => dir.delete(recursive: true));
  late AppDatabase db;
  late AppSettings settings;
  late Widget widget;
  tester.view.physicalSize = const Size(1080, 2280);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  await tester.runAsync(() async {
    db = await AppDatabase.openWith(databaseFactoryFfi, path: '${dir.path}/s.db');
    settings = (await SettingsDao(db).load()).copyWith(themeMode: 'dark');
    await ProfileDao(db).save(Profile(
        gender: 'male', heightCm: 178, weightKg: 82, birthDate: DateTime(1992, 11, 1), activityLevel: 3, goal: 'bulk'));
    if (injuries.isNotEmpty) {
      await db.db.insert(
        'app_settings',
        {'key': 'onboarding', 'value': '{"injuries":${injuries.map((i) => '"$i"').toList()}}', 'updated_at': DateTime.now().millisecondsSinceEpoch},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    widget = await screen(db);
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
      () => container.read(onboardingProvider.future),
    ]) {
      try {
        await warm();
      } catch (_) {}
    }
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
      home: AppBackground(child: widget),
    ),
  ));
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
  }
  if (beforeCapture != null) {
    await beforeCapture();
    // No pumpAndSettle here: the sheet's own animations never report idle in
    // the harness, and a settle that never returns is a ten-minute timeout.
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pump(const Duration(milliseconds: 200));
    }
  }
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/$name.png'));
  await tester.runAsync(db.close);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  setUpAll(_fonts);

  testWidgets('wendler on its barbell lifts', (tester) async {
    await _shot(tester, 'program_barbell', screen: (db) async {
      await ProgramDao(db).ensureStarter();
      final all = await ProgramDao(db).programs();
      return ProgramDetailScreen(program: all.firstWhere((p) => p.id == 'prog_wendler'));
    });
  });

  testWidgets('the same day with a back injury: warnings, nothing removed', (tester) async {
    await _shot(tester, 'program_warned', injuries: const ['low_back_strain'], screen: (db) async {
      await ProgramDao(db).ensureStarter();
      final all = await ProgramDao(db).programs();
      return ProgramDetailScreen(program: all.firstWhere((p) => p.id == 'prog_wendler'));
    });
  });

  testWidgets('بياناتك shows every answer, the injury included', (tester) async {
    await _shot(
      tester,
      'sheet_profile_answers',
      injuries: const ['low_back_strain'],
      screen: (db) async => const _SheetHost(),
      beforeCapture: () async {
        await tester.tap(find.text('افتح'));
        await tester.pump(const Duration(milliseconds: 300));
      },
    );
  });

  testWidgets('an exercise that conflicts carries the line', (tester) async {
    await _shot(tester, 'exercise_warned', injuries: const ['rotator_cuff'], screen: (db) async {
      await ProgramDao(db).ensureStarter();
      return const ExerciseDetailScreen(exerciseId: 'ex_dumbbell_shoulder_press');
    });
  });
}

/// Opens «بياناتك» the way the account screen does, so the capture is the real
/// sheet and not a copy of it.
class _SheetHost extends ConsumerWidget {
  const _SheetHost();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0B0D),
      body: Center(
        child: TextButton(
          onPressed: () => showProfileSheet(
            context,
            ref,
            const Profile(gender: 'male', heightCm: 178, weightKg: 82, birthDate: null, activityLevel: 3, goal: 'bulk'),
          ),
          child: const Text('افتح'),
        ),
      ),
    );
  }
}
