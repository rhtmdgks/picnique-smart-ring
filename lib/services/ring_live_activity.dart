import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:picnique_rosary_healthcare_smartring/ring/repository/ring_repository.dart';
import 'package:picnique_rosary_healthcare_smartring/ring/time/ring_clock_codec.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ble_command_queue.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_day_boundary_coordinator.dart';

/// Today activity from Colmi 0x73/0x12 push + periodic history poll.
class RingLiveActivity with ChangeNotifier {
  RingLiveActivity({Clock clock = const SystemClock()}) : _clock = clock;

  final RingRepository _repo = RingRepository.instance;
  final Clock _clock;

  int _steps = 0;
  int _calories = 0;
  int _distanceM = 0;
  bool _tracking = false;

  /// Local calendar day key (yyyyMMdd) the cached totals belong to.
  int? _activeDayKey;

  /// After local midnight, ignore undated 0x73 push until history refresh —
  /// the push carries ring-day totals that may still be yesterday's.
  bool _acceptLivePush = true;

  StreamSubscription<LiveActivitySnapshot>? _liveSub;
  StreamSubscription<void>? _disconnectSub;
  Timer? _pollTimer;

  int get steps => _steps;
  int get calories => _calories;
  int get distanceMeters => _distanceM;
  bool get isTracking => _tracking;
  int? get activeDayKey => _activeDayKey;

  /// Zero totals when the phone's local day rolls past midnight.
  bool _rollDayIfNeeded() {
    final today = RingClockCodec.localDayKey(_clock.now());
    if (_activeDayKey == today) return false;
    _activeDayKey = today;
    _steps = 0;
    _calories = 0;
    _distanceM = 0;
    _acceptLivePush = false;
    return true;
  }

  Future<void> start() async {
    if (_liveSub != null) return;

    _activeDayKey = RingClockCodec.localDayKey(_clock.now());
    _acceptLivePush = true;

    _liveSub = _repo.liveActivityUpdates.listen(_applySnapshot);
    _disconnectSub = _repo.disconnectEvents.listen((_) => unawaited(stop()));

    // Poll errors are handled inside refresh() — an unawaited throw here
    // would surface as an uncaught zone error every 8s while disconnected.
    _pollTimer ??= Timer.periodic(
      const Duration(seconds: 8),
      (_) => unawaited(_refreshGuarded()),
    );

    await _refreshGuarded();
  }

  Future<void> stop() async {
    await _liveSub?.cancel();
    await _disconnectSub?.cancel();
    _liveSub = null;
    _disconnectSub = null;
    _pollTimer?.cancel();
    _pollTimer = null;

    _steps = 0;
    _calories = 0;
    _distanceM = 0;
    _tracking = false;
    _activeDayKey = null;
    _acceptLivePush = true;
    notifyListeners();
  }

  Future<void> _refreshGuarded() async {
    try {
      // 8s poll doubles as a day-boundary entry point. Fire-and-forget:
      // the rollover itself calls refresh(), so awaiting here would deadlock.
      unawaited(
        RingDayBoundaryCoordinator.instance.checkNow(trigger: 'live-poll'),
      );
      await refresh();
    } catch (e) {
      debugPrint('[LIVE_ACTIVITY] refresh failed: $e');
    }
  }

  Future<void> refresh() async {
    final rolled = _rollDayIfNeeded();
    if (rolled) notifyListeners();

    final data = await BleCommandQueue.invoke<Map<dynamic, dynamic>>(
      'syncTodaySport',
    );
    if (data == null) return;
    _apply(
      steps: _asInt(data['totalSteps']),
      calories: _asInt(data['calorie']),
      distanceM: _asInt(data['walkDistance']),
      fromHistory: true,
    );
    _acceptLivePush = true;
  }

  void _applySnapshot(LiveActivitySnapshot snap) {
    final rolled = _rollDayIfNeeded();
    if (rolled) notifyListeners();
    if (!_acceptLivePush) return;
    _apply(
      steps: snap.steps,
      calories: snap.calories,
      distanceM: snap.distanceMeters,
    );
  }

  void _apply({
    required int steps,
    required int calories,
    required int distanceM,
    bool fromHistory = false,
  }) {
    _tracking = true;
    // Ring cumulative counters only grow within a day. A live-push drop means
    // the ring itself rolled its day — treat as a fresh-day snapshot and stop
    // trusting pushes until the next dated history refresh confirms the day.
    if (!fromHistory && steps < _steps) {
      debugPrint(
        '[LIVE_ACTIVITY] counter dropped ($_steps → $steps) — ring day rolled',
      );
      _steps = steps;
      _calories = calories;
      _distanceM = distanceM;
      _acceptLivePush = false;
      notifyListeners();
      return;
    }
    if (steps == _steps && calories == _calories && distanceM == _distanceM) {
      return;
    }
    _steps = steps;
    _calories = calories;
    _distanceM = distanceM;
    notifyListeners();
  }

  int _asInt(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}
