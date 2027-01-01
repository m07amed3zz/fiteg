// The exercise list holds every exercise, so its rows must not all play at
// once: only the rows a person can actually see run their 3D clip, and every
// clip stops while the list is being scrolled.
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

  testWidgets('only the rows on screen play, and none while scrolling', (tester) async {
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
    final screen = tester.getRect(list);

    List<ExercisePlayer3D> built() =>
        tester.widgetList<ExercisePlayer3D>(find.byType(ExercisePlayer3D)).toList();
    List<bool> playing() => [for (final p in built()) p.playing];

    // Rows the list keeps built above and below the viewport, out of sight.
    final rows = find.byType(ExercisePlayer3D);
    var visible = 0;
    var offScreen = 0;
    for (var i = 0; i < rows.evaluate().length; i++) {
      final r = tester.getRect(rows.at(i));
      if (r.overlaps(screen)) {
        visible++;
      } else {
        offScreen++;
      }
    }
    // ignore: avoid_print
    print('built=${built().length} visible=$visible offScreen=$offScreen playing=${playing().where((p) => p).length}');
    expect(visible, greaterThan(0), reason: 'the list must build the rows it shows');
    expect(playing().where((p) => p).length, greaterThan(0), reason: 'visible rows play');

    // A row that is built but off screen keeps its still.
    for (var i = 0; i < rows.evaluate().length; i++) {
      final r = tester.getRect(rows.at(i));
      final p = tester.widget<ExercisePlayer3D>(rows.at(i));
      if (!r.overlaps(screen)) {
        expect(p.playing, isFalse, reason: 'an off-screen row must not play');
      }
    }

    // Mid-drag every clip is stopped, even the ones on screen.
    final gesture = await tester.startGesture(tester.getCenter(list));
    await gesture.moveBy(const Offset(0, -140));
    await tester.pump();
    expect(playing().where((p) => p).length, 0, reason: 'nothing plays while the list is scrolling');
    await gesture.up();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();

    // ignore: avoid_print
    print('after scroll: built=${built().length} playing=${playing().where((p) => p).length}');
    expect(playing().where((p) => p).length, greaterThan(0), reason: 'clips resume when the list settles');
    for (var i = 0; i < rows.evaluate().length; i++) {
      final r = tester.getRect(rows.at(i));
      final p = tester.widget<ExercisePlayer3D>(rows.at(i));
      if (!r.overlaps(screen)) {
        expect(p.playing, isFalse, reason: 'a row scrolled off screen stops');
      }
    }

    // Scroll far enough that the list holds rows above the viewport in its
    // cache margin: those are built, and they must be still.
    await tester.drag(list, const Offset(0, -700));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    var above = 0;
    var below = 0;
    var shown = 0;
    for (var i = 0; i < rows.evaluate().length; i++) {
      final r = tester.getRect(rows.at(i));
      final p = tester.widget<ExercisePlayer3D>(rows.at(i));
      final onScreen = r.overlaps(screen);
      if (onScreen) shown++;
      if (r.bottom <= screen.top) above++;
      if (r.top >= screen.bottom) below++;
      if (!onScreen) expect(p.playing, isFalse, reason: 'a row outside the viewport must not play');
    }
    // ignore: avoid_print
    print('after a long drag: built=${built().length} onScreen=$shown above=$above below=$below playing=${playing().where((p) => p).length}');
    expect(above + below, greaterThan(0), reason: 'the list keeps rows built outside the viewport');
    expect(shown, greaterThan(0), reason: 'some rows are still on screen after the drag');

    // The row reveal schedules a timer per card; let the last frame's timers
    // run so the test does not end with them pending.
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  });
}
