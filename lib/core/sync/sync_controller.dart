import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/google_auth.dart';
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
  });

  final bool signedIn;
  final bool busy;
  final DateTime? lastSync;
  final int days;
  final String? message;

  SyncStatus copyWith({
    bool? signedIn,
    bool? busy,
    DateTime? lastSync,
    int? days,
    String? message,
    bool clearMessage = false,
  }) =>
      SyncStatus(
        signedIn: signedIn ?? this.signedIn,
        busy: busy ?? this.busy,
        lastSync: lastSync ?? this.lastSync,
        days: days ?? this.days,
        message: clearMessage ? null : (message ?? this.message),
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

  Future<void> _restore() async {
    try {
      final dao = SyncDao(ref.read(appDatabaseProvider));
      final last = await dao.lastSync();
      final days = await dao.storedDays();
      if (last != null || days.isNotEmpty) {
        state = state.copyWith(lastSync: last, days: days.length);
      }
    } catch (_) {
      // A cold database is not an error worth showing.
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
      state = state.copyWith(signedIn: true);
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
      state = state.copyWith(signedIn: true);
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
  void _refreshProfile() {
    ref.invalidate(onboardingProvider);
    ref.invalidate(profileProvider);
    ref.invalidate(targetsProvider);
  }

  Future<void> signOut() async {
    await GoogleAuth.signOut();
    _service?.signOut();
    state = const SyncStatus();
  }

  /// Pushes a snapshot of the recent days, then pulls anything newer from the
  /// other device. Safe to call repeatedly.
  Future<void> syncNow({bool firstRun = false}) async {
    final SyncService? service = _service;
    if (service == null) {
      state = state.copyWith(message: 'سجّل الدخول الأول.');
      return;
    }
    state = state.copyWith(busy: true, clearMessage: true);
    try {
      final SyncDao dao = SyncDao(ref.read(appDatabaseProvider));
      final List<SyncDoc> docs = await dao.dayDocs();
      // The questionnaire answers and the body facts travel with the days, so
      // a new phone gets the profile back from the account, not from a form.
      // A profile that was never filled in is not his data, so it stays off
      // the account: the row on the account screen says it is unset instead.
      final SyncDoc? profile = await dao.profileDoc();
      final bool hasProfile = profile != null && profileWasSet(await ref.read(profileDaoProvider).load());
      await service.push([...docs, if (hasProfile) profile]);
      final DateTime? since = await dao.lastSync();
      final List<SyncDoc> pulled = await service.pull(since: since);
      final int kept = await dao.applyDayDocs(pulled);
      // A first sign-in on a phone that has nothing of its own does not swallow
      // the account's answers silently: they wait for his choice on the
      // first-run screen, so restoring, editing or skipping is his call.
      SyncDoc? fromAccount;
      for (final d in pulled) {
        if (d.entity == 'profile') {
          fromAccount = d;
          break;
        }
      }
      final bool thisPhoneIsEmpty = (await dao.profileDoc()) == null;
      if (firstRun && fromAccount != null && thisPhoneIsEmpty) {
        await dao.savePendingProfile(fromAccount);
        // The shell is watching for this: it is what puts the restore choice
        // in front of him instead of the questions.
        ref.invalidate(pendingProfileProvider);
      } else {
        final int profiles = await dao.applyProfileDocs(pulled);
        if (profiles > 0) _refreshProfile();
      }
      final DateTime now = DateTime.now();
      await dao.setLastSync(now);
      final days = await dao.storedDays();
      state = state.copyWith(
        busy: false,
        signedIn: true,
        lastSync: now,
        days: days.length,
        message: 'تم النسخ: ${docs.length} يوم، واستقبلنا $kept.',
      );
    } on SyncException catch (e) {
      state = state.copyWith(busy: false, message: 'تعذّرت المزامنة (${e.status ?? e.message}).');
    } catch (_) {
      state = state.copyWith(busy: false, message: 'تعذّرت المزامنة.');
    }
  }
}

final syncControllerProvider = NotifierProvider<SyncController, SyncStatus>(SyncController.new);
