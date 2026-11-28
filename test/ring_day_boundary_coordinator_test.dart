// §5.2 — local-midnight rollover: idempotent, mutex-safe, resume-safe.

import 'package:flutter_test/flutter_test.dart';
import 'package:picnique_rosary_healthcare_smartring/ring/time/ring_clock_codec.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_day_boundary_coordinator.dart';

void main() {
  late FixedClock clock;
  late List<String> steps;

  RingDayBoundaryCoordinator build({
    Future<void> Function()? resync,
    Future<void> Function(DateTime)? catchUp,
    bool ringReady = true,
  }) {
    steps = [];
    return RingDayBoundaryCoordinator(
      clock: clock,
      hooks: RingDayBoundaryHooks(
        isRingReady: () => ringReady,
        flushPendingImports: () async => steps.add('flush'),
        resyncRingClock: resync ?? () async => steps.add('resync'),
        catchUpDay: catchUp ??
            (day) async => steps.add('catchUp:${RingClockCodec.localDayKey(day)}'),
        pullToday: () async => steps.add('pullToday'),
        switchUiDay: (key) async => steps.add('switchUi:$key'),
        restoreMonitoring: () async => steps.add('monitoring'),
        pullSleepSummary: () async => steps.add('sleep'),
      ),
    );
  }

  test('23:59:59 → 00:00:01 while connected triggers one ordered rollover',
      () async {
    clock = FixedClock(DateTime(2026, 7, 11, 23, 59, 59));
    final c = build();
    c.primeToToday();

    expect(await c.checkNow(trigger: 'tick'), isFalse);
    expect(steps, isEmpty);

    clock.value = DateTime(2026, 7, 12, 0, 0, 1);
    expect(await c.checkNow(trigger: 'tick'), isTrue);
    await Future<void>.delayed(Duration.zero); // detached sleep job

    expect(steps, [
      'flush',
      'resync',
      'catchUp:20260711',
      'pullToday',
      'switchUi:20260712',
      'monitoring',
      'sleep',
    ]);
    expect(c.lastProcessedDayKey, 20260712);
    c.dispose();
  });

  test('concurrent entry points run the rollover exactly once', () async {
    clock = FixedClock(DateTime(2026, 7, 11, 23, 59, 59));
    final c = build();
    c.primeToToday();
    clock.value = DateTime(2026, 7, 12, 0, 0, 1);

    await Future.wait([
      c.checkNow(trigger: 'ble-packet'),
      c.checkNow(trigger: 'resume'),
      c.checkNow(trigger: 'live-refresh'),
      c.checkNow(trigger: 'bg-import'),
    ]);
    await Future<void>.delayed(Duration.zero);

    expect(steps.where((s) => s == 'pullToday').length, 1);
    expect(steps.where((s) => s.startsWith('switchUi')).length, 1);
    c.dispose();
  });

  test('same-day repeated calls after rollover are no-ops', () async {
    clock = FixedClock(DateTime(2026, 7, 12, 0, 0, 1));
    final c = build();
    c.primeToToday();
    clock.value = DateTime(2026, 7, 12, 8, 0);
    expect(await c.checkNow(trigger: 'resume'), isFalse);
    expect(steps, isEmpty);
    c.dispose();
  });

  test('suspend at midnight, resume 08:00 → catch-up runs on resume',
      () async {
    clock = FixedClock(DateTime(2026, 7, 11, 22, 0));
    final c = build();
    c.primeToToday();

    // App suspended — no timer fires. Resume the next morning.
    clock.value = DateTime(2026, 7, 12, 8, 0);
    c.onAppResumed();
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    expect(steps, contains('catchUp:20260711'));
    expect(steps, contains('pullToday'));
    expect(c.lastProcessedDayKey, 20260712);
    c.dispose();
  });

  test('multi-day suspend catches up each missed day (capped)', () async {
    clock = FixedClock(DateTime(2026, 7, 10, 12, 0));
    final c = build();
    c.primeToToday();

    clock.value = DateTime(2026, 7, 13, 9, 0);
    await c.checkNow(trigger: 'resume');

    expect(
      steps.where((s) => s.startsWith('catchUp:')),
      ['catchUp:20260710', 'catchUp:20260711', 'catchUp:20260712'],
    );
    c.dispose();
  });

  test('a failing step releases the mutex and allows retry', () async {
    clock = FixedClock(DateTime(2026, 7, 11, 23, 59));
    var failOnce = true;
    final c = build(resync: () async {
      if (failOnce) {
        failOnce = false;
        throw StateError('clock write failed');
      }
      steps.add('resync');
    });
    c.primeToToday();
    clock.value = DateTime(2026, 7, 12, 0, 1);

    await c.checkNow(trigger: 'tick');
    expect(c.isRolloverRunning, isFalse, reason: 'mutex released on failure');
    expect(c.lastProcessedDayKey, 20260711,
        reason: 'failed rollover is not marked processed');

    // Next trigger retries and succeeds.
    await c.checkNow(trigger: 'tick');
    expect(c.lastProcessedDayKey, 20260712);
    expect(steps, contains('resync'));
    c.dispose();
  });

  test('BLE steps are skipped (not failed) when ring is not ready', () async {
    clock = FixedClock(DateTime(2026, 7, 11, 23, 59));
    final c = build(ringReady: false);
    c.primeToToday();
    clock.value = DateTime(2026, 7, 12, 0, 1);

    await c.checkNow(trigger: 'resume');
    await Future<void>.delayed(Duration.zero);

    expect(steps, ['flush', 'switchUi:20260712', 'sleep']);
    expect(c.lastProcessedDayKey, 20260712,
        reason: 'offline rollover still completes; BLE catch-up waits for connect');
    c.dispose();
  });

  test('deferred BLE catch-up runs once the ring becomes ready', () async {
    clock = FixedClock(DateTime(2026, 7, 11, 23, 59));
    var ready = false;
    steps = [];
    final c = RingDayBoundaryCoordinator(
      clock: clock,
      hooks: RingDayBoundaryHooks(
        isRingReady: () => ready,
        flushPendingImports: () async => steps.add('flush'),
        resyncRingClock: () async => steps.add('resync'),
        catchUpDay: (day) async =>
            steps.add('catchUp:${RingClockCodec.localDayKey(day)}'),
        pullToday: () async => steps.add('pullToday'),
        switchUiDay: (key) async => steps.add('switchUi:$key'),
        restoreMonitoring: () async => steps.add('monitoring'),
        pullSleepSummary: () async => steps.add('sleep'),
      ),
    );
    c.primeToToday();
    clock.value = DateTime(2026, 7, 12, 0, 1);

    await c.checkNow(trigger: 'timer'); // offline rollover
    await Future<void>.delayed(Duration.zero);
    // Online BLE deferred; UI + detached sleep still run on offline rollover.
    expect(steps, ['flush', 'switchUi:20260712', 'sleep']);

    steps.clear();
    ready = true;
    expect(await c.checkNow(trigger: 'connect'), isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(steps, ['resync', 'catchUp:20260711', 'pullToday', 'monitoring', 'sleep']);

    // Owed catch-up cleared — further same-day calls are no-ops.
    steps.clear();
    expect(await c.checkNow(trigger: 'connect'), isFalse);
    expect(steps, isEmpty);
    c.dispose();
  });
}
