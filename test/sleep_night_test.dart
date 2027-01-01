// The sleep card said no night was recorded while nights existed. The cause was
// the total: a night whose stages nothing measured read as zero minutes even
// though the row carried a total, so this pins the order the total is read in.
import 'package:fiteg/core/db/dao/sleep_dao.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a night with a total and no stage split still has its minutes', () {
    final night = SleepNight.fromRow(<String, Object?>{
      'date_key': '2026-12-31',
      'duration_min': 430,
    });
    expect(night.sleepMin, 430);
    expect(night.hasStages, isFalse);
  });

  test('a night with only bedtime and wake time has its span', () {
    final bed = DateTime(2026, 12, 30, 23, 30);
    final wake = DateTime(2026, 12, 31, 6, 45);
    final night = SleepNight.fromRow(<String, Object?>{
      'date_key': '2026-12-31',
      'bedtime': bed.millisecondsSinceEpoch,
      'wake_time': wake.millisecondsSinceEpoch,
    });
    expect(night.sleepMin, 435);
  });

  test('measured stages win over the row total', () {
    final night = SleepNight.fromRow(<String, Object?>{
      'date_key': '2026-12-31',
      'duration_min': 480,
      'deep_min': 90,
      'light_min': 240,
      'rem_min': 90,
    });
    expect(night.sleepMin, 420);
    expect(night.hasStages, isTrue);
  });

  test('time in bed minus the minutes awake comes before the row total', () {
    final night = SleepNight.fromRow(<String, Object?>{
      'date_key': '2026-12-31',
      'duration_min': 500,
      'in_bed_min': 480,
      'awake_min': 30,
    });
    expect(night.sleepMin, 450);
  });

  test('a row with nothing in it is still nothing', () {
    final night = SleepNight.fromRow(<String, Object?>{'date_key': '2026-12-31'});
    expect(night.sleepMin, 0);
  });

  test('the day key is the morning the night ended on', () {
    expect(SleepDao.keyFor(DateTime(2026, 1, 5)), '2026-01-05');
    expect(SleepDao.keyFor(DateTime(2026, 12, 9)), '2026-12-09');
  });
}
