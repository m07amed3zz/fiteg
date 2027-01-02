// Every exercise is a still outside and moves only inside the exercise screen:
// list rows, program days, the library grid and the cards are all stills, and
// the clip plays on the exercise screen alone. He ties that to the app's size,
// so no list may carry a moving thumbnail or a preloaded animation.
//
// The library's own test pumps the list and counts players. The source check
// below covers the lists added later: it fails the moment any screen other than
// the exercise one builds a player.
import 'dart:io';

import 'package:exercise_player_3d/exercise_player_3d.dart' hide Exercise;
import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/providers.dart';
import 'package:fiteg/core/theme/app_theme.dart';
import 'package:fiteg/features/common/app_background.dart';
import 'package:fiteg/features/exercises/exercise_list_screen.dart';
import 'package:fiteg/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  testWidgets('the library rows are stills and the list builds no players', timeout: const Timeout(Duration(seconds: 120)), (tester) async {
    late AppDatabase db;
    await tester.runAsync(() async {
      db = await AppDatabase.openWith(databaseFactoryFfi);
      await SettingsDao(db).load();
    });
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(overrides: [appDatabaseProvider.overrideWithValue(db)]);
    addTearDown(container.dispose);
    await tester.runAsync(() async {
      try {
        await container.read(exerciseListProvider.future);
      } catch (_) {}
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
      child: MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: L.supportedLocales,
        localizationsDelegates: L.localizationsDelegates,
        theme: AppTheme.dark(),
        home: const AppBackground(child: ExerciseListScreen()),
      ),
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    await tester.pump();
    await tester.pump();

    final list = find.byType(ListView).last;
    int images() => tester.widgetList<Image>(find.byType(Image)).length;
    int players() => find.byType(ExercisePlayer3D).evaluate().length;

    // ignore: avoid_print
    print('library at rest: rows built with an image=${images()} players=${players()}');
    expect(players(), 0, reason: 'no row in the library builds a 3D player');
    expect(images(), greaterThan(0), reason: 'every row shows its still');

    // A flick must not add a player or a frame sequence.
    await tester.drag(list, const Offset(0, -700));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    // ignore: avoid_print
    print('library after a long drag: rows built with an image=${images()} players=${players()}');
    expect(players(), 0, reason: 'a drag never creates a player');
    expect(images(), greaterThan(0), reason: 'the rows still show their stills after a drag');

    // The row reveal schedules a timer per card; let the last frame's timers
    // run so the test does not end with them pending.
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  });

  test('only the exercise screen builds a player, so a list added later stays still',
      timeout: const Timeout(Duration(seconds: 30)), () {
    final builders = <String>{};
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      final source = file.readAsStringSync();
      if (source.contains('ExercisePlayer3D(')) {
        builders.add(file.path);
      }
    }
    // ignore: avoid_print
    print('screens that build a 3D player: $builders');
    expect(
      builders,
      {'lib/features/exercises/exercise_detail_screen.dart'},
      reason: 'a player outside the exercise screen is a moving list row',
    );
  });

  test('the bundle carries no video and no animated thumbnail',
      timeout: const Timeout(Duration(seconds: 30)), () {
    // He settled it: the app ships no video at all. Movement is the 3D model on
    // the exercise screen; every list, card and cover is a still.
    const moving = ['.mp4', '.webm', '.mov', '.gif', '.apng'];
    final offenders = <String>[];
    for (final file in Directory('assets').listSync(recursive: true)) {
      if (file is! File) continue;
      if (moving.any((ext) => file.path.toLowerCase().endsWith(ext))) offenders.add(file.path);
    }
    expect(offenders, isEmpty, reason: 'these files move inside the app: $offenders');

    // A video player in the dependencies is the same mistake with a smaller
    // diff: the app would keep the decoder and the permission to play.
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec.contains('video_player'), isFalse, reason: 'no video player is needed to draw a still');

    // The animated thumbnails are gone; nothing may point at them again.
    final refs = <String>[];
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      if (file.readAsStringSync().contains('e3d_thumbs')) refs.add(file.path);
    }
    expect(refs, isEmpty, reason: 'a row must show one still: $refs');
  });
}
