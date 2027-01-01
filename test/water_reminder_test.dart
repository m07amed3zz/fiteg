// The water nudge is a real scheduled notification, not a switch that saves a
// value: this checks the decision the service makes — the moment it picks, the
// daily repeat, and the sleep window it refuses to fire inside.
//
// The plugin itself is stubbed out with NotificationService.dryRun, which runs
// the whole path and only skips the platform call.
import 'package:fiteg/core/notifications.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    NotificationService.dryRun = true;
    NotificationService.scheduled.clear();
  });

  tearDown(() {
    NotificationService.dryRun = false;
    NotificationService.scheduled.clear();
  });

  test('the water nudge is scheduled at the chosen time', () async {
    final when = await NotificationService.instance.scheduleWaterDaily(
      22 * 60,
      title: 'المية ناقصة النهاردة',
      body: 'لسه فاضل شرب مية قبل ما اليوم يخلص.',
    );
    expect(when, isNotNull);
    expect(when!.hour, 22);
    expect(when.minute, 0);
    // Later today, or tomorrow if ten in the evening has already gone.
    expect(when.isAfter(DateTime.now()), isTrue);
    expect(when.difference(DateTime.now()).inHours, lessThan(25));
    expect(NotificationService.scheduled.where((e) => e.kind == 'water').length, 1);
  });

  test('a time inside the sleep window is skipped, not scheduled', () async {
    // 02:00 sits inside 23:00 → 07:00.
    final when = await NotificationService.instance.scheduleWaterDaily(
      2 * 60,
      title: 'المية ناقصة النهاردة',
      body: 'لسه فاضل شرب مية قبل ما اليوم يخلص.',
      quietFrom: 23 * 60,
      quietTo: 7 * 60,
    );
    expect(when, isNull);
    expect(NotificationService.scheduled.where((e) => e.kind == 'water').isEmpty, isTrue);
    expect(NotificationService.scheduled.where((e) => e.kind == 'water-skipped').length, 1);
  });

  test('a time outside the window still goes out', () async {
    final when = await NotificationService.instance.scheduleWaterDaily(
      22 * 60,
      title: 'المية ناقصة النهاردة',
      body: 'لسه فاضل شرب مية قبل ما اليوم يخلص.',
      quietFrom: 23 * 60,
      quietTo: 7 * 60,
    );
    expect(when, isNotNull);
    expect(when!.hour, 22);
  });
}
