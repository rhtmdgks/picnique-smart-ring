import 'goal_graph.dart';
import '../../../integrations/rwfit/ring_backend.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/picnique_ui.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:picnique_rosary_healthcare_smartring/l10n/picnique_locale.dart';
import 'package:picnique_rosary_healthcare_smartring/core/constants/colors.dart';
import 'package:picnique_rosary_healthcare_smartring/core/constants/fonts.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/data_type.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/toggle_range.dart';
import 'package:picnique_rosary_healthcare_smartring/util/graph.dart';
import 'package:picnique_rosary_healthcare_smartring/providers/db/db_manager.dart';
import 'package:picnique_rosary_healthcare_smartring/core/charts/health_chart_theme.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/charts/health_bar_chart.dart';

class ActivityDayGraphsCard extends StatefulWidget {
  final DateTime date;
  final int stepGoal, calorieGoal, steps, calories;
  final double distanceGoal;
  final double distance;

  // 임시로 하고, 나중에 데이터 넘길 때 정수/실수 선택하는 게 맞는 듯

  const ActivityDayGraphsCard({
    super.key,
    required this.date,
    required this.stepGoal,
    required this.calorieGoal,
    required this.distanceGoal,
    required this.calories,
    required this.distance,
    required this.steps,
  });

  @override
  State<ActivityDayGraphsCard> createState() => _ActivityDayGraphsCardState();
}

class _ActivityDayGraphsCardState extends State<ActivityDayGraphsCard> {
  List<BarChartGroupData> hourCalories = [];
  List<BarChartGroupData> hourSteps = [];
  List<BarChartGroupData> hourDistanceKm = [];
  bool _loading = true;
  bool _failed = false;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _loadFor(widget.date);
  }

  @override
  void didUpdateWidget(covariant ActivityDayGraphsCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.date != widget.date ||
        oldWidget.steps != widget.steps ||
        oldWidget.calories != widget.calories ||
        oldWidget.distance != widget.distance) {
      _loadFor(widget.date);
    }
  }

  Future<void> _loadFor(DateTime day) async {
    final request = ++_generation;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final base = DateTime(day.year, day.month, day.day);
      final next = DateTime(day.year, day.month, day.day + 1);
      final byHour = <int, (int, int, int)>{};
      void add(DateTime at, int steps, int calorie, int meters) {
        final local = at.toLocal();
        if (local.isBefore(base) || !local.isBefore(next)) return;
        final old = byHour[local.hour] ?? (0, 0, 0);
        byHour[local.hour] = (
          old.$1 + steps,
          old.$2 + calorie,
          old.$3 + meters,
        );
      }

      final session = RingBackend.rwfit;
      final device = session?.device ?? session?.savedDevice;
      final firmware = session != null && device != null
          ? await session.store.activityBins(session.identity(device), day)
          : null;
      if (firmware != null && firmware.isNotEmpty) {
        for (final item in firmware) {
          add(item.at, item.steps, item.calories, item.meters);
        }
      } else if (firmware == null ||
          session == null ||
          device == null ||
          await session.store.activityTotals(session.identity(device), day) ==
              null) {
        // Fall back only to actual detail rows. A firmware summary alone is
        // not evidence of a particular hour or minute.
        final db = DbManager.I.heartDB;
        final rows = await db.fetchSportByDay(base);
        for (final row in rows) {
          add(
            row.date,
            row.walkSteps + row.runSteps,
            row.calorie,
            row.distance,
          );
        }
      }
      List<BarChartGroupData> plot(DataType type, Color color) {
        if (byHour.isEmpty) return [];
        return [
          for (var hour = 0; hour < 24; hour++)
            BarChartGroupData(
              x: hour,
              barRods: [
                if (byHour[hour] case final values?)
                  BarChartRodData(
                    toY: switch (type) {
                      DataType.Steps => values.$1.toDouble(),
                      DataType.Kcal => values.$2 / 1000,
                      _ => values.$3 / 1000,
                    },
                    width: getBarWidth(ToggleRange.day, type),
                    color: color,
                  ),
              ],
            ),
        ];
      }

      if (!mounted || request != _generation) return;
      setState(() {
        hourSteps = plot(DataType.Steps, GoalGraph.stepsColor);
        hourCalories = plot(DataType.Kcal, GoalGraph.calorieColor);
        hourDistanceKm = plot(DataType.Distance, GoalGraph.distanceColor);
        _loading = false;
      });
    } catch (_) {
      if (!mounted || request != _generation) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(
        child: SizedBox(width: 40, height: 40, child: PicBusy()),
      );
    }
    if (_failed) return const LocalText('불러오기 오류', style: detailStyle);
    if (hourSteps.isEmpty) {
      return const PicPanel(
        child: LocalText('이 날짜의 시간대별 활동 기록이 없어요.', style: detailStyle),
      );
    }
    return Column(
      children: [
        ActivityGraphCard(
          hourCalories: hourCalories,
          selectedDate: widget.date,
          dataType: DataType.Kcal,
          title: '칼로리',
          value: (widget.calories / 1000.0),
          goal: (widget.calorieGoal / 1000),
          tooltipColor: GoalGraph.calorieColor,
          isDataDouble: false,
          unit: 'kcal',
        ),
        const SizedBox(height: 16),
        ActivityGraphCard(
          hourCalories: hourSteps,
          selectedDate: widget.date,
          dataType: DataType.Steps,
          title: '걸음수',
          value: widget.steps,
          goal: widget.stepGoal,
          tooltipColor: GoalGraph.stepsColor,
          isDataDouble: false,
          unit: '걸음',
        ),
        const SizedBox(height: 16),
        ActivityGraphCard(
          hourCalories: hourDistanceKm,
          selectedDate: widget.date,
          dataType: DataType.Distance,
          title: '거리',
          value: widget.distance,
          goal: widget.distanceGoal,
          tooltipColor: GoalGraph.distanceColor,
          isDataDouble: true,
          unit: 'km',
        ),
      ],
    );
  }
}

class ActivityGraphCard extends StatelessWidget {
  const ActivityGraphCard({
    super.key,
    required this.hourCalories,
    required this.selectedDate,
    required this.dataType,
    required this.title,
    required this.value,
    required this.goal,
    required this.tooltipColor,
    required this.isDataDouble,
    required this.unit,
  });

  final List<BarChartGroupData> hourCalories;
  final DateTime selectedDate;
  final DataType dataType;
  final String title;
  final num value, goal;
  final Color tooltipColor;
  final bool isDataDouble;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toLanguageTag();
    final goalFormat = NumberFormat(
      dataType == DataType.Distance ? '#,##0.##' : '#,##0',
      locale,
    );
    final valueFormat = dataType == DataType.Kcal
        ? NumberFormat('#,##0.0', locale)
        : goalFormat;
    return PicPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LocalText(
            title,
            style: TextStyle(
              color: tooltipColor,
              fontSize: 16,
              fontWeight: AppFontWeight.medium,
            ),
          ),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              LocalText(
                valueFormat.format(value),
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: AppFontWeight.bold,
                ),
              ),
              Text(
                " / ${goalFormat.format(goal)} ${picniqueTr(context, unit)}",
                style: TextStyle(
                  color: AppColors.lightGray,
                  fontSize: 14,
                  fontWeight: AppFontWeight.regular,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: HealthChartTheme.chartHeightFor(context, scale: 0.72),
            child: HealthBarChart(
              data: hourCalories,
              dataType: dataType,
              range: ToggleRange.day,
              unit: unit,
              goalLineY: goal.toDouble(),
              selectedDate: selectedDate,
            ),
          ),
        ],
      ),
    );
  }
}
