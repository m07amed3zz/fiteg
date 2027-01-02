import 'package:health/health.dart';
import 'package:pedometer/pedometer.dart';

import '../db/dao/activity_dao.dart';
import '../db/dao/settings_dao.dart';
import '../db/dao/sleep_dao.dart';

/// Reads steps and sleep from Health Connect, and falls back to the phone's own
/// step counter when Health Connect is not there.
///
/// Everything here is optional: a phone with neither still opens the app, the
/// pages show what the local tables hold, and a night can always be typed in by
/// hand. Nothing throws out of this class; a failure reports zero and the UI
/// stays where it was.
class HealthService {
  HealthService({required ActivityDao activity, required SleepDao sleep, required SettingsDao settings})
      : _activity = activity,
        _sleep = sleep,
        _settings = settings;

  final ActivityDao _activity;
  final SleepDao _sleep;
  final SettingsDao _settings;
  Health? _health;

  Health get _api => _health ??= Health();

  static const List<HealthDataType> _types = <HealthDataType>[
    HealthDataType.STEPS,
    HealthDataType.SLEEP_SESSION,
    HealthDataType.SLEEP_DEEP,
    HealthDataType.SLEEP_LIGHT,
    HealthDataType.SLEEP_REM,
    HealthDataType.SLEEP_AWAKE,
  ];

  bool _configured = false;

  /// The plugin wants to be configured once before anything else. It is done
  /// lazily and quietly: a phone without Health Connect answers "no" instead of
  /// throwing.
  Future<Health> _ready() async {
    final Health api = _api;
    if (!_configured) {
      try {
        await api.configure();
      } catch (_) {
        // Older builds of the plugin do not need it.
      }
      _configured = true;
    }
    return api;
  }

  /// Whether Google Health Connect is on this phone at all.
  Future<bool> healthConnectAvailable() async {
    try {
      return await (await _ready()).isHealthConnectAvailable();
    } catch (_) {
      return false;
    }
  }

  /// Whether the steps and sleep reads are granted. Null means "cannot tell":
  /// no Health Connect, or a phone that will not answer.
  Future<bool?> hasAccess() async {
    try {
      final Health api = await _ready();
      if (!await api.isHealthConnectAvailable()) return null;
      return await api.hasPermissions(_types);
    } catch (_) {
      return null;
    }
  }

  /// Sends him to the store when Health Connect is missing on Android 13 and
  /// below.
  Future<void> installHealthConnect() async {
    try {
      await (await _ready()).installHealthConnect();
    } catch (_) {}
  }

  /// Asks for permission. False means Health Connect is missing or the user
  /// said no, which is a normal state, not an error.
  Future<bool> connect() async {
    try {
      final bool granted = await _api.requestAuthorization(_types);
      return granted;
    } catch (_) {
      return false;
    }
  }

  /// Pulls the last [days] days of steps and sleep into the local tables.
  /// Returns how many rows were written.
  Future<int> syncRecent({int days = 7}) async {
    var written = 0;
    try {
      final now = DateTime.now();
      final start = DateTime(now.year, now.month, now.day).subtract(Duration(days: days - 1));
      final points = await _api.getHealthDataFromTypes(
        startTime: start,
        endTime: now,
        types: <HealthDataType>[HealthDataType.STEPS],
      );
      final Map<String, int> stepsByDay = <String, int>{};
      for (final p in points) {
        final int steps = _numeric(p.value).round();
        if (steps <= 0) continue;
        final key = ActivityDao.keyFor(DateTime(p.dateFrom.year, p.dateFrom.month, p.dateFrom.day));
        stepsByDay[key] = (stepsByDay[key] ?? 0) + steps;
      }
      for (final entry in stepsByDay.entries) {
        final int steps = entry.value;
        await _activity.saveDay(ActivityDay(
          dateKey: entry.key,
          steps: steps,
          distanceM: steps * 0.78,
          activeMin: (steps / 145).round(),
          kcal: (steps * 0.037).round(),
          source: 'health_connect',
        ));
        written++;
      }
    } catch (_) {
      // Health Connect absent or refused: the local tables stay as they were.
    }
    written += await _syncSleep(days);
    return written;
  }

  Future<int> _syncSleep(int days) async {
    var written = 0;
    try {
      final now = DateTime.now();
      final start = now.subtract(Duration(days: days));
      final points = await _api.getHealthDataFromTypes(
        startTime: start,
        endTime: now,
        types: <HealthDataType>[HealthDataType.SLEEP_SESSION],
      );
      // Stage records carry the minutes directly; a session's own value is the
      // fallback for the versions that report them that way.
      final Map<String, int> deep = await _minutesByDay(HealthDataType.SLEEP_DEEP, start, now);
      final Map<String, int> light = await _minutesByDay(HealthDataType.SLEEP_LIGHT, start, now);
      final Map<String, int> rem = await _minutesByDay(HealthDataType.SLEEP_REM, start, now);
      final Map<String, int> awake = await _minutesByDay(HealthDataType.SLEEP_AWAKE, start, now);
      for (final p in points) {
        final DateTime from = p.dateFrom;
        final DateTime to = p.dateTo;
        final int minutes = to.difference(from).inMinutes;
        if (minutes <= 0 || minutes > 20 * 60) continue;
        final Map<String, int> stages = _stages(p.value);
        final String dayKey = SleepDao.keyFor(DateTime(to.year, to.month, to.day));
        // A night is filed under the morning it ended on.
        final key = SleepDao.keyFor(DateTime(to.year, to.month, to.day));
        await _sleep.save(SleepNight(
          dateKey: key,
          bedtime: from,
          wakeTime: to,
          deepMin: deep[dayKey] ?? stages['deep'] ?? 0,
          lightMin: light[dayKey] ?? stages['light'] ?? 0,
          remMin: rem[dayKey] ?? stages['rem'] ?? 0,
          awakeMin: awake[dayKey] ?? stages['awake'] ?? 0,
          // The session's own span, so a phone that reports a session without
          // its stage split still has a total to show.
          inBedMin: minutes,
          storedMin: minutes,
          source: 'health_connect',
        ));
        written++;
      }
    } catch (_) {
      // Same as above: no Health Connect, nothing to import.
    }
    return written;
  }

  /// Minutes of one stage, filed under the morning the stage ended on.
  Future<Map<String, int>> _minutesByDay(HealthDataType type, DateTime start, DateTime end) async {
    final Map<String, int> out = <String, int>{};
    try {
      final points = await _api.getHealthDataFromTypes(startTime: start, endTime: end, types: <HealthDataType>[type]);
      for (final p in points) {
        final double raw = _numeric(p.value);
        if (raw <= 0) continue;
        final String unit = p.unit.toString().toUpperCase();
        final int minutes = unit.contains('SECOND') ? (raw / 60).round() : raw.round();
        if (minutes <= 0) continue;
        final key = SleepDao.keyFor(DateTime(p.dateFrom.year, p.dateFrom.month, p.dateFrom.day));
        out[key] = (out[key] ?? 0) + minutes;
      }
    } catch (_) {
      // This stage is not available on this phone; the session total still is.
    }
    return out;
  }

  /// Health Connect reports a session's stages as its value; the shape differs
  /// between plugin versions, so this reads what is there and files each stage
  /// under its own name.
  Map<String, int> _stages(Object? value) {
    final Map<String, int> out = <String, int>{};
    if (value is! List) return out;
    for (final dynamic stage in value) {
      final int minutes = _numeric(stage).round();
      if (minutes <= 0) continue;
      final String name = (stage.runtimeType.toString() + ' ' + stage.toString()).toUpperCase();
      if (name.contains('DEEP')) {
        out['deep'] = (out['deep'] ?? 0) + minutes;
      } else if (name.contains('REM')) {
        out['rem'] = (out['rem'] ?? 0) + minutes;
      } else if (name.contains('AWAKE')) {
        out['awake'] = (out['awake'] ?? 0) + minutes;
      } else if (name.contains('LIGHT') || name.contains('ASLEEP') || name.contains('CORE')) {
        out['light'] = (out['light'] ?? 0) + minutes;
      }
    }
    return out;
  }

  double _numeric(Object? value) {
    if (value == null) return 0;
    if (value is num) return value.toDouble();
    if (value is List) return value.fold<double>(0, (double a, Object? v) => a + _numeric(v));
    try {
      final dynamic v = value;
      final dynamic n = v.numericValue;
      if (n is num) return n.toDouble();
    } catch (_) {
      // Not a numeric value; nothing to add.
    }
    return 0;
  }

  /// The phone's own step counter, used only when Health Connect has nothing.
  /// It counts since the last boot, so today's figure is what it reads now
  /// minus the reading taken the first time it was read today.
  Future<int?> pedometerToday() async {
    try {
      final StepCount first = await Pedometer.stepCountStream.first.timeout(const Duration(seconds: 4));
      final String key = 'pedometer_baseline_${ActivityDao.keyFor(DateTime.now())}';
      final String? stored = await _settings.get(key);
      if (stored == null) {
        await _settings.save(key, '${first.steps}');
        return null; // The baseline is this reading; today counts from here.
      }
      final int baseline = int.tryParse(stored) ?? first.steps;
      final int today = first.steps - baseline;
      return today < 0 ? 0 : today;
    } catch (_) {
      return null;
    }
  }

  Future<void> savePedometerSteps(int steps) async {
    if (steps <= 0) return;
    await _activity.saveDay(ActivityDay(
      dateKey: ActivityDao.keyFor(DateTime.now()),
      steps: steps,
      distanceM: steps * 0.78,
      activeMin: (steps / 145).round(),
      kcal: (steps * 0.037).round(),
      source: 'pedometer',
    ));
  }
}
