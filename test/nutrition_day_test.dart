// The day switcher must move one day back per tap on the right chevron (RTL)
// and never forward past today.
import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/motion_flag.dart';
import 'package:fiteg/core/providers.dart';
import 'package:fiteg/core/theme/app_theme.dart';
import 'package:fiteg/features/common/app_background.dart';
import 'package:fiteg/features/nutrition/nutrition_screen.dart';
import 'package:fiteg/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  testWidgets('day switcher goes back one day and stops at today', (tester) async {
    MotionFlag.freeze = true;
    addTearDown(() => MotionFlag.freeze = false);
    late AppDatabase db;
    await tester.runAsync(() async {
      db = await AppDatabase.openWith(databaseFactoryFfi);
      await SettingsDao(db).load();
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
      child: MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: L.supportedLocales,
        localizationsDelegates: L.localizationsDelegates,
        theme: AppTheme.light(),
        home: const AppBackground(child: NutritionScreen()),
      ),
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump();

    String label() => tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data ?? '')
        .firstWhere((d) => d.contains('ديسمبر'));

    final today = label();
    expect(today.startsWith('اليوم'), isTrue);

    // right chevron = previous day in RTL
    await tester.tap(find.byIcon(LucideIcons.chevronRight).first);
    await tester.pump();
    final past = label();
    expect(past.startsWith('اليوم'), isFalse);
    expect(past, isNot(today));

    // left chevron = next day, back to today
    IconButton forward() => tester.widget<IconButton>(find.byType(IconButton).last);
    expect(forward().onPressed, isNotNull);
    forward().onPressed!();
    await tester.pump();
    expect(label(), today);

    // and it stops at today: no way forward past today
    expect(forward().onPressed, isNull);
  });
}
