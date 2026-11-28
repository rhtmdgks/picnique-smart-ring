import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'dart:io';

import 'package:picnique_rosary_healthcare_smartring/core/constants/ring_measurement_policy.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/sleep.dart';
import 'package:picnique_rosary_healthcare_smartring/services/sleep_session_classifier.dart';

part 'app_db.g.dart'; // drift 생성 파일
part 'table.dart'; // 테이블 정의 (SleepOveralls, SleepDetails, HeartDetails, StressDetails, BloodOxygenDetails, SportDetails)

@DriftDatabase(
  tables: [
    SleepDetails,
    SleepSessions,
    HeartDetails,
    StressDetails, // ← 추가
    BloodOxygenDetails, // ← 추가
    SportDetails, // ← 추가
    RosarySessions,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase({String filename = 'db.sqlite'}) : super(_openConnection(filename));

  /// 테스트용 — in-memory 등 임의 executor 주입.
  AppDatabase.forTesting(super.e);

  // 스키마 버전 ↑ (v6 → v7: SleepSessions + SleepDetails.session_id)
  @override
  int get schemaVersion => 7;

  /// dedupe_key partial UNIQUE 인덱스 — NULL(기존 행)은 중복 허용.
  Future<void> _createDedupeIndexes() async {
    for (final table in ['heart_details', 'stress_details', 'blood_oxygen_details']) {
      await customStatement(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_${table}_dedupe_key '
        'ON $table(dedupe_key) WHERE dedupe_key IS NOT NULL',
      );
    }
  }

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _createDedupeIndexes();
    },
    onUpgrade: (m, from, to) async {
      // v1 → v2: HeartDetails 신설
      if (from < 2) {
        await m.createTable(heartDetails);
      }
      // v2 → v3: Stress/BloodOxygen/Sport 신설
      if (from < 3) {
        await m.createTable(stressDetails);
        await m.createTable(bloodOxygenDetails);
        await m.createTable(sportDetails);

        // 필요 시 인덱스 (선택)
        // await customStatement('CREATE INDEX IF NOT EXISTS idx_sport_date ON sport_details(date)');
        // await customStatement('CREATE INDEX IF NOT EXISTS idx_bloodoxygen_date ON blood_oxygen_details(date)');
      }
      if (from < 4) {
        await m.createTable(rosarySessions);
      }
      if (from < 5) {
        await m.addColumn(rosarySessions, rosarySessions.wydDedicated);
      }
      // v5 → v6: 측정 출처·중복키·펌웨어 시퀀스 컬럼 추가
      if (from < 6) {
        await m.addColumn(heartDetails, heartDetails.source);
        await m.addColumn(heartDetails, heartDetails.dedupeKey);
        await m.addColumn(heartDetails, heartDetails.ringSeq);
        await m.addColumn(stressDetails, stressDetails.source);
        await m.addColumn(stressDetails, stressDetails.dedupeKey);
        await m.addColumn(stressDetails, stressDetails.ringSeq);
        await m.addColumn(bloodOxygenDetails, bloodOxygenDetails.source);
        await m.addColumn(bloodOxygenDetails, bloodOxygenDetails.dedupeKey);
        await m.addColumn(bloodOxygenDetails, bloodOxygenDetails.ringSeq);
        await _createDedupeIndexes();
      }
      // v6 → v7: 수면 세션 테이블 + SleepDetails.session_id + backfill.
      // 기존 stage 행은 삭제하지 않고 세션에 연결만 한다.
      if (from < 7) {
        await transaction(() async {
          await m.createTable(sleepSessions);
          await m.addColumn(sleepDetails, sleepDetails.sessionId);
          await backfillSleepSessions();
        });
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA journal_mode=WAL;');
      await customStatement('PRAGMA busy_timeout=5000;');
      await customStatement('PRAGMA foreign_keys=ON;');
    },
  );
  // ------------------------------
  // SleepDetails CRUD / Query
  // ------------------------------
  Future<List<SleepDetail>> getAllDetails() => select(sleepDetails).get();

  Future<List<SleepDetail>> fetchDetailsByDate(DateTime date) =>
      (select(sleepDetails)..where((t) => t.date.equals(date))).get();

  Future<List<SleepDetail>> fetchDetailsByType(int typeValue) =>
      (select(sleepDetails)..where((t) => t.type.equals(typeValue))).get();

  Future<int> insertDetail(SleepDetailsCompanion detail) =>
      into(sleepDetails).insert(detail);

  Future<bool> updateDetail(SleepDetail detail) =>
      update(sleepDetails).replace(detail);

  Future<int> deleteDetail(int id) =>
      (delete(sleepDetails)..where((t) => t.id.equals(id))).go();

  Stream<List<SleepDetail>> watchAllDetails() => select(sleepDetails).watch();

  // ------------------------------
  // SleepSessions CRUD / Query
  // ------------------------------

  /// 안정적 source_key 로 세션 upsert.
  ///
  /// - 진행 중 수면의 end 연장 → 같은 키 행의 end/wake_day/auto_kind 갱신
  /// - 사용자가 수정한 `user_kind` 는 재동기화에서도 보존
  /// 반환: 세션 row id.
  Future<int> upsertSleepSession({
    required String sourceKey,
    required String? deviceAddress,
    required DateTime startAtUtc,
    required DateTime endAtUtc,
    required int wakeDayKey,
    required int timezoneOffsetMinutes,
    required SleepSessionKind autoKind,
    double? confidence,
    String source = 'yawellFirmware',
    DateTime? updatedAt,
  }) async {
    final existing = await (select(sleepSessions)
          ..where((t) => t.sourceKey.equals(sourceKey)))
        .getSingleOrNull();
    final now = updatedAt ?? DateTime.now().toUtc();
    if (existing != null) {
      await (update(sleepSessions)..where((t) => t.id.equals(existing.id)))
          .write(SleepSessionsCompanion(
        endAtUtc: Value(endAtUtc),
        wakeDayKey: Value(wakeDayKey),
        timezoneOffsetMinutes: Value(timezoneOffsetMinutes),
        autoKind: Value(autoKind.name),
        confidence: Value(confidence),
        updatedAt: Value(now),
        // userKind 는 건드리지 않는다 — 사용자 override 보존.
      ));
      return existing.id;
    }
    return into(sleepSessions).insert(SleepSessionsCompanion.insert(
      sourceKey: sourceKey,
      deviceAddress: Value(deviceAddress),
      startAtUtc: startAtUtc,
      endAtUtc: endAtUtc,
      wakeDayKey: wakeDayKey,
      timezoneOffsetMinutes: timezoneOffsetMinutes,
      autoKind: autoKind.name,
      confidence: Value(confidence),
      source: Value(source),
      updatedAt: now,
    ));
  }

  /// 세션의 stage 를 교체한다 — **해당 session_id 의 행만** 지운다.
  /// (시간 겹침 기준 삭제는 다른 낮잠/세션을 지울 수 있어 금지.)
  Future<void> replaceSessionStages(
    int sessionId,
    List<SleepDetailsCompanion> stages,
  ) async {
    await transaction(() async {
      await (delete(sleepDetails)
            ..where((t) => t.sessionId.equals(sessionId)))
          .go();
      await batch(
        (b) => b.insertAll(
          sleepDetails,
          [
            for (final s in stages)
              s.copyWith(sessionId: Value(sessionId)),
          ],
          mode: InsertMode.insertOrReplace,
        ),
      );
    });
  }

  Future<SleepSession?> sessionBySourceKey(String key) =>
      (select(sleepSessions)..where((t) => t.sourceKey.equals(key)))
          .getSingleOrNull();

  /// wake day 범위의 세션 조회 (dayKey: yyyyMMdd, inclusive).
  Future<List<SleepSession>> fetchSessionsByWakeDayRange(
    int fromDayKey,
    int toDayKey,
  ) =>
      (select(sleepSessions)
            ..where((t) =>
                t.wakeDayKey.isBiggerOrEqualValue(fromDayKey) &
                t.wakeDayKey.isSmallerOrEqualValue(toDayKey))
            ..orderBy([(t) => OrderingTerm(expression: t.startAtUtc)]))
          .get();

  Future<List<SleepDetail>> fetchStagesForSession(int sessionId) =>
      (select(sleepDetails)
            ..where((t) => t.sessionId.equals(sessionId))
            ..orderBy([(t) => OrderingTerm(expression: t.start)]))
          .get();

  /// 사용자 분류 수정 — null 전달 시 자동 분류로 되돌림.
  Future<void> setSessionUserKind(int sessionId, SleepSessionKind? kind) =>
      (update(sleepSessions)..where((t) => t.id.equals(sessionId))).write(
        SleepSessionsCompanion(
          userKind: Value(kind?.name),
          updatedAt: Value(DateTime.now().toUtc()),
        ),
      );

  /// v6 → v7 backfill: 기존 stage 행을 간격 30분 이내로 묶어 세션 생성 후
  /// session_id 연결. 확신할 수 없는 세션은 classifier 가 unclassified 로 둔다.
  Future<void> backfillSleepSessions() async {
    final rows = await (select(sleepDetails)
          ..orderBy([(t) => OrderingTerm(expression: t.start)]))
        .get();
    if (rows.isEmpty) return;

    const gap = Duration(minutes: RingMeasurementPolicy.sessionBackfillGapMinutes);
    const classifier = SleepSessionClassifier();

    final groups = <List<SleepDetail>>[];
    var current = <SleepDetail>[];
    DateTime? currentEnd;
    for (final row in rows) {
      if (current.isEmpty || currentEnd == null ||
          row.start.difference(currentEnd) > gap) {
        current = [row];
        groups.add(current);
        currentEnd = row.end;
      } else {
        current.add(row);
        if (row.end.isAfter(currentEnd)) currentEnd = row.end;
      }
    }

    for (final group in groups) {
      var start = group.first.start;
      var end = group.first.end;
      for (final r in group) {
        if (r.start.isBefore(start)) start = r.start;
        if (r.end.isAfter(end)) end = r.end;
      }
      final span = SleepSessionSpan(startLocal: start, endLocal: end);
      final kind = classifier.classify(span);
      final sourceKey =
          'backfill|${start.toUtc().millisecondsSinceEpoch ~/ 60000}';
      final id = await upsertSleepSession(
        sourceKey: sourceKey,
        deviceAddress: null,
        startAtUtc: start.toUtc(),
        endAtUtc: end.toUtc(),
        wakeDayKey: span.wakeDayKey,
        timezoneOffsetMinutes: start.timeZoneOffset.inMinutes,
        autoKind: kind,
        source: 'backfill',
      );
      for (final r in group) {
        await (update(sleepDetails)..where((t) => t.id.equals(r.id)))
            .write(SleepDetailsCompanion(sessionId: Value(id)));
      }
    }
  }

  // ------------------------------
  // HeartDetails CRUD / Query
  // ------------------------------
  Future<List<HeartDetail>> getAllHeartDetails() => select(heartDetails).get();

  Future<List<HeartDetail>> getAllHeartDetailsByDate(DateTime date) =>
      (select(heartDetails)..where((t) => t.date.equals(date))).get();

  Future<int> insertHeartDetail(HeartDetailsCompanion detail) =>
      into(heartDetails).insert(detail);

  Future<int> deleteHeartDetailsInRange(DateTime from, DateTime to) => (delete(
    heartDetails,
  )..where((t) => t.date.isBetweenValues(from, to))).go();

  // ------------------------------
  // StressDetails CRUD / Query
  // ------------------------------
  Future<int> insertStress(StressDetailsCompanion row) =>
      into(stressDetails).insert(row);

  Future<StressDetail?> latestStress() {
    final q = select(stressDetails)
      ..orderBy([
        (t) => OrderingTerm(expression: t.date, mode: OrderingMode.desc),
      ])
      ..limit(1);
    return q.getSingleOrNull();
  }

  Future<int> deleteStressInRange(DateTime from, DateTime to) => (delete(
    stressDetails,
  )..where((t) => t.date.isBetweenValues(from, to))).go();

  // ------------------------------
  // BloodOxygenDetails (SpO₂) CRUD / Query
  // ------------------------------
  Future<int> insertSpO2(BloodOxygenDetailsCompanion row) =>
      into(bloodOxygenDetails).insert(row);

  Future<List<BloodOxygenDetail>> fetchSpO2InRange(
    DateTime from,
    DateTime to,
  ) => (select(
    bloodOxygenDetails,
  )..where((t) => t.date.isBetweenValues(from, to))).get();

  Future<int> deleteSpO2InRange(DateTime from, DateTime to) => (delete(
    bloodOxygenDetails,
  )..where((t) => t.date.isBetweenValues(from, to))).go();

  // ------------------------------
  // SportDetails (걸음/거리/칼로리) CRUD / Query
  // ------------------------------
  Future<int> insertSport(SportDetailsCompanion row) =>
      into(sportDetails).insert(row, mode: InsertMode.insertOrIgnore);

  Future<List<SportDetail>> fetchSportByDay(DateTime dayStart) {
    final nextDay = DateTime(dayStart.year, dayStart.month, dayStart.day + 1);
    return (select(sportDetails)
          ..where(
            (t) =>
                t.date.isBiggerOrEqualValue(dayStart) &
                t.date.isSmallerThanValue(nextDay),
          )
          ..orderBy([
            (t) =>
                OrderingTerm(expression: t.timeIndex, mode: OrderingMode.asc),
          ]))
        .get();
  }

  Future<int> deleteSportByDay(DateTime dayStart) {
    final nextDay = DateTime(dayStart.year, dayStart.month, dayStart.day + 1);
    return (delete(sportDetails)..where(
          (t) =>
              t.date.isBiggerOrEqualValue(dayStart) &
              t.date.isSmallerThanValue(nextDay),
        ))
        .go();
  }

  /// `syncSportDetail` 결과 저장.
  ///
  /// - 슬롯 날짜는 packet 안의 BCD 날짜(각 row 의 year/month/day) 기준으로
  ///   그룹화한다 — sync 실행 시각을 날짜로 쓰지 않는다(자정 경계 안전).
  /// - [complete] == true 일 때만 해당 날짜를 delete 후 replace 한다.
  ///   부분 응답(timeout)은 upsert 만 수행해 기존 하루 데이터를 지우지 않는다.
  /// - delete + insert 는 하나의 transaction 으로 묶는다.
  Future<void> saveSportDetailsFromNative(
    List<Map<String, dynamic>> details, {
    bool complete = true,
  }) async {
    if (details.isEmpty) return;

    int asInt(dynamic v, {int def = 0}) {
      if (v == null) return def;
      if (v is int) return v;
      if (v is num) return v.toInt();
      if (v is String) return int.tryParse(v) ?? def;
      return def;
    }

    // 같은 응답에 여러 날짜(자정 직후 늦게 도착한 전날 packet 등)가 섞여도
    // 각 슬롯을 자기 날짜에 저장한다.
    final byDay = <DateTime, List<Map<String, dynamic>>>{};
    for (final e in details) {
      final day = DateTime(
        asInt(e['year']),
        asInt(e['month']),
        asInt(e['day']),
      );
      byDay.putIfAbsent(day, () => []).add(e);
    }

    await transaction(() async {
      for (final entry in byDay.entries) {
        final dayStart = entry.key;
        if (complete) {
          await deleteSportByDay(dayStart);
        }
        await batch((b) {
          for (final e in entry.value) {
            final ti = asInt(e['timeIndex']);
            final slotTime = dayStart.add(Duration(minutes: ti * 15));
            b.insert(
              sportDetails,
              SportDetailsCompanion.insert(
                date: slotTime,
                timeIndex: ti,
                walkSteps: asInt(e['walkSteps']),
                runSteps: asInt(e['runSteps']),
                distance: asInt(e['distance']),
                calorie: asInt(e['calorie']),
              ),
              // date+timeIndex UNIQUE — 같은 슬롯은 최신 값으로 교체.
              mode: InsertMode.insertOrReplace,
            );
          }
        });
      }
    });
  }

  // ------------------------------
  // RosarySessions CRUD / Query
  // ------------------------------
  Future<int> insertRosarySession(RosarySessionsCompanion row) =>
      into(rosarySessions).insert(row);

  Future<List<RosarySession>> fetchRosarySessions({
    DateTime? from,
    DateTime? to,
  }) {
    final q = select(rosarySessions);
    if (from != null && to != null) {
      q.where(
        (t) =>
            t.startAt.isBiggerOrEqualValue(from) &
            t.endAt.isSmallerThanValue(to),
      );
    }
    q.orderBy([(t) => OrderingTerm(expression: t.startAt)]);
    return q.get();
  }

  Future<RosarySession?> latestUndedicatedRosarySession() {
    final q = select(rosarySessions)
      ..where((t) => t.wydDedicated.equals(false) & t.tapCount.isBiggerThanValue(0))
      ..orderBy([
        (t) => OrderingTerm(expression: t.endAt, mode: OrderingMode.desc),
      ])
      ..limit(1);
    return q.getSingleOrNull();
  }

  Future<bool> markRosarySessionWydDedicated(int sessionId) async {
    final updated = await (update(rosarySessions)
          ..where((t) => t.id.equals(sessionId)))
        .write(const RosarySessionsCompanion(wydDedicated: Value(true)));
    return updated > 0;
  }
}

// DB 파일 경로 설정
LazyDatabase _openConnection(String filename) {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, filename));
    return NativeDatabase(file);
  });
}
