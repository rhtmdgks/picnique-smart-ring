import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../l10n/picnique_locale.dart';
import 'package:flutter/services.dart';
import 'package:picnique_rosary_healthcare_smartring/core/charts/health_chart_formatters.dart';
import 'package:picnique_rosary_healthcare_smartring/core/charts/health_chart_models.dart';
import 'package:picnique_rosary_healthcare_smartring/core/charts/health_chart_theme.dart';
import 'package:picnique_rosary_healthcare_smartring/core/constants/colors.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/data_type.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/toggle_range.dart';
import 'package:picnique_rosary_healthcare_smartring/util/graph.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/charts/health_chart_empty.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/charts/health_chart_tooltip.dart';

/// Native BarChart for stress, activity, rosary aggregates.
class HealthBarChart extends StatelessWidget {
  final List<BarChartGroupData> data;
  final DataType dataType;
  final ToggleRange range;
  final String unit;
  final double? goalLineY;
  final Future<void> Function()? onRequestMoreLeft;
  final void Function(String)? setWindowXLabel;
  final DateTime selectedDate;

  const HealthBarChart({
    super.key,
    required this.data,
    required this.dataType,
    required this.range,
    required this.unit,
    this.goalLineY,
    this.onRequestMoreLeft,
    this.setWindowXLabel,
    required this.selectedDate,
  });

  bool get _isHourlyActivityDay =>
      range == ToggleRange.day &&
      (dataType == DataType.Kcal ||
          dataType == DataType.Steps ||
          dataType == DataType.Distance);

  List<BarChartGroupData> _visibleData() {
    if (range == ToggleRange.day || data.isEmpty) return data;
    final window = getWindowX(range, dataType);
    if (data.length <= window) return data;
    final sorted = [...data]..sort((a, b) => a.x.compareTo(b.x));
    return sorted.sublist(sorted.length - window);
  }

  List<double> _dayXTicks(List<BarChartGroupData> visible) {
    if (!_isHourlyActivityDay) {
      final xs = visible.map((g) => g.x.toDouble()).toList()..sort();
      return computeSparseXTicks(
        minX: xs.first,
        maxX: xs.last,
        range: range,
        dataType: dataType,
      );
    }
    return const [0, 6, 12, 18, 23];
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visibleData();
    if (visible.isEmpty) {
      return SizedBox(
        height: HealthChartTheme.chartHeightFor(context),
        child: const HealthChartEmpty(),
      );
    }

    final rods = visible
        .expand((g) => g.barRods)
        .where((r) => r.toY > 0)
        .map((r) => r.toY)
        .toList();
    // The legacy 100-unit ceiling compresses sub-kilometre activity into
    // an almost invisible line. Scale the hourly plot to its actual points.
    final distanceStep = _isHourlyActivityDay && dataType == DataType.Distance
        ? ((rods.fold(0.0, (top, point) => point > top ? point : top) * 5)
                  .ceil()
                  .clamp(1, double.maxFinite)) /
              10
        : null;
    final bounds = distanceStep != null
        ? ChartYBounds(minY: 0, maxY: distanceStep * 2, intervalY: distanceStep)
        : HealthChartTheme.computeYBounds(
            dataType: dataType,
            values: rods,
            fixedMin: dataType == DataType.Stress ? 0 : null,
            fixedMax: dataType == DataType.Stress ? 100 : null,
          );

    late final distanceFormat = NumberFormat(
      '0.##',
      Localizations.localeOf(context).toLanguageTag(),
    );
    final barWidth = getBarWidth(range, dataType);
    final chartHeight = HealthChartTheme.chartHeightFor(context);

    return Semantics(
      label:
          '${picniqueTr(context, dataType.displayName)}, ${picniqueTr(context, '차트')}',
      child: SizedBox(
        height: chartHeight,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final chartWidth = constraints.maxWidth;
            final fontSize = HealthChartTheme.axisFontSizeFor(chartWidth);
            final tickCap = maxBottomAxisTicks(
              chartWidth / (MediaQuery.textScalerOf(context).scale(14) / 14),
              range,
            );
            final xs = visible.map((g) => g.x.toDouble()).toList()..sort();
            final xTicks = _isHourlyActivityDay
                ? _dayXTicks(visible)
                : computeSparseXTicks(
                    minX: xs.first,
                    maxX: xs.last,
                    range: range,
                    dataType: dataType,
                    maxTicks: tickCap,
                  );
            final xInterval = _xTitleInterval(xTicks);
            final compactWeek = range == ToggleRange.week && tickCap < 6;

            final chart = BarChart(
              BarChartData(
                minY: bounds.minY,
                maxY: bounds.maxY,
                gridData: HealthChartTheme.grid(
                  horizontalInterval: bounds.intervalY,
                ),
                borderData: HealthChartTheme.border(),
                extraLinesData: goalLineY != null && goalLineY! <= bounds.maxY
                    ? HealthChartTheme.referenceLine(
                        y: goalLineY!,
                        color: AppColors.lightOrange,
                      )
                    : null,
                alignment: _isHourlyActivityDay
                    ? BarChartAlignment.spaceBetween
                    : BarChartAlignment.spaceAround,
                groupsSpace: _isHourlyActivityDay ? 6 : 4,
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: AxisTitles(
                    sideTitles: distanceStep != null
                        ? SideTitles(
                            showTitles: true,
                            interval: distanceStep,
                            reservedSize: MediaQuery.textScalerOf(
                              context,
                            ).scale(HealthChartTheme.rightAxisSize),
                            getTitlesWidget: (value, _) => Text(
                              distanceFormat.format(value),
                              style: HealthChartTheme.axisLabelStyle(
                                fontSize: fontSize,
                              ),
                            ),
                          )
                        : HealthChartTheme.ySideTitles(
                            textScaler: MediaQuery.textScalerOf(context),
                            bounds: bounds,
                            unit: picniqueTr(context, unit),
                          ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: MediaQuery.textScalerOf(
                        context,
                      ).scale(HealthChartTheme.bottomAxisSize),
                      interval: xInterval,
                      getTitlesWidget: (v, meta) {
                        if (!isNearChartTick(
                          v,
                          xTicks,
                          tolerance: range == ToggleRange.day ? 0.4 : 0.55,
                        )) {
                          return const SizedBox.shrink();
                        }
                        return SideTitleWidget(
                          axisSide: meta.axisSide,
                          space: 4,
                          child: Text(
                            _bottomLabel(v.toInt(), compact: compactWeek),
                            style: HealthChartTheme.axisLabelStyle(
                              fontSize: fontSize,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.clip,
                            softWrap: false,
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barTouchData: BarTouchData(
                  touchCallback: (event, _) {
                    if (event is FlTapUpEvent) {
                      HapticFeedback.selectionClick();
                    }
                  },
                  touchTooltipData: BarTouchTooltipData(
                    tooltipPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    getTooltipColor: (_) => AppColors.mutePurple,
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      if (rod.toY <= 0) return null;
                      return HealthChartTooltip.barItem(
                        title: picniqueTr(
                          context,
                          _bottomLabel(group.x.toInt()),
                        ),
                        value: dataType == DataType.Distance
                            ? distanceFormat.format(rod.toY)
                            : rod.toY.toStringAsFixed(
                                dataType == DataType.Kcal ? 1 : 0,
                              ),
                        unit: picniqueTr(context, unit),
                      );
                    },
                  ),
                ),
                barGroups: visible.map((g) {
                  if (g.barRods.isEmpty) return g;
                  final rod = g.barRods.first;
                  final isZero = rod.toY <= 0;
                  final color = isZero
                      ? Colors.transparent
                      : dataType == DataType.Stress
                      ? HealthChartTheme.barColorForStress(rod.toY)
                      : (rod.color ?? HealthChartTheme.lineColor(dataType));
                  return BarChartGroupData(
                    x: g.x,
                    barRods: [
                      BarChartRodData(
                        toY: isZero ? 0 : rod.toY,
                        fromY: rod.fromY,
                        color: color,
                        width: barWidth,
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(isZero ? 0 : 6),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : HealthChartTheme.animationDuration,
            );

            return chart;
          },
        ),
      ),
    );
  }

  double _xTitleInterval(List<double> ticks) {
    if (ticks.length < 2) return 1;
    var minStep = double.infinity;
    for (var i = 1; i < ticks.length; i++) {
      final d = ticks[i] - ticks[i - 1];
      if (d > 0 && d < minStep) minStep = d;
    }
    return minStep.isFinite ? minStep : 1;
  }

  String _bottomLabel(int xIndex, {bool compact = false}) {
    if (range == ToggleRange.day) {
      return formatAxisX(
        xIndex.toDouble(),
        range,
        dataType: dataType,
        dayAnchor: selectedDate,
      );
    }
    try {
      return formatAxisX(
        xIndex.toDouble(),
        range,
        dataType: dataType,
        compact: compact,
      );
    } catch (_) {
      return '$xIndex';
    }
  }
}
