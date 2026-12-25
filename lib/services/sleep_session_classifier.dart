import 'package:picnique_rosary_healthcare_smartring/core/constants/ring_measurement_policy.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/sleep.dart';
import 'package:picnique_rosary_healthcare_smartring/ring/time/ring_clock_codec.dart';

/// Classification thresholds — injectable so tests can vary policy without
/// touching the shared constants.
class SleepClassificationPolicy {
  const SleepClassificationPolicy({
    this.nightMinMinutes = RingMeasurementPolicy.nightMinMinutes,
    this.nightCoreWindowStartHour =
        RingMeasurementPolicy.nightCoreWindowStartHour,
    this.nightCoreWindowEndHour = RingMeasurementPolicy.nightCoreWindowEndHour,
    this.nightCoreOverlapRatio = RingMeasurementPolicy.nightCoreOverlapRatio,
    this.napMinMinutes = RingMeasurementPolicy.napMinMinutes,
    this.napMaxMinutes = RingMeasurementPolicy.napMaxMinutes,
    this.napWindowStartHour = RingMeasurementPolicy.napWindowStartHour,
    this.napWindowEndHour = RingMeasurementPolicy.napWindowEndHour,
    this.napDaytimeOverlapRatio =
        RingMeasurementPolicy.napDaytimeOverlapRatio,
  });

  final int nightMinMinutes;
  final int nightCoreWindowStartHour;
  final int nightCoreWindowEndHour;
  final double nightCoreOverlapRatio;
  final int napMinMinutes;
  final int napMaxMinutes;
  final int napWindowStartHour;
  final int napWindowEndHour;
  final double napDaytimeOverlapRatio;
}

/// A session's local time span, as the classifier sees it.
class SleepSessionSpan {
  const SleepSessionSpan({required this.startLocal, required this.endLocal});

  final DateTime startLocal;
  final DateTime endLocal;

  int get durationMinutes => endLocal.difference(startLocal).inMinutes;

  /// A night session belongs to the day the sleeper woke up.
  int get wakeDayKey => RingClockCodec.localDayKey(endLocal);

  bool get crossesMidnight =>
      RingClockCodec.localDayKey(startLocal) !=
      RingClockCodec.localDayKey(endLocal);
}

class ClassifiedSession {
  const ClassifiedSession({
    required this.span,
    required this.kind,
    required this.confidence,
  });

  final SleepSessionSpan span;
  final SleepSessionKind kind;
  final double confidence;
}

/// Initial automatic night classification.
///
/// 주간 수면(낮잠)·불확실 세션은 `excluded` — 앱에 표시·축적하지 않는다.
class SleepSessionClassifier {
  const SleepSessionClassifier({
    this.policy = const SleepClassificationPolicy(),
  });

  final SleepClassificationPolicy policy;

  /// A daytime, vendor-recorded candidate, not proof of actual sleep.
  bool isDaytimeCandidate(SleepSessionSpan span) {
    final minutes = span.durationMinutes;
    return minutes >= policy.napMinMinutes &&
        minutes <= policy.napMaxMinutes &&
        !span.crossesMidnight &&
        _daytimeOverlapMinutes(span) >= minutes * policy.napDaytimeOverlapRatio;
  }

  /// Classify one session in isolation.
  SleepSessionKind classify(SleepSessionSpan span) =>
      _classifyWithConfidence(span).kind;

  ClassifiedSession _classifyWithConfidence(SleepSessionSpan span) {
    final minutes = span.durationMinutes;
    if (minutes <= 0) {
      return ClassifiedSession(
        span: span,
        kind: SleepSessionKind.excluded,
        confidence: 0,
      );
    }

    final coreOverlap = _coreWindowOverlapMinutes(span);
    final isNightLength = minutes >= policy.nightMinMinutes;
    final inCore = span.crossesMidnight ||
        coreOverlap >= minutes * policy.nightCoreOverlapRatio;

    if (isNightLength && inCore) {
      return ClassifiedSession(
        span: span,
        kind: SleepSessionKind.night,
        confidence: span.crossesMidnight ? 0.9 : 0.7,
      );
    }

    final dayOverlap = _daytimeOverlapMinutes(span);
    final isNapLength =
        minutes >= policy.napMinMinutes && minutes <= policy.napMaxMinutes;
    final mostlyDaytime = dayOverlap >= minutes * policy.napDaytimeOverlapRatio;

    if (isNapLength && !span.crossesMidnight && mostlyDaytime) {
      // 주간 수면(낮잠)은 측정·축적·표시하지 않는다.
      return ClassifiedSession(
        span: span,
        kind: SleepSessionKind.excluded,
        confidence: 0.9,
      );
    }

    // 야간으로 확신할 수 없는 세션도 앱에 노출하지 않는다.
    return ClassifiedSession(
      span: span,
      kind: SleepSessionKind.excluded,
      confidence: 0.3,
    );
  }

  /// Classify a batch, enforcing "one main night per wake day": when several
  /// night candidates share a wake day, only the longest stays `night`; the
  /// others are excluded (주간/중복 세션 비표시).
  List<ClassifiedSession> classifyAll(List<SleepSessionSpan> spans) {
    final classified = spans.map(_classifyWithConfidence).toList();

    final nightByWakeDay = <int, List<int>>{};
    for (var i = 0; i < classified.length; i++) {
      if (classified[i].kind == SleepSessionKind.night) {
        nightByWakeDay
            .putIfAbsent(classified[i].span.wakeDayKey, () => [])
            .add(i);
      }
    }

    for (final indices in nightByWakeDay.values) {
      if (indices.length < 2) continue;
      indices.sort((a, b) => classified[b]
          .span
          .durationMinutes
          .compareTo(classified[a].span.durationMinutes));
      for (final i in indices.skip(1)) {
        classified[i] = ClassifiedSession(
          span: classified[i].span,
          kind: SleepSessionKind.excluded,
          confidence: 0.4,
        );
      }
    }
    return classified;
  }

  /// Minutes of the session inside the nightly core window
  /// (21:00 → next-day 11:00 around each midnight the session touches).
  int _coreWindowOverlapMinutes(SleepSessionSpan span) {
    var overlap = 0;
    // Core windows anchored on each day the session may straddle.
    final start = span.startLocal;
    var anchor = DateTime(start.year, start.month, start.day - 1);
    final lastAnchor = RingClockCodec.localDayStart(span.endLocal);
    while (!anchor.isAfter(lastAnchor)) {
      final windowStart = DateTime(anchor.year, anchor.month, anchor.day,
          policy.nightCoreWindowStartHour);
      final windowEnd = DateTime(anchor.year, anchor.month, anchor.day + 1,
          policy.nightCoreWindowEndHour);
      overlap += _overlapMinutes(
          span.startLocal, span.endLocal, windowStart, windowEnd);
      anchor = DateTime(anchor.year, anchor.month, anchor.day + 1);
    }
    return overlap;
  }

  /// Minutes of the session inside 06:00–21:00 of its own start day.
  int _daytimeOverlapMinutes(SleepSessionSpan span) {
    final d = RingClockCodec.localDayStart(span.startLocal);
    final windowStart =
        DateTime(d.year, d.month, d.day, policy.napWindowStartHour);
    final windowEnd =
        DateTime(d.year, d.month, d.day, policy.napWindowEndHour);
    return _overlapMinutes(
        span.startLocal, span.endLocal, windowStart, windowEnd);
  }

  static int _overlapMinutes(
      DateTime aStart, DateTime aEnd, DateTime bStart, DateTime bEnd) {
    final start = aStart.isAfter(bStart) ? aStart : bStart;
    final end = aEnd.isBefore(bEnd) ? aEnd : bEnd;
    if (!end.isAfter(start)) return 0;
    return end.difference(start).inMinutes;
  }
}
