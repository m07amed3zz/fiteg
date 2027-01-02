import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Rest-timer notifications. The timer keeps running in the app, and this
/// schedules the system notification so it also fires with the screen locked
/// or the app in the background.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  static const int _restId = 1001;
  static const int _waterId = 1002;
  // A channel's importance is fixed when it is created and cannot be raised
  // afterwards, so a phone that already has the old quiet channels gets new
  // ids: these two are made at max importance the first time they are used.
  static const String _channelId = 'fiteg_rest_v2';
  static const String _waterChannelId = 'fiteg_water_v2';

  /// What the service asked the system to schedule, newest last. Tests read it
  /// to prove the decision (time, skipped-window) without a real phone.
  static final List<({String kind, DateTime when, String title})> scheduled = [];

  /// Set by tests: the decision logic still runs, the plugin call is skipped.
  static bool dryRun = false;

  Future<void> init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    try {
      final name = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(name));
    } catch (_) {
      // Fall back to the bundled default location.
    }
    if (dryRun) {
      _ready = true;
      return;
    }
    try {
      await _bootstrap();
    } catch (_) {
      // A phone (or a test harness) without the plugin still gets a working
      // app: the reminders are the only thing lost.
    }
    _ready = true;
  }

  Future<void> _bootstrap() async {
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings();
    await _plugin.initialize(const InitializationSettings(android: android, iOS: ios));

    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.createNotificationChannel(const AndroidNotificationChannel(
      _channelId,
      'Rest timer',
      description: 'Tells you when your rest is over',
      importance: Importance.max,
    ));
    await androidPlugin?.createNotificationChannel(const AndroidNotificationChannel(
      _waterChannelId,
      'Water reminder',
      description: 'The end-of-day nudge about water',
      importance: Importance.max,
    ));
    await androidPlugin?.requestNotificationsPermission();
    // Exact alarms are what make a 9 PM nudge arrive at 9 PM on a phone that
    // sleeps its apps; without the grant Android defers it into a batch. The
    // request opens the system switch for him.
    try {
      await androidPlugin?.requestExactAlarmsPermission();
    } catch (_) {
      // Older Android has no such switch and needs no grant.
    }
  }

  /// Whether the system will let this app fire at an exact minute. On Android
  /// 13+ this is a switch the user grants ("Alarms & reminders"); before that
  /// it is always true.
  Future<bool> canScheduleExact() async {
    await init();
    if (dryRun) return true;
    try {
      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      return await androidPlugin?.canScheduleExactNotifications() ?? false;
    } catch (_) {
      return false;
    }
  }

  /// The exact mode when the system allows it, the best-effort one when it
  /// does not: an inexact alarm that arrives is better than a refused exact one
  /// that never does.
  Future<AndroidScheduleMode> _mode() async {
    final bool exact = await canScheduleExact();
    return exact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle;
  }

  /// Schedules the rest-over alert. [quietFrom] and [quietTo] are minutes
  /// since midnight; when the alert would land inside the sleep window it is
  /// skipped instead of waking him up.
  Future<void> scheduleRestOver(
    int seconds, {
    required String title,
    required String body,
    int? quietFrom,
    int? quietTo,
  }) async {
    await init();
    if (quietFrom != null && quietTo != null && quietFrom != quietTo) {
      final when = tz.TZDateTime.now(tz.local).add(Duration(seconds: seconds));
      final minutes = when.hour * 60 + when.minute;
      final inside = quietFrom < quietTo
          ? minutes >= quietFrom && minutes < quietTo
          : minutes >= quietFrom || minutes < quietTo;
      if (inside) return;
    }
    await cancelRest();
    final when = tz.TZDateTime.now(tz.local).add(Duration(seconds: seconds));
    await _plugin.zonedSchedule(
      _restId,
      title,
      body,
      when,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          'Rest timer',
          channelDescription: 'Tells you when your rest is over',
          importance: Importance.high,
          priority: Priority.high,
          category: AndroidNotificationCategory.alarm,
        ),
        iOS: DarwinNotificationDetails(presentSound: true),
      ),
      androidScheduleMode: await _mode(),
    );
  }

  /// The end-of-day water nudge: one notification a day at [minutes] past
  /// midnight, and none when that time lands inside the sleep window.
  ///
  /// Returns the moment it was scheduled for, or null when it was skipped.
  Future<DateTime?> scheduleWaterDaily(
    int minutes, {
    required String title,
    required String body,
    int? quietFrom,
    int? quietTo,
    int id = _waterId,
  }) async {
    await init();
    if (quietFrom != null && quietTo != null && quietFrom != quietTo) {
      final inside = quietFrom < quietTo
          ? minutes >= quietFrom && minutes < quietTo
          : minutes >= quietFrom || minutes < quietTo;
      if (inside) {
        scheduled.add((kind: 'water-skipped', when: DateTime.now(), title: title));
        return null;
      }
    }
    final now = tz.TZDateTime.now(tz.local);
    var when = tz.TZDateTime(tz.local, now.year, now.month, now.day, minutes ~/ 60, minutes % 60);
    if (!when.isAfter(now)) when = when.add(const Duration(days: 1));
    scheduled.add((kind: 'water', when: when, title: title));
    if (dryRun) return when;
    await _plugin.zonedSchedule(
      id,
      title,
      body,
      when,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          _waterChannelId,
          'Water reminder',
          channelDescription: 'The end-of-day nudge about water',
          importance: Importance.max,
          priority: Priority.max,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: await _mode(),
      // Every day at the same time, until he turns it off.
      matchDateTimeComponents: DateTimeComponents.time,
    );
    return when;
  }

  /// Everything a person needs to know about whether a reminder can actually
  /// reach this phone, read from the system instead of guessed.
  Future<NotificationHealth> health() async {
    await init();
    if (dryRun) {
      return const NotificationHealth(
        notificationsAllowed: true,
        exactAllowed: true,
        scheduled: 0,
        timezone: 'dry-run',
        channelImportance: 'max',
      );
    }
    bool allowed = false;
    bool exact = false;
    String importance = 'unknown';
    int scheduledCount = 0;
    try {
      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      allowed = await androidPlugin?.areNotificationsEnabled() ?? false;
      exact = await androidPlugin?.canScheduleExactNotifications() ?? false;
      final channels = await androidPlugin?.getNotificationChannels() ?? const <AndroidNotificationChannel>[];
      for (final channel in channels) {
        if (channel.id == _waterChannelId) importance = channel.importance.name;
      }
      scheduledCount = (await _plugin.pendingNotificationRequests()).length;
    } catch (_) {
      // A phone that answers none of this is reported as it is.
    }
    return NotificationHealth(
      notificationsAllowed: allowed,
      exactAllowed: exact,
      scheduled: scheduledCount,
      timezone: tz.local.name,
      channelImportance: importance,
    );
  }

  /// Puts the day's water nudges back on the system's books. Called on every
  /// launch: a reboot, a system cleanup or an update can empty the schedule
  /// while the settings still read "on", and that is how a phone ends up with
  /// nine times ticked and no notification at all.
  Future<void> rescheduleWater(
    Iterable<int> minutes, {
    required String title,
    required String body,
    int? quietFrom,
    int? quietTo,
  }) async {
    await cancelWater();
    for (final int at in minutes) {
      await scheduleWaterDaily(
        at,
        id: _waterId + ((at ~/ 60) % 24),
        title: title,
        body: body,
        quietFrom: quietFrom,
        quietTo: quietTo,
      );
    }
  }

  /// Cancels the water nudges. Every hour he picked has its own id, so this
  /// clears the whole day's set unless one id is named.
  Future<void> cancelWater({int? id}) async {
    try {
      if (dryRun) return;
      if (id != null) {
        await _plugin.cancel(id);
        return;
      }
      for (var h = 0; h < 24; h++) {
        await _plugin.cancel(_waterId + h);
      }
    } catch (_) {}
  }

  Future<void> cancelRest() async {
    try {
      await _plugin.cancel(_restId);
    } catch (_) {}
  }
}


/// What the system says about this app's reminders.
class NotificationHealth {
  const NotificationHealth({
    required this.notificationsAllowed,
    required this.exactAllowed,
    required this.scheduled,
    required this.timezone,
    required this.channelImportance,
  });

  /// The app may post notifications at all (POST_NOTIFICATIONS granted).
  final bool notificationsAllowed;

  /// Alarms & reminders granted: without it every schedule is inexact and can
  /// be deferred for hours.
  final bool exactAllowed;

  /// How many reminders the system currently holds for this app.
  final int scheduled;

  /// The zone the times are worked out in. A wrong zone moves every reminder.
  final String timezone;

  /// The water channel's importance: max, high, default, low or none.
  final String channelImportance;

  bool get healthy =>
      notificationsAllowed && exactAllowed && scheduled > 0 && (channelImportance == 'max' || channelImportance == 'high');
}
