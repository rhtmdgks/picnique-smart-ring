import 'dart:math' as math;
import 'package:drift/drift.dart';
import '../../db/app_db.dart';
import '../enum/data_type.dart';
import '../enum/toggle_range.dart';

part 'personal_finding.dart';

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

/// A visual bridge is limited to nearby, distinct observation times. This is
/// a chart rendering choice and does not describe the ring's sampling cadence.
const vitalDayBridgeLimit = Duration(minutes: 90);

/// Runs of unambiguous observations for the day-line painter. Every reading,
/// including those at a shared instant, remains available as an exact marker.
Iterable<List<VitalMark>> vitalDayLineRuns(List<VitalMark> marks) sync* {
  var run = <VitalMark>[];
  for (var i = 0; i < marks.length; i++) {
    final mark = marks[i];
    final coincident =
        (i > 0 && marks[i - 1].start == mark.start) ||
        (i + 1 < marks.length && marks[i + 1].start == mark.start);
    if (coincident ||
        (run.isNotEmpty &&
            mark.start.difference(run.last.start) > vitalDayBridgeLimit)) {
      if (run.length > 1) yield run;
      run = <VitalMark>[];
    }
    if (!coincident) run.add(mark);
  }
  if (run.length > 1) yield run;
}

class VitalHistory {
  VitalHistory(this.window, this.marks, {required this.total, this.finding});
  final PersonalFinding? finding;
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
  ) => db.transaction(() async {
    final (table, value) = switch (metric) {
      DataType.HeartRate => ('heart_details', 'bpm'),
      DataType.Stress => ('stress_details', 'stress'),
      DataType.Oxygen => ('blood_oxygen_details', 'spo2'),
      _ => throw ArgumentError.value(metric, 'metric'),
    };
    // The calendar can advance beyond today; device-clock skew can also leave
    // future-dated rows in storage. Keep those rows out of visual summaries.
    final where =
        'FROM $table WHERE date >= ? AND date < ? '
        "AND date <= CAST(strftime('%s','now') AS INTEGER) "
        'AND $value > 0${metric == DataType.Oxygen || metric == DataType.Stress ? ' AND $value <= 100' : ''}';
    final variables = [
      Variable.withDateTime(window.start),
      Variable.withDateTime(window.end),
    ];
    Future<PersonalFinding?> finding() async {
      // An unavailable optional comparison cannot invalidate the chart query.
      try {
        return await _loadPersonalFinding(
          db,
          metric,
          window.start,
          window.end,
          singleDay: window.range == ToggleRange.day,
          where: where,
          column: value,
        );
      } on Exception {
        return null;
      }
    }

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
      }
      return VitalHistory(
        window,
        marks,
        total: total,
        finding: marks.isEmpty ? null : await finding(),
      );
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
    return VitalHistory(
      window,
      marks,
      total: total,
      finding: marks.isEmpty ? null : await finding(),
    );
  });
}
