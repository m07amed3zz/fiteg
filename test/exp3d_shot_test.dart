// Renders the isolated 3D experiment screen offscreen and saves a PNG, and
// measures how long a frame of the Dart-side 3D pipeline takes.
//
//   flutter test test/exp3d_shot_test.dart --update-goldens
//
// The golden lands in test/shots/exp3d.png and ships in the CI artifact.
import 'package:fiteg/experiment_3d_main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the 3D player draws the bench press', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(900, 1500);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const Experiment3dApp());

    // The clip, rig, equipment and skin load asynchronously from the bundle.
    await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 4)));
    await tester.pump();

    // Let the playback clock advance into the movement.
    for (int i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
    }

    await expectLater(
      find.byType(Experiment3dApp),
      matchesGoldenFile('shots/exp3d.png'),
    );
  });

  testWidgets('frame cost of the Dart 3D pipeline', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(900, 1500);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const Experiment3dApp());
    await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 4)));
    await tester.pump();
    for (int i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }

    final Stopwatch sw = Stopwatch()..start();
    for (int i = 0; i < 120; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    sw.stop();
    // ignore: avoid_print
    print('3D frame cost: ${(sw.elapsedMicroseconds / 120 / 1000).toStringAsFixed(2)} ms/frame');
    expect(sw.elapsedMicroseconds, greaterThan(0));
  });
}
