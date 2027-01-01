// The exercise list holds every exercise, so its rows must stay light: each row
// is one still frame of the model, and the list never builds a player or decodes
// a frame sequence. The animation lives on the exercise screen.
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
}
