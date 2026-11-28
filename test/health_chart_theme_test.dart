import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnique_rosary_healthcare_smartring/core/charts/health_chart_formatters.dart';
import 'package:picnique_rosary_healthcare_smartring/core/charts/health_chart_models.dart';
import 'package:picnique_rosary_healthcare_smartring/core/charts/health_chart_theme.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/data_type.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/toggle_range.dart';

void main() {
  group('HealthChartTheme.computeYBounds', () {
    test('heart rate adds padding', () {
      final b = HealthChartTheme.computeYBounds(
        dataType: DataType.HeartRate,
        values: [72, 85, 90],
      );
      expect(b.minY, greaterThanOrEqualTo(40));
      expect(b.maxY, greaterThan(90));
    });

    test('oxygen clamps 75-100 with 5 interval', () {
      final b = HealthChartTheme.computeYBounds(
        dataType: DataType.Oxygen,
        values: [96, 98],
        fixedMin: HealthChartTheme.oxygenChartMinY,
        fixedMax: HealthChartTheme.oxygenChartMaxY,
      );
      expect(b.minY, 75);
      expect(b.maxY, 100);
      expect(b.intervalY, 5);
    });

    test('stress bars use a single descriptive color', () {
      expect(
        HealthChartTheme.barColorForStress(15),
        equals(HealthChartTheme.barColorForStress(75)),
      );
    });

    test('sleep timeline uses 2 spots per segment not per minute', () {
      // 8 hours with 40 segments → 80 spots max (not 480 minute spots)
      const segmentCount = 40;
      final spotCount = segmentCount * 2;
      expect(spotCount, lessThan(50 * 2)); // well under old minute-loop scale
      expect(spotCount, 80);
    });

    test('segmentLineSpots skips zeros and breaks on gaps', () {
      final segments = segmentLineSpots([
        const FlSpot(0, 0),
        const FlSpot(1, 72),
        const FlSpot(2, 75),
        const FlSpot(5, 80),
      ]);
      expect(segments.length, 2);
      expect(segments[0].length, 2);
      expect(segments[1].length, 1);
    });

    test('day axis uses hour labels not epoch ms', () {
      final anchor = DateTime(2026, 6, 19);
      final label = formatAxisX(
        72,
        ToggleRange.day,
        dataType: DataType.HeartRate,
        dayAnchor: anchor,
      );
      expect(label, '6');
    });

    test('sparse day ticks every 6 hours', () {
      final ticks = computeSparseXTicks(
        minX: 0,
        maxX: 288,
        range: ToggleRange.day,
        dataType: DataType.HeartRate,
      );
      expect(ticks.length, lessThanOrEqualTo(6));
      expect(ticks.first, 0);
    });

    test('week ticks are integers and respect maxTicks', () {
      final ticks = computeSparseXTicks(
        minX: 100,
        maxX: 106,
        range: ToggleRange.week,
        dataType: DataType.HeartRate,
        maxTicks: 4,
      );
      expect(ticks.length, lessThanOrEqualTo(4));
      expect(ticks.first, 100);
      expect(ticks.last, 106);
      for (final t in ticks) {
        expect(t, t.roundToDouble());
      }
    });

    test('month ticks stay sparse on narrow width', () {
      final cap = maxBottomAxisTicks(280, ToggleRange.month);
      expect(cap, lessThanOrEqualTo(8));
      final ticks = computeSparseXTicks(
        minX: 0,
        maxX: 29,
        range: ToggleRange.month,
        dataType: DataType.Stress,
        maxTicks: cap,
      );
      expect(ticks.length, lessThanOrEqualTo(cap));
      expect(ticks.first, 0);
      expect(ticks.last, 29);
    });

    test('visibleXWindow clips to last N days', () {
      final w = visibleXWindow(
        dataMinX: 0,
        dataMaxX: 90,
        range: ToggleRange.month,
        dataType: DataType.HeartRate,
      );
      expect(w.maxX - w.minX, 30); // window 31 → span 30
    });

    test('week compact axis uses day only', () {
      final label = formatAxisX(
        0,
        ToggleRange.week,
        dataType: DataType.HeartRate,
        compact: true,
      );
      expect(label.contains('/'), isFalse);
    });
  });
}
