import 'package:flutter/foundation.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/sleep.dart';
import 'package:picnique_rosary_healthcare_smartring/db/app_db.dart';
import 'package:picnique_rosary_healthcare_smartring/providers/db/db_manager.dart';
import 'package:picnique_rosary_healthcare_smartring/ring/time/ring_clock_codec.dart';

/// Session-kind-aware sleep queries — replaces the UI's direct use of
/// `BleRepository.getTodaySleepHM()`'s 18:00~18:00 window, which merged
/// night sleep and naps into one number.
class SleepSessionRepository {
  SleepSessionRepository._();
  static final SleepSessionRepository instance = SleepSessionRepository._();

  AppDatabase get _db => DbManager.I.appDB;

  static SleepSessionKind effectiveKind(SleepSession s) =>
      SleepSessionKind.tryParse(s.userKind) ??
      SleepSessionKind.tryParse(s.autoKind) ??
      SleepSessionKind.unclassified;

  /// Sessions in a wake-day range whose effective kind matches [kind]
  /// (excluded sessions never match).
  Future<List<SleepSession>> sessionsForKind(
    SleepSessionKind kind, {
    required int fromDayKey,
    required int toDayKey,
  }) async {
    await DbManager.I.open();
    final all = await _db.fetchSessionsByWakeDayRange(fromDayKey, toDayKey);
    return all.where((s) => effectiveKind(s) == kind).toList();
  }

  Future<List<SleepSession>> needsReview({int days = 7}) async {
    await DbManager.I.open();
    final now = DateTime.now();
    final from = RingClockCodec.localDayKey(
      now.subtract(Duration(days: days - 1)),
    );
    final to = RingClockCodec.localDayKey(now);
    final all = await _db.fetchSessionsByWakeDayRange(from, to);
    return all
        .where((s) => effectiveKind(s) == SleepSessionKind.unclassified)
        .toList();
  }

  /// 사용자 분류 수정 (`null` = 자동 분류로 복귀).
  Future<void> setUserKind(int sessionId, SleepSessionKind? kind) async {
    await DbManager.I.open();
    await _db.setSessionUserKind(sessionId, kind);
    debugPrint('[SLEEP_REPO] session#$sessionId user_kind=${kind?.name}');
  }

  /// 가장 최근 야간 주 수면 요약 (같은 wake day 에 여러 night 후보면 최장).
  Future<NightSleepSummary?> latestNight({int lookBackDays = 7}) async {
    await DbManager.I.open();
    final now = DateTime.now();
    final from = RingClockCodec.localDayKey(
      now.subtract(Duration(days: lookBackDays)),
    );
    final to = RingClockCodec.localDayKey(now);
    final nights = await sessionsForKind(
      SleepSessionKind.night,
      fromDayKey: from,
      toDayKey: to,
    );
    if (nights.isEmpty) return null;

    final latestDay =
        nights.map((s) => s.wakeDayKey).reduce((a, b) => a > b ? a : b);
    final candidates =
        nights.where((s) => s.wakeDayKey == latestDay).toList()
          ..sort((a, b) => b.endAtUtc
              .difference(b.startAtUtc)
              .compareTo(a.endAtUtc.difference(a.startAtUtc)));
    final main = candidates.first;
    final sleepMinutes = await _sleepMinutes(main.id);
    return NightSleepSummary(
      session: main,
      sleepMinutes: sleepMinutes,
      bedtimeLocal: main.startAtUtc.toLocal(),
      wakeLocal: main.endAtUtc.toLocal(),
    );
  }

  /// 특정 wake day(기본: 오늘)의 낮잠 요약.
  Future<NapSummary> napsForDay({int? dayKey}) async {
    await DbManager.I.open();
    final key = dayKey ?? RingClockCodec.localDayKey(DateTime.now());
    final naps = await sessionsForKind(
      SleepSessionKind.nap,
      fromDayKey: key,
      toDayKey: key,
    );
    final entries = <NapEntry>[];
    for (final s in naps) {
      entries.add(NapEntry(
        session: s,
        sleepMinutes: await _sleepMinutes(s.id),
      ));
    }
    entries.sort(
      (a, b) => a.session.startAtUtc.compareTo(b.session.startAtUtc),
    );
    final total = entries.fold<int>(0, (sum, e) => sum + e.sleepMinutes);
    final longest = entries.isEmpty
        ? 0
        : entries.map((e) => e.sleepMinutes).reduce((a, b) => a > b ? a : b);
    return NapSummary(
      dayKey: key,
      naps: entries,
      totalMinutes: total,
      longestMinutes: longest,
    );
  }

  /// awake(5) 제외 실수면 분.
  Future<int> _sleepMinutes(int sessionId) async {
    final stages = await _db.fetchStagesForSession(sessionId);
    var minutes = 0;
    for (final st in stages) {
      if (st.type == 2 || st.type == 3 || st.type == 4) {
        minutes += st.end.difference(st.start).inMinutes;
      }
    }
    return minutes;
  }

  Future<List<SleepDetail>> stagesForSession(int sessionId) async {
    await DbManager.I.open();
    return _db.fetchStagesForSession(sessionId);
  }

  /// 최근 [days]일 낮잠 세션 (주간 탭 목록용).
  Future<List<NapEntry>> napsForRange({int days = 7}) async {
    await DbManager.I.open();
    final now = DateTime.now();
    final from = RingClockCodec.localDayKey(
      now.subtract(Duration(days: days - 1)),
    );
    final to = RingClockCodec.localDayKey(now);
    final naps = await sessionsForKind(
      SleepSessionKind.nap,
      fromDayKey: from,
      toDayKey: to,
    );
    final entries = <NapEntry>[];
    for (final s in naps) {
      entries.add(NapEntry(
        session: s,
        sleepMinutes: await _sleepMinutes(s.id),
      ));
    }
    entries.sort(
      (a, b) => b.session.startAtUtc.compareTo(a.session.startAtUtc),
    );
    return entries;
  }
}

class NightSleepSummary {
  const NightSleepSummary({
    required this.session,
    required this.sleepMinutes,
    required this.bedtimeLocal,
    required this.wakeLocal,
  });

  final SleepSession session;
  final int sleepMinutes;
  final DateTime bedtimeLocal;
  final DateTime wakeLocal;

  (int, int) get hm => (sleepMinutes ~/ 60, sleepMinutes % 60);
}

class NapEntry {
  const NapEntry({required this.session, required this.sleepMinutes});

  final SleepSession session;
  final int sleepMinutes;

  DateTime get startLocal => session.startAtUtc.toLocal();
  DateTime get endLocal => session.endAtUtc.toLocal();
}

class NapSummary {
  const NapSummary({
    required this.dayKey,
    required this.naps,
    required this.totalMinutes,
    required this.longestMinutes,
  });

  final int dayKey;
  final List<NapEntry> naps;
  final int totalMinutes;
  final int longestMinutes;

  int get count => naps.length;
}
