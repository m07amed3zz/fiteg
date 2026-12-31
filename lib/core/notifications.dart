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
  static const String _channelId = 'fiteg_rest';

  Future<void> init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    try {
      final name = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(name));
    } catch (_) {
      // Fall back to the bundled default location.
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

  Future<void> cancelRest() async {
    try {
      await _plugin.cancel(_restId);
    } catch (_) {}
  }
}
