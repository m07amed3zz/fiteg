// The launch bar, frame by frame, so the motion can be watched instead of
// guessed from one still: the bar creeping while the app loads, then filling to
// the end the moment it is ready.
//
//   flutter test test/shot_splash_film_test.dart --update-goldens
import 'package:fiteg/core/motion_flag.dart';
import 'package:fiteg/features/splash/splash_screen.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _loadFonts() async {
  final FontLoader latin = FontLoader('Roboto');
  latin.addFont(rootBundle.load('packages/forui/assets/fonts/inter/Inter.ttf'));
  await latin.load();
  final FontLoader material = FontLoader('MaterialIcons');
  material.addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await material.load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_loadFonts);

  testWidgets('the launch bar, frame by frame', (WidgetTester tester) async {
    MotionFlag.freeze = false;
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    Widget splash({required bool ready}) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData.dark(useMaterial3: true),
          home: SplashScreen(ready: ready, onDone: () {}),
        );

    await tester.pumpWidget(splash(ready: false));
    await tester.runAsync(() async {
      await precacheImage(
        const AssetImage(SplashScreen.scene),
        tester.element(find.byType(MaterialApp)),
      );
    });
    await tester.pump();

    int frame = 0;
    Future<void> capture() async {
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('shots/frames_splash/f_${frame.toString().padLeft(3, '0')}.png'),
      );
      frame++;
    }

    // Loading: twelve frames over 0.8 s, the bar creeping toward the end.
    for (int i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 70));
      await capture();
    }

    // Ready: the bar fills to the end and the screen leaves.
    await tester.pumpWidget(splash(ready: true));
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 70));
      await capture();
    }
  }, timeout: const Timeout(Duration(minutes: 5)));
}
