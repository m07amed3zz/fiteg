import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/google_auth.dart';
import '../profile/avatar.dart';
import '../db/dao/profile_dao.dart';
import '../providers.dart';
import 'sync_dao.dart';
import 'sync_service.dart';
import 'supabase_config.dart';

/// What the account screen shows about cloud backup.
class SyncStatus {
  const SyncStatus({
    this.signedIn = false,
    this.busy = false,
    this.lastSync,
    this.days = 0,
    this.message,
    this.email,
    this.choice,
  });

  final bool signedIn;
  final bool busy;
  final DateTime? lastSync;
  final int days;
  final String? message;
  /// The account this phone is linked to, restored from storage on start.
  final String? email;

  /// Set when the account and this phone hold different fixed facts: both
  /// sides, so the account screen can show the account's numbers beside the
  /// phone's and let him pick instead of deciding for him.
  final Map<String, Object?>? choice;

  SyncStatus copyWith({
    bool? signedIn,
    bool? busy,
    DateTime? lastSync,
    int? days,
    String? message,
    String? email,
    Map<String, Object?>? choice,
    bool clearMessage = false,
    bool clearChoice = false,
  }) =>
      SyncStatus(
        signedIn: signedIn ?? this.signedIn,
        busy: busy ?? this.busy,
        lastSync: lastSync ?? this.lastSync,
        days: days ?? this.days,
        message: clearMessage ? null : (message ?? this.message),
        email: email ?? this.email,
        choice: clearChoice ? null : (choice ?? this.choice),
      );
}

/// Signs in with Google, exchanges the ID token for a Supabase session, then
/// backs up a snapshot of every day that has something on it.
///
/// Nothing here runs on its own: the app stays fully offline until the user
/// asks for a backup, and every failure leaves the local data untouched.
class SyncController extends Notifier<SyncStatus> {
  SyncService? _service;

  @override
  SyncStatus build() {
    // Restore what we know without touching the network.
    _restore();
    return const SyncStatus();
  }

  static const String kAccessToken = 'sync_access_token';
  static const String kRefreshToken = 'sync_refresh_token';
  static const String kExpiresAt = 'sync_expires_at';
  static const String kUserId = 'sync_user_id';
  static const String kEmail = 'sync_email';

  Future<void> _restore() async {
    try {
      final dao = SyncDao(ref.read(appDatabaseProvider));
      final last = await dao.lastSync();
      final days = await dao.storedDays();
      final choice = await dao.loadProfileChoice();
      if (last != null || days.isNotEmpty || choice != null) {
        state = state.copyWith(lastSync: last, days: days.length, choice: choice);
      }
    } catch (_) {
      // A cold database is not an error worth showing.
    }
    // The session belongs to the account, not to the run of the app: read it
    // back so a restart does not look like a sign-out, and so the days keep
    // backing up without asking Google again.
    try {
      final settings = ref.read(settingsDaoProvider);
      final access = await settings.get(kAccessToken);
      if (access == null || access.isEmpty) return;
      final service = SyncService();
      final stored = <String, String>{'access_token': access};
      const storedKeys = <String, String>{
        kRefreshToken: 'refresh_token',
        kExpiresAt: 'expires_at',
        kUserId: 'user_id',
        kEmail: 'email',
      };
      for (final entry in storedKeys.entries) {
        final value = await settings.get(entry.key);
        if (value != null && value.isNotEmpty) stored[entry.value] = value;
      }
      service.adopt(stored);
      if (service.isExpired) {
        final ok = await service.refresh();
        if (!ok) {
          await _clearSession();
          return;
        }
        await _saveSession(service);
      }
      _service = service;
      state = state.copyWith(signedIn: true, email: service.email);
    } catch (_) {
      // A stored session that cannot be used is simply not shown.
    }
  }

  Future<void> _saveSession(SyncService service) async {
    final settings = ref.read(settingsDaoProvider);
    final session = service.session;
    for (final entry in session.entries) {
      final key = switch (entry.key) {
        'access_token' => kAccessToken,
        'refresh_token' => kRefreshToken,
        'expires_at' => kExpiresAt,
        'user_id' => kUserId,
        'email' => kEmail,
        _ => null,
      };
      if (key != null) await settings.save(key, entry.value);
    }
  }

  Future<void> _clearSession() async {
    final settings = ref.read(settingsDaoProvider);
    for (final key in <String>[kAccessToken, kRefreshToken, kExpiresAt, kUserId, kEmail]) {
      await settings.save(key, '');
    }
  }

  bool get configured => supabaseConfigured;

  /// Signs in and immediately backs up, so the button the user pressed has a
  /// visible result rather than a promise.
  Future<void> signInAndSync() async {
    if (!configured) {
      state = state.copyWith(message: 'المزامنة غير مهيّأة على هذا الإصدار.');
      return;
    }
    state = state.copyWith(busy: true, clearMessage: true);
    try {
      final GoogleAccount account = await GoogleAuth.signIn();
      final SyncService service = SyncService();
      await service.signInWithGoogleIdToken(account.idToken);
      _service = service;
      await _saveSession(service);
      state = state.copyWith(signedIn: true, email: service.email ?? account.email);
      await syncNow();
    } on GoogleAuthUnavailable {
      state = state.copyWith(busy: false, message: 'تسجيل الدخول بجوجل متاح على أندرويد فقط.');
    } on GoogleAuthFailure catch (e) {
      state = state.copyWith(
        busy: false,
        message: e.code == 'canceled' ? null : 'تعذّر تسجيل الدخول (${e.code}).',
      );
    } on SyncException catch (e) {
      state = state.copyWith(busy: false, message: 'تعذّر الاتصال بالسحابة (${e.status ?? e.message}).');
    }
  }

  /// Same as [signInAndSync] but with a token the caller already obtained, so
  /// the account screen does not ask Google twice. Returns true only when the
  /// cloud accepted the token: the caller must not treat a refused session as
  /// a signed-in phone.
  Future<bool> startWithToken(String idToken) async {
    if (!configured) {
      state = state.copyWith(message: 'المزامنة غير مهيّأة على هذا الإصدار.');
      return false;
    }
    state = state.copyWith(busy: true, clearMessage: true);
    try {
      final SyncService service = SyncService();
      await service.signInWithGoogleIdToken(idToken);
      _service = service;
      await _saveSession(service);
      state = state.copyWith(signedIn: true, email: service.email);
      await syncNow(firstRun: true);
      return true;
    } on SyncException catch (e) {
      state = state.copyWith(busy: false, message: 'تعذّر الاتصال بالسحابة (${e.status ?? e.message}).');
      return false;
    } catch (_) {
      state = state.copyWith(busy: false, message: 'تعذّرت المزامنة.');
      return false;
    }
  }

  /// Pulls every backed-up day from the cloud and merges it into this device.
  /// Used after a reinstall or on a second phone, where the local database is
  /// behind the cloud and a normal sync would skip the older days.
  Future<void> restoreNow() async {
    final SyncService? service = _service;
    if (service == null) {
      state = state.copyWith(message: 'سجّل الدخول الأول.');
      return;
    }
    state = state.copyWith(busy: true, clearMessage: true);
    try {
      final SyncDao dao = SyncDao(ref.read(appDatabaseProvider));
      final List<SyncDoc> pulled = await service.pull();
      final int kept = await dao.applyDayDocs(pulled);
      final int profiles = await dao.applyProfileDocs(pulled);
      if (profiles > 0) _refreshProfile();
      final DateTime now = DateTime.now();
      await dao.setLastSync(now);
      final days = await dao.storedDays();
      state = state.copyWith(
        busy: false,
        signedIn: true,
        lastSync: now,
        days: days.length,
        message: 'تمت الاستعادة: $kept يوم من السحابة.',
      );
    } on SyncException catch (e) {
      state = state.copyWith(busy: false, message: 'تعذّرت الاستعادة (${e.status ?? e.message}).');
    } catch (_) {
      state = state.copyWith(busy: false, message: 'تعذّرت الاستعادة.');
    }
  }

  /// A restored profile changes what the shell shows and what it asks: the
  /// questionnaire answers decide whether the questions appear at all, and the
  /// profile card reads the body facts.
  /// Settings that came from the account change what the app shows and when
  /// the reminders fire, so both are re-read.
  void _refreshSettings() {
    ref.invalidate(settingsProvider);
    ref.invalidate(notifPrefsProvider);
  }

  void _refreshProfile() {
    ref.invalidate(onboardingProvider);
    ref.invalidate(profileProvider);
    ref.invalidate(targetsProvider);
  }

  Future<void> signOut() async {
    await GoogleAuth.signOut();
    _service?.signOut();
    await _clearSession();
    state = const SyncStatus();
  }

  /// Pulls the account first, merges it into this phone, then sends what this
  /// phone has.
  ///
  /// The order is the whole point. Pushing first is what let a phone that typed
  /// its height and weight into the questions before signing in overwrite the
  /// account with them: the local row was stamped "now", so it beat the
  /// account's copy and the pull that followed had nothing left to apply. Now
  /// the account is read first, its fixed facts are what this phone shows, and
  /// only then does anything go up.
  Future<void> syncNow({bool firstRun = false, bool keepLocalProfile = false}) async {
    final SyncService? service = _service;
    if (service == null) {
      state = state.copyWith(message: 'سجّل الدخول الأول.');
      return;
    }
    state = state.copyWith(busy: true, clearMessage: true);
    try {
      final SyncDao dao = SyncDao(ref.read(appDatabaseProvider));
      final ProfileDao profiles = ref.read(profileDaoProvider);

      // 1. The account.
      final DateTime? since = firstRun ? null : await dao.lastSync();
      final List<SyncDoc> pulled = await service.pull(since: since);
      // Days merge by date: the larger count on either side wins, nothing is
      // deleted, and a day that exists on both does not double.
      final int kept = await dao.applyDayDocs(pulled);

      SyncDoc? cloudProfile;
      for (final SyncDoc d in pulled) {
        if (d.entity == 'profile') {
          cloudProfile = d;
          break;
        }
      }

      final Profile before = await profiles.load();
      final bool phoneHasProfile = profileWasSet(before);
      Map<String, Object?>? choice;

      if (cloudProfile != null && !keepLocalProfile) {
        final bool differs = phoneHasProfile && SyncDao.profileDiffers(cloudProfile, before);
        // The account's fixed facts win, always, and they land on the phone
        // before anything of this phone's goes up: a value he typed into the
        // questions before signing in never replaces a value the account
        // already holds, and a new phone gets his real numbers back instead of
        // asking for them again.
        await dao.applyProfileDocs(<SyncDoc>[cloudProfile], cloudWins: true);
        // The account's answers are on the phone now, so the first-run
        // "restore or ask?" step has nothing left to ask.
        await dao.clearPendingProfile();
        _refreshProfile();
        if (differs) {
          final Map<String, Object?> cloud = SyncDao.fixedFromDoc(cloudProfile);
          final Map<String, Object?> local = SyncDao.fixedFromProfile(before);
          await dao.saveProfileChoice(cloud: cloud, local: local);
          choice = <String, Object?>{'cloud': cloud, 'local': local};
        } else {
          await dao.clearProfileChoice();
        }
      }

      // His switches and reminder times travel the same way: the account's
      // copy is what a new phone comes back to, so the water times, the sleep
      // window and the rest alert are there without setting them again.
      final int settingsKept = await dao.applySettingsDocs(pulled, cloudWins: firstRun);
      if (settingsKept > 0) _refreshSettings();
      // His picture, if the account has one he has not got here.
      final int photoKept = await dao.applyPhotoDocs(pulled, cloudWins: firstRun);
      if (photoKept > 0) ref.invalidate(avatarProvider);

      // The rows behind the totals: meals, sessions with their sets, water,
      // weigh-ins, measurements.
      final int rowsKept = await dao.applyRowDocs(pulled);

      // 2. This phone's own work, now that it agrees with the account.
      final List<SyncDoc> docs = await dao.dayDocs();
      final List<SyncDoc> rows = await dao.rowDocs(since: firstRun ? null : since);
      final SyncDoc? profile = await dao.profileDoc();
      final SyncDoc? settings = await dao.settingsDoc();
      final SyncDoc? photo = await dao.photoDoc();
      final bool hasProfile = profile != null && profileWasSet(await profiles.load());
      await service.push(<SyncDoc>[
        ...docs,
        ...rows,
        if (hasProfile) profile,
        if (settings != null) settings,
        if (photo != null) photo,
      ]);

      final DateTime now = DateTime.now();
      await dao.setLastSync(now);
      final List<Map<String, Object?>> days = await dao.storedDays();
      state = state.copyWith(
        busy: false,
        signedIn: true,
        lastSync: now,
        days: days.length,
        choice: choice,
        clearChoice: choice == null,
        message: choice != null
            ? 'حمّلنا بيانات حسابك. فيه فرق في بياناتك الثابتة — اختار من كارت الحساب.'
            : 'تم النسخ: ${docs.length} يوم و${rows.length} صف، واستقبلنا $kept و$rowsKept.',
      );
    } on SyncException catch (e) {
      state = state.copyWith(busy: false, message: 'تعذّرت المزامنة (${e.status ?? e.message}).');
    } catch (_) {
      state = state.copyWith(busy: false, message: 'تعذّرت المزامنة.');
    }
  }

  /// His answer to the card: the account's numbers, or the phone's. Choosing
  /// the phone sends them up, so the two sides agree from then on.
  Future<void> resolveProfileChoice({required bool useCloud}) async {
    final SyncDao dao = SyncDao(ref.read(appDatabaseProvider));
    final Map<String, Object?>? saved = await dao.loadProfileChoice();
    if (saved == null) {
      state = state.copyWith(clearChoice: true);
      return;
    }
    if (useCloud) {
      await dao.clearProfileChoice();
      state = state.copyWith(clearChoice: true, message: 'بنستخدم بيانات حسابك.');
      return;
    }
    final Map<String, Object?> local = Map<String, Object?>.from(saved['local'] as Map);
    final String? birth = local['birth_date'] as String?;
    final Profile profile = Profile(
      displayName: (local['display_name'] as String?) ?? '',
      birthDate: birth == null ? null : DateTime.tryParse(birth),
      gender: (local['gender'] as String?) ?? 'male',
      heightCm: (local['height_cm'] as num?)?.toDouble(),
      weightKg: (local['weight_kg'] as num?)?.toDouble(),
      targetWeightKg: (local['target_weight_kg'] as num?)?.toDouble(),
      activityLevel: (local['activity_level'] as num?)?.toInt() ?? 2,
      goal: (local['goal'] as String?) ?? 'bulk',
    );
    await ref.read(profileDaoProvider).save(profile);
    await dao.clearProfileChoice();
    _refreshProfile();
    state = state.copyWith(clearChoice: true, message: 'بنستخدم بيانات الجهاز، وبنرفعها لحسابك.');
    await syncNow(keepLocalProfile: true);
  }
}

final syncControllerProvider = NotifierProvider<SyncController, SyncStatus>(SyncController.new);
