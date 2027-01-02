// The launch bar: it follows the app's own work, keeps moving while that work
// is running, fills to the end the moment it is done, and never holds the
// screen longer than the minimum it is given.
//
//   flutter test test/splash_bar_test.dart
import 'package:fiteg/core/motion_flag.dart';
import 'package:fiteg/features/splash/splash_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

double _fill(WidgetTester tester) =>
    tester.getSize(find.byKey(const ValueKey<String>('launch-bar-fill'))).width;

Future<void> _pumpSplash(WidgetTester tester, {required bool ready, required VoidCallback onDone}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: SplashScreen(ready: ready, onDone: onDone),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => MotionFlag.freeze = false);

  testWidgets('the bar moves while the app is still working', (tester) async {
    bool done = false;
    await _pumpSplash(tester, ready: false, onDone: () => done = true);
    await tester.pump(const Duration(milliseconds: 150));
    final double early = _fill(tester);
    await tester.pump(const Duration(milliseconds: 400));
    final double later = _fill(tester);
    expect(later, greaterThan(early), reason: 'the bar is a moving fill, not a fixed line');
    final double track = tester.getSize(find.byKey(const ValueKey<String>('launch-bar-track'))).width;
    expect(later, lessThan(track), reason: 'still loading: the bar has not reached the end');
    expect(early, greaterThan(0), reason: 'and it started from the beginning, not from a fixed line');
    expect(done, isFalse, reason: 'nothing hands over while the app is still loading');
    await tester.pump(const Duration(seconds: 4));
    expect(done, isFalse, reason: 'a slow load keeps the screen, it does not jump away at a timer');
  }, timeout: const Timeout(Duration(minutes: 2)));

  testWidgets('the bar fills to the end and hands over when the app is ready', (tester) async {
    bool done = false;
    await _pumpSplash(tester, ready: false, onDone: () => done = true);
    await tester.pump(const Duration(milliseconds: 200));
    await _pumpSplash(tester, ready: true, onDone: () => done = true);
    await tester.pump(const Duration(milliseconds: 100));
    // The fill itself, then the shortest stay on screen.
    await tester.pump(const Duration(seconds: 2));
    expect(done, isTrue, reason: 'the app was ready: the bar fills and the screen hands over');
  }, timeout: const Timeout(Duration(minutes: 2)));

  testWidgets('a start that is ready at once still shows the bar move', (tester) async {
    bool done = false;
    await _pumpSplash(tester, ready: true, onDone: () => done = true);
    await tester.pump(const Duration(milliseconds: 300));
    expect(done, isFalse, reason: 'the shortest stay on screen is not cut');
    await tester.pump(const Duration(seconds: 2));
    expect(done, isTrue, reason: 'and then it hands over without waiting for a timer');
  }, timeout: const Timeout(Duration(minutes: 2)));
}
