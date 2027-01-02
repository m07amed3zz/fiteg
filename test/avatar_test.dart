// The profile picture's order: the one he chose, then the one on his Google
// account, then the mark.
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

  testWidgets('the mark when there is no picture anywhere', (tester) async {
    await pumpAvatar(tester);
    expect(find.byIcon(Icons.person_rounded), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  }, timeout: const Timeout(Duration(minutes: 2)));

  testWidgets('the Google picture when he has not chosen one', (tester) async {
    await settings.save(kGooglePhotoUrl, 'https://example.com/me.png');
    await pumpAvatar(tester);
    final Image image = tester.widget<Image>(find.byType(Image));
    expect(image.image, isA<NetworkImage>());
  }, timeout: const Timeout(Duration(minutes: 2)));

  testWidgets('his own picture beats the Google one', (tester) async {
    await settings.save(kGooglePhotoUrl, 'https://example.com/me.png');
    await settings.save(kProfilePhotoB64, _pixel);
    await pumpAvatar(tester);
    final Image image = tester.widget<Image>(find.byType(Image));
    expect(image.image, isA<MemoryImage>(), reason: 'what he picked is the one shown');
    expect(find.byIcon(Icons.person_rounded), findsNothing);
  }, timeout: const Timeout(Duration(minutes: 2)));

  testWidgets('removing it falls back to the Google picture', (tester) async {
    await settings.save(kGooglePhotoUrl, 'https://example.com/me.png');
    await settings.save(kProfilePhotoB64, _pixel);
    await settings.save(kProfilePhotoB64, '');
    await pumpAvatar(tester);
    final Image image = tester.widget<Image>(find.byType(Image));
    expect(image.image, isA<NetworkImage>());
  }, timeout: const Timeout(Duration(minutes: 2)));
}
