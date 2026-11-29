enum SleepType {
  awake, // 깬
  shallow, // 얕은 수면
  deep, // 깊은 수면
  rem; // 렘 수면

  String get koreanChartLabel => switch (this) {
    SleepType.awake => '깨어남',
    SleepType.rem => 'REM수면',
    SleepType.shallow => '가벼운 잠',
    SleepType.deep => '깊은잠',
  };
}

/// 수면 세션 분류 — 표시 분류는 `user_kind ?? auto_kind`.
enum SleepSessionKind {
  /// 야간 주 수면 (수면 점수·규칙성 지표에 포함).
  night,

  /// 주간 수면/낮잠 (야간 합계에 합산하지 않음).
  nap,

  /// 확인 필요 — 자동 분류가 확신하지 못한 세션.
  unclassified,

  /// 기록에서 제외 (사용자 지정 오탐 또는 손상 데이터).
  excluded;

  static SleepSessionKind? tryParse(String? name) {
    if (name == null) return null;
    for (final k in SleepSessionKind.values) {
      if (k.name == name) return k;
    }
    return null;
  }
}
