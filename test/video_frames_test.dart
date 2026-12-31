// Captures a frame-by-frame sequence of the real app so CI can stitch it into
// a short video: the exercise library scrolling, then a 3D exercise playing.
//
//   flutter test test/video_frames_test.dart --update-goldens
//
// Every frame lands in test/shots/frames/f_NNN.png; the library owns 001-045
// and the 3D player 046-110, so one numbered sequence plays both in order.
import 'package:fiteg/app.dart';
import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/models/models.dart';
import 'package:fiteg/core/providers.dart';
import 'package:fiteg/features/exercises/e3d_map.dart';
import 'package:exercise_player_3d/exercise_player_3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

String _frame(int n) => 'shots/frames/f_${n.toString().padLeft(3, '0')}.png';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  testWidgets('the library scrolls', (WidgetTester tester) async {
    late AppDatabase db;
    late AppSettings settings;
    tester.view.physicalSize = const Size(720, 1280);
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
        child: const FitEgApp(),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 900)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('التمارين').last);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 900)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final Finder scroller = find.byType(Scrollable).last;
    int n = 1;
    for (int i = 0; i < 45; i++) {
      await tester.drag(scroller, const Offset(0, -26), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 60));
      await expectLater(find.byType(FitEgApp), matchesGoldenFile(_frame(n)));
      n++;
    }
    // ignore: avoid_print
    print('library frames: ${n - 1}');
    await tester.runAsync(db.close);
  });

  testWidgets('a 3D exercise plays', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final String id = kE3dExerciseIds['barbell_bench_press'] ?? kE3dExerciseIds.values.first;

    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: const Color(0xFF14151A),
        body: ExercisePlayer3D(
          dataSource: AssetExerciseDataSource(prefix: 'assets/e3d'),
          exerciseId: id,
          theme: ExerciseTheme.softBlue,
          accent: const Color(0xFFFF7A1A),
        ),
      ),
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 5)));
    await tester.pump();

    int n = 46;
    for (int i = 0; i < 65; i++) {
      await tester.pump(const Duration(milliseconds: 90));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 6)));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile(_frame(n)));
      n++;
    }
    // ignore: avoid_print
    print('3D frames: ${n - 46}');
  });
}
