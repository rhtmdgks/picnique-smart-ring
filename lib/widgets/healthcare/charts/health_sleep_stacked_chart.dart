import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:picnique_rosary_healthcare_smartring/core/charts/health_chart_formatters.dart';
import 'package:picnique_rosary_healthcare_smartring/core/charts/health_chart_theme.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/bar.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/toggle_range.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/graph/stacked_bar/_atomic/stacked_bar_graph.dart';

/// Sleep week/month/3-month stacked bars — themed wrapper.
class HealthSleepStackedChart extends StatelessWidget {
  final ToggleRange range;
  final String unit;
  final double Function(double, double) intervalYFunc;
  final List<BarChartGroupData> data;
  final DateTime? monthBaseStart;

  const HealthSleepStackedChart({
    super.key,
    required this.range,
    required this.unit,
    required this.intervalYFunc,
    required this.data,
    this.monthBaseStart,
  });

  @override
  Widget build(BuildContext context) {
    final chartHeight = HealthChartTheme.chartHeightFor(context);

    return SizedBox(
      height: chartHeight,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final tickCap = maxBottomAxisTicks(constraints.maxWidth, range);
          final (windowX, baseInterval, unitX) = switch (range) {
            ToggleRange.week => (7, 1, UnitX.day),
            ToggleRange.month => (30, 4, UnitX.day),
            ToggleRange.halfYear => (3, 1, UnitX.month),
            ToggleRange.day => (1, 1, UnitX.day),
          };

          // Widen label step when chart is narrow so X labels never overlap.
          final intervalX = switch (range) {
            ToggleRange.week => (windowX / tickCap).ceil().clamp(1, 7),
            ToggleRange.month => (windowX / tickCap).ceil().clamp(1, 15),
            ToggleRange.halfYear => baseInterval,
            ToggleRange.day => baseInterval,
          };

          return StackedBarGraph(
            windowX: windowX.toDouble(),
            intervalX: intervalX.toDouble(),
            intervalYFunc: intervalYFunc,
            unitX: unitX,
            data: data,
            monthBaseStart: monthBaseStart,
            limitedMaxY: 600,
          );
        },
      ),
    );
  }
}
