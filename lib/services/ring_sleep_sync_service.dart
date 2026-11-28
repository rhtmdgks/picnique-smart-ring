import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:picnique_rosary_healthcare_smartring/core/constants/ring_measurement_policy.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/data_type.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/sleep.dart';
import 'package:picnique_rosary_healthcare_smartring/db/app_db.dart';
import 'package:picnique_rosary_healthcare_smartring/providers/db/db_manager.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ble_command_queue.dart';
import 'package:picnique_rosary_healthcare_smartring/ring/repository/ring_repository.dart';
import 'package:picnique_rosary_healthcare_smartring/services/health_data_refresh_notifier.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_session_arbiter.dart';
import 'package:picnique_rosary_healthcare_smartring/services/sleep_session_classifier.dart';

/// 이벤트 기반 수면 sync — 주기 폴링 대신 다음 시점에만 pull 한다:
///
/// - 연결 성공 직후 (coordinator `_afterConnectSuccess`)
/// - SleepGate 기상(WAKE) 감지 직후
/// - 아침 첫 foreground 복귀 (마지막 sync 가 오늘 아침 이전일 때)
/// - 수면 탭 진입 ([syncDetailIfIdle])
///
/// Dart BLE: 한 번의 `0xBC/0x27` pull 이 여러 밤을 담으므로
/// [syncSleepAll] 한 번으로 저장한다 (네이티브 offset 루프 대체).
class RingSleepSyncService {
  RingSleepSyncService._();
  static final RingSleepSyncService instance = RingSleepSyncService._();

  Future<void>? _summaryInFlight;
  DateTime? _lastSummaryAt;
  HealthDataRefreshNotifier? _refreshNotifier;

  static const Duration _dedupeWindow = Duration(minutes: 2);

  @visibleForTesting
  DateTime? get lastSummaryAt => _lastSummaryAt;

  void bindRefreshNotifier(HealthDataRefreshNotifier? notifier) {
    _refreshNotifier = notifier;
  }

  /// 최근 수면 요약을 pull 해 SleepDetails 테이블에 저장한다.
  ///
  /// Connect + deferred day-boundary 가 동시에 호출해도 in-flight Future 를
  /// 조인하고, 최근 성공 2분 이내면 스킵한다.
  Future<void> syncSummary({int days = 3}) async {
    final inFlight = _summaryInFlight;
    if (inFlight != null) {
      debugPrint('[SLEEP_SYNC] join in-flight summary');
      await inFlight;
      return;
    }
    final last = _lastSummaryAt;
    if (last != null && DateTime.now().difference(last) < _dedupeWindow) {
      debugPrint('[SLEEP_SYNC] skipped — synced <2m ago');
      return;
    }
    final run = _syncSummaryBody(days: days);
    _summaryInFlight = run;
    try {
      await run;
    } finally {
      if (identical(_summaryInFlight, run)) {
        _summaryInFlight = null;
      }
    }
  }

  Future<void> _syncSummaryBody({required int days}) async {
    if (!await _hasPairedRing()) return;
    if (!RingRepository.instance.isConnected ||
        !RingRepository.instance.isDiscoveryComplete) {
      debugPrint('[SLEEP_SYNC] skipped — ring not connected / GATT not ready');
      return;
    }
    if (!RingRepository.instance.hasBigDataChannel) {
      debugPrint('[SLEEP_SYNC] skipped — big-data channel (de5bf728) missing');
      return;
    }
    // 수동 측정·묵주 터치 세션 중엔 시작하지 않는다 — 세션 종료 대기 후 진행.
    if (!await RingSessionArbiter.instance.waitUntilBackground()) {
      debugPrint('[SLEEP_SYNC] skipped — ring session busy');
      return;
    }
    var savedNights = 0;
    await DbManager.I.open();
    final nights = await _pullAllNights();
    if (nights == null) return;

    for (final night in nights) {
      final daysAgo = night.daysAgo;
      if (daysAgo != null && daysAgo >= days) continue;
      if (night.segments.isEmpty) continue;
      // 야간 주 수면만 저장 — 주간(낮잠) 후보는 버리기.
      if (!_isCredibleNight(night.segments)) {
        debugPrint(
          '[SLEEP_SYNC] skip non-night session '
          '(${_describeNight(night.segments)})',
        );
        continue;
      }
      await _saveNight(night.segments);
      savedNights++;
    }
    _lastSummaryAt = DateTime.now();
    if (savedNights > 0) {
      _refreshNotifier?.notifyChanged(DataType.Sleep);
      debugPrint('[SLEEP_SYNC] done — $savedNights night(s) saved');
    } else {
      debugPrint('[SLEEP_SYNC] done — no nights with stages');
    }
  }

  /// 수면 탭 진입용 — 수동 측정 중이 아닐 때만 pull.
  Future<void> syncDetailIfIdle() async {
    if (BleCommandQueue.manualInFlight) {
      debugPrint('[SLEEP_SYNC] detail skipped — manual measurement busy');
      return;
    }
    await syncSummary();
  }

  /// 아침 첫 foreground — 마지막 sync 가 오늘 아침(07:00) 이전이면 실행.
  Future<void> syncSummaryIfMorningStale() async {
    final now = DateTime.now();
    if (now.hour < RingMeasurementPolicy.sleepFallbackEndHour) return;
    final morning = DateTime(
      now.year,
      now.month,
      now.day,
      RingMeasurementPolicy.sleepFallbackEndHour,
    );
    final last = _lastSummaryAt;
    if (last != null && last.isAfter(morning)) return;
    await syncSummary();
  }

  static Future<bool> _hasPairedRing() async {
    final prefs = await SharedPreferences.getInstance();
    final addr =
        prefs.getString('ring.saved_address') ?? prefs.getString('ring_address');
    return addr != null && addr.trim().isNotEmpty;
  }

  /// One big-data pull → all nights `{st, et, list:[{d,t}]}`.
  Future<List<_SleepNight>?> _pullAllNights() async {
    final Map<dynamic, dynamic>? rsp;
    try {
      rsp = await BleCommandQueue.runWithSessionRetry(
        () => BleCommandQueue.invokeAuto<Map<dynamic, dynamic>>(
          'syncSleepAll',
        ),
      );
    } catch (e) {
      debugPrint('[SLEEP_SYNC] syncSleepAll failed: $e — fallback per-offset');
      return _pullNightsLegacy();
    }
    if (rsp == null) return null;

    final rawNights = (rsp['nights'] as List?) ?? const [];
    final nights = <_SleepNight>[];
    for (final e in rawNights) {
      final map = e as Map?;
      if (map == null) continue;
      final segments = _segmentsFromNewProto(map);
      if (segments == null || segments.isEmpty) continue;
      nights.add(_SleepNight(
        segments: segments,
        daysAgo: _asInt(map['daysAgo'], def: -1) >= 0
            ? _asInt(map['daysAgo'])
            : null,
      ));
    }
    return nights;
  }

  /// Fallback when syncSleepAll unavailable — offset 0..1 new, 2+ display.
  Future<List<_SleepNight>?> _pullNightsLegacy() async {
    final nights = <_SleepNight>[];
    for (var offset = 0; offset < 3; offset++) {
      final segments = offset <= 1
          ? await _pullSleepNew(offset)
          : await _pullSleepDisplay(offset);
      if (segments == null || segments.isEmpty) continue;
      nights.add(_SleepNight(segments: segments, daysAgo: offset));
    }
    return nights;
  }

  /// 신 프로토콜: `{st, et, list:[{d, t}]}` (t: 2=light, 3=deep, 4=rem, 5=awake).
  Future<List<_SleepSegment>?> _pullSleepNew(int offset) async {
    final Map<dynamic, dynamic>? rsp;
    try {
      rsp = await BleCommandQueue.runWithSessionRetry(
        () => BleCommandQueue.invokeAuto<Map<dynamic, dynamic>>(
          'syncSleepNew',
          {'offset': offset},
        ),
      );
    } catch (e) {
      debugPrint('[SLEEP_SYNC] syncSleepNew($offset) failed: $e');
      return null;
    }
    if (rsp == null) return null;
    return _segmentsFromNewProto(rsp);
  }

  List<_SleepSegment>? _segmentsFromNewProto(Map map) {
    final st = _asInt(map['st']);
    final rawList = (map['list'] as List?) ?? const [];
    if (st <= 0 || rawList.isEmpty) return null;

    var cursor = st;
    final segments = <_SleepSegment>[];
    for (final e in rawList) {
      final m = e as Map?;
      final dSec = _asInt(m?['d']);
      final t = _asInt(m?['t']);
      if (dSec <= 0) continue;
      final segStart = cursor;
      cursor += dSec;
      if (!(t == 2 || t == 3 || t == 4 || t == 5)) continue;
      segments.add(_SleepSegment(
        start: _fromEpochSec(segStart),
        end: _fromEpochSec(segStart + dSec),
        type: t,
      ));
    }
    return segments;
  }

  /// 구 프로토콜: `{list:[{sleepStart, sleepEnd, type}]}`
  /// (type: 1=deep, 2=light/rem, 3=awake) → DB 타입(3/2/5)으로 변환.
  Future<List<_SleepSegment>?> _pullSleepDisplay(int offset) async {
    final Map<dynamic, dynamic>? rsp;
    try {
      rsp = await BleCommandQueue.runWithSessionRetry(
        () => BleCommandQueue.invokeAuto<Map<dynamic, dynamic>>(
          'syncSleepDisplay',
          {'dayOffset': offset},
        ),
      );
    } catch (e) {
      debugPrint('[SLEEP_SYNC] syncSleepDisplay($offset) failed: $e');
      return null;
    }
    if (rsp == null) return null;

    final rawList = (rsp['list'] as List?) ?? const [];
    final segments = <_SleepSegment>[];
    for (final e in rawList) {
      final map = e as Map?;
      final startSec = _asInt(map?['sleepStart']);
      final endSec = _asInt(map?['sleepEnd']);
      final displayType = _asInt(map?['type']);
      if (startSec <= 0 || endSec <= startSec) continue;
      final dbType = switch (displayType) {
        1 => 3, // deep
        2 => 2, // light (REM 포함)
        3 => 5, // awake
        _ => 0,
      };
      if (dbType == 0) continue;
      segments.add(_SleepSegment(
        start: _fromEpochSec(startSec),
        end: _fromEpochSec(endSec),
        type: dbType,
      ));
    }
    return segments;
  }

  /// 펌웨어 저녁 정적 오탐(예: 18~22 light-only)을 DB에 넣지 않는다.
  static bool _isCredibleNight(List<_SleepSegment> segments) {
    var sleepSec = 0;
    var hasDeepOrRem = false;
    DateTime? windowStart;
    DateTime? windowEnd;
    for (final s in segments) {
      if (s.type == 3 || s.type == 4) hasDeepOrRem = true;
      if (s.type == 2 || s.type == 3 || s.type == 4) {
        sleepSec += s.end.difference(s.start).inSeconds;
      }
      if (windowStart == null || s.start.isBefore(windowStart)) {
        windowStart = s.start;
      }
      if (windowEnd == null || s.end.isAfter(windowEnd)) {
        windowEnd = s.end;
      }
    }
    final sleepMin = sleepSec ~/ 60;
    if (sleepMin < RingMeasurementPolicy.sleepSaveMinTotalMinutes) {
      return false;
    }
    if (!hasDeepOrRem &&
        sleepMin < RingMeasurementPolicy.sleepSaveMinLightOnlyMinutes) {
      return false;
    }
    // Light-only 저녁 정적: 23시 전에 끝나는 세션은 overnight 수면으로 보지 않음.
    if (!hasDeepOrRem && windowStart != null && windowEnd != null) {
      if (windowEnd.hour < 23 &&
          windowStart.hour >= 17 &&
          windowStart.day == windowEnd.day) {
        return false;
      }
    }
    return true;
  }

  static String _describeNight(List<_SleepSegment> segments) {
    var sleepSec = 0;
    var deepRem = false;
    DateTime? a;
    DateTime? b;
    for (final s in segments) {
      if (s.type == 3 || s.type == 4) deepRem = true;
      if (s.type == 2 || s.type == 3 || s.type == 4) {
        sleepSec += s.end.difference(s.start).inSeconds;
      }
      a = a == null || s.start.isBefore(a) ? s.start : a;
      b = b == null || s.end.isAfter(b) ? s.end : b;
    }
    return '${a ?? "?"}~${b ?? "?"} ${sleepSec ~/ 60}m '
        'deepRem=$deepRem';
  }

  /// 세션 단위 저장.
  ///
  /// - `source_key = {deviceAddress|unknown}|{sessionStartUtcEpochMinute}` 로
  ///   세션 upsert — 진행 중 수면의 end 연장도 같은 세션에 반영된다.
  /// - stage 교체는 **해당 session_id 행만** 지운다. 과거 `_saveNight()` 의
  ///   시간-겹침 삭제는 같은 시간대 다른 낮잠/세션까지 지웠다.
  /// - 사용자 분류(user_kind)는 upsert 에서 보존된다.
  Future<void> _saveNight(List<_SleepSegment> segments) async {
    final db = DbManager.I.appDB;

    var windowStart = segments.first.start;
    var windowEnd = segments.first.end;
    for (final s in segments) {
      if (s.start.isBefore(windowStart)) windowStart = s.start;
      if (s.end.isAfter(windowEnd)) windowEnd = s.end;
    }

    final deviceAddress = RingRepository.instance.deviceAddress;
    final sourceKey = '${deviceAddress ?? 'unknown'}|'
        '${windowStart.toUtc().millisecondsSinceEpoch ~/ 60000}';

    final span = SleepSessionSpan(
      startLocal: windowStart,
      endLocal: windowEnd,
    );
    const classifier = SleepSessionClassifier();
    final kind = classifier.classify(span);
    // 이중 방어 — classifier 가 night 가 아니면 DB 에 넣지 않는다.
    if (kind != SleepSessionKind.night) {
      debugPrint(
        '[SLEEP_SYNC] drop non-night classification=${kind.name} '
        '$windowStart~$windowEnd',
      );
      return;
    }

    DateTime day0(DateTime d) => DateTime(d.year, d.month, d.day);

    // 자정 경계 분할 — 기존 SleepDetails 스키마(date=일자, start/end/type) 유지.
    // 세션 정체성은 session_id 로 이어지므로 UI 는 두 날짜로 쪼개지 않는다.
    final inserts = <SleepDetailsCompanion>[];
    for (final seg in segments) {
      var cur = seg.start;
      while (cur.isBefore(seg.end)) {
        final dayKey = day0(cur);
        final nextDay = dayKey.add(const Duration(days: 1));
        final pieceEnd = seg.end.isBefore(nextDay) ? seg.end : nextDay;
        inserts.add(SleepDetailsCompanion.insert(
          date: dayKey,
          start: cur,
          end: pieceEnd,
          type: seg.type,
        ));
        cur = pieceEnd;
      }
    }
    if (inserts.isEmpty) return;

    final sessionId = await db.upsertSleepSession(
      sourceKey: sourceKey,
      deviceAddress: deviceAddress,
      startAtUtc: windowStart.toUtc(),
      endAtUtc: windowEnd.toUtc(),
      wakeDayKey: span.wakeDayKey,
      timezoneOffsetMinutes: windowStart.timeZoneOffset.inMinutes,
      autoKind: kind,
      confidence: null,
    );
    await db.replaceSessionStages(sessionId, inserts);

    debugPrint(
      '[SLEEP_SYNC] session#$sessionId ($sourceKey, ${kind.name}) '
      '$windowStart~$windowEnd saved (${inserts.length} rows)',
    );
  }

  static DateTime _fromEpochSec(int sec) =>
      DateTime.fromMillisecondsSinceEpoch(sec * 1000, isUtc: true).toLocal();

  static int _asInt(dynamic v, {int def = 0}) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v?.toString() ?? '') ?? def;
  }
}

class _SleepNight {
  _SleepNight({required this.segments, this.daysAgo});

  final List<_SleepSegment> segments;
  final int? daysAgo;
}

class _SleepSegment {
  _SleepSegment({required this.start, required this.end, required this.type});

  final DateTime start;
  final DateTime end;

  /// DB 타입: 2=light, 3=deep, 4=rem, 5=awake.
  final int type;
}
