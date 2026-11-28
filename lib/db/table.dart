// ignore_for_file: recursive_getters

part of 'app_db.dart';

class SleepDetails extends Table {
  // 상세 구간 ID
  IntColumn get id => integer().autoIncrement()();

  // 해당 구간이 속한 날짜(필요 시)
  DateTimeColumn get date => dateTime()();

  // 수면 구간 시작/끝
  DateTimeColumn get start => dateTime().named('start')();
  DateTimeColumn get end => dateTime().named('end')();

  // 타입: 3=deep, 2=light, 5=awake, 4=rem
  IntColumn get type =>
      integer().named('type').check(type.isIn([2, 3, 4, 5]))();

  // 소속 세션 (v7+). 기존 v6 행은 migration backfill 로 연결.
  IntColumn get sessionId =>
      integer().named('session_id').nullable().references(SleepSessions, #id)();

  @override
  List<Set<Column>> get uniqueKeys => [
    {date, start, end, type}, // 🔒 유니크 보장
  ];
}

/// 수면 세션 메타데이터 — 야간/낮잠 분류·사용자 수정·안정적 upsert 키.
///
/// `SleepDetails` 는 자정 분할된 stage 조각만 담고, 세션 정체성(진행 중 수면의
/// end 연장, wake day 귀속, night/nap 분류)은 이 테이블이 담당한다.
class SleepSessions extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// 안정적 재동기화 키: `{deviceAddress|unknown}|{startUtcEpochMinute}`.
  /// 진행 중 수면의 end 가 늘어나도 같은 키로 upsert 된다.
  TextColumn get sourceKey => text().named('source_key').unique()();

  TextColumn get deviceAddress =>
      text().named('device_address').nullable()();

  DateTimeColumn get startAtUtc => dateTime().named('start_at_utc')();
  DateTimeColumn get endAtUtc => dateTime().named('end_at_utc')();

  /// 로컬 yyyyMMdd — 야간 세션은 기상한 날에 귀속.
  IntColumn get wakeDayKey => integer().named('wake_day_key')();

  /// 저장 시점의 로컬 timezone offset(분) — UTC↔로컬 복원용.
  IntColumn get timezoneOffsetMinutes =>
      integer().named('timezone_offset_minutes')();

  /// 자동 분류 (SleepSessionKind.name: night/nap/unclassified/excluded).
  TextColumn get autoKind => text().named('auto_kind')();

  /// 사용자 수정값 — 표시 분류는 `user_kind ?? auto_kind`.
  TextColumn get userKind => text().named('user_kind').nullable()();

  RealColumn get confidence => real().named('confidence').nullable()();

  TextColumn get source =>
      text().named('source').withDefault(const Constant('yawellFirmware'))();

  DateTimeColumn get updatedAt => dateTime().named('updated_at')();
}

class HeartDetails extends Table {
  IntColumn get id => integer().autoIncrement()();

  DateTimeColumn get date => dateTime()();

  IntColumn get bpm => integer().named("bpm")();

  // 측정 출처 (MeasurementSource.name)
  TextColumn get source =>
      text().named('source').withDefault(const Constant('firmwareAuto'))();

  // 중복 방지 키: '{deviceAddress}|{stream}|{epochMs}|{source}'
  // (partial UNIQUE 인덱스 — NULL 은 중복 허용, 마이그레이션에서 생성)
  TextColumn get dedupeKey => text().named('dedupe_key').nullable()();

  // 반지 펌웨어가 부여한 시퀀스 (있을 때만)
  TextColumn get ringSeq => text().named('ring_seq').nullable()();
}

class StressDetails extends Table {
  IntColumn get id => integer().autoIncrement()(); // PK

  // 기록 시각 (로컬 DateTime)
  DateTimeColumn get date => dateTime()();

  // 스트레스 값 (예: 0~100 권장, 필요시 체크 추가 가능)
  IntColumn get stress => integer().named('stress')();

  // 측정 출처 (MeasurementSource.name)
  TextColumn get source =>
      text().named('source').withDefault(const Constant('firmwareAuto'))();

  // 중복 방지 키 (partial UNIQUE 인덱스)
  TextColumn get dedupeKey => text().named('dedupe_key').nullable()();

  // 반지 펌웨어가 부여한 시퀀스 (있을 때만)
  TextColumn get ringSeq => text().named('ring_seq').nullable()();
}

// ── 산소포화도: id / date / spo2 ─────────────────────────
class BloodOxygenDetails extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get date => dateTime()(); // 측정 시각
  IntColumn get spo2 =>
      integer().named('spo2') // 0~100 권장
      // .check(spo2.isBetweenValues(0, 100))        // 필요시 활성화
      ();

  // 측정 출처 (MeasurementSource.name)
  TextColumn get source =>
      text().named('source').withDefault(const Constant('firmwareAuto'))();

  // 중복 방지 키 (partial UNIQUE 인덱스)
  TextColumn get dedupeKey => text().named('dedupe_key').nullable()();

  // 반지 펌웨어가 부여한 시퀀스 (있을 때만)
  TextColumn get ringSeq => text().named('ring_seq').nullable()();
}

// ── 스포츠(걸음/뛰기/거리/칼로리) 15분 단위: id / date / timeIndex / walkSteps / runSteps / distance / calorie
//   - timeIndex: 0..95 (15분 슬롯)
//   - date: 슬롯의 실제 시각(= dayStart + timeIndex*15분)
class SportDetails extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get date => dateTime()(); // 해당 15분 슬롯 시작 시각 (로컬)
  IntColumn get timeIndex =>
      integer().named('time_index') // 0..95
      // .check(timeIndex.isBetweenValues(0, 95))     // 필요시 활성화
      ();

  IntColumn get walkSteps => integer().named('walk_steps')(); // 보행 걸음수
  IntColumn get runSteps => integer().named('run_steps')(); // 달리기 걸음수
  IntColumn get distance => integer().named('distance')(); // (m)로 가정
  IntColumn get calorie => integer().named('calorie')(); // (cal)로 가정

  // 같은 date(시각) 중복 입력 방지를 위해 유니크 키 권장
  @override
  List<Set<Column>> get uniqueKeys => [
    {date, timeIndex},
  ];
}

class RosarySessions extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get startAt => dateTime()(); // 기록 시작 시각
  DateTimeColumn get endAt => dateTime()(); // 기록 종료 시각
  IntColumn get tapCount => integer()(); // 세션 동안 감지된 터치 개수
  BoolColumn get wydDedicated =>
      boolean().withDefault(const Constant(false))(); // WYD 봉헌 여부
}
