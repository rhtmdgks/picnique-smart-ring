import 'package:intl/intl.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;
import '../../picnique_ui.dart';
import '../history_calendar.dart';
import 'package:flutter/material.dart';
import 'package:picnique_rosary_healthcare_smartring/l10n/picnique_locale.dart';
import 'package:picnique_rosary_healthcare_smartring/core/constants/colors.dart';
import 'package:picnique_rosary_healthcare_smartring/core/constants/fonts.dart';
import 'package:picnique_rosary_healthcare_smartring/screens/sub/health_care_activity_screen.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/activity/goal_graph.dart';

class ActivityGoalCard extends StatelessWidget {
  final DateTime date; // 현재 선택일
  final ValueChanged<DateTime> onDateChanged;
  final VoidCallback? onEditGoals;

  final int stepGoal, calorieGoal;
  final double distanceGoal;

  // 선택일 합계(헤더/그래프용)
  final int steps, calories;
  final double distance;

  // ✅ 전체 일자 합계 Map (key = day0)
  final Map<DateTime, ActivityTotals> allTotals;

  const ActivityGoalCard({
    super.key,
    required this.date,
    required this.onDateChanged,
    required this.onEditGoals,
    required this.stepGoal,
    required this.calorieGoal,
    required this.distanceGoal,
    required this.calories,
    required this.distance,
    required this.steps,
    required this.allTotals, // ✅
  });

  DateTime _day0(DateTime d) => DateTime(d.year, d.month, d.day);
  // 일요일 시작 주간(원 코드 로직 유지)
  DateTime get startOfWeek =>
      DateTime(date.year, date.month, date.day - date.weekday % 7);
  List<DateTime> get weekDates => List<DateTime>.generate(
    7,
    (index) =>
        DateTime(startOfWeek.year, startOfWeek.month, startOfWeek.day + index),
  );

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Widget _dayGraph(DateTime day) {
    final totals = allTotals[_day0(day)];
    return SizedBox(
      width: 34,
      child: GoalGraph(
        isMini: true,
        caloriePercent:
            100 *
            (totals?.calories ?? 0) /
            (calorieGoal == 0 ? 1 : calorieGoal),
        stepsPercent:
            100 * (totals?.steps ?? 0) / (stepGoal == 0 ? 1 : stepGoal),
        distancePercent:
            100 *
            (totals?.distanceKm ?? 0) /
            (distanceGoal == 0 ? 1 : distanceGoal),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toLanguageTag();
    final whole = NumberFormat.decimalPattern(locale).format;
    final decimal = NumberFormat('0.##', locale).format;
    final kcal = NumberFormat('#,##0.0', locale).format;
    return PicPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PicAction(
            DateFormat.yMMMEd(locale).format(date),
            onPressed: () async {
              final picked = await showActivityCalendarSheet(
                context: context,
                initialDate: date,
                dayDetail: _dayGraph,
              );
              if (context.mounted && picked != null) onDateChanged(picked);
            },
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 4,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              for (final day in weekDates)
                Semantics(
                  selected: _isSameDay(day, date),
                  label: DateFormat.yMMMMEEEEd(locale).format(day),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 54,
                    ),
                    child: sh.GhostButton(
                      density: sh.ButtonDensity.compact,
                      onPressed: () => onDateChanged(day),
                      child: ExcludeSemantics(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              DateFormat.E(locale).format(day),
                              style: detailStyle,
                            ),
                            Text(
                              '${day.day}',
                              style: titleStyle.copyWith(
                                color: _isSameDay(day, date)
                                    ? accentColor
                                    : inkColor,
                              ),
                            ),
                            _dayGraph(day),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          // 선택일 누적 % 그래프
          GoalGraph(
            caloriePercent:
                (calories / (calorieGoal == 0 ? 1 : calorieGoal)) * 100,
            stepsPercent: (steps / (stepGoal == 0 ? 1 : stepGoal)) * 100,
            distancePercent:
                (distance / (distanceGoal == 0 ? 1 : distanceGoal)) * 100,
            isMini: false,
          ),
          const SizedBox(height: 24),

          // 선택일 수치
          Wrap(
            spacing: 24,
            runSpacing: 12,
            children: [
              _Metric(
                label: "칼로리",
                labelColor: GoalGraph.calorieColor,
                value: kcal(calories / 1000),
                goal: "/ ${whole(calorieGoal / 1000)} kcal",
              ),
              _Metric(
                label: "걸음수",
                labelColor: GoalGraph.stepsColor,
                value: whole(steps),
                goal: "/ ${whole(stepGoal)}",
              ),
              _Metric(
                label: "거리",
                labelColor: GoalGraph.distanceColor,
                value: decimal(distance),
                goal: "/ ${decimal(distanceGoal)} km",
              ),
            ],
          ),
          const SizedBox(height: 12),
          PicAction(
            '목표 편집',
            icon: sh.LucideIcons.pencil,
            onPressed: onEditGoals,
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  final String label, value, goal;
  final Color labelColor;

  const _Metric({
    required this.label,
    required this.labelColor,
    required this.value,
    required this.goal,
  });
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LocalText(
          label,
          style: TextStyle(
            color: labelColor,
            fontSize: 16,
            fontWeight: AppFontWeight.semiBold,
          ),
        ),
        LocalText(
          value,
          style: TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: AppFontWeight.bold,
          ),
        ),
        LocalText(
          goal,
          style: TextStyle(
            color: AppColors.lightGray,
            fontSize: 16,
            fontWeight: AppFontWeight.medium,
          ),
        ),
      ],
    );
  }
}
