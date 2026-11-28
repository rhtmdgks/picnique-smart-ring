import 'dart:math' as math;
import 'package:drift/drift.dart';
import '../../db/app_db.dart';
import '../enum/data_type.dart';
import '../enum/toggle_range.dart';

DateTime _day(DateTime d, [int offset = 0]) =>
    DateTime(d.year, d.month, d.day + offset);
int _days(DateTime a, DateTime b) => DateTime.utc(
  b.year,
  b.month,
  b.day,
).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

class VitalWindow {
  VitalWindow(this.range, DateTime anchor)
    : start = switch (range) {
        ToggleRange.day => _day(anchor),
        ToggleRange.week => _day(anchor, -6),
        ToggleRange.month => _day(anchor, -29),
        ToggleRange.halfYear => DateTime(anchor.year, anchor.month - 2),
      },
      end = _day(anchor, 1);
  final ToggleRange range;
  final DateTime start, end;
  int get days => _days(start, end);
  DateTime get lastDay => _day(end, -1);
  DateTime dateAt(int day) => _day(start, day);

  /// Horizontal position uses elapsed time for individual readings and civil
  /// days for aggregates, including days with a daylight-saving transition.
  double position(DateTime date) => range == ToggleRange.day
      ? date.difference(start).inMicroseconds /
            end.difference(start).inMicroseconds
      : _days(start, date) / days;
}

class VitalMark {
  const VitalMark(this.start, this.end, this.low, this.high, this.count);
  final DateTime start, end;
  final int low, high, count;
  bool get flat => low == high;
  double center(VitalWindow w) => (w.position(start) + w.position(end)) / 2;
}

/// Counts independent observation times (days in aggregate views) separately
/// from readings so a single repeated timestamp cannot support a comparison.
class HeartEvidence {
  HeartEvidence(VitalWindow window)
    : split = window.range == ToggleRange.day
          ? DateTime(
              window.start.year,
              window.start.month,
              window.start.day,
              12,
            )
          : window.dateAt(window.days ~/ 2),
      minimumTimes = window.range == ToggleRange.day ? 3 : 2;
  final DateTime split;
  final int minimumTimes;
  final _first = _HeartGroup(), _second = _HeartGroup();
  int get firstCount => _first.count;
  int get secondCount => _second.count;
  double get firstMean => _first.sum / _first.count;
  double get secondMean => _second.sum / _second.count;
  bool get comparable =>
      _first.times >= minimumTimes && _second.times >= minimumTimes;
  int get timeCount => _first.times + _second.times;
  DateTime? get start => _first.first ?? _second.first;
  DateTime? get end => _second.last ?? _first.last;

  void _record(DateTime at, int sum, int count) {
    final group = at.isBefore(split) ? _first : _second;
    group.first ??= at;
    if (group.last != at) group.times++;
    group.last = at;
    group.count += count;
    group.sum += sum;
  }
}

class _HeartGroup {
  DateTime? first, last;
  int times = 0, count = 0, sum = 0;
}

class VitalHistory {
  VitalHistory(
    this.window,
    this.marks, {
    required this.total,
    this.heartEvidence,
  });
  final HeartEvidence? heartEvidence;
  final int total;
  int? get average => marks.isEmpty ? null : (total / count).round();
  final VitalWindow window;
  final List<VitalMark> marks;
  int get low => marks.map((m) => m.low).reduce(math.min);
  int get high => marks.map((m) => m.high).reduce(math.max);
  int get count => marks.fold(0, (n, m) => n + m.count);

  /// Extrema always come from the timestamped detail tables, across all
  /// measurement sources. Missing buckets have no entry.
  static Future<VitalHistory> load(
    AppDatabase db,
    DataType metric,
    VitalWindow window,
  ) async {
    final (table, value) = switch (metric) {
      DataType.HeartRate => ('heart_details', 'bpm'),
      DataType.Oxygen => ('blood_oxygen_details', 'spo2'),
      _ => throw ArgumentError.value(metric, 'metric'),
    };
    final where =
        'FROM $table WHERE date >= ? AND date < ? AND $value > 0${metric == DataType.Oxygen ? ' AND spo2 <= 100' : ''}';
    final variables = [
      Variable.withDateTime(window.start),
      Variable.withDateTime(window.end),
    ];
    final evidence = metric == DataType.HeartRate
        ? HeartEvidence(window)
        : null;
    if (window.range == ToggleRange.day) {
      final rows = await db
          .customSelect(
            'SELECT date, $value AS value $where ORDER BY date,id',
            variables: variables,
          )
          .get();
      final marks = <VitalMark>[];
      var total = 0;
      for (final row in rows) {
        final time = row.read<DateTime>('date').toLocal();
        final reading = row.read<int>('value');
        marks.add(VitalMark(time, time, reading, reading, 1));
        total += reading;
        evidence?._record(time, reading, 1);
      }
      return VitalHistory(window, marks, total: total, heartEvidence: evidence);
    }
    final rows = await db
        .customSelect(
          "SELECT date(date,'unixepoch','localtime') AS day, MIN($value) AS lo, MAX($value) AS hi, COUNT(*) AS n, SUM($value) AS total $where GROUP BY day ORDER BY day",
          variables: variables,
        )
        .get();
    final marks = <VitalMark>[];
    var total = 0;
    for (final row in rows) {
      final groupSum = row.read<int>('total');
      final day = DateTime.parse(row.read<String>('day'));
      total += groupSum;
      evidence?._record(day, groupSum, row.read<int>('n'));
      var start = day, end = _day(day, 1);
      if (window.range == ToggleRange.halfYear) {
        final monday = _day(day, 1 - day.weekday);
        start = monday.isBefore(window.start) ? window.start : monday;
        final next = _day(monday, 7);
        end = next.isAfter(window.end) ? window.end : next;
      }
      var mark = VitalMark(
        start,
        end,
        row.read<int>('lo'),
        row.read<int>('hi'),
        row.read<int>('n'),
      );
      if (marks.isNotEmpty && marks.last.start == start) {
        final prev = marks.removeLast();
        mark = VitalMark(
          start,
          end,
          math.min(prev.low, mark.low),
          math.max(prev.high, mark.high),
          prev.count + mark.count,
        );
      }
      marks.add(mark);
    }
    return VitalHistory(window, marks, total: total, heartEvidence: evidence);
  }
}
