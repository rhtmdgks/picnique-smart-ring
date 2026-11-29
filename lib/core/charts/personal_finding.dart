part of 'vital_history.dart';

/// Two consecutive local clock hours with observations in both hours at least
/// 30 minutes apart. Quarters carry equal weight within each hour and each
/// hour contributes equally; bursts and duplicate timestamps get no extra vote.
class _Slot {
  _Slot(QueryRow r)
    : day = DateTime.parse(r.read<String>('day')),
      hour = r.read<int>('slot'),
      source = r.read<String>('source'),
      mean = r.read<double>('v'),
      count = r.read<int>('n');
  final DateTime day;
  final String source;
  final int hour, count;
  final double mean;
}

sealed class PersonalFinding {
  const PersonalFinding(
    this.source,
    this.from,
    this.to,
    this.days,
    this.observations,
    this.difference,
  );
  final String source;
  final DateTime from, to;
  final int days, observations;
  final double difference;
}

class BaselineFinding extends PersonalFinding {
  BaselineFinding._(List<_Slot> current, List<_Slot> reference, this.baseline)
    : hour = current.first.hour,
      currentFrom = current.first.day,
      currentTo = current.last.day,
      currentMean = _mean(current),
      currentCount = current.fold(0, (n, r) => n + r.count),
      super(
        current.first.source,
        reference.first.day,
        reference.last.day,
        reference.length,
        reference.fold(0, (n, r) => n + r.count),
        _mean(current) - baseline,
      );
  final int hour, currentCount;
  final DateTime currentFrom, currentTo;
  final double currentMean, baseline;
}

class RepeatedFinding extends PersonalFinding {
  RepeatedFinding._(
    this.firstHour,
    this.lastHour,
    List<(_Slot, _Slot)> pairs,
    this.matching,
    double difference,
  ) : super(
        pairs.first.$1.source,
        pairs.first.$1.day,
        pairs.last.$1.day,
        pairs.length,
        pairs.fold(0, (n, p) => n + p.$1.count + p.$2.count),
        difference,
      );
  final int firstHour, lastHour, matching;
}

double _mean(List<_Slot> slots) =>
    slots.fold<double>(0, (sum, s) => sum + s.mean) / slots.length;

double _median(List<double> values) {
  final ordered = values.toList()..sort();
  final mid = ordered.length ~/ 2;
  return ordered.length.isOdd
      ? ordered[mid]
      : (ordered[mid - 1] + ordered[mid]) / 2;
}

/// Product display heuristics for deciding which differences merit a card.
/// These thresholds express no judgement about a person's health.
double _displayFloor(DataType metric) => switch (metric) {
  DataType.HeartRate => 8,
  DataType.Oxygen => 3,
  DataType.Stress => 10,
  _ => throw ArgumentError.value(metric, 'metric'),
};

/// `where` is the same metric-specific table/validity predicate as the chart.
/// One result row per date, source and two-hour slot bounds memory even across
/// the three-month view. Counts are distinct recorded instants, not BLE packets.
Future<PersonalFinding?> _loadPersonalFinding(
  AppDatabase db,
  DataType metric,
  DateTime start,
  DateTime end, {
  required bool singleDay,
  required String where,
  required String column,
}) async {
  final target = DateTime(end.year, end.month, end.day - 1);
  final targetDays = metric == DataType.Oxygen ? 3 : 1;
  final targetStart = DateTime(
    target.year,
    target.month,
    target.day - targetDays + 1,
  );
  final compareBaseline = singleDay || metric == DataType.Oxygen;
  final earliest = compareBaseline
      ? DateTime(targetStart.year, targetStart.month, targetStart.day - 14)
      : start;
  final rows = await db
      .customSelect(
        '''
    WITH instants AS (
      SELECT date, source, AVG(DISTINCT $column) AS v $where
      AND source IN ('firmwareAuto','appManual','appTimerFallback')
      GROUP BY source,date
    ), quarters AS (
      SELECT source, date(date,'unixepoch','localtime') AS day,
        CAST(strftime('%H',date,'unixepoch','localtime') AS INTEGER) AS h,
        CAST(strftime('%M',date,'unixepoch','localtime') AS INTEGER)/15 AS q,
        AVG(v) AS v, COUNT(*) AS n, MIN(date) AS lo, MAX(date) AS hi
      FROM instants GROUP BY source, day, h, q
    ), hours AS (
      SELECT source, day, h, AVG(v) AS v, SUM(n) AS n, MIN(lo) AS lo, MAX(hi) AS hi
      FROM quarters GROUP BY source,day,h
    )
    SELECT source, day, (h/2)*2 AS slot, AVG(v) AS v, SUM(n) AS n
    FROM hours GROUP BY source,day,slot
    HAVING COUNT(*)=2 AND MAX(hi)-MIN(lo)>=1800
    ORDER BY day,source,slot
  ''',
        variables: [
          Variable.withDateTime(earliest),
          Variable.withDateTime(end),
        ],
      )
      .get();
  final slots = rows.map(_Slot.new).toList();
  return compareBaseline
      ? _baseline(slots, targetStart, targetDays, _displayFloor(metric))
      : _recurrence(slots, _displayFloor(metric));
}

BaselineFinding? _baseline(
  List<_Slot> slots,
  DateTime targetStart,
  int targetDays,
  double floor,
) {
  // Same stored source, same clock slot, one vote per adequately sampled
  // date. Each target day must show the same shift; none enters the baseline.
  final groups = <(String, int), List<_Slot>>{};
  for (final slot in slots) {
    (groups[(slot.source, slot.hour)] ??= []).add(slot);
  }
  BaselineFinding? best;
  for (final group in groups.values) {
    final prior = group.where((s) => s.day.isBefore(targetStart)).toList();
    final current = group.where((s) => !s.day.isBefore(targetStart)).toList();
    if (prior.length < 5 ||
        prior.length <= (best?.days ?? 0) ||
        current.length != targetDays)
      continue;
    final means = prior.map((v) => v.mean).toList();
    final median = _median(means), delta = _mean(current) - median;
    final variability = _median(means.map((v) => (v - median).abs()).toList());
    if (current.any(
      (s) =>
          (s.mean - median) * delta.sign < math.max(floor, 2.5 * variability),
    ))
      continue;
    final agree = means
        .where((v) => current.every((s) => (s.mean - v) * delta.sign >= floor))
        .length;
    if (agree * 5 >= prior.length * 4)
      best = BaselineFinding._(current, prior, median);
  }
  return best;
}

RepeatedFinding? _recurrence(List<_Slot> slots, double floor) {
  // Compare the same morning and evening slots on the same dates with the
  // same stored source. Prioritize qualifying pairs by coverage,
  // independent of the size or direction of any difference.
  final byDay = <(String, DateTime), List<_Slot>>{};
  for (final slot in slots) {
    (byDay[(slot.source, slot.day)] ??= []).add(slot);
  }
  final candidates = <(String, int, int), List<(_Slot, _Slot)>>{};
  for (final day in byDay.values) {
    for (final early in day.where((s) => s.hour >= 6 && s.hour < 12)) {
      for (final late in day.where((s) => s.hour >= 16 && s.hour < 22)) {
        (candidates[(early.source, early.hour, late.hour)] ??= []).add((
          early,
          late,
        ));
      }
    }
  }
  RepeatedFinding? best;
  for (final pairs in candidates.values) {
    if (pairs.length < 5 || pairs.length <= (best?.days ?? 0)) continue;
    final differences = pairs.map((p) => p.$2.mean - p.$1.mean).toList();
    final delta = _median(differences);
    if (delta.abs() < floor) continue;
    final matching = differences.where((v) => v * delta.sign >= floor).length;
    if (matching * 5 < pairs.length * 4) continue;
    final sameDirection = differences.where((v) => v * delta.sign > 0).length;
    best = RepeatedFinding._(
      pairs.first.$1.hour,
      pairs.first.$2.hour,
      pairs,
      sameDirection,
      delta,
    );
  }
  return best;
}
