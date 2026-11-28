import 'package:picnique_rosary_healthcare_smartring/core/enum/data_type.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/toggle_range.dart';
import 'package:picnique_rosary_healthcare_smartring/util/graph.dart';

String formatChartTime(DateTime dt) {
  final h = dt.hour.toString().padLeft(2, '0');
  final m = dt.minute.toString().padLeft(2, '0');
  return '$h:$m';
}

String formatChartMd(DateTime d) =>
    '${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')}';

String formatChartYm(DateTime d) =>
    "${d.year.toString().substring(2)}.${d.month.toString().padLeft(2, '0')}";

String formatChartYmd(DateTime d) =>
    "${d.year.toString().substring(2)}.${d.month.toString().padLeft(2, '0')}.${d.day.toString().padLeft(2, '0')}";

String formatTooltipX(
  double xIndex,
  ToggleRange range, {
  DataType dataType = DataType.HeartRate,
  DateTime? dayAnchor,
}) {
  final dt = _dateTimeFromChartX(
    xIndex,
    range,
    dataType: dataType,
    dayAnchor: dayAnchor,
  );
  switch (range) {
    case ToggleRange.day:
      return formatChartTime(dt);
    case ToggleRange.week:
    case ToggleRange.month:
      return formatChartMd(dt);
    case ToggleRange.halfYear:
      return formatChartYm(dt);
  }
}

/// Sparse bottom-axis labels (x = slot/day/month index, not epoch ms).
String formatAxisX(
  double xIndex,
  ToggleRange range, {
  required DataType dataType,
  DateTime? dayAnchor,
  bool compact = false,
}) {
  final dt = _dateTimeFromChartX(
    xIndex,
    range,
    dataType: dataType,
    dayAnchor: dayAnchor,
  );
  switch (range) {
    case ToggleRange.day:
      final h = dt.hour;
      if (h == 0) return '0';
      if (h == 12) return '12';
      if (h == 23) return '23';
      return '$h';
    case ToggleRange.week:
      // Narrow width: day only; roomy: M/D
      return compact ? '${dt.day}' : '${dt.month}/${dt.day}';
    case ToggleRange.month:
      // Month boundary keeps M/D so users know which month.
      if (dt.day == 1) return '${dt.month}/${dt.day}';
      return '${dt.day}';
    case ToggleRange.halfYear:
      return '${dt.month}월';
  }
}

DateTime _dateTimeFromChartX(
  double xIndex,
  ToggleRange range, {
  required DataType dataType,
  DateTime? dayAnchor,
}) {
  if (range == ToggleRange.day && dayAnchor != null) {
    final minutes = xIndex.round() * dataType.dayUnitMins;
    return DateTime(
      dayAnchor.year,
      dayAnchor.month,
      dayAnchor.day,
    ).add(Duration(minutes: minutes));
  }
  return getDateTimeFromIndex(xIndex.round(), range, dataType);
}

/// How many bottom labels fit without overlap for [chartWidth].
int maxBottomAxisTicks(
  double chartWidth,
  ToggleRange range, {
  double rightAxisReserve = 44,
}) {
  final labelMinWidth = switch (range) {
    ToggleRange.day => 28.0,
    ToggleRange.week => 40.0,
    ToggleRange.month => 28.0,
    ToggleRange.halfYear => 36.0,
  };
  final usable = chartWidth - rightAxisReserve - 8;
  if (usable <= labelMinWidth) return 2;
  final raw = (usable / labelMinWidth).floor();
  final cap = switch (range) {
    ToggleRange.day => 6,
    ToggleRange.week => 7,
    ToggleRange.month => 8,
    ToggleRange.halfYear => 4,
  };
  return raw.clamp(2, cap);
}

/// Returns sparse tick positions for the x-axis (avoids label overlap).
///
/// Pass [maxTicks] from [maxBottomAxisTicks] when chart width known.
List<double> computeSparseXTicks({
  required double minX,
  required double maxX,
  required ToggleRange range,
  required DataType dataType,
  int? maxTicks,
}) {
  if (maxX <= minX) return [minX];

  switch (range) {
    case ToggleRange.day:
      final slotsPerHour = 60 ~/ dataType.dayUnitMins;
      final step = 6 * slotsPerHour; // every 6 hours
      final ticks = <double>[];
      for (var slot = minX.ceil(); slot <= maxX; slot += step) {
        ticks.add(slot.toDouble());
      }
      if (ticks.isEmpty || ticks.last < maxX - step / 2) {
        ticks.add(maxX);
      }
      final cap = maxTicks;
      if (cap != null && ticks.length > cap) {
        return _integerTicks(ticks.first, ticks.last, cap);
      }
      return ticks;
    case ToggleRange.week:
      return _integerTicks(minX, maxX, maxTicks ?? 7);
    case ToggleRange.month:
      return _integerTicks(minX, maxX, maxTicks ?? 5);
    case ToggleRange.halfYear:
      return _integerTicks(minX, maxX, maxTicks ?? 3);
  }
}

/// Evenly spaced **integer** ticks including endpoints (no fractional day labels).
List<double> _integerTicks(double minX, double maxX, int maxCount) {
  final lo = minX.round();
  final hi = maxX.round();
  if (hi <= lo) return [lo.toDouble()];
  final span = hi - lo;
  if (span + 1 <= maxCount) {
    return List.generate(span + 1, (i) => (lo + i).toDouble());
  }
  final count = maxCount.clamp(2, span + 1);
  final ticks = <double>{lo.toDouble(), hi.toDouble()};
  for (var i = 1; i < count - 1; i++) {
    final t = lo + ((span * i) / (count - 1)).round();
    ticks.add(t.toDouble());
  }
  final sorted = ticks.toList()..sort();
  return sorted;
}

bool isNearChartTick(double value, List<double> ticks, {double tolerance = 0.6}) {
  return ticks.any((t) => (value - t).abs() <= tolerance);
}

/// Clamp chart series to the visible range window (last N points).
({double minX, double maxX}) visibleXWindow({
  required double dataMinX,
  required double dataMaxX,
  required ToggleRange range,
  required DataType dataType,
}) {
  if (range == ToggleRange.day) {
    return (minX: dataMinX, maxX: dataMaxX);
  }
  final window = getWindowX(range, dataType);
  final span = window - 1;
  if (dataMaxX - dataMinX <= span) {
    return (minX: dataMinX, maxX: dataMaxX);
  }
  return (minX: dataMaxX - span, maxX: dataMaxX);
}

String formatTooltipXLegacy(double xMs, ToggleRange range) {
  final dt = DateTime.fromMillisecondsSinceEpoch(xMs.toInt(), isUtc: true)
      .toLocal();
  switch (range) {
    case ToggleRange.day:
      return formatChartTime(dt);
    case ToggleRange.week:
    case ToggleRange.month:
      return formatChartMd(dt);
    case ToggleRange.halfYear:
      return formatChartYm(dt);
  }
}

String rangeWindowLabel(ToggleRange range, DateTime selectedDate) {
  final now = DateTime.now();
  DateTime day0(DateTime d) => DateTime(d.year, d.month, d.day);
  DateTime endOfDay(DateTime d) => day0(d).add(const Duration(days: 1));

  switch (range) {
    case ToggleRange.day:
      final s = day0(selectedDate);
      return formatChartMd(s);
    case ToggleRange.week:
      final end = endOfDay(now).subtract(const Duration(seconds: 1));
      final start = day0(now.subtract(const Duration(days: 6)));
      return '${formatChartYmd(start)} ~ ${formatChartYmd(end)}';
    case ToggleRange.month:
      final end = endOfDay(now).subtract(const Duration(seconds: 1));
      final start = day0(now.subtract(const Duration(days: 29)));
      return '${formatChartYmd(start)} ~ ${formatChartYmd(end)}';
    case ToggleRange.halfYear:
      final cur = DateTime(now.year, now.month, 1);
      final start = DateTime(cur.year, cur.month - 2, 1);
      final end = DateTime(cur.year, cur.month + 1, 0);
      return '${formatChartYm(start)} ~ ${formatChartYm(end)}';
  }
}
