import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_charging_status_controller.dart';

void main() {
  late List<Object> seen;
  late RingChargingStatusController c;
  late Object a;

  setUp(() async {
    seen = [];
    c = RingChargingStatusController(
      publish: (p, name) async {
        seen.add(p);
      },
      end: () async {
        seen.add('end');
      },
    );
    a = Object();
    await c.attach(a);
    seen.clear();
  });

  test('real current-link charging starts, advances and ends', () async {
    await c.observe(link: a, isCharging: true, battery: 21);
    await c.observe(link: a, isCharging: true, battery: 22);
    await c.observe(link: a, isCharging: false, battery: null);
    await c.observe(link: a, isCharging: false, battery: 22);
    expect(seen, [21, 22, 'end']);
  });

  test(
    'unknown charge or missing/invalid level cannot start a surface',
    () async {
      for (final value in <int?>[null, -1, 101]) {
        await c.observe(link: a, isCharging: true, battery: value);
      }
      await c.observe(link: a, isCharging: null, battery: 28);
      expect(seen, isEmpty);
      await c.observe(link: a, isCharging: true, battery: 0);
      expect(seen, [0]);
    },
  );

  test('switch/reconnect ignores old link and ends the old surface', () async {
    await c.observe(link: a, isCharging: true, battery: 31);
    final b = Object();
    await c.attach(b);
    await c.observe(link: a, isCharging: true, battery: 90);
    await c.disconnect(a);
    await c.observe(link: b, isCharging: true, battery: 33);
    await c.disconnect(b);
    await c.observe(link: b, isCharging: true, battery: 34);
    expect(seen, [31, 'end', 33, 'end']);
  });

  test('queued stale samples cannot restart after switching links', () async {
    final latch = Completer<void>();
    c = RingChargingStatusController(
      publish: (p, name) async {
        seen.add(p);
      },
      end: () async {
        await latch.future;
        seen.add('end');
      },
    );
    final b = Object();
    unawaited(c.attach(a));
    unawaited(c.observe(link: a, isCharging: true, battery: 40));
    unawaited(c.attach(b));
    final done = c.observe(link: b, isCharging: true, battery: 41);
    latch.complete();
    await done;
    expect(seen, ['end', 'end', 41]);
  });
}
