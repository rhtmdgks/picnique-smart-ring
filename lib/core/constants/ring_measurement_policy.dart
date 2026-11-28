/// 반지·앱 건강 데이터 축적 정책.
///
/// - **연결 끊김·앱 종료**: 반지 펌웨어 자동 측정 ON → 반지 내부 메모리에 저장
/// - **연결 유지**: 네이티브 10분 주기 pull → pending 큐 → Drift DB
abstract final class RingMeasurementPolicy {
  /// 연결 중 앱 주도 자동 측정 주기(분). 심박·스트레스·SpO₂ 순차 측정.
  static const int autoMeasureIntervalMinutes = 5;

  static const Duration autoMeasureInterval = Duration(
    minutes: autoMeasureIntervalMinutes,
  );

  /// 반지 자동 심박 측정 간격(분). SpO₂·스트레스는 SDK가 on/off만 지원(펌웨어 주기).
  static const int ringAutoHeartIntervalMinutes = 10;

  /// 연결 중 앱 DB로 병합하는 주기(분).
  static const int appCollectIntervalMinutes = 10;

  static const Duration appCollectInterval = Duration(
    minutes: appCollectIntervalMinutes,
  );

  // ── 수면 감지(SleepGate) 정책 ─────────────────────────────
  /// 수면 후보 시간대 시작 시각(시). 21:00 부터 probe 후보.
  static const int sleepCandidateStartHour = 21;

  /// 수면 후보 시간대 종료 시각(시). 11:00 지나면 AWAKE 확정.
  static const int sleepCandidateEndHour = 11;

  /// 아침 sync / UI 기준 시각(시). (구 시간폴백 종료와 동일 값 유지)
  static const int sleepFallbackEndHour = 7;

  /// SleepGate 가 SLEEPING 으로 들어가려면 최소 이만큼의 수면(분).
  /// 저녁 정적(앉아 TV/폰) light 오탐으로 자동측정이 멈추는 것 방지.
  static const int sleepGateMinSleepMinutes = 60;

  /// SLEEPING hold 상한 — 이보다 길면 강제 기상(오탐 잠김 방지).
  static const Duration sleepGateMaxHold = Duration(hours: 12);

  /// DB 저장 최소 총 수면(분). 이보다 짧으면 버림.
  static const int sleepSaveMinTotalMinutes = 90;

  /// deep/REM 없이 light 만일 때 저장하려면 최소 이만큼(분).
  static const int sleepSaveMinLightOnlyMinutes = 180;

  /// 수면 probe(syncSleepNew offset 0) 간격.
  static const Duration sleepProbeInterval = Duration(minutes: 30);

  // ── 수면 세션 분류(SleepSessionClassifier) 정책 ──────────────
  /// 야간 주 수면 최소 길이(분).
  static const int nightMinMinutes = 180;

  /// 야간 core window 시작(시) — 21:00.
  static const int nightCoreWindowStartHour = 21;

  /// 야간 core window 종료(시, 다음날) — 11:00.
  static const int nightCoreWindowEndHour = 11;

  /// core window 와의 최소 겹침 비율 (세션 길이 대비).
  static const double nightCoreOverlapRatio = 0.5;

  /// 낮잠 최소/최대 길이(분).
  static const int napMinMinutes = 10;
  static const int napMaxMinutes = 180;

  /// 낮잠으로 인정하는 주간 구간(시) — 06:00~21:00.
  static const int napWindowStartHour = 6;
  static const int napWindowEndHour = 21;

  /// 낮잠이 주간 구간에 포함되어야 하는 비율.
  static const double napDaytimeOverlapRatio = 0.7;

  /// 세션 backfill 시 인접 stage 를 한 세션으로 묶는 최대 간격(분).
  static const int sessionBackfillGapMinutes = 30;

  /// 마지막 수면 세그먼트 종료 후 이 시간이 지나면 기상으로 판정.
  static const Duration sleepWakeConfirm = Duration(minutes: 30);
}
