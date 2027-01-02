// The first sign-in rule: the account is the source of the fixed facts.
//
// A phone that typed its height and weight into the questions before signing
// in used to push them over the account, because the sync pushed before it
// pulled and the local row was stamped "now". These are the two scenarios he
// reported, run against a fake cloud:
//
//   an empty phone + an account with data  -> the phone ends up with the account's
//   a phone with its own numbers + an account with different ones -> the account wins,
//   and he is asked instead of the app choosing.
//
//   flutter test test/sync_first_sign_in_test.dart
import 'dart:convert';

import 'package:fiteg/core/db/app_database.dart';
import 'package:fiteg/core/db/dao/profile_dao.dart';
import 'package:fiteg/core/db/dao/settings_dao.dart';
import 'package:fiteg/core/models/models.dart';
import 'package:fiteg/core/profile/avatar.dart';
import 'package:fiteg/core/providers.dart';
import 'package:fiteg/core/sync/sync_controller.dart';
import 'package:fiteg/core/sync/sync_dao.dart';
import 'package:fiteg/core/sync/sync_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// A Supabase-shaped cloud that lives in memory: the same endpoints the real
/// service calls, so the sync code runs unmodified.
class FakeCloud {
  final Map<String, Map<String, dynamic>> rows = <String, Map<String, dynamic>>{};

  void put(SyncDoc doc) {
    rows['${doc.entity}:${doc.id}'] = <String, dynamic>{
      ...doc.toRow(),
      'user_id': 'user-1',
    };
  }

  Map<String, dynamic>? doc(String entity, String id) => rows['$entity:$id'];

  http.Client client() => MockClient((http.Request request) async {
        final String path = request.url.path;
        if (path.endsWith('/auth/v1/token')) {
          return http.Response(
            jsonEncode(<String, Object?>{
              'access_token': 'access-1',
              'refresh_token': 'refresh-1',
              'expires_in': 3600,
              'user': <String, Object?>{'id': 'user-1', 'email': 'az0arap@gmail.com'},
            }),
            200,
          );
        }
        if (path.endsWith('/rest/v1/docs') && request.method == 'GET') {
          final List<Map<String, dynamic>> list = rows.values.toList()
            ..sort((a, b) => (a['updated_at'] as String).compareTo(b['updated_at'] as String));
          return http.Response(jsonEncode(list), 200);
        }
        if (path.endsWith('/rest/v1/docs') && request.method == 'POST') {
          final List<dynamic> body = jsonDecode(request.body) as List<dynamic>;
          for (final dynamic raw in body) {
            final Map<String, dynamic> row = Map<String, dynamic>.from(raw as Map);
            rows['${row['entity']}:${row['id']}'] = row;
          }
          return http.Response('', 201);
        }
        if (path.contains('/rest/v1/rpc/')) return http.Response('{}', 200);
        return http.Response('not found', 404);
      });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late AppDatabase db;
  late FakeCloud cloud;

  setUp(() async {
    db = await AppDatabase.openWith(databaseFactoryFfi);
    cloud = FakeCloud();
    syncClientFactory = cloud.client;
  });

  tearDown(() async {
    syncClientFactory = http.Client.new;
    await db.close();
  });

  ProviderContainer makeContainer() => ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
      );

  SyncDoc accountProfile({
    double height = 178,
    double weight = 82,
    String birth = '1992-11-01',
    int activity = 3,
    String goal = 'bulk',
    Duration age = const Duration(hours: 3),
  }) =>
      SyncDoc(
        entity: 'profile',
        id: 'me',
        data: <String, dynamic>{
          'display_name': 'محمد',
          'birth_date': birth,
          'gender': 'male',
          'height_cm': height,
          'weight_kg': weight,
          'target_weight_kg': 86.0,
          'activity_level': activity,
          'goal': goal,
          'onboarding': <String, dynamic>{'heightCm': height, 'weightKg': weight, 'completed': true},
        },
        updatedAt: DateTime.now().subtract(age),
      );

  test('an empty phone ends up with the account\'s fixed facts', () async {
    cloud.put(accountProfile());
    final ProviderContainer container = makeContainer();
    final bool ok = await container.read(syncControllerProvider.notifier).startWithToken('id-token');
    expect(ok, isTrue, reason: 'the cloud accepted the token');
    expect(container.read(syncControllerProvider).message ?? '', startsWith('تم النسخ'),
        reason: 'the sync must finish, not fail: ${container.read(syncControllerProvider).message}');

    final Profile p = await ProfileDao(db).load();
    expect(p.heightCm, 178, reason: 'height comes from the account');
    expect(p.weightKg, 82, reason: 'weight comes from the account');
    expect(p.birthDate?.year, 1992, reason: 'birth date comes from the account');
    expect(p.goal, 'bulk');
    expect(container.read(syncControllerProvider).choice, isNull, reason: 'nothing on this phone to choose between');
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('a phone that typed its own numbers does not overwrite the account', () async {
    // What he did: the questions were filled in on the device first.
    await ProfileDao(db).save(const Profile(
      birthDate: null,
      heightCm: 175,
      weightKg: 70,
      activityLevel: 2,
      goal: 'cut',
    ));
    cloud.put(accountProfile());

    final ProviderContainer container = makeContainer();
    final bool ok = await container.read(syncControllerProvider.notifier).startWithToken('id-token');
    expect(ok, isTrue);
    expect(container.read(syncControllerProvider).message ?? '', startsWith('تم النسخ'),
        reason: 'the sync must finish, not fail: ${container.read(syncControllerProvider).message}');

    final Profile p = await ProfileDao(db).load();
    expect(p.heightCm, 178, reason: 'the account wins over the number typed on the phone');
    expect(p.weightKg, 82);
    expect(p.goal, 'bulk');

    final Map<String, dynamic>? remote = cloud.doc('profile', 'me');
    expect((remote!['data'] as Map)['height_cm'], 178, reason: 'the account was never overwritten by the phone');
    expect((remote['data'] as Map)['weight_kg'], 82);

    final Map<String, Object?>? choice = container.read(syncControllerProvider).choice;
    expect(choice, isNotNull, reason: 'two different sets of numbers: he is asked, not decided for');
    expect((choice!['cloud'] as Map)['height_cm'], 178);
    expect((choice['local'] as Map)['height_cm'], 175);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('the account\'s switches and reminder times come back on a new phone', () async {
    cloud.put(SyncDoc(
      entity: 'settings',
      id: 'me',
      data: <String, dynamic>{
        'notif_rest': '1',
        'water_reminder': '1',
        'notif_quiet': '1',
        'notif_quiet_from': '1380',
        'notif_quiet_to': '420',
        'notif_water_times': '540,780,1320',
        'locale': 'ar',
      },
      updatedAt: DateTime.now().subtract(const Duration(hours: 2)),
    ));
    final ProviderContainer container = makeContainer();
    await container.read(syncControllerProvider.notifier).startWithToken('id-token');

    final SettingsDao settings = SettingsDao(db);
    expect(await settings.get('notif_water_times'), '540,780,1320', reason: 'the nine times he picked are back');
    expect(await settings.get('notif_quiet'), '1');
    expect(await settings.get('notif_quiet_from'), '1380');
    expect(await settings.get('water_reminder'), '1');
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('a picture he removed stays removed on the next phone', () async {
    // He took his picture off: the account holds an empty photo, not the old
    // one, so signing in on a new phone does not bring it back.
    cloud.put(SyncDoc(
      entity: 'photo',
      id: 'me',
      data: <String, dynamic>{'b64': ''},
      updatedAt: DateTime.now().subtract(const Duration(minutes: 5)),
      deleted: true,
    ));
    await SettingsDao(db).save(kProfilePhotoB64, 'AAAA');
    final ProviderContainer container = makeContainer();
    await container.read(syncControllerProvider.notifier).startWithToken('id-token');
    expect(await SettingsDao(db).get(kProfilePhotoB64), '', reason: 'the removal travelled with the account');
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('a day that exists on both sides merges without doubling or deleting', () async {
    final String today = SyncDao.dateKey(DateTime.now());
    await db.db.insert('water_logs', <String, Object?>{
      'date_key': today,
      'amount_ml': 500.0,
      'updated_at': DateTime.now().millisecondsSinceEpoch,
    });
    cloud.put(SyncDoc(
      entity: 'day',
      id: today,
      data: <String, dynamic>{
        'date': today,
        'kcal': 1800,
        'protein': 120,
        'carbs': 200,
        'fat': 60,
        'meals': 3,
        'water_ml': 750,
        'workouts': 1,
        'sets': 12,
        'reps': 120,
        'volume_kg': 4200,
        'weight_kg': 82.0,
      },
      updatedAt: DateTime.now().subtract(const Duration(hours: 2)),
    ));

    final ProviderContainer container = makeContainer();
    await container.read(syncControllerProvider.notifier).startWithToken('id-token');

    final List<Map<String, Object?>> after = await SyncDao(db).storedDays();
    final Map<String, Object?> day = after.firstWhere((Map<String, Object?> d) => d['date'] == today);
    expect(day['water_ml'], 750, reason: 'the larger count wins: 750, not 1250 and not 500');
    expect(day['kcal'], 1800, reason: 'a number only the account had is kept');
    expect(day['meals'], 3);

    // And a second sync does not double it either.
    await container.read(syncControllerProvider.notifier).syncNow();
    final List<Map<String, Object?>> again = await SyncDao(db).storedDays();
    final Map<String, Object?> dayAgain = again.firstWhere((Map<String, Object?> d) => d['date'] == today);
    expect(dayAgain['water_ml'], 750);
    expect(dayAgain['kcal'], 1800);
  }, timeout: const Timeout(Duration(minutes: 2)));
}
