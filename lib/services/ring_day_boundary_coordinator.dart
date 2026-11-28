import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:picnique_rosary_healthcare_smartring/ring/time/ring_clock_codec.dart';

/// Injectable rollover step implementations. Every hook is optional — the
/// coordinator runs whatever is bound and logs the rest as skipped.
class RingDayBoundaryHooks {
  RingDayBoundaryHooks({
    this.flushPendingImports,
    this.resyncRingClock,
    this.catchUpDay,
    this.pullToday,
    this.switchUiDay,
    this.restoreMonitoring,
    this.pullSleepSummary,
    this.isRingReady,
  });

  /// Flush pending import queue / DB writes belonging to the previous day.
  final Future<void> Function()? flushPendingImports;

  /// Re-send local wall clock to the ring (0x01).
  final Future<void> Function()? resyncRingClock;

  /// Catch up activity/HR for [day] (a previous local day).
  final Future<void> Function(DateTime day)? catchUpDay;

  /// Initial pull of today's activity/HR.
  final Future<void> Function()? pullToday;

  /// Switch RingLiveActivity / daily UI state to the new day.
  final Future<void> Function(int newDayKey)? switchUiDay;

  /// Read back auto-monitoring settings and restore what's missing.
  final Future<void> Function()? restoreMonitoring;

  /// Sleep summary pull — runs detached from the rollover (its own errors).
  final Future<void> Function()? pullSleepSummary;

  /// Ring connected + ready? BLE steps are skipped (not failed) when false.
  final bool Function()? isRingReady;
}

/// Owns the local-midnight rollover.
///
/// Every entry point (BLE packet, periodic sync tick, app resume, connect
/// success, live-activity refresh) calls [checkNow]; the actual rollover runs
/// at most once per day change, guarded by a mutex. A one-shot midnight timer
/// exists only as a fallback — OS timers are not trusted to fire in
/// background, so resume/packet triggers are the primary path.
class RingDayBoundaryCoordinator {
  RingDayBoundaryCoordinator({
    Clock clock = const SystemClock(),
    RingDayBoundaryHooks? hooks,
  })  : _clock = clock,
        _hooks = hooks ?? RingDayBoundaryHooks();

  static final RingDayBoundaryCoordinator instance =
      RingDayBoundaryCoordinator();

  final Clock _clock;
  RingDayBoundaryHooks _hooks;

  int? _lastProcessedDayKey;
  Future<bool>? _rolloverInFlight;
  Timer? _midnightTimer;

  /// Set when a rollover ran while the ring was offline — the BLE catch-up
  /// (clock resync, previous-day pull, today pull) still owes from this day
  /// and runs on the first ring-ready trigger.
  int? _pendingBleCatchUpFromKey;

  int? get lastProcessedDayKey => _lastProcessedDayKey;

  @visibleForTesting
  bool get isRolloverRunning => _rolloverInFlight != null;

  void bindHooks(RingDayBoundaryHooks hooks) => _hooks = hooks;

  /// Adopt the current day without running a rollover — used at first start
  /// so app launch is not treated as a midnight crossing.
  void primeToToday() {
    _lastProcessedDayKey ??= RingClockCodec.localDayKey(_clock.now());
    _scheduleMidnightTimer();
  }

  /// Idempotent day check. Returns true when a rollover ran (or was joined).
  ///
  /// Concurrent calls from multiple entry points join the same in-flight
  /// rollover — the work itself runs exactly once per day change.
  Future<bool> checkNow({required String trigger}) async {
    final inFlight = _rolloverInFlight;
    if (inFlight != null) {
      await inFlight; // join, don't start a second rollover
      return true;
    }

    final today = RingClockCodec.localDayKey(_clock.now());
    final last = _lastProcessedDayKey;
    if (last == null) {
      // First observation this process — nothing to catch up deterministically.
      _lastProcessedDayKey = today;
      _scheduleMidnightTimer();
      return false;
    }
    if (last == today) {
      // Same day, but an offline rollover may still owe the BLE catch-up.
      final owed = _pendingBleCatchUpFromKey;
      if (owed != null && (_hooks.isRingReady?.call() ?? true)) {
        final future = _runBleCatchUp(fromDayKey: owed, toDayKey: today);
        _rolloverInFlight = future;
        try {
          final ok = await future;
          if (ok) _pendingBleCatchUpFromKey = null;
        } finally {
          _rolloverInFlight = null;
        }
        return true;
      }
      return false;
    }

    final future = _runRollover(
      fromDayKey: last,
      toDayKey: today,
      trigger: trigger,
    );
    _rolloverInFlight = future;
    try {
      final ok = await future;
      if (ok) _lastProcessedDayKey = today;
      // On failure the day key stays — the next trigger retries the rollover.
      return true;
    } finally {
      // Mutex is ALWAYS released, even when a step threw.
      _rolloverInFlight = null;
      _scheduleMidnightTimer();
    }
  }

  void onAppResumed() => unawaited(checkNow(trigger: 'resume'));

  void dispose() {
    _midnightTimer?.cancel();
    _midnightTimer = null;
  }

  /// Auxiliary one-shot timer — if the app is suspended at midnight it simply
  /// never fires; resume/packet triggers cover that case.
  void _scheduleMidnightTimer() {
    _midnightTimer?.cancel();
    final now = _clock.now();
    final nextMidnight = RingClockCodec.localDayStart(now)
        .add(const Duration(days: 1))
        .add(const Duration(seconds: 2)); // small skew guard
    _midnightTimer = Timer(nextMidnight.difference(now), () {
      unawaited(checkNow(trigger: 'midnight-timer'));
    });
  }

  Future<bool> _runRollover({
    required int fromDayKey,
    required int toDayKey,
    required String trigger,
  }) async {
    debugPrint(
      '[DAY_ROLLOVER] begin $fromDayKey → $toDayKey (trigger=$trigger)',
    );
    final ringReady = _hooks.isRingReady?.call() ?? true;
    var ok = true;

    // 1. Previous day's pending imports / DB flush.
    ok &= await _step('flushPendingImports', _hooks.flushPendingImports);

    // 2–4. BLE steps (clock resync, catch-up, today pull) — deferred to the
    // next ring-ready trigger when offline; the day itself still rolls.
    if (ringReady) {
      ok &= await _bleSteps(fromDayKey: fromDayKey, toDayKey: toDayKey);
    } else {
      debugPrint('[DAY_ROLLOVER] ring not ready — BLE catch-up deferred');
      _pendingBleCatchUpFromKey = _minDayKey(
        _pendingBleCatchUpFromKey,
        fromDayKey,
      );
    }

    // 5. UI daily state / live activity to new day.
    final switchUi = _hooks.switchUiDay;
    ok &= await _step(
      'switchUiDay',
      switchUi == null ? null : () => switchUi(toDayKey),
    );

    // 6. Auto-monitoring read-back (needs the ring).
    if (ringReady) {
      ok &= await _step('restoreMonitoring', _hooks.restoreMonitoring);
    }

    // 7. Sleep summary — independent job, never blocks or fails the rollover.
    final sleep = _hooks.pullSleepSummary;
    if (sleep != null) {
      unawaited(sleep().catchError(
        (Object e) => debugPrint('[DAY_ROLLOVER] sleep pull failed: $e'),
      ));
    }

    debugPrint('[DAY_ROLLOVER] done ok=$ok');
    return ok;
  }

  /// Deferred BLE-only catch-up after the ring reconnects on the same day.
  Future<bool> _runBleCatchUp({
    required int fromDayKey,
    required int toDayKey,
  }) async {
    debugPrint('[DAY_ROLLOVER] deferred BLE catch-up $fromDayKey → $toDayKey');
    var ok = await _bleSteps(fromDayKey: fromDayKey, toDayKey: toDayKey);
    ok &= await _step('restoreMonitoring', _hooks.restoreMonitoring);
    // Symmetric with online rollover — offline midnight must still pull sleep
    // once the ring is ready (was previously omitted → previous-night missing).
    final sleep = _hooks.pullSleepSummary;
    if (sleep != null) {
      unawaited(sleep().catchError(
        (Object e) =>
            debugPrint('[DAY_ROLLOVER] deferred sleep pull failed: $e'),
      ));
    }
    return ok;
  }

  Future<bool> _bleSteps({
    required int fromDayKey,
    required int toDayKey,
  }) async {
    var ok = await _step('resyncRingClock', _hooks.resyncRingClock);
    final catchUp = _hooks.catchUpDay;
    if (catchUp != null) {
      var day = RingClockCodec.dayStartFromKey(fromDayKey);
      final today = RingClockCodec.dayStartFromKey(toDayKey);
      var guard = 0;
      while (day.isBefore(today) && guard < 7) {
        final d = day;
        ok &= await _step('catchUpDay($d)', () => catchUp(d));
        day = day.add(const Duration(days: 1));
        guard++;
      }
    }
    ok &= await _step('pullToday', _hooks.pullToday);
    return ok;
  }

  Future<bool> _step(String name, Future<void> Function()? fn) async {
    if (fn == null) return true;
    try {
      await fn();
      return true;
    } catch (e) {
      debugPrint('[DAY_ROLLOVER] step $name failed: $e');
      return false;
    }
  }

  static int _minDayKey(int? a, int b) => a == null ? b : (a < b ? a : b);
}
