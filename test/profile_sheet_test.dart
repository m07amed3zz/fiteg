import 'dart:io';

import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/profile_dao.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/models/models.dart';
import 'package:fiteg/core/providers.dart';
import 'package:fiteg/core/theme/app_theme.dart';
import 'package:fiteg/features/account/profile_sheet.dart';
import 'package:fiteg/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _loadFonts() async {
  final arabic = FontLoader('NotoSansArabic');
  for (final name in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    arabic.addFont(Future.value(ByteData.view(File('assets/fonts/NotoSansArabic-$name.ttf').readAsBytesSync().buffer)));
  }
  await arabic.load();
  final flutterRoot = Platform.environment['FLUTTER_ROOT'];
  if (flutterRoot == null) return;
  final roboto = FontLoader('Roboto');
  for (final name in ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf']) {
    final f = File('$flutterRoot/bin/cache/artifacts/material_fonts/$name');
    if (f.existsSync()) roboto.addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  }
  await roboto.load();
  final icons = FontLoader('MaterialIcons');
  final iconFile = File('$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (iconFile.existsSync()) {
    icons.addFont(Future.value(ByteData.view(iconFile.readAsBytesSync().buffer)));
    await icons.load();
  }
  final lucide = File('${Platform.environment['HOME']}/.pub-cache/hosted/pub.dev/lucide_icons_flutter-4.0.5/assets/lucide.ttf');
  if (lucide.existsSync()) {
    final loader = FontLoader('packages/lucide_icons_flutter/Lucide');
    loader.addFont(Future.value(ByteData.view(lucide.readAsBytesSync().buffer)));
    await loader.load();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  setUpAll(_loadFonts);

  testWidgets('profile sheet and date picker', (tester) async {
    final dir = await Directory.systemTemp.createTemp('fiteg_sheet');
    addTearDown(() => dir.delete(recursive: true));
    late AppDatabase db;
    late AppSettings settings;
    await tester.runAsync(() async {
      db = await AppDatabase.openWith(databaseFactoryFfi, path: '${dir.path}/p.db');
      settings = (await SettingsDao(db).load()).copyWith(themeMode: 'dark');
      await ProfileDao(db).save(Profile(gender: 'male', heightCm: 175, weightKg: 65, birthDate: DateTime(1992, 11, 1), activityLevel: 2, goal: 'bulk'));
      // An answer from the first-run questions, so the sheet has an injury to
      // show and to take off.
      await db.db.insert(
        'app_settings',
        {'key': 'onboarding', 'value': '{"injuries":["back"]}', 'updated_at': DateTime.now().millisecondsSinceEpoch},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final key = GlobalKey();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        initialSettingsProvider.overrideWithValue(settings),
      ],
      child: RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: const Locale('ar'),
          supportedLocales: L.supportedLocales,
          localizationsDelegates: L.localizationsDelegates,
          theme: AppTheme.dark(),
          home: const _Host(),
        ),
      ),
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    await tester.pump();
    await tester.tap(find.text('افتح'));
    await tester.pumpAndSettle();
    await expectLater(find.byKey(key), matchesGoldenFile('shots/sheet_profile.png'));

    await tester.tap(find.text('تاريخ الميلاد').last);
    await tester.pumpAndSettle();
    await expectLater(find.byKey(key), matchesGoldenFile('shots/sheet_picker.png'));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 200));
  });
}

class _Host extends ConsumerWidget {
  const _Host();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0B0D),
      body: Center(
        child: TextButton(
          onPressed: () => showProfileSheet(context, ref, const Profile(gender: 'male', heightCm: 175, weightKg: 65, birthDate: null, activityLevel: 2, goal: 'bulk')),
          child: const Text('افتح'),
        ),
      ),
    );
  }
}
