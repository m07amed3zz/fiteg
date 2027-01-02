// «بياناتك» has to show every answer the plan is chosen from and the whole
// injury list, opening on the answers he saved.
//
// The answers are handed in as a finished value rather than read from the
// database: a real read inside the sheet needs the test to wait on real async
// while the sheet is on screen, and that wait never returns in this harness.
import 'package:fiteg/core/db/dao/profile_dao.dart';
import 'package:fiteg/core/plan/injury_catalog.dart';
import 'package:fiteg/core/plan/onboarding.dart';
import 'package:fiteg/core/providers.dart';
import 'package:fiteg/core/theme/app_theme.dart';
import 'package:fiteg/features/account/profile_sheet.dart';
import 'package:fiteg/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('بياناتك shows every answer and the whole injury list',
      timeout: const Timeout(Duration(seconds: 60)), (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        onboardingProvider.overrideWith((ref) async => const OnboardingAnswers(
              goal: Goal.bulk,
              daysPerWeek: 4,
              experience: 2,
              equipment: 'gym',
              sessionMinutes: 60,
              injuries: {'low_back_strain'},
            )),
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
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }

    for (final heading in <String>[
      'أيام التمرين في الأسبوع',
      'المستوى',
      'الأجهزة المتاحة',
      'مدة الجلسة',
      'إصابة أو ألم',
    ]) {
      expect(find.text(heading), findsOneWidget, reason: 'the sheet is missing «$heading»');
    }

    for (final (code, labelAr, _) in kInjuryQuestion) {
      expect(find.text(labelAr), findsWidgets, reason: 'the sheet is missing the injury $code');
    }

    // The answers it opens with are the ones he saved.
    expect(find.text('٤ أيام'), findsWidgets);
    expect(find.text('متوسط'), findsWidgets);
    expect(find.text('جيم كامل'), findsWidgets);
    expect(find.text('ساعة'), findsWidgets);
  });
}
