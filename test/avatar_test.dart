// The profile picture is the app's own: the mark, or the one he picked. Nothing
// is read from his Google account.
//
//   flutter test test/avatar_test.dart
import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/profile/avatar.dart';
import 'package:fiteg/core/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// A 1x1 transparent PNG: enough to prove a picture is drawn.
const String _pixel =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late AppDatabase db;
  late SettingsDao settings;

  setUp(() async {
    db = await AppDatabase.openWith(databaseFactoryFfi);
    settings = SettingsDao(db);
  });

  tearDown(() async => db.close());

  Future<void> pumpAvatar(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: const MaterialApp(home: Scaffold(body: Center(child: ProfileAvatar(size: 56)))),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  testWidgets('the mark when he has not put a picture', (tester) async {
    await pumpAvatar(tester);
    expect(find.byIcon(Icons.person_rounded), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  }, timeout: const Timeout(Duration(minutes: 2)));

  testWidgets('his own picture is the one shown', (tester) async {
    await settings.save(kProfilePhotoB64, _pixel);
    await pumpAvatar(tester);
    final Image image = tester.widget<Image>(find.byType(Image));
    expect(image.image, isA<MemoryImage>());
    expect(find.byIcon(Icons.person_rounded), findsNothing);
  }, timeout: const Timeout(Duration(minutes: 2)));

  testWidgets('removing it brings the mark back', (tester) async {
    await settings.save(kProfilePhotoB64, _pixel);
    await settings.save(kProfilePhotoB64, '');
    await pumpAvatar(tester);
    expect(find.byIcon(Icons.person_rounded), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  }, timeout: const Timeout(Duration(minutes: 2)));
}
