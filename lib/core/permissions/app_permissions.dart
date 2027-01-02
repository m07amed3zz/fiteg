import 'package:flutter/services.dart';

/// What the system currently grants this app, read from Android itself.
///
/// The switches in the app are a promise; these are the facts. HyperOS hides
/// several of them under different menus, so each one also has the system page
/// that grants it, opened from here.
class PermissionSnapshot {
  const PermissionSnapshot({
    this.notifications = false,
    this.exactAlarm = false,
    this.battery = false,
    this.activity = false,
    this.camera = false,
    this.available = true,
  });

  final bool notifications;
  final bool exactAlarm;
  final bool battery;
  final bool activity;
  final bool camera;

  /// False when there is no Android side to ask (tests, a desktop build).
  final bool available;

  /// Everything the app actually needs to keep its reminders alive.
  bool get allReady => available && notifications && exactAlarm && battery;
}

/// The bridge to MainActivity's `fiteg/permissions` channel.
class AppPermissions {
  AppPermissions._();

  static const MethodChannel _channel = MethodChannel('fiteg/permissions');

  static Future<PermissionSnapshot> status() async {
    try {
      final Map<String, dynamic>? raw = await _channel.invokeMapMethod<String, dynamic>('status');
      if (raw == null) return const PermissionSnapshot(available: false);
      return PermissionSnapshot(
        notifications: raw['notifications'] == true,
        exactAlarm: raw['exactAlarm'] == true,
        battery: raw['battery'] == true,
        activity: raw['activity'] == true,
        camera: raw['camera'] == true,
      );
    } on MissingPluginException {
      return const PermissionSnapshot(available: false);
    } catch (_) {
      return const PermissionSnapshot(available: false);
    }
  }

  /// Opens the system page for one permission: notifications, exact, battery,
  /// camera, activity, or app (the app's own page, where HyperOS keeps
  /// autostart).
  static Future<bool> open(String what) async {
    try {
      return await _channel.invokeMethod<bool>('open', <String, Object?>{'what': what}) ?? false;
    } catch (_) {
      return false;
    }
  }
}
