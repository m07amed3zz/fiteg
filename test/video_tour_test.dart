// A scripted tour of the real app, captured frame by frame so CI can stitch a
// single demo video: the sections, one section's list scrolling, then an
// exercise screen with the live 3D player, the muscle map and the phases.
//
//   flutter test test/video_tour_test.dart --update-goldens
//
// Frames land in test/shots/frames/f_NNN.png and the CI step turns them into
// test/shots/fiteg_demo.mp4.
import 'package:fiteg/app.dart';
import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/models/models.dart';
import 'package:fiteg/core/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  testWidgets('a tour of the app', (WidgetTester tester) async {
    late AppDatabase db;
    late AppSettings settings;
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      db = await AppDatabase.openWith(databaseFactoryFfi);
      settings = await SettingsDao(db).load();
    });

    int n = 0;
    Future<void> settle([int ms = 700]) async {
      await tester.runAsync(() => Future<void>.delayed(Duration(milliseconds: ms)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
    }

    Future<void> frames(int count, {Duration step = const Duration(milliseconds: 150)}) async {
      for (int i = 0; i < count; i++) {
        await tester.pump(step);
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
        n++;
        await expectLater(
          find.byType(FitEgApp),
          matchesGoldenFile('shots/frames/f_${n.toString().padLeft(3, '0')}.png'),
        );
      }
    }

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          initialSettingsProvider.overrideWithValue(settings),
        ],
        child: const FitEgApp(),
      ),
    );
    await settle(900);

    // 1) The exercise sections.
    await tester.tap(find.text('التمارين').last);
    await settle(900);
    await frames(12);

    // 2) One section, scrolled.
    final Finder list = find.byType(ListView).last;
    for (int i = 0; i < 4; i++) {
      await tester.drag(list, const Offset(0, -140), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 120));
      await frames(5, step: const Duration(milliseconds: 90));
    }

    // 3) Open the first exercise: the 3D player runs here.
    final Finder card = find
        .descendant(of: find.byType(ListView).last, matching: find.byType(InkWell))
        .first;
    await tester.tap(card, warnIfMissed: false);
    await settle(1600);
    await frames(24, step: const Duration(milliseconds: 120));

    // 4) Down the exercise screen: muscle map, phases, how to perform it.
    final Finder detail = find.byType(Scrollable).last;
    for (int i = 0; i < 5; i++) {
      await tester.drag(detail, const Offset(0, -150), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 120));
      await frames(4, step: const Duration(milliseconds: 100));
    }

    // ignore: avoid_print
    print('tour frames: $n');
    await tester.runAsync(db.close);
  });
}
