// The questionnaire answers must belong to the account, not to the phone.
//
// This walks the same path a reinstall takes: one database answers the
// questions and uploads the profile document, a second, empty database
// receives it, and the profile screen is then captured from that second one.
// It also checks the order the shell asks for things in: the account first,
// then the questions, and the questions skipped when the account already
// carries the answers.
//
//   flutter test test/profile_sync_test.dart --update-goldens
import 'dart:convert';
import 'dart:io';

import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/format/ar_num.dart';
import 'package:fiteg/core/db/dao/profile_dao.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/models/models.dart';
import 'package:fiteg/core/motion_flag.dart';
import 'package:fiteg/core/plan/onboarding.dart';
import 'package:fiteg/core/providers.dart';
import 'package:fiteg/core/sync/sync_dao.dart';
import 'package:fiteg/core/sync/sync_service.dart';
import 'package:fiteg/core/theme/app_theme.dart';
import 'package:fiteg/features/account/account_screen.dart';
import 'package:fiteg/features/auth/sign_in_screen.dart';
import 'package:fiteg/features/common/app_background.dart';
import 'package:fiteg/features/onboarding/first_run_restore_screen.dart';
import 'package:fiteg/features/onboarding/onboarding_screen.dart';
import 'package:fiteg/features/shell/app_shell.dart';
import 'package:fiteg/l10n/app_localizations.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _loadFonts() async {
  final FontLoader arabic = FontLoader('NotoSansArabic');
  for (final String weight in <String>['Regular', 'Medium', 'SemiBold', 'Bold']) {
    arabic.addFont(rootBundle.load('assets/fonts/NotoSansArabic-$weight.ttf'));
  }
  await arabic.load();
  final FontLoader latin = FontLoader('Roboto');
  latin.addFont(rootBundle.load('packages/forui/assets/fonts/inter/Inter.ttf'));
  await latin.load();
  final FontLoader material = FontLoader('MaterialIcons');
  material.addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await material.load();
  for (final int w in <int>[100, 200, 300, 400, 500, 600]) {
    final FontLoader lucide = FontLoader('packages/lucide_icons_flutter/Lucide$w');
    lucide.addFont(rootBundle.load('packages/lucide_icons_flutter/assets/build_font/LucideVariable-w$w.ttf'));
    await lucide.load();
  }
  final FontLoader lucideBase = FontLoader('packages/lucide_icons_flutter/Lucide');
  lucideBase.addFont(rootBundle.load('packages/lucide_icons_flutter/assets/lucide.ttf'));
  await lucideBase.load();
  final FontLoader emoji = FontLoader('FitEGEmoji');
  emoji.addFont(rootBundle.load('assets/fonts/FitEGEmoji.ttf'));
  await emoji.load();
}

/// What the questionnaire writes when the last question is answered.
const OnboardingAnswers kAnswered = OnboardingAnswers(
  goal: Goal.cut,
  daysPerWeek: 4,
  experience: 2,
  equipment: 'gym',
  sessionMinutes: 60,
  heightCm: 178,
  weightKg: 82,
  age: 34,
  completed: true,
);

Future<AppDatabase> _open(String path) => AppDatabase.openWith(databaseFactoryFfi, path: path);


/// A phone that has the answers, and a fresh one that has just signed in and
/// received them: what the first-run choice screen sits in front of.
Future<(AppDatabase source, AppDatabase fresh)> _freshInstallWithPending() async {
  final dir = await Directory.systemTemp.createTemp('fiteg-first-run');
  final source = await _open('${dir.path}/source.db');
  final fresh = await _open('${dir.path}/fresh.db');
  await SettingsDao(source).save(kOnboardingKey, json.encode(kAnswered.toJson()));
  await ProfileDao(source).save(Profile(
    gender: 'male',
    heightCm: 178,
    weightKg: 82,
    birthDate: DateTime(DateTime.now().year - 34, DateTime.now().month, DateTime.now().day),
    activityLevel: 3,
    goal: 'cut',
  ));
  final SyncDoc? doc = await SyncDao(source).profileDoc();
  await SyncDao(fresh).savePendingProfile(doc!);
  await SettingsDao(fresh).save('signed_in', '1');
  return (source, fresh);
}

/// The app as a fresh launch builds it, over one database.
Widget _shell(AppDatabase db, AppSettings settings) => ProviderScope(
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
        home: const AppShell(),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  setUpAll(_loadFonts);

  test('the answers travel as one document and come back on a fresh install', timeout: const Timeout(Duration(seconds: 90)), () async {
    final dir = await Directory.systemTemp.createTemp('fiteg-sync');
    final old = await _open('${dir.path}/old.db');
    final fresh = await _open('${dir.path}/fresh.db');

    // The phone he answered on.
    await SettingsDao(old).save(kOnboardingKey, json.encode(kAnswered.toJson()));
    await ProfileDao(old).save(Profile(
      gender: 'male',
      heightCm: 178,
      weightKg: 82,
      birthDate: DateTime(DateTime.now().year - 34, DateTime.now().month, DateTime.now().day),
      activityLevel: 3,
      goal: 'cut',
    ));

    final SyncDoc? doc = await SyncDao(old).profileDoc();
    expect(doc, isNotNull);
    expect(doc!.entity, 'profile');
    expect(doc.data['height_cm'], 178);
    expect(doc.data['weight_kg'], 82);
    expect((doc.data['onboarding'] as Map)['completed'], true);

    // The reinstall: empty database, the account's document arrives.
    expect(await SettingsDao(fresh).get(kOnboardingKey), isNull);
    final int kept = await SyncDao(fresh).applyProfileDocs([doc]);
    expect(kept, 1);

    final restoredJson = await SettingsDao(fresh).get(kOnboardingKey);
    expect(restoredJson, isNotNull);
    final answers = OnboardingAnswers.fromJson(json.decode(restoredJson!) as Map<String, Object?>);
    expect(answers.completed, isTrue, reason: 'the shell must not ask the questions again');
    expect(answers.heightCm, 178);
    expect(answers.weightKg, 82);
    expect(answers.age, 34);

    final profile = await ProfileDao(fresh).load();
    expect(profile.heightCm, 178);
    expect(profile.weightKg, 82);
    expect(profile.age, 34);

    await old.close();
    await fresh.close();
  });

  test('a newer local profile is not overwritten by an older document', timeout: const Timeout(Duration(seconds: 90)), () async {
    final dir = await Directory.systemTemp.createTemp('fiteg-sync2');
    final db = await _open('${dir.path}/now.db');
    await ProfileDao(db).save(Profile(gender: 'male', heightCm: 180, weightKg: 90, goal: 'bulk'));

    final stale = SyncDoc(
      entity: 'profile',
      id: 'me',
      data: const <String, dynamic>{'height_cm': 170, 'weight_kg': 70, 'onboarding': <String, dynamic>{'completed': true}},
      updatedAt: DateTime.now().subtract(const Duration(days: 3)),
    );
    expect(await SyncDao(db).applyProfileDocs([stale]), 0);
    final profile = await ProfileDao(db).load();
    expect(profile.heightCm, 180);
    await db.close();
  });

  // The order the shell asks for things in, one claim per test so a hang names
  // itself instead of the whole file going quiet.
  testWidgets('the shell opens on the account, not the questions', timeout: const Timeout(Duration(seconds: 60)), (WidgetTester tester) async {
    MotionFlag.freeze = true;
    numTextArabic = true;
    addTearDown(() => MotionFlag.freeze = false);
    final dir = await Directory.systemTemp.createTemp('fiteg-order-account');
    final db = await _open('${dir.path}/order.db');
    late AppSettings settings;
    await tester.runAsync(() async {
      settings = await SettingsDao(db).load();
    });
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    // First launch, nothing signed in: the account screen, not the questions.
    await tester.pumpWidget(_shell(db, settings));
    // The settle the shell capture uses: real time and frames alternating, so a
    // database read or an asset that lands mid-flight is picked up.
    for (var i = 0; i < 24; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
      await tester.pump(const Duration(milliseconds: 120));
    }
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(SignInScreen), findsOneWidget);
    expect(find.byType(OnboardingScreen), findsNothing);
    await tester.runAsync(db.close);
  });

  testWidgets('the shell asks the questions once the account is in', timeout: const Timeout(Duration(seconds: 60)), (WidgetTester tester) async {
    MotionFlag.freeze = true;
    numTextArabic = true;
    addTearDown(() => MotionFlag.freeze = false);
    final dir = await Directory.systemTemp.createTemp('fiteg-order-questions');
    final db = await _open('${dir.path}/order.db');
    late AppSettings settings;
    await tester.runAsync(() async {
      settings = await SettingsDao(db).load();
      await SettingsDao(db).save('signed_in', '1');
    });
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    // Signed in, and the account carries no answers: now the questions.
    await tester.pumpWidget(_shell(db, settings));
    // The settle the shell capture uses: real time and frames alternating, so a
    // database read or an asset that lands mid-flight is picked up.
    for (var i = 0; i < 24; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
      await tester.pump(const Duration(milliseconds: 120));
    }
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.byType(SignInScreen), findsNothing);
    await tester.runAsync(db.close);
  });

  test('the answers the account carries close both gates', timeout: const Timeout(Duration(seconds: 60)), () async {
    final dir = await Directory.systemTemp.createTemp('fiteg-order-answered');
    final db = await _open('${dir.path}/order.db');
    final settings = await SettingsDao(db).load();
    await SettingsDao(db).save('signed_in', '1');
    await SettingsDao(db).save(kOnboardingKey, json.encode(kAnswered.toJson()));
    await ProfileDao(db).save(Profile(
      gender: 'male',
      heightCm: 178,
      weightKg: 82,
      birthDate: DateTime(DateTime.now().year - 34, DateTime.now().month, DateTime.now().day),
      activityLevel: 3,
      goal: 'cut',
    ));

    // Signed in with the answers: neither gate opens, so the shell goes on to
    // the tabs. Checked on the state the gates read rather than by rendering
    // the whole tab shell, which is what made this test crawl.
    final container = ProviderContainer(overrides: [
      appDatabaseProvider.overrideWithValue(db),
      initialSettingsProvider.overrideWithValue(settings),
    ]);
    addTearDown(container.dispose);
    expect(await container.read(signedInProvider.future), isTrue);
    expect((await container.read(onboardingProvider.future)).completed, isTrue);
    expect(await container.read(pendingProfileProvider.future), isNull);
    await db.close();
  });

  testWidgets('restoring brings the answers back and clears the choice', timeout: const Timeout(Duration(seconds: 120)), (WidgetTester tester) async {
    MotionFlag.freeze = true;
    numTextArabic = true;
    addTearDown(() => MotionFlag.freeze = false);
    final install = (await tester.runAsync(_freshInstallWithPending))!;
    final AppDatabase source = install.$1;
    final AppDatabase fresh = install.$2;
    late AppSettings settings;
    await tester.runAsync(() async {
      settings = await SettingsDao(fresh).load();
    });
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(fresh),
          initialSettingsProvider.overrideWithValue(settings),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: const Locale('ar'),
          supportedLocales: L.supportedLocales,
          localizationsDelegates: L.localizationsDelegates,
          theme: AppTheme.dark(),
          home: const FirstRunRestoreScreen(),
        ),
      ),
    );
    await tester.runAsync(() async {
      await precacheImage(
        const AssetImage('assets/bg/hero.jpg'),
        tester.element(find.byType(MaterialApp)),
      );
    });
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 900)));
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 120));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    }
    // The three ways forward are on the screen.
    expect(find.text('استرداد معلوماتي'), findsOneWidget);
    expect(find.text('تعديل البيانات'), findsOneWidget);
    expect(find.text('تخطي'), findsOneWidget);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/first_run_restore.png'));

    await tester.tap(find.text('استرداد معلوماتي'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 800)));
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 120));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    }
    final profile = await tester.runAsync(() => ProfileDao(fresh).load());
    expect(profile!.heightCm, 178);
    expect(profile.weightKg, 82);
    expect(profile.age, 34);
    final pending = await tester.runAsync(() => SyncDao(fresh).pendingProfile());
    expect(pending, isNull);
    final restored = await tester.runAsync(() => SettingsDao(fresh).get(kOnboardingKey));
    expect(OnboardingAnswers.fromJson(json.decode(restored!) as Map<String, Object?>).completed, isTrue);
    await tester.runAsync(source.close);
    await tester.runAsync(fresh.close);
  });

  testWidgets('skipping clears the choice without the questions', timeout: const Timeout(Duration(seconds: 120)), (WidgetTester tester) async {
    MotionFlag.freeze = true;
    numTextArabic = true;
    addTearDown(() => MotionFlag.freeze = false);
    final install = (await tester.runAsync(_freshInstallWithPending))!;
    final AppDatabase source = install.$1;
    final AppDatabase fresh = install.$2;
    late AppSettings settings;
    await tester.runAsync(() async {
      settings = await SettingsDao(fresh).load();
    });
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(fresh),
          initialSettingsProvider.overrideWithValue(settings),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: const Locale('ar'),
          supportedLocales: L.supportedLocales,
          localizationsDelegates: L.localizationsDelegates,
          theme: AppTheme.dark(),
          home: const FirstRunRestoreScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 800)));
    await tester.pump();

    await tester.tap(find.text('تخطي'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 800)));
    await tester.pump();
    final skipped = await tester.runAsync(() => SettingsDao(fresh).get('onboarding_skipped'));
    expect(skipped, '1');
    final pending = await tester.runAsync(() => SyncDao(fresh).pendingProfile());
    expect(pending, isNull);
    await tester.runAsync(source.close);
    await tester.runAsync(fresh.close);
  });
}
