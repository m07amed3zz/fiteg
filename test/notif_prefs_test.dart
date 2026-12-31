import 'package:fiteg/core/providers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the sleep window wraps midnight and can be switched off', () {
    const night = NotifPrefs(quietFrom: 23 * 60, quietTo: 7 * 60);
    expect(night.quietAt(23 * 60), isTrue);
    expect(night.quietAt(2 * 60), isTrue);
    expect(night.quietAt(6 * 60 + 59), isTrue);
    expect(night.quietAt(7 * 60), isFalse);
    expect(night.quietAt(15 * 60), isFalse);

    const day = NotifPrefs(quietFrom: 13 * 60, quietTo: 15 * 60);
    expect(day.quietAt(14 * 60), isTrue);
    expect(day.quietAt(12 * 60 + 59), isFalse);
    expect(day.quietAt(15 * 60), isFalse);

    const off = NotifPrefs(quiet: false);
    expect(off.quietAt(2 * 60), isFalse);

    // An empty window (from == to) never silences anything.
    const empty = NotifPrefs(quietFrom: 9 * 60, quietTo: 9 * 60);
    expect(empty.quietAt(9 * 60), isFalse);
  });

  test('the defaults keep the rest alert on and the water nudge off', () {
    const d = NotifPrefs();
    expect(d.rest, isTrue);
    expect(d.water, isFalse);
    expect(d.quiet, isTrue);
  });
}
