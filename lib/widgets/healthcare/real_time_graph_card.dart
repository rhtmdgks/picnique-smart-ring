import 'package:shadcn_flutter/shadcn_flutter.dart' show Colors;
import 'vital_date_picker.dart';
import 'sleep_wake_badge.dart';
export 'history_calendar.dart' show showActivityCalendarSheet;
import '../picnique_ui.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/widgets.dart';
import 'package:picnique_rosary_healthcare_smartring/l10n/picnique_locale.dart';
import 'package:picnique_rosary_healthcare_smartring/core/constants/colors.dart';
import 'package:picnique_rosary_healthcare_smartring/core/constants/date.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/bar.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/data_type.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/sleep.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/toggle_range.dart';
import 'package:picnique_rosary_healthcare_smartring/core/models/sleep.dart';
import 'package:picnique_rosary_healthcare_smartring/util/BLEUtil.dart';
import 'package:picnique_rosary_healthcare_smartring/util/graph.dart';
import 'package:picnique_rosary_healthcare_smartring/util/sleep.dart';
import 'charts/vital_history_chart.dart';
import '../../core/charts/vital_history.dart';
import '../../core/charts/sleep_history.dart';
import 'package:intl/intl.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/charts/health_bar_chart.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/charts/health_sleep_timeline_chart.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/charts/health_sleep_stacked_chart.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/range_toggle.dart';
import 'package:picnique_rosary_healthcare_smartring/providers/db/db_manager.dart';
import 'package:picnique_rosary_healthcare_smartring/services/health_data_refresh_notifier.dart';
import 'package:provider/provider.dart';
import 'package:picnique_rosary_healthcare_smartring/core/charts/health_chart_theme.dart';

// [ ]: 나중에 그래프 별로 분리하기...
// [ ]: 로딩 로직...
// [ ]: 연결 안 됐을 때
class SleepStackBar {
  final DateTime x; // 막대의 기준 시각(일/월/버킷 시작)
  final int deep; // 분
  final int light; // 분
  final int rem; // 분
  final int awake; // 분

  const SleepStackBar({
    required this.x,
    required this.deep,
    required this.light,
    required this.rem,
    required this.awake,
  });

  int get total => deep + light + rem + awake;

  SleepStackBar operator +(SleepStackBar other) {
    return SleepStackBar(
      x: x,
      deep: deep + other.deep,
      light: light + other.light,
      rem: rem + other.rem,
      awake: awake + other.awake,
    );
  }
}

DateTime _day0(DateTime d) => DateTime(d.year, d.month, d.day);

List<BarChartGroupData> _buildMonthlySleepAverageBars({
  required List<SleepData> daily,
  required int months,
  required DateTime anchor,
  required double width,
}) {
  DateTime monthStart(DateTime d) => DateTime(d.year, d.month, 1);

  final lastMonthStart = monthStart(anchor);
  final oldestMonthStart = DateTime(
    lastMonthStart.year,
    lastMonthStart.month - (months - 1),
    1,
  );

  int monthDiff(DateTime a, DateTime b) =>
      (a.year - b.year) * 12 + (a.month - b.month);

  final monthlySums = List.generate(
    months,
    (_) => {'shallow': 0, 'rem': 0, 'deep': 0, 'awake': 0, 'days': 0},
  );

  for (final day in daily) {
    final mStart = monthStart(day.date);
    final idx = monthDiff(mStart, oldestMonthStart);
    if (idx < 0 || idx >= months) continue;

    int shallow = 0, rem = 0, deep = 0, awake = 0;
    for (final s in day.sleep) {
      final dur = s.endTime.difference(s.startTime).inMinutes;
      switch (s.sleepType) {
        case SleepType.shallow:
          shallow += dur;
          break;
        case SleepType.rem:
          rem += dur;
          break;
        case SleepType.deep:
          deep += dur;
          break;
        case SleepType.awake:
          awake += dur;
          break;
      }
    }
    final totalDay = shallow + rem + deep + awake;
    if (totalDay > 0) {
      monthlySums[idx]['shallow'] = monthlySums[idx]['shallow']! + shallow;
      monthlySums[idx]['rem'] = monthlySums[idx]['rem']! + rem;
      monthlySums[idx]['deep'] = monthlySums[idx]['deep']! + deep;
      monthlySums[idx]['awake'] = monthlySums[idx]['awake']! + awake;
      monthlySums[idx]['days'] = monthlySums[idx]['days']! + 1;
    }
  }

  final groups = <BarChartGroupData>[];
  for (int i = 0; i < months; i++) {
    final m = monthlySums[i];
    final days = m['days']!;
    if (days == 0) {
      groups.add(BarChartGroupData(x: i, barRods: []));
      continue;
    }

    double toMs(int minutes) => minutes * 60 * 1000.0;
    final avgShallow = toMs((m['shallow']! / days).round());
    final avgRem = toMs((m['rem']! / days).round());
    final avgDeep = toMs((m['deep']! / days).round());
    final avgAwake = toMs((m['awake']! / days).round());

    double cursor = 0;
    final stacks = <BarChartRodStackItem>[
      BarChartRodStackItem(cursor, cursor += avgAwake, AppColors.lightGray),
      BarChartRodStackItem(cursor, cursor += avgShallow, AppColors.lightPurple),
      BarChartRodStackItem(cursor, cursor += avgRem, AppColors.purple),
      BarChartRodStackItem(cursor, cursor += avgDeep, AppColors.darkPurple),
    ];

    groups.add(
      BarChartGroupData(
        x: i,
        barRods: [
          BarChartRodData(
            fromY: 0,
            toY: cursor,
            rodStackItems: stacks,
            width: width,
            borderRadius: BorderRadius.circular(4),
            color: Colors.transparent,
          ),
        ],
      ),
    );
  }

  return groups;
}

class RealTimeGraphCard extends StatefulWidget {
  final String unit;
  final ToggleRange selectedRange;
  final void Function(ToggleRange) onChanged;
  final GraphType barType;
  final double Function(double, double) intervalYFunc;
  final DataType dataType;
  final Widget? widget;
  final Widget Function(VitalHistory)? summaryBuilder;
  final Widget Function(VitalHistory)? insightBuilder;

  /// 수면 차트의 세션 종류 필터 — 야간/주간이 서로의 합계를 오염시키지 않는다.
  final SleepSessionKind sleepKind;
  final ValueChanged<DateTime>? onSleepDayChanged;

  const RealTimeGraphCard({
    super.key,
    required this.unit,
    required this.selectedRange,
    required this.onChanged,
    required this.barType,
    required this.intervalYFunc,
    required this.dataType,
    this.widget,
    this.summaryBuilder,
    this.insightBuilder,
    this.sleepKind = SleepSessionKind.night,
    this.onSleepDayChanged,
  });

  @override
  State<RealTimeGraphCard> createState() => _RealTimeGraphCardState();
}

class _RealTimeGraphCardState extends State<RealTimeGraphCard> {
  List<BarChartGroupData> barData = [];

  bool _dbLoading = false;
  VitalHistory? _vitals;
  int _vitalRequest = 0;
  bool _vitalLoadFailed = false;
  int _sleepRequest = 0;
  bool _sleepFailed = false;

  DateTime selectedDate = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    DateTime.now().day,
    0,
    0,
    0,
  );

  List<SleepData> _stackedData = const [];
  int? _stackedBarScore;
  DateTime? _stackedAnchor;

  String windowXLabel = '';

  HealthDataRefreshNotifier? _healthRefresh;

  @override
  void initState() {
    super.initState();
    _stackedAnchor = selectedDate;
    refreshDB(anchor: selectedDate);
    windowXLabel = _rangeLabel(widget.selectedRange);
    WidgetsBinding.instance.addPostFrameCallback((_) => _attachHealthRefresh());
  }

  void _attachHealthRefresh() {
    if (!mounted) return;
    final next = context.read<HealthDataRefreshNotifier>();
    if (identical(_healthRefresh, next)) return;
    _healthRefresh?.removeListener(_onHealthDataChanged);
    _healthRefresh = next;
    _healthRefresh!.addListener(_onHealthDataChanged);
  }

  void _onHealthDataChanged() {
    if (_healthRefresh?.affects(widget.dataType) ?? false) {
      refreshDB(anchor: selectedDate);
    }
  }

  @override
  void dispose() {
    _healthRefresh?.removeListener(_onHealthDataChanged);
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant RealTimeGraphCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedRange != widget.selectedRange ||
        oldWidget.sleepKind != widget.sleepKind) {
      refreshDB(anchor: selectedDate);
    }
  }

  DateTime _calcMonthBaseStart(DateTime anchor, ToggleRange range) {
    switch (range) {
      case ToggleRange.halfYear:
        {
          final lastMonth = DateTime(anchor.year, anchor.month, 1);
          return DateTime(lastMonth.year, lastMonth.month - 2, 1);
        }
      case ToggleRange.day:
      case ToggleRange.week:
      case ToggleRange.month:
        {
          final day0 = _day0(anchor);
          return DateTime(day0.year, day0.month, 1);
        }
    }
  }

  void refreshDB({DateTime? anchor}) {
    switch (widget.barType) {
      case GraphType.dot:
        _fetchVitals();
        break;
      case GraphType.bar:
        _fetchBarDB(widget.selectedRange);
        break;
      case GraphType.stackedBar:
        _loadSleep(widget.selectedRange);
        break;
    }
  }

  Future<void> _fetchVitals() async {
    final request = ++_vitalRequest;
    final range = widget.selectedRange;
    final window = VitalWindow(
      range,
      range == ToggleRange.day ? selectedDate : DateTime.now(),
    );
    setState(() {
      _dbLoading = true;
      _vitalLoadFailed = false;
    });
    try {
      final next = await VitalHistory.load(
        DbManager.I.appDB,
        widget.dataType,
        window,
      );
      if (!mounted || request != _vitalRequest) return;
      setState(() {
        _vitals = next;
        _dbLoading = false;
      });
    } catch (_) {
      if (!mounted || request != _vitalRequest) return;
      setState(() {
        _vitals = null;
        _dbLoading = false;
        _vitalLoadFailed = true;
      });
    }
  }

  // 범위에 맞게 DB 데이터 로드
  Future<void> _loadSleep(ToggleRange range) async {
    final request = ++_sleepRequest;
    final anchor = range == ToggleRange.day
        ? selectedDate
        : _day0(DateTime.now());
    setState(() {
      _dbLoading = true;
      _sleepFailed = false;
      _stackedBarScore = null;
    });
    try {
      final data = await loadSleepStages(
        DbManager.I.appDB,
        range,
        anchor,
        widget.sleepKind,
      );
      int? score;
      if (range == ToggleRange.day) {
        final stages = data.firstOrNull?.sleep ?? const <SleepStage>[];
        if (stages.isNotEmpty) {
          final result = computeSleepScoreFromList(
            [
              for (final stage in stages)
                {
                  'type': switch (stage.sleepType) {
                    SleepType.deep => 1,
                    SleepType.awake => 3,
                    _ => 2,
                  },
                  'sleepStart': stage.startTime.millisecondsSinceEpoch ~/ 1000,
                  'sleepEnd': stage.endTime.millisecondsSinceEpoch ~/ 1000,
                },
            ],
            inputIsSeconds: true,
            keysAreEpoch: true,
          );
          if (result['status'] == 'ok')
            score = (result['S_total'] as num?)?.toInt();
        }
      }
      if (!mounted || request != _sleepRequest) return;
      setState(() {
        _stackedAnchor = anchor;
        _stackedData = data;
        _stackedBarScore = score;
        _dbLoading = false;
      });
    } catch (_) {
      if (!mounted || request != _sleepRequest) return;
      setState(() {
        _sleepFailed = true;
        _dbLoading = false;
        _stackedData = const [];
      });
    }
  }

  Future<void> _fetchBarDB(ToggleRange range) async {
    final request = ++_vitalRequest;
    final endDate = DateTime.now();
    final window = VitalWindow(
      range,
      range == ToggleRange.day ? selectedDate : endDate,
    );
    setState(() {
      _dbLoading = true;
      _vitalLoadFailed = false;
    });
    List<BarChartGroupData> bars;
    try {
      switch (range) {
        case ToggleRange.day:
          final now = DateTime.now();
          final isToday =
              selectedDate.year == now.year &&
              selectedDate.month == now.month &&
              selectedDate.day == now.day;
          final int baseEndHour;
          final int baseEndMinute;
          if (isToday) {
            baseEndHour = now.hour;
            baseEndMinute = now.minute;
          } else {
            baseEndHour = 24;
            baseEndMinute = 0;
          }
          bars = await fetchDayBarGroups(
            dataType: widget.dataType,
            anchor: selectedDate,
            selectedRange: widget.selectedRange,
            baseStartHour: widget.dataType.startOfDay,
            baseStartMinute: 0,
            baseEndHour: baseEndHour,
            baseEndMinute: baseEndMinute,
          );
          break;
        case ToggleRange.week:
        case ToggleRange.month:
          bars = await fetchDailyBarGroups(
            endDate: endDate,
            dataType: widget.dataType,
            selectedRange: widget.selectedRange,
          );
          break;
        case ToggleRange.halfYear:
          bars = await fetchMonthlyBarGroups(
            endDate: endDate,
            dataType: widget.dataType,
            selectedRange: widget.selectedRange,
          );
          break;
      }
      VitalHistory? history;
      if (widget.insightBuilder != null) {
        try {
          history = await VitalHistory.load(
            DbManager.I.appDB,
            widget.dataType,
            window,
          );
        } on Exception {
          // Bar aggregates can be available even when the detail query fails.
          history = null;
        }
      }
      if (!mounted || request != _vitalRequest) return;
      setState(() {
        barData = bars;
        _vitals = history;
        _dbLoading = false;
      });
    } catch (_) {
      if (!mounted || request != _vitalRequest) return;
      setState(() {
        barData = [];
        _vitals = null;
        _vitalLoadFailed = true;
        _dbLoading = false;
      });
    }
  }

  DateTime _startOfDay(DateTime dt) => DateTime(dt.year, dt.month, dt.day);
  DateTime _endOfDay(DateTime dt) =>
      _startOfDay(dt).add(const Duration(days: 1));
  Widget renderStackedBarGraph() {
    if (_sleepFailed) {
      return const Center(child: LocalText('불러오기 오류', style: detailStyle));
    }
    final gd = _stackedData;

    switch (widget.selectedRange) {
      case ToggleRange.day:
        // 선택한 날짜(anchor) 기준으로 보여주되, 데이터가 없으면 빈 데이터로 표시
        final anchorDay = _stackedAnchor ?? selectedDate;
        final todayData = gd.firstWhere(
          (d) => _day0(d.date) == _day0(anchorDay),
          orElse: () => SleepData(date: anchorDay, sleep: const []),
        );
        return HealthSleepTimelineChart(data: todayData);
      case ToggleRange.week:
        return HealthSleepStackedChart(
          range: ToggleRange.week,
          unit: widget.unit,
          intervalYFunc: widget.intervalYFunc,
          data: convertToDailyChartData(gd, 16),
        );

      case ToggleRange.month:
        return HealthSleepStackedChart(
          range: ToggleRange.month,
          unit: widget.unit,
          intervalYFunc: widget.intervalYFunc,
          data: convertToDailyChartData(gd, 4),
        );

      case ToggleRange.halfYear:
        {
          final anchor = _stackedAnchor ?? selectedDate;
          final base = _calcMonthBaseStart(anchor, widget.selectedRange);
          final data = _buildMonthlySleepAverageBars(
            daily: gd,
            months: 3,
            anchor: anchor,
            width: 16,
          );
          return HealthSleepStackedChart(
            range: ToggleRange.halfYear,
            unit: widget.unit,
            intervalYFunc: widget.intervalYFunc,
            data: data,
            monthBaseStart: base,
          );
        }
    }
  }

  Future<void> fetchMoreBarData() async {
    if (widget.selectedRange == ToggleRange.day) return;
    if (barData.isEmpty) return;

    switch (widget.selectedRange) {
      case ToggleRange.week:
      case ToggleRange.month:
        {
          final endX = barData.first.x - 1;
          final endDate = DateTime(
            BASE_DATE.year,
            BASE_DATE.month,
            BASE_DATE.day + endX,
          );

          final older = await fetchDailyBarGroups(
            dataType: widget.dataType,
            selectedRange: widget.selectedRange,
            endDate: endDate,
          );

          setState(() {
            barData = mergeAndSortByX(older, barData);
          });
        }
        return;

      case ToggleRange.halfYear:
        {
          final endMonthX = barData.first.x - 1;
          final endDate = DateTime(
            BASE_DATE.year,
            BASE_DATE.month + endMonthX,
            1,
          );

          final older = await fetchMonthlyBarGroups(
            dataType: widget.dataType,
            selectedRange: widget.selectedRange,
            endDate: endDate,
          );

          setState(() {
            barData = mergeAndSortByX(older, barData);
          });
        }
        return;

      case ToggleRange.day:
        return;
    }
  }

  Widget renderGraph() {
    switch (widget.barType) {
      case GraphType.dot:
        if (_vitalLoadFailed || _vitals == null) {
          return const LocalText('불러오기 오류', style: detailStyle);
        }
        return VitalHistoryChart(
          history: _vitals!,
          metric: widget.dataType,
          unit: widget.unit,
        );
      case GraphType.bar:
        if (_vitalLoadFailed) {
          return const LocalText('불러오기 오류', style: detailStyle);
        }
        return HealthBarChart(
          data: barData,
          dataType: widget.dataType,
          range: widget.selectedRange,
          unit: widget.unit,
          onRequestMoreLeft: widget.selectedRange == ToggleRange.day
              ? null
              : fetchMoreBarData,
          setWindowXLabel: (label) => setState(() => windowXLabel = label),
          selectedDate: selectedDate,
        );
      case GraphType.stackedBar:
        return renderStackedBarGraph();
    }
  }

  void _chooseChartDay(DateTime day) {
    if (!mounted || selectedDate == day) return;
    setState(() {
      selectedDate = day;
      windowXLabel = _rangeLabel(widget.selectedRange);
    });
    refreshDB(anchor: day);
    widget.onSleepDayChanged?.call(day);
  }

  // RealTimeGraphCard 내부에 헬퍼 추가
  String _fmtYMD(DateTime d) =>
      "${d.year.toString().substring(2)}년 ${d.month.toString().padLeft(2, '0')}월 ${d.day.toString().padLeft(2, '0')}일";
  String _fmtMD(DateTime d) =>
      "${d.month.toString().padLeft(2, '0')}월 ${d.day.toString().padLeft(2, '0')}일";
  String _fmtYM(DateTime d) =>
      "${d.year.toString().substring(2)}년 ${d.month.toString().padLeft(2, '0')}월";

  // 선택 범위에 따른 라벨 생성

  String _rangeLabel(ToggleRange r) {
    final now = DateTime.now();
    switch (r) {
      case ToggleRange.day:
        {
          final s = _startOfDay(selectedDate);
          return _fmtMD(s);
        }
      case ToggleRange.week:
        {
          final end = _endOfDay(now).subtract(const Duration(seconds: 1));
          final start = _startOfDay(now.subtract(const Duration(days: 6)));
          return "${_fmtYMD(start)} ~ ${_fmtYMD(end)}";
        }
      case ToggleRange.month:
        {
          final end = _endOfDay(now).subtract(const Duration(seconds: 1));
          final start = _startOfDay(now.subtract(const Duration(days: 29)));
          return "${_fmtYMD(start)} ~ ${_fmtYMD(end)}";
        }
      case ToggleRange.halfYear:
        {
          final curMonth = DateTime(now.year, now.month, 1);
          final start = DateTime(
            curMonth.year,
            curMonth.month - 2,
            1,
          ); // 최근 3개월
          final end = DateTime(curMonth.year, curMonth.month + 1, 0); // 이번달 말일
          return "${_fmtYM(start)} ~ ${_fmtYM(end)}";
        }
    }
  }

  Widget _sleepDaySummary(BuildContext context) {
    final wake = _stackedData.firstOrNull?.observedEnd;
    final score = _stackedBarScore;
    if (wake == null && score == null) return const SizedBox.shrink();

    final locale = Localizations.localeOf(context).toLanguageTag();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scoreReading = score == null
              ? null
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const LocalText('수면 점수', style: detailStyle),
                    const SizedBox(height: 4),
                    Text(
                      NumberFormat.decimalPattern(locale).format(score),
                      style: titleStyle,
                    ),
                  ],
                );
          final wakeReading = wake == null
              ? null
              : SleepWakeBadge(
                  key: const ValueKey('sleep-recorded-wake-time'),
                  wake: wake,
                );
          final large = MediaQuery.textScalerOf(context).scale(16) >= 24;
          if (large || constraints.maxWidth < 238) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ?scoreReading,
                if (scoreReading != null && wakeReading != null)
                  const SizedBox(height: 8),
                if (wakeReading != null)
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: wakeReading,
                  ),
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 2, child: scoreReading ?? const SizedBox.shrink()),
              const SizedBox(width: 12),
              if (wakeReading != null)
                Flexible(
                  flex: 3,
                  child: Align(
                    alignment: AlignmentDirectional.topEnd,
                    child: wakeReading,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sleep = widget.dataType == DataType.Sleep;
    final sleepDay = sleep && widget.selectedRange == ToggleRange.day;
    var summaryLabel = '평균';
    var averageData = '—';
    if (sleep && !sleepDay && _stackedData.isNotEmpty) {
      final nights = _stackedData.where((d) => d.sleep.isNotEmpty);
      if (nights.isNotEmpty) {
        final total = nights
            .expand((d) => d.sleep)
            .where((s) => s.sleepType != SleepType.awake)
            .fold<Duration>(
              Duration.zero,
              (v, s) => v + s.endTime.difference(s.startTime),
            );
        final minutes = (total.inMinutes / nights.length).round();
        summaryLabel = '기록된 밤 평균';
        averageData = '${minutes ~/ 60} h  ${minutes % 60} m';
      }
    } else if (widget.dataType == DataType.Stress) {
      final value = _vitals?.average;
      if (value != null && !_dbLoading) averageData = value.toString();
    }
    final vital = widget.barType == GraphType.dot;
    final fmt = DateFormat.yMMMd(
      Localizations.localeOf(context).toLanguageTag(),
    );
    final period = VitalWindow(
      widget.selectedRange,
      widget.selectedRange == ToggleRange.day ? selectedDate : DateTime.now(),
    );
    final effectiveWindowXLabel = vital || widget.dataType == DataType.Stress
        ? (widget.selectedRange == ToggleRange.day
              ? fmt.format(period.start)
              : '${fmt.format(period.start)} – ${DateFormat.MMMd(Localizations.localeOf(context).toLanguageTag()).format(period.lastDay)}')
        : windowXLabel;

    final chart = PicPanel(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RangeToggle(
            selectedRange: widget.selectedRange,
            onChanged: widget.onChanged,
          ),
          SizedBox(height: 16),
          if (widget.selectedRange == ToggleRange.day && (vital || sleep))
            VitalDateNavigator(date: selectedDate, onChanged: _chooseChartDay)
          else
            LocalText(effectiveWindowXLabel, style: detailStyle),
          if (sleepDay && !_dbLoading)
            _sleepDaySummary(context)
          else if ((!vital ||
                  widget.dataType == DataType.Stress &&
                      widget.selectedRange != ToggleRange.day) &&
              !sleepDay &&
              !(sleep && _dbLoading))
            Wrap(
              spacing: 6,
              runSpacing: 2,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                LocalText(summaryLabel, style: detailStyle),
                LocalText(averageData, style: titleStyle),
                if (widget.unit.isNotEmpty)
                  LocalText(widget.unit, style: detailStyle),
              ],
            ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            height:
                vital && !_dbLoading ||
                    widget.dataType == DataType.Sleep &&
                        widget.selectedRange == ToggleRange.day &&
                        !_dbLoading
                ? null
                : HealthChartTheme.chartHeightFor(context),
            color: Colors.transparent,
            child: _dbLoading ? const Center(child: PicBusy()) : renderGraph(),
          ),
          widget.widget ?? SizedBox.shrink(),
        ],
      ),
    );
    final history = _vitals;
    final summary = widget.summaryBuilder;
    final insight = widget.insightBuilder;
    if (_dbLoading ||
        _vitalLoadFailed ||
        history == null ||
        (summary == null && insight == null)) {
      return chart;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (insight != null && history.finding != null) ...[
          insight(history),
          const SizedBox(height: 24),
        ],
        chart,
        if (summary != null &&
            history.window.range != ToggleRange.day &&
            history.marks.isNotEmpty) ...[
          const SizedBox(height: 24),
          summary(history),
        ],
      ],
    );
  }
}
