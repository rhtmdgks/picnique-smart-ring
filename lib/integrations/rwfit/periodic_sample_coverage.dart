/// A timestamp read from a record that has already been durably persisted.
/// A missing timestamp is not replaced with receipt or synchronization time.
class PeriodicSampleIdentity {
  const PeriodicSampleIdentity({
    required this.metric,
    required this.measuredAtUtc,
  });

  final String metric;
  final DateTime? measuredAtUtc;
}

/// Evidence about expected measurements within one clock-anchored gap.
///
/// Check each bound ring separately; pass only persisted records for that ring.
/// Unresolved means missing, invalid or excessive scheduling evidence. It never
/// counts as complete coverage.
class PeriodicSampleCoverage {
  const PeriodicSampleCoverage._(
    this.isResolved,
    this.expectedUtc,
    this.coveredUtc,
    this.missingUtc,
  );

  static const _unresolved = PeriodicSampleCoverage._(false, [], [], []);

  static const maxSlots = 4096;
  static const maxInterval = Duration(days: 1);
  static const maxTolerance = Duration(minutes: 5);

  final bool isResolved;
  final List<DateTime> expectedUtc;
  final List<DateTime> coveredUtc;
  final List<DateTime> missingUtc;

  bool get hasCompleteCoverage => isResolved && missingUtc.isEmpty;

  /// Enumerate expected slot times on [startUtc, endUtc), starting at startUtc.
  /// The caller must provide a confirmed expected first slot and enabled
  /// interval, not merely the time of a sync or a disconnected session.
  ///
  /// Tolerance is limited to five minutes and strictly less than half the
  /// interval so candidate slot windows never overlap.
  static PeriodicSampleCoverage evaluate({
    required String metric,
    required DateTime? startUtc,
    required DateTime? endUtc,
    required Duration? interval,
    Iterable<PeriodicSampleIdentity> persisted = const [],
    Duration tolerance = Duration.zero,
  }) {
    if (metric.isEmpty ||
        startUtc == null ||
        endUtc == null ||
        interval == null ||
        !startUtc.isUtc ||
        !endUtc.isUtc ||
        !startUtc.isBefore(endUtc) ||
        interval <= Duration.zero ||
        interval > maxInterval ||
        tolerance < Duration.zero ||
        tolerance > maxTolerance ||
        tolerance.inMicroseconds * 2 >= interval.inMicroseconds) {
      return _unresolved;
    }
    final first = startUtc.microsecondsSinceEpoch;
    final end = endUtc.microsecondsSinceEpoch;
    final step = interval.inMicroseconds;
    final count = (end - first - 1) ~/ step + 1;
    if (count > maxSlots) return _unresolved;

    final slack = tolerance.inMicroseconds;
    final covered = <int>{};
    for (final identity in persisted) {
      final date = identity.measuredAtUtc;
      if (identity.metric != metric || date == null || !date.isUtc) continue;
      final timestamp = date.microsecondsSinceEpoch;
      if (timestamp < first || timestamp >= end) continue;
      final offset = timestamp - first;
      var slot = offset ~/ step;
      final remainder = offset % step;
      if (remainder > slack) {
        if (step - remainder > slack) continue;
        slot++;
      }
      if (slot < count) covered.add(slot);
      if (covered.length == count) break;
    }

    final expectedUtc = <DateTime>[];
    final coveredUtc = <DateTime>[];
    final missingUtc = <DateTime>[];
    for (var slot = 0; slot < count; slot++) {
      final time = DateTime.fromMicrosecondsSinceEpoch(
        first + slot * step,
        isUtc: true,
      );
      expectedUtc.add(time);
      (covered.contains(slot) ? coveredUtc : missingUtc).add(time);
    }
    return PeriodicSampleCoverage._(
      true,
      List.unmodifiable(expectedUtc),
      List.unmodifiable(coveredUtc),
      List.unmodifiable(missingUtc),
    );
  }
}
