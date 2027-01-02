// Captures the four screens whose backdrop he asked to see: the welcome
// questionnaire, the exercise library, home, and the new sign-in screen.
//
//   flutter test test/shot_screens_test.dart --update-goldens
import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/models/models.dart';
import 'package:fiteg/core/motion_flag.dart';
import 'package:fiteg/core/providers.dart';
import 'package:fiteg/core/theme/app_theme.dart';
import 'package:fiteg/features/auth/sign_in_screen.dart';
import 'package:fiteg/features/common/app_background.dart';
import 'package:fiteg/features/account/account_screen.dart';
import 'package:fiteg/features/exercises/exercise_list_screen.dart';
import 'package:fiteg/features/home/home_screen.dart';
import 'package:fiteg/features/onboarding/onboarding_screen.dart';
import 'package:fiteg/features/programs/programs_screen.dart';
import 'package:fiteg/features/settings/notifications_screen.dart';
import 'package:fiteg/features/settings/settings_screen.dart';
import 'package:fiteg/features/splash/splash_screen.dart';
import 'package:fiteg/features/progress/progress_screen.dart';
import 'package:fiteg/l10n/app_localizations.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  setUpAll(_loadFonts);

  // The screenshot harness shows the still poster, never a video frame.
  MotionFlag.freeze = true;

  final Map<String, Widget Function()> screens = <String, Widget Function()>{
    'welcome': () => OnboardingScreen(onDone: () {}),
    'exercises': () => const ExerciseListScreen(),
    'home': () => const HomeScreen(),
    'signin': () => SignInScreen(onSignedIn: () {}),
    'progress': () => const ProgressScreen(),
    'programs': () => const ProgramsScreen(),
    'notifications': () => const NotificationsScreen(),
    'splash': () => SplashScreen(onDone: () {}),
    'settings': () => const SettingsScreen(),
    'account': () => const AccountScreen(),
  };

  for (final MapEntry<String, Widget Function()> entry in screens.entries) {
    testWidgets('screen ${entry.key}', (WidgetTester tester) async {
      late AppDatabase db;
      late AppSettings settings;
      tester.view.physicalSize = const Size(720, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.runAsync(() async {
        db = await AppDatabase.openWith(databaseFactoryFfi);
        settings = await SettingsDao(db).load();
      });

      await tester.pumpWidget(
        ProviderScope(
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
            // Every tab screen is transparent and sits on the shell's
            // backdrop; capturing it on its own paints the cards on black and
            // makes the light theme look broken. Wrap it in the real backdrop.
            home: AppBackground(scene: true, child: entry.value()),
          ),
        ),
      );
      // Decode the backdrop before the capture: an Image.asset that has not
      // finished decoding paints nothing, which makes a real photo look like
      // an empty gradient in the screenshot.
      await tester.runAsync(() async {
        await precacheImage(
          const AssetImage('assets/bg/hero.jpg'),
          tester.element(find.byType(MaterialApp)),
        );
      });
      await tester.pump();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1500)));
      for (int i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 120));
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      }
      await tester.pump(const Duration(milliseconds: 400));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('shots/screen_${entry.key}.png'),
      );
      await tester.runAsync(db.close);
    });
  }
}
