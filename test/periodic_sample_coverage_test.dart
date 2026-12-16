import 'package:flutter_test/flutter_test.dart';

import '../lib/integrations/rwfit/periodic_sample_coverage.dart';

DateTime _time(int minutes) =>
    DateTime.utc(2026, 12, 16).add(Duration(minutes: minutes));

PeriodicSampleIdentity _sample(String metric, int? minutes) =>
    PeriodicSampleIdentity(
      metric: metric,
      measuredAtUtc: minutes == null ? null : _time(minutes),
    );

PeriodicSampleCoverage _evaluate(
  Iterable<PeriodicSampleIdentity> persisted, {
  Duration tolerance = Duration.zero,
}) => PeriodicSampleCoverage.evaluate(
  metric: 'heartRate',
  startUtc: _time(30),
  endUtc: _time(90),
  interval: const Duration(minutes: 30),
  persisted: persisted,
  tolerance: tolerance,
);

void main() {
  test('only persisted same-metric expected times close the gap', () {
    final partial = _evaluate([
      _sample('heartRate', 30),
      _sample('heartRate', 30),
      _sample('bloodOxygen', 60),
      _sample('heartRate', 61),
      _sample('heartRate', 90),
      _sample('heartRate', null),
    ]);
    expect(partial.isResolved, isTrue);
    expect(partial.expectedUtc, [_time(30), _time(60)]);
    expect(partial.coveredUtc, [_time(30)]);
    expect(partial.missingUtc, [_time(60)]);
    expect(partial.hasCompleteCoverage, isFalse);

    final complete = _evaluate([
      _sample('heartRate', 60),
      _sample('heartRate', 30),
    ]);
    expect(complete.hasCompleteCoverage, isTrue);
  });

  test(
    'bounded tolerance cannot reuse samples or admit out-of-window time',
    () {
      final coverage = _evaluate([
        _sample('heartRate', 29),
        _sample('heartRate', 58),
        _sample('heartRate', 58),
        _sample('heartRate', 62),
      ], tolerance: const Duration(minutes: 2));
      expect(coverage.coveredUtc, [_time(60)]);
      expect(coverage.missingUtc, [_time(30)]);
    },
  );

  test('unknown or ambiguous clock evidence is never called covered', () {
    for (final coverage in [
      PeriodicSampleCoverage.evaluate(
        metric: 'heartRate',
        startUtc: null,
        endUtc: _time(90),
        interval: const Duration(minutes: 30),
      ),
      PeriodicSampleCoverage.evaluate(
        metric: 'heartRate',
        startUtc: _time(30),
        endUtc: _time(90),
        interval: null,
      ),
      PeriodicSampleCoverage.evaluate(
        metric: 'heartRate',
        startUtc: _time(30).toLocal(),
        endUtc: _time(90),
        interval: const Duration(minutes: 30),
      ),
      PeriodicSampleCoverage.evaluate(
        metric: 'heartRate',
        startUtc: _time(30),
        endUtc: _time(90),
        interval: const Duration(minutes: 4),
        tolerance: const Duration(minutes: 2),
      ),
      PeriodicSampleCoverage.evaluate(
        metric: 'heartRate',
        startUtc: _time(30),
        endUtc: _time(90),
        interval: const Duration(milliseconds: 1),
      ),
    ]) {
      expect(coverage.isResolved, isFalse);
      expect(coverage.hasCompleteCoverage, isFalse);
      expect(coverage.expectedUtc, isEmpty);
    }
  });
}
