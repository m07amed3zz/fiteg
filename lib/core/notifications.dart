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
  static const String _channelId = 'fiteg_rest';
  static const String _waterChannelId = 'fiteg_water';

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
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings();
    await _plugin.initialize(const InitializationSettings(android: android, iOS: ios));

    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.createNotificationChannel(const AndroidNotificationChannel(
      _channelId,
      'Rest timer',
      description: 'Tells you when your rest is over',
      importance: Importance.high,
    ));
    await androidPlugin?.createNotificationChannel(const AndroidNotificationChannel(
      _waterChannelId,
      'Water reminder',
      description: 'The end-of-day nudge about water',
      importance: Importance.defaultImportance,
    ));
    await androidPlugin?.requestNotificationsPermission();
    _ready = true;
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
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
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
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      // Every day at the same time, until he turns it off.
      matchDateTimeComponents: DateTimeComponents.time,
    );
    return when;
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
