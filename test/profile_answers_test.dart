// «بياناتك» has to show every answer the plan is chosen from, and the whole
// injury list, and it has to be able to change them without the first-run
// questions. The screenshot of this sheet hangs in the capture harness, so the
// check is here: every label is on the sheet, and the answers it opens with are
// the ones he saved.
import 'dart:io';

import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/profile_dao.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/models/models.dart';
import 'package:fiteg/core/plan/injury_catalog.dart';
import 'package:fiteg/core/providers.dart';
import 'package:fiteg/core/theme/app_theme.dart';
import 'package:fiteg/features/account/profile_sheet.dart';
import 'package:fiteg/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  testWidgets('بياناتك shows every answer and the whole injury list',
      timeout: const Timeout(Duration(seconds: 120)), (tester) async {
    final dir = await Directory.systemTemp.createTemp('fiteg_answers');
    addTearDown(() => dir.delete(recursive: true));
    late AppDatabase db;
    late AppSettings settings;
    await tester.runAsync(() async {
      db = await AppDatabase.openWith(databaseFactoryFfi, path: '${dir.path}/a.db');
      settings = (await SettingsDao(db).load()).copyWith(themeMode: 'dark');
      await ProfileDao(db).save(Profile(
          gender: 'male', heightCm: 178, weightKg: 82, birthDate: DateTime(1992, 11, 1), activityLevel: 3, goal: 'bulk'));
      await db.db.insert(
        'app_settings',
        {
          'key': 'onboarding',
          'value': '{"completed":true,"goal":"bulk","daysPerWeek":4,"experience":2,'
              '"equipment":"gym","sessionMinutes":60,"injuries":["low_back_strain"]}',
          'updated_at': DateTime.now().millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
    tester.view.physicalSize = const Size(1080, 2400);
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
        home: const Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: ProfileSheet(
              profile: Profile(gender: 'male', heightCm: 178, weightKg: 82, birthDate: null, activityLevel: 3, goal: 'bulk'),
            ),
          ),
        ),
      ),
    ));
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
      await tester.pump(const Duration(milliseconds: 250));
    }

    // The five answer sections are on the sheet.
    for (final heading in <String>[
      'أيام التمرين في الأسبوع',
      'المستوى',
      'الأجهزة المتاحة',
      'مدة الجلسة',
      'إصابة أو ألم',
    ]) {
      expect(find.text(heading), findsOneWidget, reason: 'the sheet is missing «$heading»');
    }

    // Every injury the question offers is here, named the same way.
    for (final (code, labelAr, _) in kInjuryQuestion) {
      expect(find.text(labelAr), findsWidgets, reason: 'the sheet is missing the injury $code');
    }

    // And the answers it opened with are the ones he saved.
    expect(find.text('٤ أيام'), findsWidgets);
    expect(find.text('متوسط'), findsWidgets);
    expect(find.text('جيم كامل'), findsWidgets);
    expect(find.text('ساعة'), findsWidgets);
    await tester.runAsync(db.close);
  });
}
