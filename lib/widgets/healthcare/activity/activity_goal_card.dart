import 'package:intl/intl.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;
import '../../picnique_ui.dart';
import '../vital_date_picker.dart';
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

  Widget _dayGraph(DateTime day, {double width = 28}) {
    final totals = allTotals[_day0(day)];
    return SizedBox(
      width: width,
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
          VitalDateNavigator(
            date: date,
            onChanged: onDateChanged,
            dayDetail: (day) => _dayGraph(day, width: 26),
          ),
          const SizedBox(height: 6),
          LayoutBuilder(
            builder: (context, constraints) {
              const minimumDayWidth = 44.0;
              final width = constraints.maxWidth < 7 * minimumDayWidth
                  ? 7 * minimumDayWidth
                  : constraints.maxWidth;
              final dateFormat = DateFormat.yMMMMEEEEd(locale);
              final numbers = NumberFormat.decimalPattern(locale);
              final row = SizedBox(
                key: const ValueKey('activity-week-row'),
                width: width,
                child: Row(
                  children: [
                    for (final day in weekDates)
                      Expanded(
                        child: Semantics(
                          selected: _isSameDay(day, date),
                          button: true,
                          label: dateFormat.format(day),
                          onTap: () => onDateChanged(day),
                          child: ExcludeSemantics(
                            child: sh.Button(
                              key: ValueKey('activity-week-day-${day.weekday}'),
                              style: const sh.ButtonStyle.ghost().withPadding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                ),
                              ),
                              disableTransition: MediaQuery.disableAnimationsOf(
                                context,
                              ),
                              onPressed: () => onDateChanged(day),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minHeight: 56,
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      dateFormat
                                          .dateSymbols
                                          .SHORTWEEKDAYS[day.weekday % 7],
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: detailStyle.copyWith(fontSize: 12),
                                    ),
                                    Text(
                                      numbers.format(day.day),
                                      style: rowStyle.copyWith(
                                        fontSize: 16,
                                        color: _isSameDay(day, date)
                                            ? accentColor
                                            : inkColor,
                                        decoration: _isSameDay(day, date)
                                            ? TextDecoration.underline
                                            : null,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    _dayGraph(day),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
              return constraints.maxWidth < width
                  ? SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: row,
                    )
                  : row;
            },
          ),
          const SizedBox(height: 12),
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
