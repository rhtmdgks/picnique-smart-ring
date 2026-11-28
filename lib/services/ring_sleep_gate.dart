import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:picnique_rosary_healthcare_smartring/core/constants/ring_measurement_policy.dart';
import 'package:picnique_rosary_healthcare_smartring/providers/ring.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ble_command_queue.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_auto_measurement_service.dart';

/// SleepGate 상태.
enum SleepGateState { awake, candidate, sleeping }

/// 야간 수면 감지 게이트.
///
/// QCBandSDK 에는 실시간 수면 시작/종료 알림이 없어 주기 probe 로 근사한다:
///
/// ```
/// AWAKE ──(후보 시간대 21:00~11:00)──▶ CANDIDATE
/// CANDIDATE: 30분마다 probe (syncSleepNew offset 0)
///   ├─ 진행 중 수면(et 30분 이내) + 최소 수면 길이 → SLEEPING
///   ├─ 빈/실패 probe → streak 만 증가 (시간 폴백으로 SLEEPING 안 함)
///   └─ 11:00 지나면 → AWAKE
/// SLEEPING: 자동 측정 pause
///   ├─ sober 꼬리 / et+30분 / 빈 probe 2회 / foreground → WAKE
///   └─ WAKE → AWAKE + 자동 측정 재개
/// ```
///
/// 미연결이면 probe 중단(상태 유지).
class RingSleepGate {
  RingSleepGate._({DateTime Function()? now}) : _now = now ?? DateTime.now;

  static final RingSleepGate instance = RingSleepGate._();

  /// 테스트 전용 — 시계 주입이 가능한 독립 인스턴스.
  @visibleForTesting
  factory RingSleepGate.forTest({DateTime Function()? now}) =>
      RingSleepGate._(now: now);

  final DateTime Function() _now;

  Ring? _ring;
  void Function()? _onWake;
  Timer? _timer;
  SleepGateState _state = SleepGateState.awake;
  bool _probing = false;

  /// CANDIDATE 에서 연속 빈/실패 probe (로깅·디버그용, SLEEPING 트리거 아님).
  int _failedProbeStreak = 0;

  /// SLEEPING 중 연속 빈/실패 probe — 깨어있음 신호.
  int _emptyWhileSleeping = 0;

  /// 마지막으로 관측한 수면 종료 시각.
  DateTime? _lastSleepEnd;

  /// SLEEPING 진입 시각 — 최대 hold 안전장치.
  DateTime? _enteredSleepAt;

  /// 마지막 명시적 기상 시각 — stale 데이터로 재수면 판정 방지.
  DateTime? _lastWakeAt;

  /// 테스트 전용 — BLE 대신 probe 응답 주입. `null` 반환 = 빈 결과,
  /// throw = 실패. 미설정 시 실제 `syncSleepNew` 호출.
  @visibleForTesting
  Future<dynamic> Function()? debugProbeOverride;

  SleepGateState get state => _state;

  void bind(Ring ring, {void Function()? onWake}) {
    _ring = ring;
    _onWake = onWake;
    _syncTimer();
  }

  void unbind() {
    _ring = null;
    _onWake = null;
    _stopTimer();
  }

  /// 연결·sdkReady 상태 변화 시 호출 — 미연결이면 probe 타이머 중단.
  void onRingStateChanged() => _syncTimer();

  /// 앱 foreground — 사용자가 폰을 쓰는 중이면 깨어 있는 것으로 본다.
  void onAppResumed() {
    if (_state != SleepGateState.sleeping) return;
    _wake('foreground');
  }

  void _syncTimer() {
    final ring = _ring;
    if (ring != null && ring.isConnected && ring.sdkReady) {
      _startTimer();
    } else {
      _stopTimer();
    }
  }

  void _startTimer() {
    if (_timer != null) return;
    _timer = Timer.periodic(
      RingMeasurementPolicy.sleepProbeInterval,
      (_) => unawaited(tick()),
    );
    unawaited(tick());
    debugPrint('[SLEEP_GATE] probe timer started');
  }

  void _stopTimer() {
    if (_timer == null) return;
    _timer?.cancel();
    _timer = null;
    debugPrint('[SLEEP_GATE] probe timer stopped');
  }

  /// 21:00 ~ 11:00 (자정 걸침) — 수면 후보 시간대.
  bool _inCandidateWindow(DateTime now) =>
      now.hour >= RingMeasurementPolicy.sleepCandidateStartHour ||
      now.hour < RingMeasurementPolicy.sleepCandidateEndHour;

  /// 상태머신 1회 평가. 타이머가 30분마다 호출한다.
  @visibleForTesting
  Future<void> tick() async {
    if (_probing) return;
    final ring = _ring;
    if (ring == null || !ring.isConnected || !ring.sdkReady) return;

    _probing = true;
    try {
      final now = _now();
      switch (_state) {
        case SleepGateState.awake:
          if (_inCandidateWindow(now)) {
            _state = SleepGateState.candidate;
            _failedProbeStreak = 0;
            debugPrint('[SLEEP_GATE] AWAKE → CANDIDATE');
            await _probeCandidate(now);
          } else {
            // 낮 시간에도 진행 중 세션(낮잠)은 무시하지 않는다 —
            // 실제 진행 중 수면이 확인될 때만 pause (시간대 근거 아님).
            await _probeCandidate(now, daytimeNap: true);
          }
        case SleepGateState.candidate:
          if (!_inCandidateWindow(now)) {
            _state = SleepGateState.awake;
            _failedProbeStreak = 0;
            debugPrint('[SLEEP_GATE] CANDIDATE → AWAKE (window closed)');
            return;
          }
          await _probeCandidate(now);
        case SleepGateState.sleeping:
          await _probeSleeping(now);
      }
    } finally {
      _probing = false;
    }
  }

  Future<_SleepProbe?> _fetchProbe() async {
    final override = debugProbeOverride;
    if (override != null) {
      final res = await override();
      return _SleepProbe.parse(res);
    }
    final res = await BleCommandQueue.invokeAuto<dynamic>(
      'syncSleepNew',
      {'offset': 0},
    );
    return _SleepProbe.parse(res);
  }

  Future<void> _probeCandidate(DateTime now, {bool daytimeNap = false}) async {
    _SleepProbe? probe;
    try {
      probe = await _fetchProbe();
    } catch (e) {
      debugPrint('[SLEEP_GATE] probe failed: $e');
    }

    if (probe == null) {
      // 빈 결과·실패 — 자정 직후 offset0 빈 세션이 흔함.
      // 예전엔 23~07시 폴백으로 SLEEPING → 자동측정 중단. 제거함.
      _failedProbeStreak++;
      debugPrint(
        '[SLEEP_GATE] empty/fail probe streak=$_failedProbeStreak '
        '(no time-fallback)',
      );
      return;
    }
    _failedProbeStreak = 0;

    // 기상 직후 stale 수면 데이터로 재수면 판정하지 않는다.
    final wakeAt = _lastWakeAt;
    if (wakeAt != null && !probe.end.isAfter(wakeAt)) return;

    // 너무 짧은/저녁 정적 오탐은 자동측정 pause 하지 않음.
    if (probe.sleepMinutes < RingMeasurementPolicy.sleepGateMinSleepMinutes) {
      debugPrint(
        '[SLEEP_GATE] ignore short session ${probe.sleepMinutes}m '
        '(need ${RingMeasurementPolicy.sleepGateMinSleepMinutes}m)',
      );
      return;
    }

    // 진행 중 수면: 마지막 세그먼트 종료가 now 기준 30분 이내.
    if (now.difference(probe.end) <= RingMeasurementPolicy.sleepWakeConfirm) {
      _enterSleep(
        now,
        end: probe.end,
        reason: daytimeNap ? 'ongoing daytime nap' : 'ongoing sleep segment',
      );
    }
  }

  Future<void> _probeSleeping(DateTime now) async {
    // 안전장치: 과도한 hold (깨어있는데 폴백/오탐으로 잠긴 경우).
    final entered = _enteredSleepAt;
    if (entered != null &&
        now.difference(entered) >= RingMeasurementPolicy.sleepGateMaxHold) {
      _wake('max sleep hold exceeded');
      return;
    }

    _SleepProbe? probe;
    try {
      probe = await _fetchProbe();
    } catch (e) {
      debugPrint('[SLEEP_GATE] sleeping probe failed: $e');
    }

    if (probe == null) {
      _emptyWhileSleeping++;
      if (_emptyWhileSleeping >= 2) {
        _wake('no sleep data while held');
      }
      return;
    }
    _emptyWhileSleeping = 0;

    final prev = _lastSleepEnd;
    if (prev == null || probe.end.isAfter(prev)) {
      _lastSleepEnd = probe.end;
    }
    // sober(깨어 있음) 꼬리 — 반지가 기상을 감지한 것으로 본다.
    if (probe.lastType == 5) {
      _wake('sober tail segment');
      return;
    }

    final lastEnd = _lastSleepEnd;
    if (lastEnd != null &&
        now.difference(lastEnd) >= RingMeasurementPolicy.sleepWakeConfirm) {
      _wake('sleep ended ${now.difference(lastEnd).inMinutes}m ago');
    }
  }

  void _enterSleep(DateTime now, {DateTime? end, required String reason}) {
    _state = SleepGateState.sleeping;
    _lastSleepEnd = end;
    _enteredSleepAt = now;
    _emptyWhileSleeping = 0;
    RingAutoMeasurementService.instance.pauseForSleep();
    debugPrint('[SLEEP_GATE] → SLEEPING ($reason)');
  }

  void _wake(String reason) {
    _state = SleepGateState.awake;
    _failedProbeStreak = 0;
    _emptyWhileSleeping = 0;
    _lastSleepEnd = null;
    _enteredSleepAt = null;
    _lastWakeAt = _now();
    RingAutoMeasurementService.instance.resumeAfterWake();
    debugPrint('[SLEEP_GATE] → AWAKE ($reason)');
    final onWake = _onWake;
    if (onWake != null) onWake();
  }
}

/// `syncSleepNew` 응답 파싱 결과 — 밤 전체의 시작/종료와 마지막 세그먼트 타입.
class _SleepProbe {
  _SleepProbe({
    required this.start,
    required this.end,
    required this.lastType,
    required this.sleepMinutes,
  });

  final DateTime start;
  final DateTime end;

  /// 마지막 세그먼트 타입 (2=light, 3=deep, 4=rem, 5=awake/sober).
  final int lastType;

  /// awake 제외 수면(분).
  final int sleepMinutes;

  /// `{st, et, list}` 형식 파싱. list 원소는 `{d, t}`(iOS 누적 duration)와
  /// `{st, et, type}`(세그먼트 절대 시각) 두 형식을 모두 지원한다.
  static _SleepProbe? parse(dynamic res) {
    if (res is! Map) return null;
    final st = _asInt(res['st']);
    final et = _asInt(res['et']);
    final list = (res['list'] as List?) ?? const [];
    if (st == null || st <= 0 || list.isEmpty) return null;

    var cursor = st;
    var lastEnd = st;
    var lastType = 0;
    var sleepSec = 0;
    for (final e in list) {
      if (e is! Map) continue;
      final d = _asInt(e['d']);
      if (d != null && d > 0) {
        final t = _asInt(e['t']) ?? 0;
        cursor += d;
        if (cursor >= lastEnd) {
          lastEnd = cursor;
          lastType = t;
        }
        if (t == 2 || t == 3 || t == 4) sleepSec += d;
        continue;
      }
      final segSt = _asInt(e['st']);
      final segEt = _asInt(e['et']);
      final t = _asInt(e['type']) ?? 0;
      if (segEt != null && segEt > 0 && segEt >= lastEnd) {
        lastEnd = segEt;
        lastType = t;
      }
      if (segSt != null &&
          segEt != null &&
          segEt > segSt &&
          (t == 2 || t == 3 || t == 4)) {
        sleepSec += segEt - segSt;
      }
    }

    final endSec = math.max(et ?? 0, lastEnd);
    if (endSec <= st) return null;
    return _SleepProbe(
      start: DateTime.fromMillisecondsSinceEpoch(st * 1000),
      end: DateTime.fromMillisecondsSinceEpoch(endSec * 1000),
      lastType: lastType,
      sleepMinutes: sleepSec ~/ 60,
    );
  }

  static int? _asInt(dynamic v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v?.toString() ?? '');
  }
}
