// Night-only classification — naps / unclassified → excluded.

import 'package:flutter_test/flutter_test.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/sleep.dart';
import 'package:picnique_rosary_healthcare_smartring/services/sleep_session_classifier.dart';

SleepSessionSpan span(DateTime start, DateTime end) =>
    SleepSessionSpan(startLocal: start, endLocal: end);

void main() {
  const classifier = SleepSessionClassifier();

  test('22:30~07:00 → night, wake day is the next day', () {
    final s = span(DateTime(2026, 7, 10, 22, 30), DateTime(2026, 7, 11, 7));
    expect(classifier.classify(s), SleepSessionKind.night);
    expect(s.wakeDayKey, 20260711);
  });

  test('00:30~08:00 (after midnight, no crossing) → night by core window', () {
    final s = span(DateTime(2026, 7, 11, 0, 30), DateTime(2026, 7, 11, 8));
    expect(classifier.classify(s), SleepSessionKind.night);
    expect(s.wakeDayKey, 20260711);
  });

  test('14:00~14:45 daytime nap → excluded (not shown)', () {
    final s = span(DateTime(2026, 7, 11, 14), DateTime(2026, 7, 11, 14, 45));
    expect(classifier.classify(s), SleepSessionKind.excluded);
  });

  test('12:00~16:00 long daytime stillness → excluded', () {
    final s = span(DateTime(2026, 7, 11, 12), DateTime(2026, 7, 11, 16));
    expect(classifier.classify(s), SleepSessionKind.excluded);
  });

  test('very short session (<10m) → excluded', () {
    final s = span(DateTime(2026, 7, 11, 14), DateTime(2026, 7, 11, 14, 5));
    expect(classifier.classify(s), SleepSessionKind.excluded);
  });

  test('multiple night candidates on one wake day → only longest stays night',
      () {
    final short = span(DateTime(2026, 7, 10, 21), DateTime(2026, 7, 11, 1));
    final long = span(DateTime(2026, 7, 11, 1, 30), DateTime(2026, 7, 11, 8));
    final results = classifier.classifyAll([short, long]);

    expect(results[1].kind, SleepSessionKind.night);
    expect(results[0].kind, SleepSessionKind.excluded);
  });

  test('night candidates on different wake days are both night', () {
    final n1 = span(DateTime(2026, 7, 9, 23), DateTime(2026, 7, 10, 7));
    final n2 = span(DateTime(2026, 7, 10, 23), DateTime(2026, 7, 11, 7));
    final results = classifier.classifyAll([n1, n2]);
    expect(results.map((r) => r.kind),
        everyElement(SleepSessionKind.night));
  });

  test('policy is injectable', () {
    const strict = SleepSessionClassifier(
      policy: SleepClassificationPolicy(nightMinMinutes: 600),
    );
    final s = span(DateTime(2026, 7, 10, 23), DateTime(2026, 7, 11, 7));
    expect(strict.classify(s), SleepSessionKind.excluded);
  });
}
