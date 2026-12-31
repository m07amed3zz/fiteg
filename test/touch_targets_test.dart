// Measures what the reviewer can only estimate from a picture: the real
// painted size of the filter pills, on the layout the device uses.
import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/motion_flag.dart';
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

  testWidgets('filter pills are at least 48dp tall', (tester) async {
    MotionFlag.freeze = true;
    addTearDown(() => MotionFlag.freeze = false);
    late AppDatabase db;
    await tester.runAsync(() async {
      db = await AppDatabase.openWith(databaseFactoryFfi);
      await SettingsDao(db).load();
    });
    tester.view.physicalSize = const Size(1080, 3600);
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
        theme: AppTheme.light(),
        home: const AppBackground(child: ExerciseListScreen()),
      ),
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump();

    final pills = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_FilterPill');
    expect(pills, findsWidgets);
    for (final e in pills.evaluate().take(4)) {
      final size = tester.getSize(find.byWidget(e.widget));
      // ignore: avoid_print
      print('pill ${size.width} x ${size.height}');
      expect(size.height, greaterThanOrEqualTo(48));
    }
  });
}
