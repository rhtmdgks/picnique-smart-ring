import 'package:shadcn_flutter/shadcn_flutter.dart' show Colors;
import '../../integrations/rwfit/ring_backend.dart';
import '../../core/charts/sleep_history.dart';
import '../../core/models/sleep.dart';
import '../../widgets/healthcare/recorded_total_insight.dart';
import '../../providers/db/db_manager.dart';
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:picnique_rosary_healthcare_smartring/l10n/picnique_locale.dart';
import 'package:provider/provider.dart';
import '../../services/ring_background_sync.dart';
import 'package:picnique_rosary_healthcare_smartring/services/health_data_refresh_notifier.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_sleep_sync_service.dart';
import 'package:picnique_rosary_healthcare_smartring/core/constants/colors.dart';
import 'package:picnique_rosary_healthcare_smartring/core/constants/fonts.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/bar.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/data_type.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/sleep.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/toggle_range.dart';
import '../../widgets/picnique_ui.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/health_message.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/real_time_card.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/charts/health_chart_card.dart';

// y축 간격은 간단 고정
double calculateIntervalY(double localMaxY, double localMinY) {
  final diff =
      (localMaxY - localMinY) / Duration.millisecondsPerHour.toDouble();
  final hour = Duration.millisecondsPerHour.toDouble();
  if (diff.abs() <= 4) {
    return hour;
  } else if (diff.abs() <= 8) {
    return hour * 2;
  } else if (diff.abs() <= 16) {
    return hour * 4;
  }
  {
    return hour * 6;
  }
}

class HealthCareSleepScreen extends StatefulWidget {
  const HealthCareSleepScreen({super.key});

  @override
  State<HealthCareSleepScreen> createState() => _HealthCareSleepScreenState();
}

class _HealthCareSleepScreenState extends State<HealthCareSleepScreen> {
  ToggleRange _selectedRange = ToggleRange.day;

  bool _loading = false;
  String? _error;

  ({DateTime bedtimeLocal, DateTime wakeLocal, int minutes})? _night;
  int _nightRequest = 0;

  Map<DateTime, int> _nightTotals = const {};
  List<SleepData> _daytimeCandidates = const [];
  DateTime? _selectedWakeDay;
  HealthDataRefreshNotifier? _healthRefresh;

  @override
  void initState() {
    super.initState();
    // Load the selected wake day on entry and request missing RWFit history once.
    unawaited(_syncThenLoad());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = context.read<HealthDataRefreshNotifier>();
    if (identical(_healthRefresh, next)) return;
    _healthRefresh?.removeListener(_onHealthDataRefresh);
    _healthRefresh = next;
    _healthRefresh!.addListener(_onHealthDataRefresh);
  }

  @override
  void dispose() {
    _healthRefresh?.removeListener(_onHealthDataRefresh);
    super.dispose();
  }

  void _onHealthDataRefresh() {
    if (!(_healthRefresh?.affects(DataType.Sleep) ?? false)) return;
    // Defer — notifyListeners may fire during build (sync from initState).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_loadSessions());
    });
  }

  Future<void> _syncThenLoad() async {
    setState(() => _loading = true);
    try {
      await RingBackend.refresh(() async {
        await RingSleepSyncService.instance.syncDetailIfIdle();
      });
    } catch (e) {
      debugPrint('[SLEEP_UI] sync failed: $e');
    }
    if (!mounted) return;
    final hasToday = await _loadSessions();
    if (mounted && RingBackend.isRwfit && hasToday == false) {
      // A healthcare-tab sync may have finished before the ring closed the
      // night. Reuse its single queued sync rather than starting a second one.
      context.read<RingSyncController>().requestHealthcareEntryRefresh();
    }
  }

  Future<bool?> _loadSessions() async {
    final request = ++_nightRequest;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final first = DateTime(now.year, now.month, now.day - 21);
      final nights = await loadSleepDays(
        DbManager.I.appDB,
        first,
        today,
        SleepSessionKind.night,
      );
      final recent = DateTime(now.year, now.month, now.day - 7);
      final SleepData? latest = nights.lastOrNull;
      final day = latest != null && !latest.date.isBefore(recent)
          ? latest.date
          : null;
      final summary = day == null
          ? null
          : (
              bedtimeLocal: latest!.bedtime,
              wakeLocal: latest.wakeTime,
              minutes: latest.sleepMinutes,
            );
      final selected = _selectedWakeDay ?? today;
      final daytimeCandidates = await loadDaytimeSleepCandidates(
        DbManager.I.appDB,
        selected,
      );
      final baselineStart = DateTime(
        selected.year,
        selected.month,
        selected.day - 14,
      );
      final comparisonNights = baselineStart.isBefore(first)
          ? await loadSleepDays(
              DbManager.I.appDB,
              baselineStart,
              selected,
              SleepSessionKind.night,
            )
          : nights;
      if (!mounted || request != _nightRequest) return null;
      setState(() {
        _night = summary;
        _daytimeCandidates = daytimeCandidates;
        _nightTotals = {
          for (final night in comparisonNights)
            if (night.hasComparableCoverage) night.date: night.sleepMinutes,
        };
        _loading = false;
      });
      return latest?.date == today;
    } catch (e) {
      debugPrint('[SLEEP_UI] session load failed: $e');
      if (!mounted || request != _nightRequest) return null;
      setState(() {
        _loading = false;
        _error = '수면 데이터를 불러오지 못했습니다. 다시 시도해 주세요.';
      });
      return null;
    }
  }

  static DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  static String _hm(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return PicPage(
      header: PicHeading("수면"),
      body: SingleChildScrollView(
        child: Padding(
          padding: pageInsets,
          child: Column(
            children: [
              if (_error != null) _buildErrorCard(),
              ..._buildNightView(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorCard() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: HealthMessageCard(message: _error!),
    );
  }

  List<Widget> _buildNightView() {
    final night = _night;
    final minutes = night?.minutes;
    return [
      RealTimeDataCard(
        dataType: DataType.Sleep,
        iconSvgPath: "assets/icons/sleep.svg",
        realTime: _loading
            ? "대기 중"
            : night == null
            ? "지난 밤 수면 없음"
            : '취침 ${_hm(night.bedtimeLocal)} · 기상 ${_hm(night.wakeLocal)}',
        realTimeData: Wrap(
          crossAxisAlignment: WrapCrossAlignment.end,
          children: [
            LocalText(
              minutes == null ? '—' : (minutes ~/ 60).toString(),
              style: TextStyle(
                color: Colors.white,
                fontSize: 28,
                fontWeight: AppFontWeight.semiBold,
              ),
            ),
            const SizedBox(width: 4),
            LocalText(
              "h",
              style: TextStyle(
                color: AppColors.lightGray,
                fontSize: 16,
                fontWeight: AppFontWeight.regular,
              ),
            ),
            const SizedBox(width: 8),
            LocalText(
              minutes == null ? '—' : (minutes % 60).toString(),
              style: TextStyle(
                color: Colors.white,
                fontSize: 28,
                fontWeight: AppFontWeight.semiBold,
              ),
            ),
            const SizedBox(width: 4),
            LocalText(
              "m",
              style: TextStyle(
                color: AppColors.lightGray,
                fontSize: 16,
                fontWeight: AppFontWeight.regular,
              ),
            ),
          ],
        ),
        isButtonExist: false,
      ),
      const SizedBox(height: 24),
      HealthChartCard(
        unit: "",
        selectedRange: _selectedRange,
        onChanged: (range) => setState(() => _selectedRange = range),
        barType: GraphType.stackedBar,
        intervalYFunc: calculateIntervalY,
        dataType: DataType.Sleep,
        sleepKind: SleepSessionKind.night,
        onSleepDayChanged: (day) {
          _selectedWakeDay = day;
          unawaited(_loadSessions());
        },
        widget: _selectedRange == ToggleRange.day ? null : _stageLegend(),
      ),
      if (_selectedRange == ToggleRange.day && !_loading && _error == null) ...[
        const SizedBox(height: 24),
        if (_daytimeCandidates.isNotEmpty) ...[
          HealthMessageCard(
            title: '주간 수면 기록·후보 (확인 필요)',
            message: [
              '링에서 받은 수면 단계 기록입니다. 야간 수면 합계에 포함하지 않습니다.',
              for (final candidate in _daytimeCandidates)
                _hm(candidate.bedtime) + ' ~ ' + _hm(candidate.wakeTime) +
                    ' · 기록된 수면 단계 ' + candidate.sleepMinutes.toString() + '분',
            ].join('\n'),
          ),
          const SizedBox(height: 24),
        ],
        RecordedTotalInsight(
          metric: RecordedTotal.sleep,
          day: _selectedWakeDay ?? _today(),
          recorded: _nightTotals,
        ),
      ],
    ];
  }

  Widget _stageLegend() {
    final korean = Localizations.localeOf(context).languageCode == 'ko';
    Widget item(Color color, SleepType stage, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(color: color, width: 16, height: 16),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            korean ? stage.koreanChartLabel : picniqueTr(context, label),
            style: const TextStyle(color: Colors.white, fontSize: 16),
          ),
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        children: [
          item(const Color(0xFFBB8EFA), SleepType.shallow, "얕은 수면"),
          item(AppColors.purple, SleepType.rem, "렘 수면"),
          item(const Color(0xFF500EAD), SleepType.deep, "깊은 수면"),
        ],
      ),
    );
  }
}
