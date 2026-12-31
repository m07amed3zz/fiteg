// Renders the bundled 3D clip for one mapped exercise offscreen and saves a
// PNG, so the release artifact carries a picture of the live 3D player.
//
//   flutter test test/shot_e3d_test.dart --update-goldens
import 'package:exercise_player_3d/exercise_player_3d.dart';
import 'package:fiteg/features/exercises/e3d_map.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the bundled 3D clip draws', (WidgetTester tester) async {
    final String slug = kE3dExerciseIds.keys.first;
    final String id = kE3dExerciseIds[slug]!;
    tester.view.physicalSize = const Size(900, 1100);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: const Color(0xFF14151A),
        body: Center(
          child: SizedBox(
            width: 860,
            height: 748,
            child: ExercisePlayer3D(
              dataSource: AssetExerciseDataSource(prefix: 'assets/e3d'),
              exerciseId: id,
              theme: ExerciseTheme.softBlue,
              accent: const Color(0xFFFF7A1A),
            ),
          ),
        ),
      ),
    ));

    await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 5)));
    await tester.pump();
    for (int i = 0; i < 50; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
    }
    // ignore: avoid_print
    print('3D shot for $slug -> $id');
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/e3d_detail.png'));
  });
}
